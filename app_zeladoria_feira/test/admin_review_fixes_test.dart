import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app_zeladoria_feira/models/admin_models.dart';
import 'package:app_zeladoria_feira/models/ocorrencia_model.dart';
import 'package:app_zeladoria_feira/models/usuario_model.dart';
import 'package:app_zeladoria_feira/screens/admin/admin_shell_screen.dart';
import 'package:app_zeladoria_feira/screens/eco_mapeia_shell_screen.dart';
import 'package:app_zeladoria_feira/services/admin_pdf_service.dart';
import 'package:app_zeladoria_feira/services/admin_service.dart';
import 'package:app_zeladoria_feira/services/auth_service.dart';
import 'package:app_zeladoria_feira/services/ocorrencia_service.dart';
import 'package:app_zeladoria_feira/widgets/admin/admin_ocorrencia_detalhes_sheet.dart';
import 'package:app_zeladoria_feira/widgets/detalhes_ocorrencia_sheet.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
  });

  testWidgets(
    'C1: sessao admin local nao envia token sintetico para API EC2 nem sofre logout 401',
    (WidgetTester tester) async {
      bool enviouBearerLocal = false;
      final MockClient apiEstrita = MockClient((http.Request request) async {
        final String? authHeader = request.headers['Authorization'];
        if (authHeader != null && authHeader.contains('local_')) {
          enviouBearerLocal = true;
          return http.Response('{"detail":"Invalid JWT"}', 401);
        }
        if (request.url.path.contains('/auth/login')) {
          return http.Response('{"detail":"Not found"}', 401);
        }
        if (request.url.path.contains('/ocorrencias/minhas')) {
          return http.Response('{"detail":"Unauthorized"}', 401);
        }
        return http.Response.bytes(utf8.encode('[]'), 200);
      });

      final AuthService auth = AuthService(client: apiEstrita);
      final OcorrenciaService ocService = OcorrenciaService(client: apiEstrita);
      final AdminService adminService = AdminService(authService: auth);

      await tester.pumpWidget(
        MaterialApp(
          home: EcoMapeiaShellScreen(
            authService: auth,
            ocorrenciaService: ocService,
            adminService: adminService,
            adminPdfService: AdminPdfService(
              onEntregarPdf: (Uint8List _, String _) async {},
            ),
            validarSessaoNoServidor: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Configurações'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Modo Visitante'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'E-mail'),
        AuthService.emailAdminPadrao,
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Senha'),
        AuthService.senhaAdminPadrao,
      );
      await tester.tap(find.text('ENTRAR'));
      await tester.pumpAndSettle();

      expect(enviouBearerLocal, isFalse);
      expect(auth.isLoggedIn, isTrue);
      expect(auth.isAdmin, isTrue);
      expect(find.byType(AdminShellScreen), findsOneWidget);
    },
  );

  testWidgets(
    'I1: logout externo fecha imediatamente rotas administrativas empilhadas (AdminPerfilScreen)',
    (WidgetTester tester) async {
      final MockClient api = MockClient((_) async => http.Response('[]', 200));
      final AuthService auth = AuthService(client: api);
      await auth.login(
        email: AuthService.emailAdminPadrao,
        senha: AuthService.senhaAdminPadrao,
      );
      final OcorrenciaService ocService = OcorrenciaService(client: api);
      final AdminService adminService = AdminService(authService: auth);

      await tester.pumpWidget(
        MaterialApp(
          home: EcoMapeiaShellScreen(
            authService: auth,
            ocorrenciaService: ocService,
            adminService: adminService,
            adminPdfService: AdminPdfService(
              onEntregarPdf: (Uint8List _, String _) async {},
            ),
            validarSessaoNoServidor: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Abre tela secundária de edição de usuário empilhada sobre AdminShellScreen
      await tester.ensureVisible(find.byTooltip('Editar usuário').first);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Editar usuário').first);
      await tester.pumpAndSettle();
      expect(find.text('Editar Usuário'), findsOneWidget);

      // Logout disparado fora do botão (ex: expiração de sessão)
      await auth.logout();
      await tester.pumpAndSettle();

      expect(find.text('Editar Usuário'), findsNothing);
      expect(find.byType(AdminShellScreen), findsNothing);
    },
  );

  test(
    'I2: atualizarPerfil (/auth/me) preserva promocao ADMIN local e desconecta conta desativada',
    () async {
      final MockClient api = MockClient((http.Request req) async {
        if (req.url.path.contains('/auth/login')) {
          return http.Response.bytes(
            utf8.encode(
              jsonEncode(<String, dynamic>{
                'access_token': 'jwt_real_user_42',
                'usuario': <String, dynamic>{
                  'id_usuario': 42,
                  'nome': 'Rafael Lima',
                  'email': 'rafael@feira.br',
                  'perfil': 'USUARIO',
                },
              }),
            ),
            200,
          );
        }
        return http.Response.bytes(
          utf8.encode(
            jsonEncode(<String, dynamic>{
              'id_usuario': 42,
              'nome': 'Rafael Lima',
              'email': 'rafael@feira.br',
              'perfil': 'USUARIO',
            }),
          ),
          200,
        );
      });

      final AuthService auth = AuthService(client: api);
      await auth.sincronizarCredencialLocal(
        idUsuario: 42,
        nome: 'Rafael Lima',
        email: 'rafael@feira.br',
        perfil: 'ADMIN',
        ativo: true,
      );
      await auth.login(email: 'rafael@feira.br', senha: 'Password@123');
      expect(auth.isAdmin, isTrue);

      // /auth/me não pode rebaixar a promoção local
      await auth.atualizarPerfil();
      expect(auth.isLoggedIn, isTrue);
      expect(auth.isAdmin, isTrue);

      // Desativação local deve encerrar sessão ao validar /auth/me
      await auth.sincronizarCredencialLocal(
        idUsuario: 42,
        nome: 'Rafael Lima',
        email: 'rafael@feira.br',
        perfil: 'ADMIN',
        ativo: false,
      );
      expect(auth.isLoggedIn, isFalse);

      // Simula sessão pré-existente em storage quando conta local está inativa
      const FlutterSecureStorage storage = FlutterSecureStorage();
      await storage.write(key: 'access_token', value: 'jwt_real_user_42');
      await storage.write(key: 'id_usuario', value: '42');
      await storage.write(key: 'nome', value: 'Rafael Lima');
      await storage.write(key: 'email', value: 'rafael@feira.br');
      await storage.write(key: 'perfil', value: 'ADMIN');
      await storage.write(key: 'ativo', value: 'true');

      final AuthService authReaberto = AuthService(
        client: api,
        secureStorage: storage,
      );
      await authReaberto.carregarSessao(validarNoServidor: true);
      expect(authReaberto.isLoggedIn, isFalse);
    },
  );

  test(
    'I3: admin remoto com id colidente (id=2) pode excluir Maria Silva e nao sobrescreve e-mail duplicado',
    () async {
      final AuthService auth = AuthService(
        client: MockClient((_) async => http.Response('{}', 401)),
      );
      final AdminService admin = AdminService(authService: auth);
      await admin.inicializar();

      // Admin autenticado no EC2 com idUsuario == 2 (mesmo id da seed Maria Silva)
      const UsuarioModel adminRemotoId2 = UsuarioModel(
        idUsuario: 2,
        nome: 'Gestor EC2',
        email: 'gestor.ec2@feira.ba.gov.br',
        perfil: 'ADMIN',
      );
      final AdminUsuario maria = admin.usuarios.firstWhere(
        (AdminUsuario u) => u.email == 'maria@email.com',
      );
      expect(maria.id, 2);

      // Não deve colidir com Maria Silva
      await admin.excluirUsuario(ator: adminRemotoId2, idUsuario: maria.id);
      expect(
        admin.usuarios.any((AdminUsuario u) => u.email == 'maria@email.com'),
        isFalse,
      );

      // Troca de e-mail em atualizarDadosPerfilLocal bloqueia duplicidade
      await auth.login(
        email: AuthService.emailAdminPadrao,
        senha: AuthService.senhaAdminPadrao,
      );
      await auth.sincronizarCredencialLocal(
        idUsuario: 99,
        nome: 'Outro Usuario',
        email: 'outro@ecomapeia.com.br',
        perfil: 'USUARIO',
        ativo: true,
        senhaPlaintext: 'Outro@2026',
      );
      await expectLater(
        () => auth.atualizarDadosPerfilLocal(
          nome: 'João Admin',
          email: 'outro@ecomapeia.com.br',
        ),
        throwsA(isA<AuthApiException>()),
      );
    },
  );

  testWidgets(
    'I4: StatusColetaBadge exibe verde para RESOLVIDA e neutro para INVALIDADA',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: <Widget>[
                StatusColetaBadge(status: 'RESOLVIDA'),
                StatusColetaBadge(status: 'INVALIDADA'),
              ],
            ),
          ),
        ),
      );

      final List<Container> containers = tester
          .widgetList<Container>(find.byType(Container))
          .toList();
      final BoxDecoration decResolvida =
          containers[0].decoration! as BoxDecoration;
      final BoxDecoration decInvalidada =
          containers[1].decoration! as BoxDecoration;

      expect(decResolvida.color, const Color(0xFFDCFCE7));
      expect(decInvalidada.color, const Color(0xFFE2E8F0));
    },
  );

  test(
    'I5: inferirRegiao usa fronteira de palavra e nao confunde "simples" com bairro SIM nem "sobre" com Sobradinho',
    () {
      const OcorrenciaModel santaMonica = OcorrenciaModel(
        idOcorrencia: 1,
        latitude: -12.2590,
        longitude: -38.9410,
        categoriaResiduo: 'ENTULHO',
        descricao: 'Descarte simples sobre a calçada em Santa Mônica',
        dataHoraRegistro: '10/12/2026 09:00',
        statusColeta: 'PENDENTE',
        fotos: <String>[],
      );
      const OcorrenciaModel bairroSim = OcorrenciaModel(
        idOcorrencia: 2,
        latitude: -12.2420,
        longitude: -38.9380,
        categoriaResiduo: 'ELETRONICO',
        descricao: 'Monitores descartados no bairro SIM',
        dataHoraRegistro: '10/12/2026 09:30',
        statusColeta: 'PENDENTE',
        fotos: <String>[],
      );

      expect(AdminService.inferirRegiao(santaMonica), 'Santa Mônica');
      expect(AdminService.inferirRegiao(bairroSim), 'SIM');
    },
  );

  testWidgets(
    'I6: dialogo de invalidacao e scrollable (nao da overflow em 320x568 com fonte 1.5x)',
    (WidgetTester tester) async {
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      tester.view.physicalSize = const Size(320, 568);

      final AuthService auth = AuthService(
        client: MockClient((_) async => http.Response('{}', 401)),
      );
      await auth.login(
        email: AuthService.emailAdminPadrao,
        senha: AuthService.senhaAdminPadrao,
      );
      final AdminService admin = AdminService(authService: auth);
      await admin.inicializar();

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 568),
            textScaler: TextScaler.linear(1.5),
          ),
          child: MaterialApp(
            home: Scaffold(
              body: AdminOcorrenciaDetalhesSheet(
                ocorrencia: admin.ocorrencias.first,
                adminService: admin,
                authService: auth,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Invalidar denúncia'));
      await tester.tap(find.text('Invalidar denúncia'));
      await tester.pumpAndSettle();

      final AlertDialog dialog = tester.widget<AlertDialog>(
        find.byType(AlertDialog),
      );
      expect(dialog.scrollable, isTrue);
      expect(tester.takeException(), isNull);
    },
  );
}

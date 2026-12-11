import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app_zeladoria_feira/screens/admin/admin_shell_screen.dart';
import 'package:app_zeladoria_feira/screens/eco_mapeia_shell_screen.dart';
import 'package:app_zeladoria_feira/services/admin_pdf_service.dart';
import 'package:app_zeladoria_feira/services/admin_service.dart';
import 'package:app_zeladoria_feira/services/auth_service.dart';
import 'package:app_zeladoria_feira/services/ocorrencia_service.dart';

MockClient _criarMockApiOcorrencias() {
  final List<Map<String, dynamic>> ocorrencias = <Map<String, dynamic>>[
    <String, dynamic>{
      'id_ocorrencia': 10,
      'latitude': -12.2564,
      'longitude': -38.9560,
      'categoria_residuo': 'ENTULHO',
      'descricao': 'Av. Getúlio Vargas, Centro - Feira de Santana',
      'data_hora_registro': '10/12/2026 09:00',
      'status_coleta': 'PENDENTE',
      'fotos': <String>[],
    },
    <String, dynamic>{
      'id_ocorrencia': 11,
      'latitude': -12.2610,
      'longitude': -38.9520,
      'categoria_residuo': 'BIOLOGICO',
      'descricao': 'Kalilândia, próximo à unidade de saúde',
      'data_hora_registro': '10/12/2026 11:30',
      'status_coleta': 'PENDENTE',
      'fotos': <String>[],
    },
  ];
  return MockClient((http.Request request) async {
    if (request.url.path.contains('/auth/login')) {
      return http.Response('{"detail":"Não encontrado"}', 401);
    }
    return http.Response.bytes(utf8.encode(jsonEncode(ocorrencias)), 200);
  });
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
  });

  testWidgets(
    'login como administrador redireciona automaticamente ao AdminShellScreen e logout volta ao modo cidadao',
    (WidgetTester tester) async {
      final MockClient mock = _criarMockApiOcorrencias();
      final AuthService auth = AuthService(client: mock);
      final OcorrenciaService ocService = OcorrenciaService(client: mock);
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

      // Começa no fluxo cidadão (Modo Visitante)
      expect(find.text('Juntos por uma cidade mais verde!'), findsOneWidget);
      expect(find.byType(AdminShellScreen), findsNothing);

      // Faz login como administrador pela tela AuthScreen (via Configurações -> Modo Visitante)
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

      // Deve redirecionar automaticamente para o AdminShellScreen na aba Início (Painel Administrativo)
      expect(find.byType(AdminShellScreen), findsOneWidget);
      expect(find.text('Painel Administrativo'), findsOneWidget);
      expect(find.text('Visão Geral do Sistema'), findsOneWidget);
      expect(find.text('Gerenciar Usuários'), findsOneWidget);
      expect(find.text('Relatórios'), findsWidgets);
      expect(find.text('Configurações'), findsWidgets);

      // Aba Configurações exibe diretamente Minha Conta (Admin) (Imagem 2)
      await tester.tap(find.text('Configurações').last);
      await tester.pumpAndSettle();
      expect(find.text('Minha Conta (Admin)'), findsOneWidget);
      expect(find.text('Editar Perfil'), findsOneWidget);
      expect(find.text('Sair da Conta'), findsOneWidget);

      // Aba Relatórios exibe tela de Relatórios
      await tester.tap(find.text('Relatórios').last);
      await tester.pumpAndSettle();
      expect(find.text('Geral'), findsOneWidget);

      // Volta para Início (Painel Administrativo com pílulas)
      await tester.tap(find.text('Início').last);
      await tester.pumpAndSettle();
      expect(find.text('Gerenciar Usuários'), findsOneWidget);

      // Resolve ocorrência #10 e ativa Modo de Manutenção
      await adminService.resolverOcorrencia(
        ator: auth.usuario,
        idOcorrencia: 10,
      );
      await adminService.atualizarConfiguracoes(
        ator: auth.usuario,
        novasConfiguracoes: adminService.configuracoes.copyWith(
          modoManutencao: true,
        ),
      );
      await tester.pumpAndSettle();

      // Encerra sessão e verifica retorno ao modo cidadão com banner de manutenção e status atualizado
      await auth.logout();
      await tester.pumpAndSettle();

      expect(find.byType(AdminShellScreen), findsNothing);
      expect(find.text('Acesso Administrativo'), findsOneWidget);

      await tester.tap(find.text('Histórico'));
      await tester.pumpAndSettle();
      expect(find.text('Resolvido'), findsWidgets);
    },
  );

  testWidgets(
    'AdminShellScreen renderiza todas as abas sem overflow em 320x568 com fonte 1.5x e em 1280x800',
    (WidgetTester tester) async {
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final MockClient mock = _criarMockApiOcorrencias();
      final AuthService auth = AuthService(client: mock);
      await auth.login(
        email: AuthService.emailAdminPadrao,
        senha: AuthService.senhaAdminPadrao,
      );
      final OcorrenciaService ocService = OcorrenciaService(client: mock);
      final AdminService adminService = AdminService(authService: auth);
      await adminService.inicializar();

      final List<String> errosLayout = <String>[];
      final void Function(FlutterErrorDetails)? onErrorOriginal =
          FlutterError.onError;
      FlutterError.onError = (FlutterErrorDetails details) {
        errosLayout.add(details.toString());
        onErrorOriginal?.call(details);
      };
      addTearDown(() => FlutterError.onError = onErrorOriginal);

      tester.view.physicalSize = const Size(320, 568);
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 568),
            textScaler: TextScaler.linear(1.5),
          ),
          child: MaterialApp(
            home: AdminShellScreen(
              authService: auth,
              ocorrenciaService: ocService,
              adminService: adminService,
              pdfService: AdminPdfService(
                onEntregarPdf: (Uint8List _, String _) async {},
              ),
              onConfirmarLogout: () async => auth.logout(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final Object? errInicial = tester.takeException();
      expect(
        errInicial,
        isNull,
        reason: errosLayout.join('\n---\n'),
      );

      for (final String aba in <String>[
        'Início',
        'Mapa',
        'Relatórios',
        'Configurações',
      ]) {
        await tester.tap(find.text(aba).last);
        await tester.pumpAndSettle();
        final Object? errAba = tester.takeException();
        expect(
          errAba,
          isNull,
          reason: errosLayout.join('\n---\n'),
        );
      }

      // Redimensionar para desktop 1280x800
      tester.view.physicalSize = const Size(1280, 800);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
}

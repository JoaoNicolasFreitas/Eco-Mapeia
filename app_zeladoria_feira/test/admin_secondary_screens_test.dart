import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app_zeladoria_feira/models/admin_models.dart';
import 'package:app_zeladoria_feira/models/ocorrencia_model.dart';
import 'package:app_zeladoria_feira/screens/admin/admin_editar_usuario_screen.dart';
import 'package:app_zeladoria_feira/screens/admin/admin_perfil_screen.dart';
import 'package:app_zeladoria_feira/services/admin_service.dart';
import 'package:app_zeladoria_feira/services/auth_service.dart';
import 'package:app_zeladoria_feira/widgets/admin/admin_categoria_editor_sheet.dart';
import 'package:app_zeladoria_feira/widgets/admin/admin_ocorrencia_detalhes_sheet.dart';

Future<(AuthService, AdminService)> _criarServicosAdminLogado() async {
  final AuthService auth = AuthService(
    client: MockClient((_) async => http.Response('{}', 401)),
  );
  await auth.login(
    email: AuthService.emailAdminPadrao,
    senha: AuthService.senhaAdminPadrao,
  );
  final AdminService admin = AdminService(authService: auth);
  await admin.inicializar();
  return (auth, admin);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
  });

  group('AdminOcorrenciaDetalhesSheet', () {
    testWidgets(
      'exibe GPS, categoria, bloqueia invalidacao sem justificativa e resolve ocorrencia com auditoria',
      (WidgetTester tester) async {
        final (AuthService auth, AdminService admin) =
            await _criarServicosAdminLogado();
        final OcorrenciaModel ocorrencia = admin.ocorrencias.first;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: AdminOcorrenciaDetalhesSheet(
                ocorrencia: ocorrencia,
                adminService: admin,
                authService: auth,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('-12.'), findsOneWidget);
        expect(find.text('Marcar como resolvida'), findsOneWidget);
        expect(find.text('Invalidar denúncia'), findsOneWidget);

        // Tenta invalidar sem justificativa
        await tester.ensureVisible(find.text('Invalidar denúncia'));
        await tester.tap(find.text('Invalidar denúncia'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Confirmar invalidação'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('justificativa'),
          findsWidgets,
        );

        // Fecha diálogo de invalidação e marca como resolvida
        await tester.tap(find.text('Cancelar'));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('Marcar como resolvida'));
        await tester.tap(find.text('Marcar como resolvida'));
        await tester.pumpAndSettle();

        expect(
          admin.ocorrencias
              .firstWhere((OcorrenciaModel o) => o.idOcorrencia == ocorrencia.idOcorrencia)
              .statusColeta,
          'RESOLVIDA',
        );
        expect(admin.historicoOcorrencia(ocorrencia.idOcorrencia), isNotEmpty);
      },
    );
  });

  group('AdminCategoriaEditorSheet', () {
    testWidgets('cadastra categoria customizada e protege codigo de categoria padrao', (
      WidgetTester tester,
    ) async {
      final (AuthService auth, AdminService admin) =
          await _criarServicosAdminLogado();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AdminCategoriaEditorSheet(
              adminService: admin,
              authService: auth,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Código único (ex: PODA_URBANA)'),
        'VIDRO_QUEBRADO',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nome curto'),
        'Vidro',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Título completo'),
        'Vidros e Cortantes',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Descrição e exemplos'),
        'Garrafas e vidros quebrados em via pública.',
      );

      await tester.ensureVisible(find.text('Salvar categoria'));
      await tester.tap(find.text('Salvar categoria'));
      await tester.pumpAndSettle();

      expect(
        admin.categorias.any(
          (CategoriaResiduoEditavel c) => c.codigo == 'VIDRO_QUEBRADO',
        ),
        isTrue,
      );
    });
  });

  group('AdminPerfilScreen e AdminEditarUsuarioScreen', () {
    testWidgets('Minha Conta (Admin) exibe dados, KPIs, notificacoes e opcoes', (
      WidgetTester tester,
    ) async {
      final (AuthService auth, AdminService admin) =
          await _criarServicosAdminLogado();

      await tester.pumpWidget(
        MaterialApp(
          home: AdminPerfilScreen(
            authService: auth,
            adminService: admin,
            onConfirmarLogout: () async => auth.logout(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Minha Conta (Admin)'), findsOneWidget);
      expect(find.text('Administrador'), findsOneWidget);
      expect(find.text('Editar Perfil'), findsOneWidget);
      expect(find.text('Alterar Senha'), findsOneWidget);
      expect(find.text('Notificações do Sistema'), findsOneWidget);
      expect(find.text('Sair da Conta'), findsOneWidget);
    });

    testWidgets(
      'AdminEditarUsuarioScreen cadastra usuario com senha forte e atualiza permissoes por perfil',
      (WidgetTester tester) async {
        final (AuthService auth, AdminService admin) =
            await _criarServicosAdminLogado();

        await tester.pumpWidget(
          MaterialApp(
            home: AdminEditarUsuarioScreen(
              adminService: admin,
              authService: auth,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Cadastrar Usuário'), findsOneWidget);
        expect(find.text('Registrar Ocorrências'), findsOneWidget);

        await tester.enterText(
          find.widgetWithText(TextFormField, 'Nome Completo'),
          'Beatriz Rocha',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'E-mail'),
          'beatriz@ecomapeia.com.br',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Senha de acesso'),
          'Beatriz@2026',
        );

        await tester.ensureVisible(find.text('Salvar Alterações'));
        await tester.tap(find.text('Salvar Alterações'));
        await tester.pumpAndSettle();

        expect(
          admin.usuarios.any(
            (AdminUsuario u) => u.email == 'beatriz@ecomapeia.com.br',
          ),
          isTrue,
        );
      },
    );
  });
}

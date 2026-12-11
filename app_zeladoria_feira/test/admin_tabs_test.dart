import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app_zeladoria_feira/screens/admin/admin_dashboard_tab.dart';
import 'package:app_zeladoria_feira/screens/admin/admin_gestao_tab.dart';
import 'package:app_zeladoria_feira/screens/admin/admin_relatorios_tab.dart';
import 'package:app_zeladoria_feira/services/admin_pdf_service.dart';
import 'package:app_zeladoria_feira/services/admin_service.dart';
import 'package:app_zeladoria_feira/services/auth_service.dart';

Future<(AuthService, AdminService)> _criarAmbienteAdmin() async {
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

  testWidgets('AdminDashboardTab exibe KPIs, graficos e pendencias', (
    WidgetTester tester,
  ) async {
    final (AuthService auth, AdminService admin) = await _criarAmbienteAdmin();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AdminDashboardTab(
            adminService: admin,
            authService: auth,
            carregando: false,
            onAtualizar: () async {},
            onAbrirPerfil: () {},
            onIrParaGestao: (_) {},
            onIrParaRelatorios: () {},
            onAbrirOcorrencia: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Dashboard Administrativo'), findsOneWidget);
    expect(find.text('Ocorrências'), findsWidgets);
    expect(find.text('Pendentes'), findsWidgets);
    expect(find.text('Resolvidas'), findsWidgets);
    expect(find.text('Invalidadas'), findsWidgets);
    expect(find.text('Usuários'), findsWidgets);
    expect(find.text('Evolução das Ocorrências'), findsOneWidget);
  });

  testWidgets(
    'AdminRelatoriosTab exibe filtros, regioes e aciona exportacao PDF',
    (WidgetTester tester) async {
      final (AuthService auth, AdminService admin) =
          await _criarAmbienteAdmin();
      bool pdfExportado = false;
      final AdminPdfService pdfService = AdminPdfService(
        onEntregarPdf: (Uint8List bytes, String filename) async {
          pdfExportado = bytes.isNotEmpty && filename.endsWith('.pdf');
        },
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AdminRelatoriosTab(
              adminService: admin,
              authService: auth,
              pdfService: pdfService,
              onVoltarInicio: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Relatórios'), findsOneWidget);
      expect(find.text('Geral'), findsOneWidget);
      expect(find.text('Ocorrências'), findsWidgets);
      expect(find.text('Usuários'), findsWidgets);
      await tester.scrollUntilVisible(
        find.text('Categorias Mais Reportadas'),
        200,
      );
      expect(find.text('Categorias Mais Reportadas'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Exportar Relatório (PDF)'),
        200,
      );
      await tester.tap(find.text('Exportar Relatório (PDF)'));
      await tester.pumpAndSettle();

      expect(pdfExportado, isTrue);
    },
  );

  testWidgets(
    'AdminGestaoTab reproduz Painel Administrativo e navega pelas 5 pilulas de gestao',
    (WidgetTester tester) async {
      final (AuthService auth, AdminService admin) =
          await _criarAmbienteAdmin();
      AdminSecaoGestao secao = AdminSecaoGestao.usuarios;

      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) {
              return Scaffold(
                body: AdminGestaoTab(
                  adminService: admin,
                  authService: auth,
                  secaoAtiva: secao,
                  onSecaoChanged: (AdminSecaoGestao nova) =>
                      setState(() => secao = nova),
                  onAtualizar: () async {},
                  onAbrirPerfil: () {},
                  onIrParaRelatorios: () {},
                  onAbrirOcorrencia: (_) {},
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Pílula Usuários (Imagem 1)
      expect(find.text('Painel Administrativo'), findsOneWidget);
      expect(find.text('Visão Geral do Sistema'), findsOneWidget);
      expect(find.text('Gerenciar Usuários'), findsOneWidget);
      expect(find.text('João Nicolas Freitas'), findsOneWidget);
      final Finder scrollVertical = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('Ações Rápidas'),
        200,
        scrollable: scrollVertical,
      );
      expect(find.text('Ações Rápidas'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Visão Geral do Sistema'),
        -200,
        scrollable: scrollVertical,
      );

      // Pílula Ocorrências
      await tester.tap(find.text('Ocorrências').last);
      await tester.pumpAndSettle();
      expect(find.text('Gerenciar Ocorrências'), findsOneWidget);

      // Pílula Categorias
      await tester.tap(find.text('Categorias'));
      await tester.pumpAndSettle();
      expect(find.text('Gerenciar Categorias'), findsOneWidget);
      expect(find.text('Risco Biológico / Hospitalar'), findsOneWidget);

      // Pílula Configurações
      await tester.ensureVisible(find.text('Configurações'));
      await tester.tap(find.text('Configurações'));
      await tester.pumpAndSettle();
      expect(find.text('Configurações do Sistema'), findsOneWidget);
      expect(find.text('Modo de Manutenção'), findsOneWidget);

      // Pílula Auditoria
      await tester.ensureVisible(find.text('Auditoria'));
      await tester.tap(find.text('Auditoria'));
      await tester.pumpAndSettle();
      expect(find.text('Auditoria e Segurança'), findsOneWidget);
    },
  );
}

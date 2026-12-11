import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:app_zeladoria_feira/models/admin_models.dart';
import 'package:app_zeladoria_feira/models/ocorrencia_model.dart';
import 'package:app_zeladoria_feira/services/admin_pdf_service.dart';
import 'package:app_zeladoria_feira/widgets/admin/admin_charts.dart';

const RelatorioMetricasAdmin _metricasTeste = RelatorioMetricasAdmin(
  totalOcorrencias: 128,
  pendentes: 16,
  resolvidas: 112,
  invalidadas: 4,
  totalUsuarios: 2845,
  usuariosAtivos: 2790,
  novosUsuariosPeriodo: 241,
  taxaResolucaoPercentual: 87.5,
  evolucao: <PontoEvolucaoAdmin>[
    PontoEvolucaoAdmin(rotulo: '01/12', valor: 18),
    PontoEvolucaoAdmin(rotulo: '08/12', valor: 34),
    PontoEvolucaoAdmin(rotulo: '15/12', valor: 28),
    PontoEvolucaoAdmin(rotulo: '22/12', valor: 48),
  ],
  categorias: <ItemCategoriaRelatorio>[
    ItemCategoriaRelatorio(
      codigo: 'ENTULHO',
      nome: 'Entulho',
      corValue: 0xFFF59E0B,
      quantidade: 42,
      percentual: 32.8,
    ),
    ItemCategoriaRelatorio(
      codigo: 'ORGANICO',
      nome: 'Orgânico',
      corValue: 0xFF16A34A,
      quantidade: 36,
      percentual: 28.1,
    ),
    ItemCategoriaRelatorio(
      codigo: 'CUSTOM_REMOVIDA',
      nome: 'CUSTOM_REMOVIDA',
      corValue: 0xFF64748B,
      quantidade: 50,
      percentual: 39.1,
    ),
  ],
  regioes: <ItemRegiaoRelatorio>[
    ItemRegiaoRelatorio(regiao: 'Centro', quantidade: 52, resolvidas: 46),
    ItemRegiaoRelatorio(regiao: 'Kalilândia', quantidade: 31, resolvidas: 27),
  ],
);

void main() {
  group('AdminPdfService', () {
    test('gera documento PDF binario valido com cabecalho %PDF-', () async {
      const AdminPdfService pdfService = AdminPdfService();
      final Uint8List bytes = await pdfService.gerarPdfBytes(
        metricas: _metricasTeste,
        ocorrencias: const <OcorrenciaModel>[
          OcorrenciaModel(
            idOcorrencia: 10,
            latitude: -12.2564,
            longitude: -38.9560,
            categoriaResiduo: 'ENTULHO',
            descricao: 'Entulho em terreno baldio no Centro',
            dataHoraRegistro: '10/12/2026 09:30',
            statusColeta: 'PENDENTE',
            fotos: <String>[],
          ),
        ],
        periodoRotulo: '01/12/2026 - 31/12/2026',
        nomeAdministrador: 'João Nicolas Freitas',
      );

      expect(bytes.length, greaterThan(500));
      expect(String.fromCharCodes(bytes.sublist(0, 5)), '%PDF-');
    });

    test('exportarRelatorio entrega arquivo .pdf mesmo com lista vazia', () async {
      Uint8List? bytesEntregues;
      String? nomeArquivo;
      final AdminPdfService pdfService = AdminPdfService(
        onEntregarPdf: (Uint8List bytes, String filename) async {
          bytesEntregues = bytes;
          nomeArquivo = filename;
        },
      );

      await pdfService.exportarRelatorio(
        metricas: _metricasTeste,
        ocorrencias: const <OcorrenciaModel>[],
        periodoRotulo: 'Todos os períodos',
        nomeAdministrador: 'João Nicolas Freitas',
      );

      expect(bytesEntregues, isNotNull);
      expect(String.fromCharCodes(bytesEntregues!.sublist(0, 5)), '%PDF-');
      expect(nomeArquivo, isNotNull);
      expect(nomeArquivo!.endsWith('.pdf'), isTrue);
    });
  });

  group('AdminCharts', () {
    testWidgets(
      'renderiza graficos de evolucao e categorias sem overflow em 320px e com estado vazio',
      (WidgetTester tester) async {
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        tester.view.physicalSize = const Size(320, 640);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: <Widget>[
                    AdminEvolucaoLineChart(pontos: _metricasTeste.evolucao),
                    const SizedBox(height: 12),
                    AdminCategoriasPieChart(itens: _metricasTeste.categorias),
                    const SizedBox(height: 12),
                    const AdminEvolucaoLineChart(pontos: <PontoEvolucaoAdmin>[]),
                    const SizedBox(height: 12),
                    const AdminCategoriasPieChart(
                      itens: <ItemCategoriaRelatorio>[],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Entulho'), findsOneWidget);
        expect(find.text('CUSTOM_REMOVIDA'), findsOneWidget);
      },
    );
  });
}

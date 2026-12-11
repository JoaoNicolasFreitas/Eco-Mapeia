import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../models/admin_models.dart';
import '../models/ocorrencia_model.dart';

typedef PdfDeliveryCallback =
    Future<void> Function(Uint8List bytes, String filename);

class AdminPdfService {
  const AdminPdfService({this.onEntregarPdf});

  final PdfDeliveryCallback? onEntregarPdf;

  static const PdfColor _verdeEscuro = PdfColor.fromInt(0xFF10491E);
  static const PdfColor _verdeFloresta = PdfColor.fromInt(0xFF1B5E20);
  static const PdfColor _mentaSuave = PdfColor.fromInt(0xFFE6F4E7);
  static const PdfColor _bordaClara = PdfColor.fromInt(0xFFDCE8DE);
  static const PdfColor _textoEscuro = PdfColor.fromInt(0xFF163A24);
  static const PdfColor _textoSecundario = PdfColor.fromInt(0xFF4B6354);

  Future<Uint8List> gerarPdfBytes({
    required RelatorioMetricasAdmin metricas,
    required List<OcorrenciaModel> ocorrencias,
    required String periodoRotulo,
    required String nomeAdministrador,
  }) async {
    final pw.Document doc = pw.Document(
      title: 'Relatorio Administrativo EcoMapeia',
      author: _seguroPdf(nomeAdministrador),
    );
    final DateTime agora = DateTime.now();
    final String geradoEm =
        '${agora.day.toString().padLeft(2, '0')}/${agora.month.toString().padLeft(2, '0')}/${agora.year} '
        '${agora.hour.toString().padLeft(2, '0')}:${agora.minute.toString().padLeft(2, '0')}';

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (pw.Context context) {
          return <pw.Widget>[
            pw.Container(
              padding: const pw.EdgeInsets.all(16),
              decoration: pw.BoxDecoration(
                color: _verdeEscuro,
                borderRadius: pw.BorderRadius.circular(10),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: <pw.Widget>[
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: <pw.Widget>[
                      pw.Text(
                        'EcoMapeia 1.0 - Relatorio Administrativo',
                        style: pw.TextStyle(
                          color: PdfColors.white,
                          fontSize: 16,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        'Periodo: ${_seguroPdf(periodoRotulo)}',
                        style: const pw.TextStyle(
                          color: PdfColors.white,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: <pw.Widget>[
                      pw.Text(
                        'Gerado em: $geradoEm',
                        style: const pw.TextStyle(
                          color: PdfColors.white,
                          fontSize: 9.5,
                        ),
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        'Responsavel: ${_seguroPdf(nomeAdministrador)}',
                        style: const pw.TextStyle(
                          color: PdfColors.white,
                          fontSize: 9.5,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 16),
            pw.Text(
              'Resumo Executivo',
              style: pw.TextStyle(
                color: _textoEscuro,
                fontSize: 13,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 8),
            pw.Row(
              children: <pw.Widget>[
                _blocoKpiPdf('Ocorrencias', '${metricas.totalOcorrencias}'),
                pw.SizedBox(width: 8),
                _blocoKpiPdf('Resolvidas', '${metricas.resolvidas}'),
                pw.SizedBox(width: 8),
                _blocoKpiPdf('Pendentes', '${metricas.pendentes}'),
                pw.SizedBox(width: 8),
                _blocoKpiPdf('Invalidadas', '${metricas.invalidadas}'),
              ],
            ),
            pw.SizedBox(height: 8),
            pw.Row(
              children: <pw.Widget>[
                _blocoKpiPdf('Usuarios', '${metricas.totalUsuarios}'),
                pw.SizedBox(width: 8),
                _blocoKpiPdf('Usuarios Ativos', '${metricas.usuariosAtivos}'),
                pw.SizedBox(width: 8),
                _blocoKpiPdf(
                  'Taxa de Resolucao',
                  '${metricas.taxaResolucaoPercentual.toStringAsFixed(1)}%',
                ),
              ],
            ),
            pw.SizedBox(height: 18),
            pw.Text(
              'Categorias Mais Registradas',
              style: pw.TextStyle(
                color: _textoEscuro,
                fontSize: 13,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 6),
            if (metricas.categorias.isEmpty)
              pw.Text(
                'Nenhuma ocorrencia registrada no periodo selecionado.',
                style: const pw.TextStyle(color: _textoSecundario, fontSize: 10),
              )
            else
              pw.TableHelper.fromTextArray(
                headerStyle: pw.TextStyle(
                  color: PdfColors.white,
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 10,
                ),
                headerDecoration: const pw.BoxDecoration(
                  color: _verdeFloresta,
                ),
                cellStyle: const pw.TextStyle(
                  color: _textoEscuro,
                  fontSize: 9.5,
                ),
                border: pw.TableBorder.all(color: _bordaClara, width: 0.6),
                headers: const <String>['Categoria', 'Quantidade', 'Participacao'],
                data: metricas.categorias
                    .map(
                      (ItemCategoriaRelatorio item) => <String>[
                        _seguroPdf(item.nome),
                        '${item.quantidade}',
                        '${item.percentual.toStringAsFixed(1)}%',
                      ],
                    )
                    .toList(),
              ),
            pw.SizedBox(height: 18),
            pw.Text(
              'Ocorrencias por Regiao',
              style: pw.TextStyle(
                color: _textoEscuro,
                fontSize: 13,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 6),
            if (metricas.regioes.isEmpty)
              pw.Text(
                'Sem dados regionais para o periodo selecionado.',
                style: const pw.TextStyle(color: _textoSecundario, fontSize: 10),
              )
            else
              pw.TableHelper.fromTextArray(
                headerStyle: pw.TextStyle(
                  color: PdfColors.white,
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 10,
                ),
                headerDecoration: const pw.BoxDecoration(
                  color: _verdeFloresta,
                ),
                cellStyle: const pw.TextStyle(
                  color: _textoEscuro,
                  fontSize: 9.5,
                ),
                border: pw.TableBorder.all(color: _bordaClara, width: 0.6),
                headers: const <String>['Regiao / Bairro', 'Total', 'Resolvidas'],
                data: metricas.regioes
                    .map(
                      (ItemRegiaoRelatorio item) => <String>[
                        _seguroPdf(item.regiao),
                        '${item.quantidade}',
                        '${item.resolvidas}',
                      ],
                    )
                    .toList(),
              ),
            pw.SizedBox(height: 18),
            pw.Text(
              'Detalhamento de Ocorrencias (${ocorrencias.length})',
              style: pw.TextStyle(
                color: _textoEscuro,
                fontSize: 13,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 6),
            if (ocorrencias.isEmpty)
              pw.Text(
                'Nenhuma ocorrencia listada para o periodo filtrado.',
                style: const pw.TextStyle(color: _textoSecundario, fontSize: 10),
              )
            else
              pw.TableHelper.fromTextArray(
                headerStyle: pw.TextStyle(
                  color: PdfColors.white,
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 9.5,
                ),
                headerDecoration: const pw.BoxDecoration(
                  color: _verdeFloresta,
                ),
                cellStyle: const pw.TextStyle(
                  color: _textoEscuro,
                  fontSize: 8.5,
                ),
                border: pw.TableBorder.all(color: _bordaClara, width: 0.5),
                headers: const <String>[
                  'ID',
                  'Categoria',
                  'Status',
                  'Data',
                  'Descricao',
                ],
                data: ocorrencias
                    .take(60)
                    .map(
                      (OcorrenciaModel o) => <String>[
                        '#${o.idOcorrencia}',
                        _seguroPdf(o.categoriaResiduo),
                        _seguroPdf(o.statusColeta),
                        _seguroPdf(o.dataHoraRegistro),
                        _seguroPdf(o.descricao),
                      ],
                    )
                    .toList(),
              ),
          ];
        },
      ),
    );

    return doc.save();
  }

  Future<Uint8List> exportarRelatorio({
    required RelatorioMetricasAdmin metricas,
    required List<OcorrenciaModel> ocorrencias,
    required String periodoRotulo,
    required String nomeAdministrador,
  }) async {
    final Uint8List bytes = await gerarPdfBytes(
      metricas: metricas,
      ocorrencias: ocorrencias,
      periodoRotulo: periodoRotulo,
      nomeAdministrador: nomeAdministrador,
    );
    final DateTime agora = DateTime.now();
    final String filename =
        'relatorio_ecomapeia_${agora.year}${agora.month.toString().padLeft(2, '0')}${agora.day.toString().padLeft(2, '0')}.pdf';

    if (onEntregarPdf != null) {
      await onEntregarPdf!(bytes, filename);
    } else {
      await Printing.sharePdf(bytes: bytes, filename: filename);
    }
    return bytes;
  }

  static pw.Widget _blocoKpiPdf(String titulo, String valor) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: pw.BoxDecoration(
          color: _mentaSuave,
          borderRadius: pw.BorderRadius.circular(8),
          border: pw.Border.all(color: _bordaClara, width: 0.7),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: <pw.Widget>[
            pw.Text(
              titulo,
              style: const pw.TextStyle(color: _textoSecundario, fontSize: 8.5),
            ),
            pw.SizedBox(height: 3),
            pw.Text(
              valor,
              style: pw.TextStyle(
                color: _textoEscuro,
                fontSize: 14,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Garante compatibilidade com a fonte embutida Latin-1 do pacote pdf.
  static String _seguroPdf(String texto) {
    final StringBuffer buffer = StringBuffer();
    for (final int rune in texto.runes) {
      if (rune == 0x2022) {
        buffer.write('-');
      } else if (rune >= 0x20 && rune <= 0xFF) {
        buffer.writeCharCode(rune);
      } else if (rune == 0x0A || rune == 0x0D || rune == 0x09) {
        buffer.write(' ');
      }
    }
    return buffer.toString().trim();
  }
}

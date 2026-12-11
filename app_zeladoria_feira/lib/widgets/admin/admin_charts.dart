import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../models/admin_models.dart';
import '../eco_header_curvo.dart';

/// Gráfico de linha e área suave para evolução de ocorrências (fiel à referência).
class AdminEvolucaoLineChart extends StatelessWidget {
  const AdminEvolucaoLineChart({
    super.key,
    required this.pontos,
    this.altura = 156,
  });

  final List<PontoEvolucaoAdmin> pontos;
  final double altura;

  @override
  Widget build(BuildContext context) {
    if (pontos.isEmpty) {
      return Container(
        height: 110,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: EcoThemeTokens.surface,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Text(
          'Sem registros no período para traçar a evolução.',
          textAlign: TextAlign.center,
          style: TextStyle(color: EcoThemeTokens.inkMuted, fontSize: 12.5),
        ),
      );
    }

    final int maxValor = math.max(
      1,
      pontos
          .map((PontoEvolucaoAdmin p) => p.valor)
          .reduce((int a, int b) => a > b ? a : b),
    );
    final int topoEixo = ((maxValor / 5).ceil() * 5).clamp(5, 100000);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SizedBox(
          height: altura,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              SizedBox(
                width: 32,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    _rotuloEixo('$topoEixo'),
                    _rotuloEixo('${(topoEixo / 2).round()}'),
                    _rotuloEixo('0'),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: CustomPaint(
                  painter: _EvolucaoLinePainter(
                    pontos: pontos,
                    topoEixo: topoEixo.toDouble(),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.only(left: 40),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: _selecionarRotulosX(pontos)
                .map(
                  (String rotulo) => Flexible(
                    child: Text(
                      rotulo,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: EcoThemeTokens.inkMuted,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
        ),
      ],
    );
  }

  static Widget _rotuloEixo(String texto) {
    return Text(
      texto,
      style: const TextStyle(
        fontSize: 10.5,
        color: EcoThemeTokens.inkMuted,
        fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
      ),
    );
  }

  static List<String> _selecionarRotulosX(List<PontoEvolucaoAdmin> pontos) {
    if (pontos.length <= 5) {
      return pontos.map((PontoEvolucaoAdmin p) => p.rotulo).toList();
    }
    final int passo = (pontos.length / 4).floor().clamp(1, pontos.length);
    final List<String> selecionados = <String>[];
    for (int i = 0; i < pontos.length; i += passo) {
      selecionados.add(pontos[i].rotulo);
    }
    if (selecionados.last != pontos.last.rotulo) {
      selecionados[selecionados.length - 1] = pontos.last.rotulo;
    }
    return selecionados;
  }
}

class _EvolucaoLinePainter extends CustomPainter {
  const _EvolucaoLinePainter({required this.pontos, required this.topoEixo});

  final List<PontoEvolucaoAdmin> pontos;
  final double topoEixo;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0 || pontos.isEmpty) return;

    const double padV = 10;
    final double usableH = math.max(1.0, size.height - padV * 2);

    // Linhas horizontais de referência
    final Paint gridPaint = Paint()
      ..color = const Color(0xFFDCE8DE)
      ..strokeWidth = 1;
    for (int i = 0; i < 3; i++) {
      final double y = padV + (usableH / 2) * i;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final List<Offset> coords = <Offset>[];
    for (int i = 0; i < pontos.length; i++) {
      final double dx = pontos.length == 1
          ? size.width / 2
          : (size.width * i) / (pontos.length - 1);
      final double ratio = (pontos[i].valor / topoEixo).clamp(0.0, 1.0);
      final double dy = padV + usableH * (1 - ratio);
      coords.add(Offset(dx, dy));
    }

    final Path linha = Path()..moveTo(coords.first.dx, coords.first.dy);
    for (int i = 1; i < coords.length; i++) {
      linha.lineTo(coords[i].dx, coords[i].dy);
    }

    final Path area = Path.from(linha)
      ..lineTo(coords.last.dx, padV + usableH)
      ..lineTo(coords.first.dx, padV + usableH)
      ..close();

    final Paint areaPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          EcoThemeTokens.waveLight.withValues(alpha: 0.34),
          EcoThemeTokens.waveLight.withValues(alpha: 0.03),
        ],
      ).createShader(Rect.fromLTWH(0, padV, size.width, usableH))
      ..style = PaintingStyle.fill;
    canvas.drawPath(area, areaPaint);

    final Paint strokePaint = Paint()
      ..color = EcoThemeTokens.forest
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    canvas.drawPath(linha, strokePaint);

    final Paint dotFill = Paint()..color = EcoThemeTokens.forest;
    final Paint dotBorder = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    for (final Offset ponto in coords) {
      canvas.drawCircle(ponto, 4.2, dotFill);
      canvas.drawCircle(ponto, 4.2, dotBorder);
    }
  }

  @override
  bool shouldRepaint(covariant _EvolucaoLinePainter oldDelegate) =>
      oldDelegate.pontos != pontos || oldDelegate.topoEixo != topoEixo;
}

/// Gráfico de pizza com legenda percentual (fiel à seção Categorias Mais Reportadas).
class AdminCategoriasPieChart extends StatelessWidget {
  const AdminCategoriasPieChart({super.key, required this.itens});

  final List<ItemCategoriaRelatorio> itens;

  @override
  Widget build(BuildContext context) {
    if (itens.isEmpty) {
      return Container(
        height: 100,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: EcoThemeTokens.surface,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Text(
          'Nenhuma categoria reportada neste período.',
          textAlign: TextAlign.center,
          style: TextStyle(color: EcoThemeTokens.inkMuted, fontSize: 12.5),
        ),
      );
    }

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool compacto = constraints.maxWidth < 250;
        final Widget grafico = SizedBox(
          width: 108,
          height: 108,
          child: CustomPaint(painter: _CategoriasPiePainter(itens: itens)),
        );
        final Widget legenda = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: itens.map((ItemCategoriaRelatorio item) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 3.5),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: item.cor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      item.nome,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: EcoThemeTokens.ink,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${item.percentual.round()}%',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: EcoThemeTokens.inkMuted,
                      fontWeight: FontWeight.w700,
                      fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        );

        if (compacto) {
          return Column(
            children: <Widget>[
              grafico,
              const SizedBox(height: 12),
              legenda,
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            grafico,
            const SizedBox(width: 16),
            Expanded(child: legenda),
          ],
        );
      },
    );
  }
}

class _CategoriasPiePainter extends CustomPainter {
  const _CategoriasPiePainter({required this.itens});

  final List<ItemCategoriaRelatorio> itens;

  @override
  void paint(Canvas canvas, Size size) {
    final int total = itens.fold<int>(
      0,
      (int soma, ItemCategoriaRelatorio i) => soma + i.quantidade,
    );
    if (total <= 0) return;

    final Rect rect = Rect.fromLTWH(2, 2, size.width - 4, size.height - 4);
    double anguloInicial = -math.pi / 2;

    for (final ItemCategoriaRelatorio item in itens) {
      final double varredura = (item.quantidade / total) * (2 * math.pi);
      final Paint slicePaint = Paint()
        ..color = item.cor
        ..style = PaintingStyle.fill;
      canvas.drawArc(rect, anguloInicial, varredura, true, slicePaint);

      final Paint sepPaint = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4;
      canvas.drawArc(rect, anguloInicial, varredura, true, sepPaint);

      anguloInicial += varredura;
    }
  }

  @override
  bool shouldRepaint(covariant _CategoriasPiePainter oldDelegate) =>
      oldDelegate.itens != itens;
}

import 'package:material_ui/material_ui.dart';

import '../../models/admin_models.dart';
import '../../models/ocorrencia_model.dart';
import '../../services/admin_pdf_service.dart';
import '../../services/admin_service.dart';
import '../../services/auth_service.dart';
import '../../widgets/admin/admin_charts.dart';
import '../../widgets/eco_header_curvo.dart';

enum _AbaRelatorio { geral, ocorrencias, usuarios }

/// Aba 3 — Relatórios e Estatísticas (fiel à Imagem 2, direita).
class AdminRelatoriosTab extends StatefulWidget {
  const AdminRelatoriosTab({
    super.key,
    required this.adminService,
    required this.authService,
    required this.pdfService,
    required this.onVoltarInicio,
  });

  final AdminService adminService;
  final AuthService authService;
  final AdminPdfService pdfService;
  final VoidCallback onVoltarInicio;

  @override
  State<AdminRelatoriosTab> createState() => _AdminRelatoriosTabState();
}

class _AdminRelatoriosTabState extends State<AdminRelatoriosTab> {
  _AbaRelatorio _aba = _AbaRelatorio.geral;
  DateTime? _inicioPeriodo;
  DateTime? _fimPeriodo;
  bool _exportandoPdf = false;

  String get _rotuloPeriodo {
    if (_inicioPeriodo == null && _fimPeriodo == null) {
      return 'Todos os períodos';
    }
    final String ini = _inicioPeriodo != null
        ? _formatarData(_inicioPeriodo!)
        : '...';
    final String fim = _fimPeriodo != null ? _formatarData(_fimPeriodo!) : '...';
    return '$ini - $fim';
  }

  static String _formatarData(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  Future<void> _selecionarPeriodo() async {
    final DateTime agora = DateTime.now();
    final String? escolha = await showModalBottomSheet<String>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const ListTile(
                title: Text(
                  'Filtrar relatório por período',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.all_inclusive_rounded),
                title: const Text('Todos os períodos'),
                onTap: () => Navigator.of(sheetContext).pop('todos'),
              ),
              ListTile(
                leading: const Icon(Icons.date_range_rounded),
                title: const Text('Últimos 7 dias'),
                onTap: () => Navigator.of(sheetContext).pop('7d'),
              ),
              ListTile(
                leading: const Icon(Icons.calendar_month_rounded),
                title: const Text('Últimos 30 dias'),
                onTap: () => Navigator.of(sheetContext).pop('30d'),
              ),
              ListTile(
                leading: const Icon(Icons.edit_calendar_rounded),
                title: const Text('Escolher datas no calendário'),
                onTap: () => Navigator.of(sheetContext).pop('custom'),
              ),
            ],
          ),
        );
      },
    );

    if (escolha == null || !mounted) return;
    if (escolha == 'todos') {
      setState(() {
        _inicioPeriodo = null;
        _fimPeriodo = null;
      });
      return;
    }
    if (escolha == '7d') {
      setState(() {
        _inicioPeriodo = agora.subtract(const Duration(days: 7));
        _fimPeriodo = agora;
      });
      return;
    }
    if (escolha == '30d') {
      setState(() {
        _inicioPeriodo = agora.subtract(const Duration(days: 30));
        _fimPeriodo = agora;
      });
      return;
    }

    final DateTimeRange? intervalo = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024, 1, 1),
      lastDate: DateTime(agora.year + 1, 12, 31),
      initialDateRange: _inicioPeriodo != null && _fimPeriodo != null
          ? DateTimeRange(start: _inicioPeriodo!, end: _fimPeriodo!)
          : DateTimeRange(
              start: agora.subtract(const Duration(days: 30)),
              end: agora,
            ),
    );
    if (intervalo != null && mounted) {
      setState(() {
        _inicioPeriodo = intervalo.start;
        _fimPeriodo = intervalo.end;
      });
    }
  }

  Future<void> _exportarPdf() async {
    if (_exportandoPdf) return;
    setState(() => _exportandoPdf = true);
    try {
      final RelatorioMetricasAdmin metricas = widget.adminService.gerarMetricas(
        inicio: _inicioPeriodo,
        fim: _fimPeriodo,
      );
      final List<OcorrenciaModel> filtradas = widget.adminService
          .filtrarOcorrenciasPorPeriodo(
            inicio: _inicioPeriodo,
            fim: _fimPeriodo,
          );
      await widget.pdfService.exportarRelatorio(
        metricas: metricas,
        ocorrencias: filtradas,
        periodoRotulo: _rotuloPeriodo,
        nomeAdministrador:
            widget.authService.usuario?.nome ?? 'Administrador EcoMapeia',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Relatório PDF gerado com sucesso!'),
          backgroundColor: EcoThemeTokens.forest,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Não foi possível exportar o relatório PDF.'),
          backgroundColor: Color(0xFFB91C1C),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _exportandoPdf = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.adminService,
      builder: (BuildContext context, _) {
        final RelatorioMetricasAdmin metricas = widget.adminService
            .gerarMetricas(inicio: _inicioPeriodo, fim: _fimPeriodo);
        final List<OcorrenciaModel> ocorrenciasPeriodo = widget.adminService
            .filtrarOcorrenciasPorPeriodo(
              inicio: _inicioPeriodo,
              fim: _fimPeriodo,
            );

        return Container(
          color: EcoThemeTokens.surface,
          child: Column(
            children: <Widget>[
              EcoHeaderCurvo(
                tituloSimples: 'Relatórios',
                mostrarBotaoVoltar: true,
                onVoltarTap: widget.onVoltarInicio,
                acaoDireitaCustom: IconButton(
                  tooltip: 'Selecionar período',
                  onPressed: _selecionarPeriodo,
                  icon: const Icon(
                    Icons.calendar_month_outlined,
                    color: Colors.white,
                  ),
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
                  children: <Widget>[
                    // Segmentador Geral | Ocorrências | Usuários
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(26),
                        border: Border.all(color: const Color(0xFFDCE8DE)),
                      ),
                      child: Row(
                        children: <Widget>[
                          _pillAba('Geral', _AbaRelatorio.geral),
                          _pillAba('Ocorrências', _AbaRelatorio.ocorrencias),
                          _pillAba('Usuários', _AbaRelatorio.usuarios),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    // Seletor de Período
                    Material(
                      color: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: const BorderSide(color: Color(0xFFDCE8DE)),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: _selecionarPeriodo,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                          child: Row(
                            children: <Widget>[
                              const Icon(
                                Icons.calendar_today_outlined,
                                size: 18,
                                color: EcoThemeTokens.forest,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  _rotuloPeriodo,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: EcoThemeTokens.ink,
                                  ),
                                ),
                              ),
                              const Icon(
                                Icons.keyboard_arrow_down_rounded,
                                color: EcoThemeTokens.inkMuted,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Grade 2x2 de KPIs
                    LayoutBuilder(
                      builder: (
                        BuildContext context,
                        BoxConstraints constraints,
                      ) {
                        final double largura = (constraints.maxWidth - 10) / 2;
                        return Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: <Widget>[
                            _CardKpiRelatorio(
                              largura: largura,
                              icone: Icons.location_on_rounded,
                              cor: EcoThemeTokens.forest,
                              rotulo: 'Total de Ocorrências',
                              valor: '${metricas.totalOcorrencias}',
                            ),
                            _CardKpiRelatorio(
                              largura: largura,
                              icone: Icons.check_circle_rounded,
                              cor: const Color(0xFF16A34A),
                              rotulo: 'Resolvidas',
                              valor: '${metricas.resolvidas}',
                            ),
                            _CardKpiRelatorio(
                              largura: largura,
                              icone: Icons.schedule_rounded,
                              cor: const Color(0xFFD97706),
                              rotulo: 'Pendentes',
                              valor: '${metricas.pendentes}',
                            ),
                            _CardKpiRelatorio(
                              largura: largura,
                              icone: Icons.group_add_rounded,
                              cor: const Color(0xFF0F766E),
                              rotulo: _aba == _AbaRelatorio.ocorrencias
                                  ? 'Invalidadas'
                                  : 'Novos Usuários',
                              valor: _aba == _AbaRelatorio.ocorrencias
                                  ? '${metricas.invalidadas}'
                                  : '${metricas.novosUsuariosPeriodo}',
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    if (_aba != _AbaRelatorio.usuarios) ...<Widget>[
                      _BlocoRelatorio(
                        icone: Icons.bar_chart_rounded,
                        titulo: 'Evolução das Ocorrências',
                        child: AdminEvolucaoLineChart(
                          pontos: metricas.evolucao,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _BlocoRelatorio(
                        icone: Icons.check_circle_outline_rounded,
                        titulo: 'Categorias Mais Reportadas',
                        child: AdminCategoriasPieChart(
                          itens: metricas.categorias,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _BlocoRelatorio(
                        icone: Icons.map_outlined,
                        titulo: 'Ocorrências por Região',
                        child: metricas.regioes.isEmpty
                            ? const Text(
                                'Sem ocorrências registradas para agrupar por região.',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: EcoThemeTokens.inkMuted,
                                ),
                              )
                            : Column(
                                children: metricas.regioes.take(6).map((
                                  ItemRegiaoRelatorio reg,
                                ) {
                                  final double fracao =
                                      metricas.totalOcorrencias == 0
                                      ? 0
                                      : reg.quantidade /
                                            metricas.totalOcorrencias;
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Row(
                                          children: <Widget>[
                                            Expanded(
                                              child: Text(
                                                reg.regiao,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w700,
                                                  color: EcoThemeTokens.ink,
                                                ),
                                              ),
                                            ),
                                            Text(
                                              '${reg.quantidade} (${reg.resolvidas} res.)',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: EcoThemeTokens.inkMuted,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                          child: LinearProgressIndicator(
                                            value: fracao.clamp(0.05, 1.0),
                                            minHeight: 8,
                                            backgroundColor:
                                                EcoThemeTokens.mintTile,
                                            color: EcoThemeTokens.forest,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }).toList(),
                              ),
                      ),
                    ],
                    if (_aba == _AbaRelatorio.ocorrencias) ...<Widget>[
                      const SizedBox(height: 12),
                      _BlocoRelatorio(
                        icone: Icons.list_alt_rounded,
                        titulo:
                            'Resumo de Ocorrências (${ocorrenciasPeriodo.length})',
                        child: Column(
                          children: ocorrenciasPeriodo.take(8).map((
                            OcorrenciaModel o,
                          ) {
                            final CategoriaResiduoEditavel cat = widget
                                .adminService
                                .obterCategoriaPorCodigo(o.categoriaResiduo);
                            return ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              leading: CircleAvatar(
                                radius: 16,
                                backgroundColor: cat.cor.withValues(
                                  alpha: 0.14,
                                ),
                                child: Icon(cat.icone, size: 16, color: cat.cor),
                              ),
                              title: Text(
                                '${cat.nomeCurto} • ${o.statusColeta}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12.5,
                                ),
                              ),
                              subtitle: Text(
                                o.descricao,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11.5),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                    if (_aba == _AbaRelatorio.usuarios) ...<Widget>[
                      _BlocoRelatorio(
                        icone: Icons.groups_rounded,
                        titulo: 'Distribuição de Usuários',
                        child: Column(
                          children: <Widget>[
                            _linhaResumoUsuario(
                              'Total cadastrado',
                              '${metricas.totalUsuarios}',
                            ),
                            _linhaResumoUsuario(
                              'Contas ativas',
                              '${metricas.usuariosAtivos}',
                            ),
                            _linhaResumoUsuario(
                              'Contas inativas',
                              '${metricas.totalUsuarios - metricas.usuariosAtivos}',
                            ),
                            _linhaResumoUsuario(
                              'Administradores',
                              '${widget.adminService.usuarios.where((AdminUsuario u) => u.isAdmin).length}',
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 50,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: EcoThemeTokens.ctaDark,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(25),
                          ),
                        ),
                        onPressed: _exportandoPdf ? null : _exportarPdf,
                        icon: _exportandoPdf
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.download_rounded, size: 20),
                        label: Text(
                          _exportandoPdf
                              ? 'Gerando PDF...'
                              : 'Exportar Relatório (PDF)',
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _pillAba(String rotulo, _AbaRelatorio valor) {
    final bool ativa = _aba == valor;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => setState(() => _aba = valor),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
          decoration: BoxDecoration(
            color: ativa ? EcoThemeTokens.headerDark : Colors.transparent,
            borderRadius: BorderRadius.circular(22),
          ),
          alignment: Alignment.center,
          child: Text(
            rotulo,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: ativa ? Colors.white : EcoThemeTokens.inkMuted,
            ),
          ),
        ),
      ),
    );
  }

  Widget _linhaResumoUsuario(String titulo, String valor) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              titulo,
              style: const TextStyle(
                fontSize: 13.5,
                color: EcoThemeTokens.inkMuted,
              ),
            ),
          ),
          Text(
            valor,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: EcoThemeTokens.ink,
              fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _CardKpiRelatorio extends StatelessWidget {
  const _CardKpiRelatorio({
    required this.largura,
    required this.icone,
    required this.cor,
    required this.rotulo,
    required this.valor,
  });

  final double largura;
  final IconData icone;
  final Color cor;
  final String rotulo;
  final String valor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: largura,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFDCE8DE)),
      ),
      child: Row(
        children: <Widget>[
          CircleAvatar(
            radius: 18,
            backgroundColor: cor.withValues(alpha: 0.14),
            child: Icon(icone, size: 18, color: cor),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  rotulo,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: EcoThemeTokens.inkMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  valor,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: EcoThemeTokens.ink,
                    fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BlocoRelatorio extends StatelessWidget {
  const _BlocoRelatorio({
    required this.icone,
    required this.titulo,
    required this.child,
  });

  final IconData icone;
  final String titulo;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFDCE8DE)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(icone, size: 19, color: EcoThemeTokens.forest),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  titulo,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: EcoThemeTokens.ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

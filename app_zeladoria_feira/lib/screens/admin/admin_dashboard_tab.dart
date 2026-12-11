import 'package:material_ui/material_ui.dart';

import '../../models/admin_models.dart';
import '../../models/ocorrencia_model.dart';
import '../../services/admin_service.dart';
import '../../services/auth_service.dart';
import '../../widgets/admin/admin_charts.dart';
import '../../widgets/eco_header_curvo.dart';
import 'admin_gestao_tab.dart';

/// Aba 1 — Dashboard Administrativo Principal.
class AdminDashboardTab extends StatelessWidget {
  const AdminDashboardTab({
    super.key,
    required this.adminService,
    required this.authService,
    required this.carregando,
    required this.onAtualizar,
    required this.onAbrirPerfil,
    required this.onIrParaGestao,
    required this.onIrParaRelatorios,
    required this.onAbrirOcorrencia,
  });

  final AdminService adminService;
  final AuthService authService;
  final bool carregando;
  final Future<void> Function() onAtualizar;
  final VoidCallback onAbrirPerfil;
  final ValueChanged<AdminSecaoGestao> onIrParaGestao;
  final VoidCallback onIrParaRelatorios;
  final ValueChanged<OcorrenciaModel> onAbrirOcorrencia;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[adminService, authService]),
      builder: (BuildContext context, _) {
        final RelatorioMetricasAdmin metricas = adminService.gerarMetricas();
        final List<OcorrenciaModel> pendentes = adminService.ocorrencias
            .where(
              (OcorrenciaModel o) =>
                  !adminService.isStatusResolvida(o.statusColeta) &&
                  !adminService.isStatusInvalidada(o.statusColeta),
            )
            .toList();

        return Container(
          color: EcoThemeTokens.surface,
          child: Column(
            children: <Widget>[
              EcoHeaderCurvo(
                destacarMapeia: true,
                subtitulo: 'Dashboard Administrativo',
                acaoDireitaCustom: _BotaoChipPerfilAdmin(
                  onTap: onAbrirPerfil,
                ),
              ),
              Expanded(
                child: RefreshIndicator(
                  color: EcoThemeTokens.forest,
                  onRefresh: onAtualizar,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
                    children: <Widget>[
                      if (adminService.configuracoes.modoManutencao) ...<Widget>[
                        Container(
                          padding: const EdgeInsets.all(12),
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFFBEB),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0xFFF59E0B)),
                          ),
                          child: Row(
                            children: <Widget>[
                              const Icon(
                                Icons.engineering_rounded,
                                color: Color(0xFFB45309),
                                size: 20,
                              ),
                              const SizedBox(width: 10),
                              const Expanded(
                                child: Text(
                                  'Modo de Manutenção ativo para cidadãos.',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF92400E),
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: () => onIrParaGestao(
                                  AdminSecaoGestao.configuracoes,
                                ),
                                child: const Text('Gerenciar'),
                              ),
                            ],
                          ),
                        ),
                      ],
                      // Bloco Visão Geral (menta #E6F4E7)
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: EcoThemeTokens.mintTile,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: const Color(0xFFCDE5CF)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                const Icon(
                                  Icons.bar_chart_rounded,
                                  color: EcoThemeTokens.headerDark,
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                const Expanded(
                                  child: Text(
                                    'Visão Geral do Sistema',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: EcoThemeTokens.ink,
                                    ),
                                  ),
                                ),
                                if (carregando)
                                  const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: EcoThemeTokens.forest,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            LayoutBuilder(
                              builder: (
                                BuildContext context,
                                BoxConstraints constraints,
                              ) {
                                final int colunas =
                                    constraints.maxWidth < 290 ? 2 : 3;
                                final double larguraItem =
                                    (constraints.maxWidth - (colunas - 1) * 8) /
                                    colunas;
                                return Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: <Widget>[
                                    _KpiTileDashboard(
                                      largura: larguraItem,
                                      icone: Icons.location_on_rounded,
                                      corIcone: EcoThemeTokens.headerDark,
                                      valor: '${metricas.totalOcorrencias}',
                                      rotulo: 'Ocorrências',
                                    ),
                                    _KpiTileDashboard(
                                      largura: larguraItem,
                                      icone: Icons.schedule_rounded,
                                      corIcone: const Color(0xFFD97706),
                                      valor: '${metricas.pendentes}',
                                      rotulo: 'Pendentes',
                                    ),
                                    _KpiTileDashboard(
                                      largura: larguraItem,
                                      icone: Icons.check_circle_rounded,
                                      corIcone: const Color(0xFF16A34A),
                                      valor: '${metricas.resolvidas}',
                                      rotulo: 'Resolvidas',
                                    ),
                                    _KpiTileDashboard(
                                      largura: larguraItem,
                                      icone: Icons.block_rounded,
                                      corIcone: const Color(0xFF64748B),
                                      valor: '${metricas.invalidadas}',
                                      rotulo: 'Invalidadas',
                                    ),
                                    _KpiTileDashboard(
                                      largura: larguraItem,
                                      icone: Icons.groups_rounded,
                                      corIcone: EcoThemeTokens.forest,
                                      valor: '${metricas.totalUsuarios}',
                                      rotulo: 'Usuários',
                                    ),
                                    _KpiTileDashboard(
                                      largura: larguraItem,
                                      icone: Icons.trending_up_rounded,
                                      corIcone: const Color(0xFF0D9488),
                                      valor:
                                          '${metricas.taxaResolucaoPercentual.round()}%',
                                      rotulo: 'Resolução',
                                    ),
                                  ],
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      // Evolução das Ocorrências
                      _CardSecaoDashboard(
                        icone: Icons.show_chart_rounded,
                        titulo: 'Evolução das Ocorrências',
                        acao: TextButton(
                          onPressed: onIrParaRelatorios,
                          child: const Text('Relatórios'),
                        ),
                        child: AdminEvolucaoLineChart(
                          pontos: metricas.evolucao,
                          altura: 138,
                        ),
                      ),
                      const SizedBox(height: 12),
                      // Categorias Mais Reportadas
                      _CardSecaoDashboard(
                        icone: Icons.pie_chart_outline_rounded,
                        titulo: 'Categorias Mais Reportadas',
                        child: AdminCategoriasPieChart(
                          itens: metricas.categorias,
                        ),
                      ),
                      const SizedBox(height: 12),
                      // Fila de pendências
                      _CardSecaoDashboard(
                        icone: Icons.pending_actions_rounded,
                        titulo: 'Denúncias Pendentes (${pendentes.length})',
                        acao: TextButton(
                          onPressed: () =>
                              onIrParaGestao(AdminSecaoGestao.ocorrencias),
                          child: const Text('Ver todas'),
                        ),
                        child: pendentes.isEmpty
                            ? const Padding(
                                padding: EdgeInsets.symmetric(vertical: 8),
                                child: Text(
                                  'Nenhuma denúncia pendente de moderação no momento.',
                                  style: TextStyle(
                                    color: EcoThemeTokens.inkMuted,
                                    fontSize: 13,
                                  ),
                                ),
                              )
                            : Column(
                                children: pendentes.take(4).map((
                                  OcorrenciaModel item,
                                ) {
                                  final CategoriaResiduoEditavel cat =
                                      adminService.obterCategoriaPorCodigo(
                                        item.categoriaResiduo,
                                      );
                                  return Material(
                                    color: Colors.transparent,
                                    child: ListTile(
                                      contentPadding: EdgeInsets.zero,
                                      leading: CircleAvatar(
                                        backgroundColor: cat.cor.withValues(
                                          alpha: 0.14,
                                        ),
                                        child: Icon(
                                          cat.icone,
                                          color: cat.cor,
                                          size: 20,
                                        ),
                                      ),
                                      title: Text(
                                        '${cat.nomeCurto} • #${item.idOcorrencia}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13.5,
                                          color: EcoThemeTokens.ink,
                                        ),
                                      ),
                                      subtitle: Text(
                                        item.descricao,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: EcoThemeTokens.inkMuted,
                                        ),
                                      ),
                                      trailing: const Icon(
                                        Icons.chevron_right_rounded,
                                        color: EcoThemeTokens.inkMuted,
                                      ),
                                      onTap: () => onAbrirOcorrencia(item),
                                    ),
                                  );
                                }).toList(),
                              ),
                      ),
                      const SizedBox(height: 12),
                      // Atalhos de gestão
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: EcoThemeTokens.mintTile,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: const Color(0xFFCDE5CF)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            const Row(
                              children: <Widget>[
                                Icon(
                                  Icons.verified_user_rounded,
                                  color: EcoThemeTokens.headerDark,
                                  size: 18,
                                ),
                                SizedBox(width: 6),
                                Text(
                                  'Atalhos Administrativos',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: EcoThemeTokens.ink,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: <Widget>[
                                _ChipAtalho(
                                  icone: Icons.people_outline_rounded,
                                  rotulo: 'Usuários',
                                  onTap: () => onIrParaGestao(
                                    AdminSecaoGestao.usuarios,
                                  ),
                                ),
                                _ChipAtalho(
                                  icone: Icons.category_outlined,
                                  rotulo: 'Categorias',
                                  onTap: () => onIrParaGestao(
                                    AdminSecaoGestao.categorias,
                                  ),
                                ),
                                _ChipAtalho(
                                  icone: Icons.history_edu_rounded,
                                  rotulo: 'Auditoria',
                                  onTap: () => onIrParaGestao(
                                    AdminSecaoGestao.auditoria,
                                  ),
                                ),
                                _ChipAtalho(
                                  icone: Icons.settings_outlined,
                                  rotulo: 'Configurações',
                                  onTap: () => onIrParaGestao(
                                    AdminSecaoGestao.configuracoes,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _BotaoChipPerfilAdmin extends StatelessWidget {
  const _BotaoChipPerfilAdmin({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Minha conta administrador',
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Stack(
                clipBehavior: Clip.none,
                children: <Widget>[
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.4),
                      ),
                    ),
                    child: const Icon(
                      Icons.person_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  Positioned(
                    right: -2,
                    bottom: -2,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: const BoxDecoration(
                        color: EcoThemeTokens.forest,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.verified_user_rounded,
                        size: 11,
                        color: EcoThemeTokens.limeBrand,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              const Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    'Admin',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: Colors.white,
                    size: 14,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _KpiTileDashboard extends StatelessWidget {
  const _KpiTileDashboard({
    required this.largura,
    required this.icone,
    required this.corIcone,
    required this.valor,
    required this.rotulo,
  });

  final double largura;
  final IconData icone;
  final Color corIcone;
  final String valor;
  final String rotulo;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: largura,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFDCE8DE)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icone, size: 19, color: corIcone),
          const SizedBox(height: 4),
          Text(
            valor,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: EcoThemeTokens.ink,
              fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
          Text(
            rotulo,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11,
              color: EcoThemeTokens.inkMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _CardSecaoDashboard extends StatelessWidget {
  const _CardSecaoDashboard({
    required this.icone,
    required this.titulo,
    required this.child,
    this.acao,
  });

  final IconData icone;
  final String titulo;
  final Widget child;
  final Widget? acao;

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
              ?acao,
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class _ChipAtalho extends StatelessWidget {
  const _ChipAtalho({
    required this.icone,
    required this.rotulo,
    required this.onTap,
  });

  final IconData icone;
  final String rotulo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: Color(0xFFCDE5CF)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icone, size: 16, color: EcoThemeTokens.forest),
              const SizedBox(width: 6),
              Text(
                rotulo,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: EcoThemeTokens.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

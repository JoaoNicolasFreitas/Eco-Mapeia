import 'package:material_ui/material_ui.dart';

import '../../config/api_config.dart';
import '../../models/admin_models.dart';
import '../../models/ocorrencia_model.dart';
import '../../services/admin_service.dart';
import '../../services/auth_service.dart';
import '../../widgets/admin/admin_categoria_editor_sheet.dart';
import '../../widgets/eco_header_curvo.dart';
import 'admin_editar_usuario_screen.dart';

enum AdminSecaoGestao {
  usuarios,
  ocorrencias,
  categorias,
  configuracoes,
  auditoria,
}

/// Aba 4 — Painel Administrativo (fiel à Imagem 1: Visão Geral, Pílulas, Listas e Ações Rápidas).
class AdminGestaoTab extends StatefulWidget {
  const AdminGestaoTab({
    super.key,
    required this.adminService,
    required this.authService,
    required this.secaoAtiva,
    required this.onSecaoChanged,
    required this.onAtualizar,
    required this.onAbrirPerfil,
    required this.onIrParaRelatorios,
    required this.onAbrirOcorrencia,
  });

  final AdminService adminService;
  final AuthService authService;
  final AdminSecaoGestao secaoAtiva;
  final ValueChanged<AdminSecaoGestao> onSecaoChanged;
  final Future<void> Function() onAtualizar;
  final VoidCallback onAbrirPerfil;
  final VoidCallback onIrParaRelatorios;
  final ValueChanged<OcorrenciaModel> onAbrirOcorrencia;

  @override
  State<AdminGestaoTab> createState() => _AdminGestaoTabState();
}

class _AdminGestaoTabState extends State<AdminGestaoTab> {
  static const int _itensPorPagina = 5;

  final TextEditingController _buscaUsuarioCtrl = TextEditingController();
  final TextEditingController _buscaOcorrenciaCtrl = TextEditingController();
  final TextEditingController _buscaAuditoriaCtrl = TextEditingController();

  String _filtroPerfilUsuario = 'TODOS';
  String _filtroStatusUsuario = 'TODOS';
  int _paginaUsuarios = 0;

  String _filtroStatusOcorrencia = 'TODAS';
  String _filtroCategoriaOcorrencia = 'TODAS';
  int _paginaOcorrencias = 0;

  String _filtroEntidadeAuditoria = 'TODAS';

  @override
  void dispose() {
    _buscaUsuarioCtrl.dispose();
    _buscaOcorrenciaCtrl.dispose();
    _buscaAuditoriaCtrl.dispose();
    super.dispose();
  }

  Future<void> _abrirFormularioUsuario({AdminUsuario? usuario}) async {
    final bool? salvo = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => AdminEditarUsuarioScreen(
          adminService: widget.adminService,
          authService: widget.authService,
          usuarioInicial: usuario,
        ),
      ),
    );
    if (salvo == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            usuario == null
                ? 'Usuário cadastrado com sucesso.'
                : 'Alterações do usuário salvas.',
          ),
          backgroundColor: EcoThemeTokens.forest,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _confirmarExcluirUsuario(AdminUsuario usuario) async {
    final bool? confirmar = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Excluir usuário'),
          content: Text(
            'Tem certeza que deseja excluir ${usuario.nome} (${usuario.email})?',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Excluir'),
            ),
          ],
        );
      },
    );
    if (confirmar != true || !mounted) return;
    try {
      await widget.adminService.excluirUsuario(
        ator: widget.authService.usuario,
        idUsuario: usuario.id,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Usuário excluído com registro na auditoria.'),
          backgroundColor: EcoThemeTokens.forest,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: const Color(0xFFB91C1C),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _abrirFiltroUsuarios() async {
    await showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext c, StateSetter setModal) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      'Filtrar usuários',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: EcoThemeTokens.ink,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text('Perfil de acesso'),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      children: <String>[
                        'TODOS',
                        'ADMIN',
                        'MODERADOR',
                        'USUARIO',
                      ].map((String p) {
                        final String label = p == 'TODOS'
                            ? 'Todos'
                            : p == 'ADMIN'
                            ? 'Administrador'
                            : p == 'MODERADOR'
                            ? 'Moderador'
                            : 'Usuário';
                        return ChoiceChip(
                          label: Text(label),
                          selected: _filtroPerfilUsuario == p,
                          onSelected: (_) {
                            setModal(() => _filtroPerfilUsuario = p);
                            setState(() {
                              _filtroPerfilUsuario = p;
                              _paginaUsuarios = 0;
                            });
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                    const Text('Status da conta'),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      children: <String>['TODOS', 'ATIVOS', 'INATIVOS'].map((
                        String s,
                      ) {
                        final String label = s == 'TODOS'
                            ? 'Todos'
                            : s == 'ATIVOS'
                            ? 'Ativos'
                            : 'Inativos';
                        return ChoiceChip(
                          label: Text(label),
                          selected: _filtroStatusUsuario == s,
                          onSelected: (_) {
                            setModal(() => _filtroStatusUsuario = s);
                            setState(() {
                              _filtroStatusUsuario = s;
                              _paginaUsuarios = 0;
                            });
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),
                    Align(
                      alignment: Alignment.centerRight,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: EcoThemeTokens.forest,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () => Navigator.of(ctx).pop(),
                        child: const Text('Aplicar'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _abrirEditorCategoria({
    CategoriaResiduoEditavel? categoria,
  }) async {
    final bool? salva = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => AdminCategoriaEditorSheet(
        adminService: widget.adminService,
        authService: widget.authService,
        categoriaInicial: categoria,
      ),
    );
    if (salva == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Categoria salva com sucesso.'),
          backgroundColor: EcoThemeTokens.forest,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _confirmarRemoverCategoria(CategoriaResiduoEditavel cat) async {
    final int vinculadas = widget.adminService.ocorrencias
        .where(
          (OcorrenciaModel o) =>
              o.categoriaResiduo.toUpperCase() == cat.codigo.toUpperCase(),
        )
        .length;
    final bool? confirmar = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Remover categoria'),
          content: Text(
            vinculadas > 0
                ? 'Esta categoria possui $vinculadas ocorrência(s) vinculada(s). Ela passará a ser exibida com rótulo padrão. Deseja remover mesmo assim?'
                : 'Deseja remover a categoria "${cat.titulo}"?',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Remover'),
            ),
          ],
        );
      },
    );
    if (confirmar != true || !mounted) return;
    try {
      await widget.adminService.removerCategoria(
        ator: widget.authService.usuario,
        codigo: cat.codigo,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: const Color(0xFFB91C1C),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[
        widget.adminService,
        widget.authService,
      ]),
      builder: (BuildContext context, _) {
        final RelatorioMetricasAdmin metricas =
            widget.adminService.gerarMetricas();

        return Container(
          color: EcoThemeTokens.surface,
          child: Column(
            children: <Widget>[
              EcoHeaderCurvo(
                destacarMapeia: true,
                subtitulo: 'Painel Administrativo',
                acaoDireitaCustom: _HeaderAdminChip(
                  onTap: widget.onAbrirPerfil,
                ),
              ),
              Expanded(
                child: RefreshIndicator(
                  color: EcoThemeTokens.forest,
                  onRefresh: widget.onAtualizar,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 22),
                    children: <Widget>[
                      // Card menta Visão Geral do Sistema (Imagem 1)
                      _buildCardVisaoGeral(metricas),
                      const SizedBox(height: 12),
                      // Faixa horizontal de pílulas
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: <Widget>[
                            _pillSecao(
                              AdminSecaoGestao.usuarios,
                              Icons.groups_rounded,
                              'Usuários',
                            ),
                            const SizedBox(width: 8),
                            _pillSecao(
                              AdminSecaoGestao.ocorrencias,
                              Icons.location_on_rounded,
                              'Ocorrências',
                            ),
                            const SizedBox(width: 8),
                            _pillSecao(
                              AdminSecaoGestao.categorias,
                              Icons.recycling_rounded,
                              'Categorias',
                            ),
                            const SizedBox(width: 8),
                            _pillSecao(
                              AdminSecaoGestao.configuracoes,
                              Icons.settings_rounded,
                              'Configurações',
                            ),
                            const SizedBox(width: 8),
                            _pillSecao(
                              AdminSecaoGestao.auditoria,
                              Icons.verified_user_outlined,
                              'Auditoria',
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      // Card branco da seção selecionada
                      _buildSecaoAtiva(),
                      const SizedBox(height: 12),
                      // Card menta Ações Rápidas (Imagem 1)
                      _buildAcoesRapidas(),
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

  Widget _buildCardVisaoGeral(RelatorioMetricasAdmin metricas) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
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
                Icons.bar_chart_rounded,
                color: EcoThemeTokens.headerDark,
                size: 20,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Visão Geral do Sistema',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: EcoThemeTokens.ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final bool compacto = constraints.maxWidth < 310;
              final List<Widget> itens = <Widget>[
                _KpiCompacto(
                  icone: Icons.location_on_rounded,
                  corIcone: EcoThemeTokens.headerDark,
                  valor: '${metricas.totalOcorrencias}',
                  rotulo: 'Ocorrências',
                ),
                _KpiCompacto(
                  icone: Icons.groups_rounded,
                  corIcone: EcoThemeTokens.headerDark,
                  valor: '${metricas.totalUsuarios}',
                  rotulo: 'Usuários',
                ),
                _KpiCompacto(
                  icone: Icons.check_circle_rounded,
                  corIcone: const Color(0xFF16A34A),
                  valor: '${metricas.resolvidas}',
                  rotulo: 'Resolvidas',
                ),
                _KpiCompacto(
                  icone: Icons.schedule_rounded,
                  corIcone: EcoThemeTokens.headerDark,
                  valor: '${metricas.pendentes}',
                  rotulo: 'Pendentes',
                ),
              ];

              if (compacto) {
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: itens
                      .map(
                        (Widget w) => SizedBox(
                          width: (constraints.maxWidth - 8) / 2,
                          child: w,
                        ),
                      )
                      .toList(),
                );
              }

              return Row(
                children: <Widget>[
                  Expanded(child: itens[0]),
                  _divisorKpi(),
                  Expanded(child: itens[1]),
                  _divisorKpi(),
                  Expanded(child: itens[2]),
                  _divisorKpi(),
                  Expanded(child: itens[3]),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _divisorKpi() => Container(
    width: 1,
    height: 36,
    margin: const EdgeInsets.symmetric(horizontal: 4),
    color: const Color(0xFFC2DFC5),
  );

  Widget _pillSecao(AdminSecaoGestao secao, IconData icone, String rotulo) {
    final bool ativa = widget.secaoAtiva == secao;
    return Material(
      color: ativa ? EcoThemeTokens.headerDark : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(
          color: ativa ? EcoThemeTokens.headerDark : const Color(0xFFDCE8DE),
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: () => widget.onSecaoChanged(secao),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                icone,
                size: 16,
                color: ativa ? Colors.white : EcoThemeTokens.ink,
              ),
              const SizedBox(width: 6),
              Text(
                rotulo,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: ativa ? Colors.white : EcoThemeTokens.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSecaoAtiva() {
    switch (widget.secaoAtiva) {
      case AdminSecaoGestao.usuarios:
        return _buildCardUsuarios();
      case AdminSecaoGestao.ocorrencias:
        return _buildCardOcorrencias();
      case AdminSecaoGestao.categorias:
        return _buildCardCategorias();
      case AdminSecaoGestao.configuracoes:
        return _buildCardConfiguracoes();
      case AdminSecaoGestao.auditoria:
        return _buildCardAuditoria();
    }
  }

  Widget _buildCardUsuarios() {
    final String termo = _buscaUsuarioCtrl.text.trim().toLowerCase();
    final List<AdminUsuario> filtrados = widget.adminService.usuarios.where((
      AdminUsuario u,
    ) {
      if (_filtroPerfilUsuario != 'TODOS' && u.perfil != _filtroPerfilUsuario) {
        return false;
      }
      if (_filtroStatusUsuario == 'ATIVOS' && !u.ativo) return false;
      if (_filtroStatusUsuario == 'INATIVOS' && u.ativo) return false;
      if (termo.isEmpty) return true;
      return u.nome.toLowerCase().contains(termo) ||
          u.email.toLowerCase().contains(termo);
    }).toList();

    final int totalPaginas = (filtrados.length / _itensPorPagina).ceil().clamp(
      1,
      999,
    );
    final int paginaAtual = _paginaUsuarios.clamp(0, totalPaginas - 1);
    final List<AdminUsuario> paginaItens = filtrados
        .skip(paginaAtual * _itensPorPagina)
        .take(_itensPorPagina)
        .toList();

    return _ContainerTrabalhoAdmin(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.groups_rounded,
                color: EcoThemeTokens.headerDark,
                size: 24,
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Gerenciar Usuários',
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: EcoThemeTokens.ink,
                      ),
                    ),
                    Text(
                      'Visualize, edite ou remova os usuários do sistema.',
                      style: TextStyle(
                        fontSize: 12,
                        color: EcoThemeTokens.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  foregroundColor: EcoThemeTokens.forest,
                  side: const BorderSide(color: EcoThemeTokens.forest),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: widget.onAtualizar,
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('Atualizar', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  controller: _buscaUsuarioCtrl,
                  onChanged: (_) => setState(() => _paginaUsuarios = 0),
                  decoration: InputDecoration(
                    hintText: 'Buscar por nome ou e-mail...',
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    isDense: true,
                    filled: true,
                    fillColor: const Color(0xFFF3F5F4),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: const Color(0xFFF3F5F4),
                borderRadius: BorderRadius.circular(12),
                child: IconButton(
                  tooltip: 'Filtrar usuários',
                  onPressed: _abrirFiltroUsuarios,
                  icon: const Icon(
                    Icons.filter_alt_outlined,
                    color: EcoThemeTokens.ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (paginaItens.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: Text(
                  'Nenhum usuário encontrado com os filtros atuais.',
                  style: TextStyle(color: EcoThemeTokens.inkMuted, fontSize: 13),
                ),
              ),
            )
          else
            ...paginaItens.map((AdminUsuario u) {
              return Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: const BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: Color(0xFFECF2ED)),
                  ),
                ),
                child: Row(
                  children: <Widget>[
                    CircleAvatar(
                      radius: 21,
                      backgroundColor: u.corAvatar,
                      child: Text(
                        u.iniciais,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            u.nome,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                              color: EcoThemeTokens.ink,
                            ),
                          ),
                          Text(
                            u.email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: EcoThemeTokens.inkMuted,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: <Widget>[
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: u.isAdmin
                                      ? EcoThemeTokens.mintTile
                                      : const Color(0xFFF1F5F9),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  u.rotuloPerfil,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: u.isAdmin
                                        ? EcoThemeTokens.forest
                                        : EcoThemeTokens.inkMuted,
                                  ),
                                ),
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Container(
                                    width: 7,
                                    height: 7,
                                    decoration: BoxDecoration(
                                      color: u.ativo
                                          ? const Color(0xFF16A34A)
                                          : const Color(0xFF94A3B8),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    u.ativo ? 'Ativo' : 'Inativo',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: u.ativo
                                          ? const Color(0xFF15803D)
                                          : const Color(0xFF64748B),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    _BotaoQuadradoAcao(
                      tooltip: 'Editar usuário',
                      icone: Icons.edit_rounded,
                      corIcone: EcoThemeTokens.forest,
                      corFundo: EcoThemeTokens.mintTile,
                      corBorda: const Color(0xFFC2DFC5),
                      onTap: () => _abrirFormularioUsuario(usuario: u),
                    ),
                    const SizedBox(width: 6),
                    _BotaoQuadradoAcao(
                      tooltip: 'Excluir usuário',
                      icone: Icons.delete_outline_rounded,
                      corIcone: const Color(0xFFDC2626),
                      corFundo: const Color(0xFFFEF2F2),
                      corBorda: const Color(0xFFFECACA),
                      onTap: () => _confirmarExcluirUsuario(u),
                    ),
                  ],
                ),
              );
            }),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              IconButton(
                tooltip: 'Página anterior',
                onPressed: paginaAtual > 0
                    ? () => setState(() => _paginaUsuarios = paginaAtual - 1)
                    : null,
                icon: const Icon(Icons.arrow_back_rounded, size: 18),
              ),
              Flexible(
                child: Text(
                  'Página ${paginaAtual + 1} de $totalPaginas',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: EcoThemeTokens.ink,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Próxima página',
                onPressed: paginaAtual < totalPaginas - 1
                    ? () => setState(() => _paginaUsuarios = paginaAtual + 1)
                    : null,
                icon: const Icon(Icons.arrow_forward_rounded, size: 18),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCardOcorrencias() {
    final String termo = _buscaOcorrenciaCtrl.text.trim().toLowerCase();
    final List<OcorrenciaModel> filtradas = widget.adminService.ocorrencias
        .where((OcorrenciaModel o) {
          final bool res = widget.adminService.isStatusResolvida(
            o.statusColeta,
          );
          final bool inv = widget.adminService.isStatusInvalidada(
            o.statusColeta,
          );
          if (_filtroStatusOcorrencia == 'PENDENTES' && (res || inv)) {
            return false;
          }
          if (_filtroStatusOcorrencia == 'RESOLVIDAS' && !res) return false;
          if (_filtroStatusOcorrencia == 'INVALIDADAS' && !inv) return false;
          if (_filtroCategoriaOcorrencia != 'TODAS' &&
              o.categoriaResiduo.toUpperCase() != _filtroCategoriaOcorrencia) {
            return false;
          }
          if (termo.isEmpty) return true;
          return o.descricao.toLowerCase().contains(termo) ||
              o.categoriaResiduo.toLowerCase().contains(termo) ||
              '#${o.idOcorrencia}'.contains(termo);
        })
        .toList();

    final int totalPaginas = (filtradas.length / _itensPorPagina).ceil().clamp(
      1,
      999,
    );
    final int paginaAtual = _paginaOcorrencias.clamp(0, totalPaginas - 1);
    final List<OcorrenciaModel> paginaItens = filtradas
        .skip(paginaAtual * _itensPorPagina)
        .take(_itensPorPagina)
        .toList();

    return _ContainerTrabalhoAdmin(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Row(
            children: <Widget>[
              Icon(
                Icons.location_on_rounded,
                color: EcoThemeTokens.headerDark,
                size: 22,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Gerenciar Ocorrências',
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: EcoThemeTokens.ink,
                      ),
                    ),
                    Text(
                      'Consulte fotos, GPS, resolva, invalide ou exclua denúncias.',
                      style: TextStyle(
                        fontSize: 12,
                        color: EcoThemeTokens.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _buscaOcorrenciaCtrl,
            onChanged: (_) => setState(() => _paginaOcorrencias = 0),
            decoration: InputDecoration(
              hintText: 'Buscar por descrição, #ID ou categoria...',
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              isDense: true,
              filled: true,
              fillColor: const Color(0xFFF3F5F4),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <String>[
                'TODAS',
                'PENDENTES',
                'RESOLVIDAS',
                'INVALIDADAS',
              ].map((String st) {
                final String rotulo = st == 'TODAS'
                    ? 'Todas'
                    : st == 'PENDENTES'
                    ? 'Pendentes'
                    : st == 'RESOLVIDAS'
                    ? 'Resolvidas'
                    : 'Invalidadas';
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(rotulo, style: const TextStyle(fontSize: 12)),
                    selected: _filtroStatusOcorrencia == st,
                    onSelected: (_) => setState(() {
                      _filtroStatusOcorrencia = st;
                      _paginaOcorrencias = 0;
                    }),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilterChip(
                    label: const Text(
                      'Todas categorias',
                      style: TextStyle(fontSize: 11.5),
                    ),
                    selected: _filtroCategoriaOcorrencia == 'TODAS',
                    onSelected: (_) => setState(() {
                      _filtroCategoriaOcorrencia = 'TODAS';
                      _paginaOcorrencias = 0;
                    }),
                  ),
                ),
                ...widget.adminService.categorias.map((
                  CategoriaResiduoEditavel c,
                ) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: FilterChip(
                      label: Text(
                        c.nomeCurto,
                        style: const TextStyle(fontSize: 11.5),
                      ),
                      selected: _filtroCategoriaOcorrencia == c.codigo,
                      onSelected: (_) => setState(() {
                        _filtroCategoriaOcorrencia = c.codigo;
                        _paginaOcorrencias = 0;
                      }),
                    ),
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 8),
          if (paginaItens.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: Text(
                  'Nenhuma ocorrência encontrada para os filtros aplicados.',
                  style: TextStyle(color: EcoThemeTokens.inkMuted, fontSize: 13),
                ),
              ),
            )
          else
            ...paginaItens.map((OcorrenciaModel o) {
              final CategoriaResiduoEditavel cat = widget.adminService
                  .obterCategoriaPorCodigo(o.categoriaResiduo);
              final bool res = widget.adminService.isStatusResolvida(
                o.statusColeta,
              );
              final bool inv = widget.adminService.isStatusInvalidada(
                o.statusColeta,
              );
              final Color corSt = res
                  ? const Color(0xFF16A34A)
                  : inv
                  ? const Color(0xFF64748B)
                  : const Color(0xFFD97706);
              return Material(
                color: Colors.transparent,
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(vertical: 4),
                  leading: CircleAvatar(
                    backgroundColor: cat.cor.withValues(alpha: 0.14),
                    child: Icon(cat.icone, color: cat.cor, size: 20),
                  ),
                  title: Text(
                    '#${o.idOcorrencia} • ${cat.nomeCurto}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                      color: EcoThemeTokens.ink,
                    ),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        o.descricao,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12),
                      ),
                      Text(
                        '${o.dataHoraRegistro} • ${res ? 'Resolvida' : inv ? 'Invalidada' : 'Pendente'}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: corSt,
                        ),
                      ),
                    ],
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => widget.onAbrirOcorrencia(o),
                ),
              );
            }),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              IconButton(
                tooltip: 'Página anterior',
                onPressed: paginaAtual > 0
                    ? () => setState(() => _paginaOcorrencias = paginaAtual - 1)
                    : null,
                icon: const Icon(Icons.arrow_back_rounded, size: 18),
              ),
              Flexible(
                child: Text(
                  'Página ${paginaAtual + 1} de $totalPaginas',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Próxima página',
                onPressed: paginaAtual < totalPaginas - 1
                    ? () => setState(() => _paginaOcorrencias = paginaAtual + 1)
                    : null,
                icon: const Icon(Icons.arrow_forward_rounded, size: 18),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCardCategorias() {
    final List<CategoriaResiduoEditavel> categorias =
        widget.adminService.categorias;
    return _ContainerTrabalhoAdmin(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.recycling_rounded,
                color: EcoThemeTokens.headerDark,
                size: 22,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Gerenciar Categorias',
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: EcoThemeTokens.ink,
                      ),
                    ),
                    Text(
                      '5 categorias NBR 10.004 protegidas + categorias customizadas.',
                      style: TextStyle(
                        fontSize: 12,
                        color: EcoThemeTokens.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: EcoThemeTokens.forest,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                ),
                onPressed: () => _abrirEditorCategoria(),
                icon: const Icon(Icons.add, size: 16),
                label: const Text('Nova', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...categorias.map((CategoriaResiduoEditavel c) {
            return Container(
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: const BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: Color(0xFFECF2ED)),
                ),
              ),
              child: Row(
                children: <Widget>[
                  CircleAvatar(
                    backgroundColor: c.cor.withValues(alpha: 0.16),
                    child: Icon(c.icone, color: c.cor, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          c.titulo,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                            color: EcoThemeTokens.ink,
                          ),
                        ),
                        Text(
                          c.descricao,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: EcoThemeTokens.inkMuted,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          children: <Widget>[
                            _tagPequena(c.codigo, EcoThemeTokens.surface),
                            if (c.padraoSistema)
                              _tagPequena('NBR 10.004', EcoThemeTokens.mintTile),
                            if (c.altoRisco)
                              _tagPequena(
                                'Alto risco',
                                const Color(0xFFFEE2E2),
                                corTexto: const Color(0xFFB91C1C),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  _BotaoQuadradoAcao(
                    tooltip: 'Editar categoria',
                    icone: Icons.edit_rounded,
                    corIcone: EcoThemeTokens.forest,
                    corFundo: EcoThemeTokens.mintTile,
                    corBorda: const Color(0xFFC2DFC5),
                    onTap: () => _abrirEditorCategoria(categoria: c),
                  ),
                  if (!c.padraoSistema) ...<Widget>[
                    const SizedBox(width: 6),
                    _BotaoQuadradoAcao(
                      tooltip: 'Remover categoria',
                      icone: Icons.delete_outline_rounded,
                      corIcone: const Color(0xFFDC2626),
                      corFundo: const Color(0xFFFEF2F2),
                      corBorda: const Color(0xFFFECACA),
                      onTap: () => _confirmarRemoverCategoria(c),
                    ),
                  ],
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildCardConfiguracoes() {
    final ConfiguracoesSistemaAdmin config = widget.adminService.configuracoes;
    return _ContainerTrabalhoAdmin(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Row(
            children: <Widget>[
              Icon(
                Icons.settings_rounded,
                color: EcoThemeTokens.headerDark,
                size: 22,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Configurações do Sistema',
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: EcoThemeTokens.ink,
                      ),
                    ),
                    Text(
                      'Notificações, parâmetros gerais, segurança e manutenção.',
                      style: TextStyle(
                        fontSize: 12,
                        color: EcoThemeTokens.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Material(
            color: EcoThemeTokens.surface,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: <Widget>[
                SwitchListTile(
                  title: const Text(
                    'Notificações de novas denúncias',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                  ),
                  activeThumbColor: EcoThemeTokens.forest,
                  value: config.notificacoesNovasOcorrencias,
                  onChanged: (bool v) => widget.adminService
                      .atualizarConfiguracoes(
                        ator: widget.authService.usuario,
                        novasConfiguracoes: config.copyWith(
                          notificacoesNovasOcorrencias: v,
                        ),
                      ),
                ),
                SwitchListTile(
                  title: const Text(
                    'Alertas prioritários de alto risco',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                  ),
                  activeThumbColor: EcoThemeTokens.forest,
                  value: config.notificacoesAltoRisco,
                  onChanged: (bool v) => widget.adminService
                      .atualizarConfiguracoes(
                        ator: widget.authService.usuario,
                        novasConfiguracoes: config.copyWith(
                          notificacoesAltoRisco: v,
                        ),
                      ),
                ),
                SwitchListTile(
                  title: const Text(
                    'Modo de Manutenção',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    config.modoManutencao
                        ? 'Ativo: cidadãos visualizam aviso de manutenção.'
                        : 'Desativado: aplicativo operando normalmente.',
                    style: const TextStyle(fontSize: 12),
                  ),
                  activeThumbColor: const Color(0xFFD97706),
                  value: config.modoManutencao,
                  onChanged: (bool v) => widget.adminService
                      .atualizarConfiguracoes(
                        ator: widget.authService.usuario,
                        novasConfiguracoes: config.copyWith(modoManutencao: v),
                      ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Parâmetros gerais',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: EcoThemeTokens.ink,
            ),
          ),
          const SizedBox(height: 8),
          _linhaParametro(
            'Limite de descrição',
            '${config.limiteCaracteresDescricao} caracteres',
            () => widget.adminService.atualizarConfiguracoes(
              ator: widget.authService.usuario,
              novasConfiguracoes: config.copyWith(
                limiteCaracteresDescricao:
                    config.limiteCaracteresDescricao == 255 ? 180 : 255,
              ),
            ),
          ),
          _linhaParametro(
            'Raio de monitoramento',
            '${config.raioMonitoramentoKm} km',
            () => widget.adminService.atualizarConfiguracoes(
              ator: widget.authService.usuario,
              novasConfiguracoes: config.copyWith(
                raioMonitoramentoKm: config.raioMonitoramentoKm >= 25
                    ? 5
                    : config.raioMonitoramentoKm + 5,
              ),
            ),
          ),
          _linhaParametro(
            'Intervalo de atualização',
            '${config.intervaloAtualizacaoSegundos}s',
            () => widget.adminService.atualizarConfiguracoes(
              ator: widget.authService.usuario,
              novasConfiguracoes: config.copyWith(
                intervaloAtualizacaoSegundos:
                    config.intervaloAtualizacaoSegundos >= 120 ? 30 : 120,
              ),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Segurança obrigatória (OWASP MASVS & LGPD)',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: EcoThemeTokens.ink,
            ),
          ),
          const SizedBox(height: 6),
          _itemSegurancaProtegida('Bloqueio Anti-Fake GPS (isMocked)'),
          _itemSegurancaProtegida('Validação de senha forte no cadastro'),
          _itemSegurancaProtegida('Justificativa obrigatória na invalidação'),
          _itemSegurancaProtegida('Trilha de auditoria administrativa ativa'),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: EcoThemeTokens.mintTile,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Informações da Aplicação',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                    color: EcoThemeTokens.ink,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'EcoMapeia 1.0.0 • Modo Híbrido (API EC2 + Persistência Local)\nEndpoint REST: ${ApiConfig.baseUrl}',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: EcoThemeTokens.inkMuted,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCardAuditoria() {
    final String termo = _buscaAuditoriaCtrl.text.trim().toLowerCase();
    final List<RegistroAuditoria> logs = widget.adminService.auditoria.where((
      RegistroAuditoria r,
    ) {
      if (_filtroEntidadeAuditoria != 'TODAS' &&
          r.entidadeTipo != _filtroEntidadeAuditoria) {
        return false;
      }
      if (termo.isEmpty) return true;
      return r.resumo.toLowerCase().contains(termo) ||
          r.autorNome.toLowerCase().contains(termo) ||
          r.autorEmail.toLowerCase().contains(termo) ||
          (r.justificativa?.toLowerCase().contains(termo) ?? false);
    }).toList();

    return _ContainerTrabalhoAdmin(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Row(
            children: <Widget>[
              Icon(
                Icons.verified_user_outlined,
                color: EcoThemeTokens.headerDark,
                size: 22,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Auditoria e Segurança',
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: EcoThemeTokens.ink,
                      ),
                    ),
                    Text(
                      'Registro completo de quem alterou, quando e com qual justificativa.',
                      style: TextStyle(
                        fontSize: 12,
                        color: EcoThemeTokens.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _buscaAuditoriaCtrl,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Filtrar por autor, ação ou justificativa...',
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              isDense: true,
              filled: true,
              fillColor: const Color(0xFFF3F5F4),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <String>[
                'TODAS',
                'OCORRENCIA',
                'USUARIO',
                'CATEGORIA',
                'SISTEMA',
                'PERFIL',
              ].map((String tipo) {
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(
                      tipo == 'TODAS' ? 'Todas' : tipo,
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    selected: _filtroEntidadeAuditoria == tipo,
                    onSelected: (_) =>
                        setState(() => _filtroEntidadeAuditoria = tipo),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 10),
          if (logs.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: Text(
                  'Nenhuma ação administrativa registrada ainda. Cada edição, invalidação ou exclusão aparecerá aqui.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: EcoThemeTokens.inkMuted, fontSize: 12.5),
                ),
              ),
            )
          else
            ...logs.take(25).map((RegistroAuditoria r) {
              return Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: EcoThemeTokens.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFDCE8DE)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        _tagPequena(r.entidadeTipo, EcoThemeTokens.mintTile),
                        Text(
                          r.dataHoraFormatada,
                          style: const TextStyle(
                            fontSize: 11,
                            color: EcoThemeTokens.inkMuted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      r.resumo,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: EcoThemeTokens.ink,
                      ),
                    ),
                    Text(
                      'Autor: ${r.autorNome} (${r.autorEmail})',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: EcoThemeTokens.inkMuted,
                      ),
                    ),
                    if (r.justificativa != null &&
                        r.justificativa!.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 4),
                      Text(
                        'Justificativa: ${r.justificativa}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontStyle: FontStyle.italic,
                          color: Color(0xFF92400E),
                        ),
                      ),
                    ],
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildAcoesRapidas() {
    return Container(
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
                size: 18,
                color: EcoThemeTokens.headerDark,
              ),
              SizedBox(width: 6),
              Text(
                'Ações Rápidas',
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
              _BotaoAcaoRapida(
                icone: Icons.person_add_alt_1_rounded,
                rotulo: 'Cadastrar Usuário',
                onTap: () => _abrirFormularioUsuario(),
              ),
              _BotaoAcaoRapida(
                icone: Icons.list_alt_rounded,
                rotulo: 'Gerenciar Categorias',
                onTap: () => widget.onSecaoChanged(AdminSecaoGestao.categorias),
              ),
              _BotaoAcaoRapida(
                icone: Icons.bar_chart_rounded,
                rotulo: 'Ver Relatórios',
                onTap: widget.onIrParaRelatorios,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _linhaParametro(String titulo, String valor, VoidCallback onAlterar) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              titulo,
              style: const TextStyle(
                fontSize: 13,
                color: EcoThemeTokens.inkMuted,
              ),
            ),
          ),
          TextButton(
            onPressed: onAlterar,
            child: Text(
              valor,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: EcoThemeTokens.forest,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _itemSegurancaProtegida(String texto) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: <Widget>[
          const Icon(
            Icons.lock_rounded,
            size: 16,
            color: EcoThemeTokens.forest,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              texto,
              style: const TextStyle(fontSize: 12.5, color: EcoThemeTokens.ink),
            ),
          ),
          const Text(
            'Ativo',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: EcoThemeTokens.forest,
            ),
          ),
        ],
      ),
    );
  }

  Widget _tagPequena(
    String texto,
    Color fundo, {
    Color corTexto = EcoThemeTokens.ink,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: fundo,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        texto,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: corTexto,
        ),
      ),
    );
  }
}

class _ContainerTrabalhoAdmin extends StatelessWidget {
  const _ContainerTrabalhoAdmin({required this.child});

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
      child: child,
    );
  }
}

class _HeaderAdminChip extends StatelessWidget {
  const _HeaderAdminChip({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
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
    );
  }
}

class _KpiCompacto extends StatelessWidget {
  const _KpiCompacto({
    required this.icone,
    required this.corIcone,
    required this.valor,
    required this.rotulo,
  });

  final IconData icone;
  final Color corIcone;
  final String valor;
  final String rotulo;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(icone, size: 18, color: corIcone),
        const SizedBox(height: 3),
        Text(
          valor,
          style: const TextStyle(
            fontSize: 16.5,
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
            fontSize: 10.5,
            color: EcoThemeTokens.inkMuted,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _BotaoQuadradoAcao extends StatelessWidget {
  const _BotaoQuadradoAcao({
    required this.tooltip,
    required this.icone,
    required this.corIcone,
    required this.corFundo,
    required this.corBorda,
    required this.onTap,
  });

  final String tooltip;
  final IconData icone;
  final Color corIcone;
  final Color corFundo;
  final Color corBorda;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: corFundo,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: corBorda),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: SizedBox(
            width: 34,
            height: 34,
            child: Icon(icone, size: 17, color: corIcone),
          ),
        ),
      ),
    );
  }
}

class _BotaoAcaoRapida extends StatelessWidget {
  const _BotaoAcaoRapida({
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
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: Color(0xFFCDE5CF)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icone, size: 16, color: EcoThemeTokens.headerDark),
              const SizedBox(width: 6),
              Text(
                rotulo,
                style: const TextStyle(
                  fontSize: 12,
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

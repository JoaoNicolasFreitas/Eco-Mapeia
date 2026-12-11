import 'package:material_ui/material_ui.dart';

import '../../constants/categorias_residuos.dart';
import '../../models/ocorrencia_model.dart';
import '../../utils/seguranca_validators.dart';
import '../../widgets/eco_header_curvo.dart';

enum _FiltroAbaHistorico { todas, minhas, validadas }

class HistoricoTab extends StatefulWidget {
  const HistoricoTab({
    super.key,
    required this.ocorrencias,
    required this.minhasOcorrencias,
    this.erroMinhas,
    required this.estaLogado,
    required this.carregando,
    required this.onVoltarInicio,
    required this.onAtualizar,
    required this.onSelecionarOcorrencia,
    required this.onAbrirAuth,
  });

  final List<OcorrenciaModel> ocorrencias;
  final List<OcorrenciaModel> minhasOcorrencias;
  final String? erroMinhas;
  final bool estaLogado;
  final bool carregando;
  final VoidCallback onVoltarInicio;
  final Future<void> Function() onAtualizar;
  final ValueChanged<OcorrenciaModel> onSelecionarOcorrencia;
  final Future<void> Function() onAbrirAuth;

  @override
  State<HistoricoTab> createState() => _HistoricoTabState();
}

class _HistoricoTabState extends State<HistoricoTab> {
  _FiltroAbaHistorico _abaSelecionada = _FiltroAbaHistorico.todas;
  String? _categoriaFiltro;

  List<OcorrenciaModel> get _itensExibidos {
    final List<OcorrenciaModel> base;
    switch (_abaSelecionada) {
      case _FiltroAbaHistorico.todas:
        base = widget.ocorrencias;
      case _FiltroAbaHistorico.minhas:
        base = widget.estaLogado
            ? widget.minhasOcorrencias
            : const <OcorrenciaModel>[];
      case _FiltroAbaHistorico.validadas:
        // Regra anti-viés: exibe apenas ocorrências validadas pelo próprio
        // usuário logado (meuVoto != null) ou concluídas, nunca contadores públicos.
        base = widget.ocorrencias.where((OcorrenciaModel item) {
          final String st = item.statusColeta.trim().toUpperCase();
          return (widget.estaLogado && item.meuVoto != null) ||
              st.contains('RECOLHIDO') ||
              st.contains('COLETADO') ||
              st.contains('RESOLVID') ||
              st.contains('CONCLUIDO') ||
              st.contains('CONCLUÍDO');
        }).toList();
    }

    if (_categoriaFiltro == null) return base;
    return base
        .where(
          (OcorrenciaModel item) =>
              item.categoriaResiduo.toUpperCase() == _categoriaFiltro,
        )
        .toList();
  }

  void _abrirFiltroCategoria() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext sheetContext) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Expanded(
                      child: Text(
                        'Filtrar histórico por categoria',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: EcoThemeTokens.ink,
                        ),
                      ),
                    ),
                    if (_categoriaFiltro != null)
                      TextButton(
                        onPressed: () {
                          setState(() => _categoriaFiltro = null);
                          Navigator.of(sheetContext).pop();
                        },
                        child: const Text('Limpar'),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: CategoriasResiduos.todas.map((
                    CategoriaResiduo cat,
                  ) {
                    final bool selecionado = _categoriaFiltro == cat.codigo;
                    final Color cor = EcoThemeTokens.corDestaqueCategoria(cat);
                    return FilterChip(
                      selected: selecionado,
                      selectedColor: cor.withValues(alpha: 0.16),
                      checkmarkColor: cor,
                      avatar: CircleAvatar(backgroundColor: cor, radius: 6),
                      label: Text(cat.nomeCurto),
                      onSelected: (_) {
                        setState(() {
                          _categoriaFiltro = selecionado ? null : cat.codigo;
                        });
                        Navigator.of(sheetContext).pop();
                      },
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  _VisualStatus _estiloStatus(String statusBruto) {
    final String s = statusBruto.trim().toUpperCase();
    if (s.contains('RECOLHIDO') ||
        s.contains('COLETADO') ||
        s.contains('RESOLVID')) {
      return const _VisualStatus(
        rotulo: 'Resolvido',
        fundo: Color(0xFFDDF5E3),
        corTexto: Color(0xFF15803D),
        icone: Icons.check_rounded,
      );
    }
    if (s.contains('INVALID')) {
      return const _VisualStatus(
        rotulo: 'Invalidada',
        fundo: Color(0xFFE2E8F0),
        corTexto: Color(0xFF475569),
        icone: Icons.block_rounded,
      );
    }
    if (s.contains('ROTA') || s.contains('ANALISE') || s.contains('ANÁLISE')) {
      return const _VisualStatus(
        rotulo: 'Em análise',
        fundo: Color(0xFFDBEAFE),
        corTexto: Color(0xFF1D4ED8),
        icone: Icons.schedule_rounded,
      );
    }
    if (s.contains('CANCELADO')) {
      return const _VisualStatus(
        rotulo: 'Cancelado',
        fundo: Color(0xFFE2E8F0),
        corTexto: Color(0xFF475569),
        icone: Icons.schedule_rounded,
      );
    }
    return const _VisualStatus(
      rotulo: 'Pendente',
      fundo: Color(0xFFE4F4DC),
      corTexto: Color(0xFF2E7D32),
      icone: Icons.schedule_rounded,
    );
  }

  String _subtituloLocalizacao(OcorrenciaModel item) {
    final String desc = item.descricao.trim();
    if (desc.isNotEmpty &&
        desc != 'Sem descrição informada.' &&
        desc != 'Foco de descarte irregular reportado via aplicativo') {
      return desc;
    }
    return '${item.latitude.toStringAsFixed(4)}, ${item.longitude.toStringAsFixed(4)} • Feira de Santana - BA';
  }

  @override
  Widget build(BuildContext context) {
    final List<OcorrenciaModel> itens = _itensExibidos;

    return Container(
      color: EcoThemeTokens.surface,
      child: Column(
        children: <Widget>[
          EcoHeaderCurvo(
            tituloSimples: 'Histórico',
            mostrarBotaoVoltar: true,
            onVoltarTap: widget.onVoltarInicio,
            acaoDireitaCustom: IconButton(
              tooltip: 'Filtrar por categoria',
              onPressed: _abrirFiltroCategoria,
              icon: Icon(
                _categoriaFiltro != null
                    ? Icons.filter_alt_rounded
                    : Icons.filter_alt_outlined,
                color: _categoriaFiltro != null
                    ? EcoThemeTokens.limeBrand
                    : Colors.white,
              ),
            ),
          ),

          // Container segmentado: Todas | Minhas | Validadas
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                children: <Widget>[
                  _BotaoSegmentado(
                    rotulo: 'Todas',
                    selecionado: _abaSelecionada == _FiltroAbaHistorico.todas,
                    onTap: () => setState(
                      () => _abaSelecionada = _FiltroAbaHistorico.todas,
                    ),
                  ),
                  _BotaoSegmentado(
                    rotulo: 'Minhas',
                    selecionado: _abaSelecionada == _FiltroAbaHistorico.minhas,
                    onTap: () => setState(
                      () => _abaSelecionada = _FiltroAbaHistorico.minhas,
                    ),
                  ),
                  _BotaoSegmentado(
                    rotulo: 'Validadas',
                    selecionado:
                        _abaSelecionada == _FiltroAbaHistorico.validadas,
                    onTap: () => setState(
                      () => _abaSelecionada = _FiltroAbaHistorico.validadas,
                    ),
                  ),
                ],
              ),
            ),
          ),

          if (_categoriaFiltro != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: InputChip(
                  label: Text(
                    'Filtro: ${CategoriasResiduos.obterPorCodigo(_categoriaFiltro!).nomeCurto}',
                  ),
                  onDeleted: () => setState(() => _categoriaFiltro = null),
                ),
              ),
            ),

          Expanded(
            child: RefreshIndicator(
              color: EcoThemeTokens.forest,
              onRefresh: widget.onAtualizar,
              child: _construirCorpoLista(itens),
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirCorpoLista(List<OcorrenciaModel> itens) {
    if (_abaSelecionada == _FiltroAbaHistorico.minhas && !widget.estaLogado) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              children: <Widget>[
                Container(
                  width: 56,
                  height: 56,
                  decoration: const BoxDecoration(
                    color: EcoThemeTokens.mintTile,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.person_outline_rounded,
                    color: EcoThemeTokens.forest,
                    size: 30,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Acompanhe suas denúncias',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: EcoThemeTokens.ink,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Entre na sua conta gratuita para visualizar o histórico das ocorrências registradas por você.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: EcoThemeTokens.inkMuted,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: EcoThemeTokens.forest,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                  onPressed: widget.onAbrirAuth,
                  icon: const Icon(Icons.login_rounded, size: 18),
                  label: const Text('Entrar ou Criar Conta'),
                ),
              ],
            ),
          ),
        ],
      );
    }

    if (widget.carregando && itens.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: EcoThemeTokens.forest),
      );
    }

    if (_abaSelecionada == _FiltroAbaHistorico.minhas &&
        widget.erroMinhas != null &&
        itens.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              children: <Widget>[
                const Icon(
                  Icons.cloud_off_rounded,
                  size: 40,
                  color: Color(0xFFDC2626),
                ),
                const SizedBox(height: 10),
                Text(
                  widget.erroMinhas!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 14,
                    color: EcoThemeTokens.inkMuted,
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: EcoThemeTokens.forest,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: widget.onAtualizar,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Tentar novamente'),
                ),
              ],
            ),
          ),
        ],
      );
    }

    if (itens.isEmpty) {
      final String mensagemVazia = switch (_abaSelecionada) {
        _FiltroAbaHistorico.todas =>
          'Nenhuma ocorrência encontrada para os filtros selecionados.',
        _FiltroAbaHistorico.minhas =>
          'Você ainda não registrou nenhuma ocorrência. Use "Registrar Ocorrência" no Início ou Mapa.',
        _FiltroAbaHistorico.validadas =>
          'Ainda não há ocorrências validadas por você ou concluídas.',
      };

      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              children: <Widget>[
                const Icon(
                  Icons.eco_outlined,
                  size: 46,
                  color: EcoThemeTokens.waveMid,
                ),
                const SizedBox(height: 10),
                Text(
                  mensagemVazia,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 14,
                    color: EcoThemeTokens.inkMuted,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      itemCount: itens.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (BuildContext context, int index) {
        final OcorrenciaModel item = itens[index];
        final CategoriaResiduo cat = CategoriasResiduos.obterPorCodigo(
          item.categoriaResiduo,
        );
        final Color corCat = EcoThemeTokens.corDestaqueCategoria(cat);
        final _VisualStatus status = _estiloStatus(item.statusColeta);
        final String? fotoUrl =
            item.fotos.isNotEmpty &&
                SegurancaValidators.urlImagemRemotaSegura(item.fotos.first)
            ? item.fotos.first
            : null;

        return Material(
          color: Colors.white,
          elevation: 1.5,
          shadowColor: Colors.black.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => widget.onSelecionarOcorrencia(item),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  // Miniatura da evidência fotográfica
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(
                      width: 82,
                      height: 82,
                      child: fotoUrl != null
                          ? Image.network(
                              fotoUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) =>
                                  _MiniaturaFallback(cat: cat, cor: corCat),
                            )
                          : _MiniaturaFallback(cat: cat, cor: corCat),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 6,
                          runSpacing: 4,
                          children: <Widget>[
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Container(
                                  width: 24,
                                  height: 24,
                                  decoration: BoxDecoration(
                                    color: corCat,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    cat.icone,
                                    color: Colors.white,
                                    size: 14,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    cat.nomeCurto,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: EcoThemeTokens.ink,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: status.fundo,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Icon(
                                    status.icone,
                                    size: 12,
                                    color: status.corTexto,
                                  ),
                                  const SizedBox(width: 3),
                                  Flexible(
                                    child: Text(
                                      status.rotulo,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: status.corTexto,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: <Widget>[
                            const Icon(
                              Icons.location_on_rounded,
                              size: 14,
                              color: EcoThemeTokens.inkMuted,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                _subtituloLocalizacao(item),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: EcoThemeTokens.inkMuted,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: <Widget>[
                            const Icon(
                              Icons.calendar_today_rounded,
                              size: 13,
                              color: EcoThemeTokens.inkMuted,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                item.dataHoraRegistro.isEmpty
                                    ? 'Registro recente'
                                    : item.dataHoraRegistro,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: EcoThemeTokens.inkMuted,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: EcoThemeTokens.inkMuted,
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
        );
      },
    );
  }
}

class _BotaoSegmentado extends StatelessWidget {
  const _BotaoSegmentado({
    required this.rotulo,
    required this.selecionado,
    required this.onTap,
  });

  final String rotulo;
  final bool selecionado;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selecionado ? EcoThemeTokens.ctaDark : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
          ),
          alignment: Alignment.center,
          child: Text(
            rotulo,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: selecionado ? Colors.white : EcoThemeTokens.inkMuted,
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniaturaFallback extends StatelessWidget {
  const _MiniaturaFallback({required this.cat, required this.cor});

  final CategoriaResiduo cat;
  final Color cor;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: cor.withValues(alpha: 0.14),
      alignment: Alignment.center,
      child: Icon(cat.icone, color: cor, size: 32),
    );
  }
}

class _VisualStatus {
  const _VisualStatus({
    required this.rotulo,
    required this.fundo,
    required this.corTexto,
    required this.icone,
  });

  final String rotulo;
  final Color fundo;
  final Color corTexto;
  final IconData icone;
}

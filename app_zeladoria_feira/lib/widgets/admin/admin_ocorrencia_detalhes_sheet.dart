import 'package:material_ui/material_ui.dart';

import '../../models/admin_models.dart';
import '../../models/ocorrencia_model.dart';
import '../../services/admin_service.dart';
import '../../services/auth_service.dart';
import '../../utils/seguranca_validators.dart';
import '../eco_header_curvo.dart';

class AdminOcorrenciaDetalhesSheet extends StatefulWidget {
  const AdminOcorrenciaDetalhesSheet({
    super.key,
    required this.ocorrencia,
    required this.adminService,
    required this.authService,
    this.onVerNoMapa,
  });

  final OcorrenciaModel ocorrencia;
  final AdminService adminService;
  final AuthService authService;
  final VoidCallback? onVerNoMapa;

  @override
  State<AdminOcorrenciaDetalhesSheet> createState() =>
      _AdminOcorrenciaDetalhesSheetState();
}

class _AdminOcorrenciaDetalhesSheetState
    extends State<AdminOcorrenciaDetalhesSheet> {
  bool _processando = false;

  OcorrenciaModel get _ocorrenciaAtual {
    for (final OcorrenciaModel item in widget.adminService.ocorrencias) {
      if (item.idOcorrencia == widget.ocorrencia.idOcorrencia) return item;
    }
    return widget.ocorrencia;
  }

  Future<void> _marcarResolvida() async {
    if (_processando) return;
    setState(() => _processando = true);
    try {
      await widget.adminService.resolverOcorrencia(
        ator: widget.authService.usuario,
        idOcorrencia: widget.ocorrencia.idOcorrencia,
      );
      if (!mounted) return;
      _mostrarSnack('Ocorrência marcada como resolvida.', EcoThemeTokens.forest);
    } catch (e) {
      if (!mounted) return;
      _mostrarSnack(e.toString(), const Color(0xFFB91C1C));
    } finally {
      if (mounted) setState(() => _processando = false);
    }
  }

  Future<void> _abrirDialogInvalidar() async {
    if (_processando) return;
    final TextEditingController justificativaCtrl = TextEditingController();
    String? erroLocal;

    final String? justificativaConfirmada = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setDialogState) {
            return AlertDialog(
              scrollable: true,
              title: const Text('Invalidar denúncia'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Text(
                    'Informe a justificativa obrigatória. Ela ficará registrada na trilha de auditoria.',
                    style: TextStyle(fontSize: 13, color: EcoThemeTokens.inkMuted),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: justificativaCtrl,
                    maxLines: 3,
                    maxLength: 255,
                    decoration: InputDecoration(
                      labelText: 'Justificativa da invalidação',
                      hintText: 'Ex.: Foto sem evidência ou local incorreto',
                      errorText: erroLocal,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ],
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancelar'),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFD97706),
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () {
                    final String texto = justificativaCtrl.text.trim();
                    if (texto.isEmpty) {
                      setDialogState(() {
                        erroLocal =
                            'Digite uma justificativa obrigatória antes de confirmar.';
                      });
                      return;
                    }
                    Navigator.of(dialogContext).pop(texto);
                  },
                  child: const Text('Confirmar invalidação'),
                ),
              ],
            );
          },
        );
      },
    );

    justificativaCtrl.dispose();
    if (justificativaConfirmada == null || !mounted) return;

    setState(() => _processando = true);
    try {
      await widget.adminService.invalidarOcorrencia(
        ator: widget.authService.usuario,
        idOcorrencia: widget.ocorrencia.idOcorrencia,
        justificativa: justificativaConfirmada,
      );
      if (!mounted) return;
      _mostrarSnack(
        'Denúncia invalidada e registrada na auditoria.',
        const Color(0xFFB45309),
      );
    } catch (e) {
      if (!mounted) return;
      _mostrarSnack(e.toString(), const Color(0xFFB91C1C));
    } finally {
      if (mounted) setState(() => _processando = false);
    }
  }

  Future<void> _confirmarExclusao() async {
    if (_processando) return;
    final TextEditingController motivoCtrl = TextEditingController();
    final bool? confirmar = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          scrollable: true,
          title: const Text('Excluir denúncia'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Deseja excluir a ocorrência #${widget.ocorrencia.idOcorrencia} por duplicidade ou conteúdo indevido?',
                style: const TextStyle(fontSize: 13.5),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: motivoCtrl,
                maxLines: 2,
                maxLength: 200,
                decoration: InputDecoration(
                  labelText: 'Motivo (opcional)',
                  hintText: 'Ex.: Registro duplicado',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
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

    final String motivo = motivoCtrl.text.trim();
    motivoCtrl.dispose();
    if (confirmar != true || !mounted) return;

    setState(() => _processando = true);
    try {
      await widget.adminService.excluirOcorrencia(
        ator: widget.authService.usuario,
        idOcorrencia: widget.ocorrencia.idOcorrencia,
        motivo: motivo.isEmpty ? null : motivo,
      );
      if (!mounted) return;
      _mostrarSnack('Ocorrência excluída com registro em auditoria.', EcoThemeTokens.ink);
      Navigator.of(context).maybePop();
    } catch (e) {
      if (!mounted) return;
      _mostrarSnack(e.toString(), const Color(0xFFB91C1C));
    } finally {
      if (mounted) setState(() => _processando = false);
    }
  }

  void _mostrarSnack(String msg, Color cor) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: cor,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.adminService,
      builder: (BuildContext context, _) {
        final OcorrenciaModel item = _ocorrenciaAtual;
        final CategoriaResiduoEditavel cat = widget.adminService
            .obterCategoriaPorCodigo(item.categoriaResiduo);
        final OcorrenciaSobreposicaoAdmin? overlay = widget.adminService
            .obterSobreposicao(item.idOcorrencia);
        final List<RegistroAuditoria> historico = widget.adminService
            .historicoOcorrencia(item.idOcorrencia);
        final List<String> fotosSeguras = item.fotos
            .where(SegurancaValidators.urlImagemRemotaSegura)
            .toList();

        final bool resolvida = widget.adminService.isStatusResolvida(
          item.statusColeta,
        );
        final bool invalidada = widget.adminService.isStatusInvalidada(
          item.statusColeta,
        );
        final Color corStatus = resolvida
            ? const Color(0xFF16A34A)
            : invalidada
            ? const Color(0xFF64748B)
            : const Color(0xFFD97706);
        final String rotuloStatus = resolvida
            ? 'Resolvida'
            : invalidada
            ? 'Invalidada'
            : 'Pendente';

        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFCBD5E1),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: <Widget>[
                    CircleAvatar(
                      backgroundColor: cat.cor.withValues(alpha: 0.14),
                      child: Icon(cat.icone, color: cat.cor, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Ocorrência #${item.idOcorrencia} • ${cat.nomeCurto}',
                            style: const TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              color: EcoThemeTokens.ink,
                            ),
                          ),
                          Text(
                            item.dataHoraRegistro,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: EcoThemeTokens.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: corStatus.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        rotuloStatus,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: corStatus,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (fotosSeguras.isNotEmpty)
                  SizedBox(
                    height: 170,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: fotosSeguras.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 10),
                      itemBuilder: (_, int i) {
                        return ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Image.network(
                            fotosSeguras[i],
                            width: 240,
                            height: 170,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) =>
                                _placeholderFoto(cat, largura: 240),
                          ),
                        );
                      },
                    ),
                  )
                else
                  _placeholderFoto(cat, largura: double.infinity),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: EcoThemeTokens.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFDCE8DE)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        cat.titulo,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                          color: EcoThemeTokens.ink,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        item.descricao,
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: EcoThemeTokens.inkMuted,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          const Icon(
                            Icons.location_on_outlined,
                            size: 16,
                            color: EcoThemeTokens.forest,
                          ),
                          Text(
                            'GPS: ${item.latitude.toStringAsFixed(5)}, ${item.longitude.toStringAsFixed(5)}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: EcoThemeTokens.ink,
                              fontFeatures: <FontFeature>[
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          if (widget.onVerNoMapa != null)
                            TextButton.icon(
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              onPressed: () {
                                Navigator.of(context).pop();
                                widget.onVerNoMapa!.call();
                              },
                              icon: const Icon(Icons.map_outlined, size: 15),
                              label: const Text('Ver no mapa'),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (overlay?.justificativaInvalidacao != null &&
                    overlay!.justificativaInvalidacao!.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFFBEB),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFFDE68A)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Text(
                          'Justificativa registrada',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF92400E),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          overlay.justificativaInvalidacao!,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: Color(0xFF78350F),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                const Text(
                  'Ações de moderação',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: EcoThemeTokens.ink,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: EcoThemeTokens.forest,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: _processando ? null : _marcarResolvida,
                      icon: const Icon(Icons.check_circle_outline, size: 18),
                      label: const Text('Marcar como resolvida'),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFB45309),
                        side: const BorderSide(color: Color(0xFFF59E0B)),
                      ),
                      onPressed: _processando ? null : _abrirDialogInvalidar,
                      icon: const Icon(Icons.report_off_outlined, size: 18),
                      label: const Text('Invalidar denúncia'),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFDC2626),
                        side: const BorderSide(color: Color(0xFFFCA5A5)),
                      ),
                      onPressed: _processando ? null : _confirmarExclusao,
                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                      label: const Text('Excluir denúncia'),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  'Histórico de alterações (${historico.length})',
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: EcoThemeTokens.ink,
                  ),
                ),
                const SizedBox(height: 8),
                if (historico.isEmpty)
                  const Text(
                    'Nenhuma alteração administrativa registrada para esta ocorrência.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: EcoThemeTokens.inkMuted,
                    ),
                  )
                else
                  ...historico.map((RegistroAuditoria reg) {
                    return Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFDCE8DE)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            reg.resumo,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: EcoThemeTokens.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Por ${reg.autorNome} (${reg.autorEmail}) em ${reg.dataHoraFormatada}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: EcoThemeTokens.inkMuted,
                            ),
                          ),
                          if (reg.justificativa != null &&
                              reg.justificativa!.isNotEmpty) ...<Widget>[
                            const SizedBox(height: 4),
                            Text(
                              'Justificativa: ${reg.justificativa}',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontStyle: FontStyle.italic,
                                color: EcoThemeTokens.ink,
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _placeholderFoto(
    CategoriaResiduoEditavel cat, {
    required double largura,
  }) {
    return Container(
      width: largura,
      constraints: const BoxConstraints(minHeight: 100),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: cat.cor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cat.cor.withValues(alpha: 0.28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Icon(cat.icone, color: cat.cor, size: 32),
          const SizedBox(height: 6),
          const Text(
            'Sem foto anexada ou imagem indisponível',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: EcoThemeTokens.inkMuted),
          ),
        ],
      ),
    );
  }
}

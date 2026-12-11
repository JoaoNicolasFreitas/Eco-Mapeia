import 'package:material_ui/material_ui.dart';

import '../constants/categorias_residuos.dart';
import '../models/ocorrencia_model.dart';
import '../services/auth_service.dart';
import '../services/ocorrencia_service.dart';
import '../utils/seguranca_validators.dart';

class DetalhesOcorrenciaSheet extends StatefulWidget {
  const DetalhesOcorrenciaSheet({
    super.key,
    required this.ocorrencia,
    required this.authService,
    required this.ocorrenciaService,
    this.onOcorrenciaAtualizada,
    this.onSessaoExpirada,
  });

  final OcorrenciaModel ocorrencia;
  final AuthService authService;
  final OcorrenciaService ocorrenciaService;
  final ValueChanged<OcorrenciaModel>? onOcorrenciaAtualizada;
  final VoidCallback? onSessaoExpirada;

  @override
  State<DetalhesOcorrenciaSheet> createState() =>
      _DetalhesOcorrenciaSheetState();
}

class _DetalhesOcorrenciaSheetState extends State<DetalhesOcorrenciaSheet> {
  late OcorrenciaModel _ocorrenciaAtual;
  bool _enviandoValidacao = false;
  String? _mensagemConflito409;
  String? _mensagemErroValidacao;

  @override
  void initState() {
    super.initState();
    _ocorrenciaAtual = widget.ocorrencia;
  }

  Future<void> _registrarValidacao(bool lixoPresente) async {
    if (_enviandoValidacao) return;
    final String? token = widget.authService.token;
    if (!widget.authService.isLoggedIn || token == null || token.isEmpty) {
      return;
    }

    setState(() {
      _enviandoValidacao = true;
      _mensagemErroValidacao = null;
    });

    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);

    try {
      final ValidacaoOcorrenciaResponse resposta = await widget
          .ocorrenciaService
          .enviarValidacao(
            idOcorrencia: _ocorrenciaAtual.idOcorrencia,
            lixoPresente: lixoPresente,
            token: token,
          );

      if (!mounted) return;
      final OcorrenciaModel atualizada = _ocorrenciaAtual.copyWith(
        meuVoto: resposta.meuVoto,
      );
      setState(() {
        _ocorrenciaAtual = atualizada;
        _enviandoValidacao = false;
      });
      widget.onOcorrenciaAtualizada?.call(atualizada);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(resposta.mensagem),
            backgroundColor: const Color(0xFF15803D),
            behavior: SnackBarBehavior.floating,
          ),
        );
    } on OcorrenciaApiException catch (e) {
      if (e.isNaoAutorizado) {
        await widget.authService.logout();
        if (!mounted) return;
        Navigator.of(context).pop();
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(e.mensagem),
              backgroundColor: const Color(0xFFB91C1C),
              behavior: SnackBarBehavior.floating,
            ),
          );
        widget.onSessaoExpirada?.call();
        return;
      }

      if (e.isConflito) {
        if (!mounted) return;
        setState(() {
          _enviandoValidacao = false;
          _mensagemConflito409 = e.mensagem;
        });
        return;
      }

      if (!mounted) return;
      setState(() {
        _enviandoValidacao = false;
        _mensagemErroValidacao = e.mensagem;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _enviandoValidacao = false;
        _mensagemErroValidacao =
            'Não foi possível enviar sua validação. Tente novamente.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final CategoriaResiduo categoria = CategoriasResiduos.obterPorCodigo(
      _ocorrenciaAtual.categoriaResiduo,
    );
    final ThemeData theme = Theme.of(context);

    return ListenableBuilder(
      listenable: widget.authService,
      builder: (BuildContext context, _) {
        final bool usuarioLogado = widget.authService.isLoggedIn;
        final List<String> fotosSeguras = _ocorrenciaAtual.fotos
            .where(SegurancaValidators.urlImagemRemotaSegura)
            .toList();

        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFCBD5E1),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: categoria.cor,
                        shape: BoxShape.circle,
                        boxShadow: const <BoxShadow>[
                          BoxShadow(
                            color: Color(0x26000000),
                            blurRadius: 6,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Icon(
                        categoria.icone,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            categoria.titulo,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            categoria.subtitulo,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: const Color(0xFF475569),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    StatusColetaBadge(status: _ocorrenciaAtual.statusColeta),
                  ],
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 16,
                  runSpacing: 8,
                  children: <Widget>[
                    _InfoMetaItem(
                      icone: Icons.schedule,
                      texto: _ocorrenciaAtual.dataHoraRegistro.isNotEmpty
                          ? _ocorrenciaAtual.dataHoraRegistro
                          : 'Data não informada',
                    ),
                    _InfoMetaItem(
                      icone: Icons.location_on_outlined,
                      texto:
                          '${_ocorrenciaAtual.latitude.toStringAsFixed(5)}, ${_ocorrenciaAtual.longitude.toStringAsFixed(5)}',
                    ),
                    if (_ocorrenciaAtual.idOcorrencia > 0)
                      _InfoMetaItem(
                        icone: Icons.tag,
                        texto: 'Registro #${_ocorrenciaAtual.idOcorrencia}',
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Descrição da ocorrência',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: const Color(0xFF475569),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _ocorrenciaAtual.descricao,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: const Color(0xFF1E293B),
                        ),
                      ),
                    ],
                  ),
                ),
                if (categoria.altoRisco) ...<Widget>[
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFFCA5A5)),
                    ),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Icon(
                          Icons.health_and_safety,
                          color: Color(0xFFDC2626),
                          size: 22,
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Alerta de Risco (NBR 10.004): Não manuseie este resíduo sem Equipamento de Proteção Individual (EPI). Há risco de contaminação biológica, exposição química ou acidentes com perfurocortantes.',
                            style: TextStyle(
                              color: Color(0xFF991B1B),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                Text(
                  'Evidências fotográficas',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 10),
                if (fotosSeguras.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      vertical: 20,
                      horizontal: 16,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Icon(
                          Icons.photo_library_outlined,
                          color: Color(0xFF94A3B8),
                        ),
                        SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'Nenhuma foto disponível para este registro.',
                            style: TextStyle(color: Color(0xFF64748B)),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  SizedBox(
                    height: 152,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: fotosSeguras.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 12),
                      itemBuilder: (BuildContext context, int index) {
                        final String urlFoto = fotosSeguras[index];
                        return _MiniaturaFotoS3(
                          url: urlFoto,
                          onTap: () => _abrirFotoTelaCheia(context, urlFoto),
                        );
                      },
                    ),
                  ),
                if (usuarioLogado) ...<Widget>[
                  const SizedBox(height: 20),
                  const Divider(height: 1),
                  const SizedBox(height: 18),
                  _construirSecaoValidacaoComunitaria(theme),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _construirSecaoValidacaoComunitaria(ThemeData theme) {
    final String? meuVoto = _ocorrenciaAtual.meuVoto;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'Ajude a manter o mapa atualizado',
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.bold,
            color: const Color(0xFF0F172A),
          ),
        ),
        const SizedBox(height: 3),
        const Text(
          'Você passou por este local recentemente?',
          style: TextStyle(fontSize: 13, color: Color(0xFF475569)),
        ),
        const SizedBox(height: 12),
        if (meuVoto != null)
          _CardConfirmacaoIndividualVoto(meuVoto: meuVoto)
        else if (_mensagemConflito409 != null)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFCBD5E1)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Icon(
                  Icons.verified_outlined,
                  color: Color(0xFF475569),
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _mensagemConflito409!,
                    style: const TextStyle(
                      color: Color(0xFF334155),
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          )
        else ...<Widget>[
          if (_enviandoValidacao)
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2.3),
                  ),
                  SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      'Registrando sua validação...',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF475569),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF15803D),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: _enviandoValidacao
                  ? null
                  : () => _registrarValidacao(false),
              icon: const Icon(Icons.check_circle_outline, size: 20),
              label: const Text(
                'Lixo não está mais presente',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: _enviandoValidacao
                  ? null
                  : () => _registrarValidacao(true),
              icon: const Icon(Icons.report_problem_outlined, size: 20),
              label: const Text(
                'Lixo ainda está presente',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
          if (_mensagemErroValidacao != null) ...<Widget>[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFCA5A5)),
              ),
              child: Text(
                _mensagemErroValidacao!,
                style: const TextStyle(
                  color: Color(0xFF991B1B),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ],
      ],
    );
  }

  void _abrirFotoTelaCheia(BuildContext context, String url) {
    if (!SegurancaValidators.urlImagemRemotaSegura(url)) return;
    showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return Dialog.fullscreen(
          backgroundColor: Colors.black,
          child: Stack(
            children: <Widget>[
              Center(
                child: InteractiveViewer(
                  minScale: 0.8,
                  maxScale: 5.0,
                  child: Image.network(
                    url,
                    fit: BoxFit.contain,
                    loadingBuilder:
                        (
                          BuildContext context,
                          Widget child,
                          ImageChunkEvent? loadingProgress,
                        ) {
                          if (loadingProgress == null) return child;
                          return const Center(
                            child: CircularProgressIndicator(
                              color: Colors.white,
                            ),
                          );
                        },
                    errorBuilder:
                        (
                          BuildContext context,
                          Object error,
                          StackTrace? stackTrace,
                        ) {
                          return const Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Icon(
                                Icons.broken_image_outlined,
                                color: Colors.white70,
                                size: 56,
                              ),
                              SizedBox(height: 12),
                              Text(
                                'Não foi possível carregar a imagem.',
                                style: TextStyle(color: Colors.white70),
                              ),
                            ],
                          );
                        },
                  ),
                ),
              ),
              Positioned(
                top: 12,
                right: 12,
                child: SafeArea(
                  child: IconButton.filled(
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.black54,
                      foregroundColor: Colors.white,
                    ),
                    tooltip: 'Fechar visualização',
                    onPressed: () => Navigator.of(dialogContext).pop(),
                    icon: const Icon(Icons.close),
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

class _CardConfirmacaoIndividualVoto extends StatelessWidget {
  const _CardConfirmacaoIndividualVoto({required this.meuVoto});

  final String meuVoto;

  @override
  Widget build(BuildContext context) {
    final bool coletado = meuVoto.toUpperCase() == 'COLETADO';
    final Color fundo = coletado
        ? const Color(0xFFF0FDF4)
        : const Color(0xFFFEF2F2);
    final Color borda = coletado
        ? const Color(0xFF86EFAC)
        : const Color(0xFFFCA5A5);
    final Color corTexto = coletado
        ? const Color(0xFF166534)
        : const Color(0xFF991B1B);
    final String texto = coletado
        ? 'Você informou: Lixo não está mais presente. Sua contribuição foi enviada à moderação.'
        : 'Você informou: Lixo ainda está presente. Sua contribuição foi enviada à moderação.';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: fundo,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borda),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.verified, color: corTexto, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              texto,
              style: TextStyle(
                color: corTexto,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class StatusColetaBadge extends StatelessWidget {
  const StatusColetaBadge({super.key, required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final String normalizado = status.trim().toUpperCase();
    final (Color fundo, Color borda, Color texto, String rotulo) = switch (
      normalizado
    ) {
      'RECOLHIDO' ||
      'COLETADO' ||
      'CONCLUIDO' ||
      'CONCLUÍDO' ||
      'RESOLVIDO' ||
      'RESOLVIDA' => (
        const Color(0xFFDCFCE7),
        const Color(0xFF86EFAC),
        const Color(0xFF15803D),
        normalizado.replaceAll('_', ' '),
      ),
      'INVALIDADA' ||
      'INVALIDADO' ||
      'CANCELADA' ||
      'CANCELADO' => (
        const Color(0xFFE2E8F0),
        const Color(0xFFCBD5E1),
        const Color(0xFF475569),
        normalizado.replaceAll('_', ' '),
      ),
      'EM ROTA DE COLETA' ||
      'EM_ROTA_DE_COLETA' ||
      'EM_ROTA' ||
      'EM ROTA' ||
      'EM_ANDAMENTO' ||
      'EM ANDAMENTO' ||
      'EM_COLETA' => (
        const Color(0xFFDBEAFE),
        const Color(0xFF93C5FD),
        const Color(0xFF1D4ED8),
        normalizado == 'EM_ROTA' || normalizado == 'EM ROTA'
            ? 'EM ROTA DE COLETA'
            : normalizado.replaceAll('_', ' '),
      ),
      _ => (
        const Color(0xFFFEF3C7),
        const Color(0xFFFCD34D),
        const Color(0xFFB45309),
        normalizado.isEmpty ? 'PENDENTE' : normalizado.replaceAll('_', ' '),
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: fundo,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borda),
      ),
      child: Text(
        rotulo,
        style: TextStyle(
          color: texto,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}

class _InfoMetaItem extends StatelessWidget {
  const _InfoMetaItem({required this.icone, required this.texto});

  final IconData icone;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(icone, size: 16, color: const Color(0xFF64748B)),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            texto,
            style: const TextStyle(
              fontSize: 13,
              color: Color(0xFF475569),
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

class _MiniaturaFotoS3 extends StatelessWidget {
  const _MiniaturaFotoS3({required this.url, required this.onTap});

  final String url;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 190,
          height: 152,
          color: const Color(0xFFF1F5F9),
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              Image.network(
                url,
                fit: BoxFit.cover,
                loadingBuilder:
                    (
                      BuildContext context,
                      Widget child,
                      ImageChunkEvent? loadingProgress,
                    ) {
                      if (loadingProgress == null) return child;
                      final int? total = loadingProgress.expectedTotalBytes;
                      final double? progress = total != null
                          ? loadingProgress.cumulativeBytesLoaded / total
                          : null;
                      return Center(
                        child: CircularProgressIndicator(
                          value: progress,
                          strokeWidth: 2.5,
                        ),
                      );
                    },
                errorBuilder:
                    (
                      BuildContext context,
                      Object error,
                      StackTrace? stackTrace,
                    ) {
                      return const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          Icon(
                            Icons.broken_image_outlined,
                            color: Color(0xFF94A3B8),
                            size: 32,
                          ),
                          SizedBox(height: 6),
                          Padding(
                            padding: EdgeInsets.symmetric(horizontal: 8),
                            child: Text(
                              'Falha ao carregar foto',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
              ),
              Positioned(
                right: 8,
                bottom: 8,
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: const BoxDecoration(
                    color: Colors.black54,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.zoom_in,
                    color: Colors.white,
                    size: 16,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

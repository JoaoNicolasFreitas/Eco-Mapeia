import 'dart:async';

import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../constants/categorias_residuos.dart';
import '../models/ocorrencia_model.dart';
import '../services/admin_pdf_service.dart';
import '../services/admin_service.dart';
import '../services/auth_service.dart';
import '../services/configuracoes_service.dart';
import '../services/ocorrencia_service.dart';
import '../utils/seguranca_validators.dart';
import '../widgets/detalhes_ocorrencia_sheet.dart';
import '../widgets/eco_header_curvo.dart';
import '../widgets/nova_denuncia_sheet.dart';
import 'admin/admin_shell_screen.dart';
import 'ajuda_screen.dart';
import 'auth_screen.dart';
import 'conta_screen.dart';
import 'contatos_screen.dart';
import 'sobre_onboarding_screen.dart';
import 'tabs/configuracoes_tab.dart';
import 'tabs/historico_tab.dart';
import 'tabs/inicio_tab.dart';
import 'tabs/mapa_tab.dart';

class EcoMapeiaShellScreen extends StatefulWidget {
  const EcoMapeiaShellScreen({
    super.key,
    this.ocorrenciaService,
    this.authService,
    this.adminService,
    this.adminPdfService = const AdminPdfService(),
    this.configuracoesService = const ConfiguracoesService(),
    this.validarSessaoNoServidor = true,
    this.obterPosicaoGpsOverride,
    this.capturarFotoCameraOverride,
  });

  final OcorrenciaService? ocorrenciaService;
  final AuthService? authService;
  final AdminService? adminService;
  final AdminPdfService adminPdfService;
  final ConfiguracoesService configuracoesService;
  final bool validarSessaoNoServidor;
  final Future<Position> Function()? obterPosicaoGpsOverride;
  final Future<XFile?> Function()? capturarFotoCameraOverride;

  @override
  State<EcoMapeiaShellScreen> createState() => _EcoMapeiaShellScreenState();
}

class _EcoMapeiaShellScreenState extends State<EcoMapeiaShellScreen> {
  final ImagePicker _imagePicker = ImagePicker();

  late final OcorrenciaService _ocorrenciaService;
  late final AuthService _authService;
  late final AdminService _adminService;
  late final bool _ownsOcorrenciaService;
  late final bool _ownsAuthService;
  late final bool _ownsAdminService;

  int _abaAtual = 0;
  int _versaoCarga = 0;
  bool _eraAdmin = false;
  List<OcorrenciaModel> _ocorrencias = const <OcorrenciaModel>[];
  List<OcorrenciaModel> _minhasOcorrencias = const <OcorrenciaModel>[];
  String? _erroMinhas;
  LatLng? _posicaoUsuario;
  bool _carregandoOcorrencias = false;
  bool _processandoAcao = false;
  PreferenciasUsuario _preferencias = const PreferenciasUsuario(
    notificacoesAtivas: true,
    usoLocalizacaoAtivo: true,
  );

  @override
  void initState() {
    super.initState();
    _ownsOcorrenciaService = widget.ocorrenciaService == null;
    _ownsAuthService = widget.authService == null;
    _ownsAdminService = widget.adminService == null;
    _ocorrenciaService = widget.ocorrenciaService ?? OcorrenciaService();
    _authService = widget.authService ?? AuthService();
    _adminService = widget.adminService ?? AdminService(authService: _authService);
    _eraAdmin = _authService.isAdmin;
    _authService.addListener(_onAuthChanged);
    _inicializar();
  }

  void _onAuthChanged() {
    final bool agoraAdmin = _authService.isAdmin;
    if (_eraAdmin && !agoraAdmin && mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context).popUntil((Route<dynamic> r) => r.isFirst);
      });
    }
    _eraAdmin = agoraAdmin;
  }

  @override
  void dispose() {
    _authService.removeListener(_onAuthChanged);
    if (_ownsOcorrenciaService) {
      _ocorrenciaService.dispose();
    }
    if (_ownsAuthService) {
      _authService.dispose();
    }
    if (_ownsAdminService) {
      _adminService.dispose();
    }
    super.dispose();
  }

  Future<void> _inicializar() async {
    final PreferenciasUsuario prefs = await widget.configuracoesService
        .carregar();
    if (mounted) {
      setState(() {
        _preferencias = prefs;
      });
    }

    await _adminService.inicializar();
    await _authService.carregarSessao(
      validarNoServidor: widget.validarSessaoNoServidor,
    );
    if (!mounted) return;
    await _carregarDados();
  }

  Future<void> _carregarDados() async {
    final int versaoAtual = ++_versaoCarga;

    setState(() {
      _carregandoOcorrencias = true;
      _erroMinhas = null;
    });

    try {
      final bool sessaoLocal = _authService.isSessaoLocal;
      final String? token =
          (_authService.isLoggedIn && !sessaoLocal) ? _authService.token : null;
      final List<OcorrenciaModel> lista = await _ocorrenciaService
          .listarOcorrencias(token: token);

      List<OcorrenciaModel> minhas = const <OcorrenciaModel>[];
      String? erroMinhasLocal;
      if (token != null && token.isNotEmpty) {
        try {
          minhas = await _ocorrenciaService.listarMinhasOcorrencias(token);
        } on OcorrenciaApiException catch (e) {
          if (e.isNaoAutorizado) rethrow;
          erroMinhasLocal = e.mensagem;
        }
      }

      if (!mounted || versaoAtual != _versaoCarga) return;
      _adminService.sincronizarOcorrenciasApi(lista);
      setState(() {
        _ocorrencias = lista;
        _minhasOcorrencias = minhas;
        _erroMinhas = erroMinhasLocal;
      });
    } on OcorrenciaApiException catch (e) {
      if (!mounted || versaoAtual != _versaoCarga) return;
      if (e.isNaoAutorizado && _authService.isLoggedIn) {
        await _authService.logout();
        _limparEstadoSensivelEmMemoria();
        if (!mounted) return;
        setState(() {
          _carregandoOcorrencias = false;
        });
        await _carregarDados();
        if (!mounted) return;
        _exibirSnackBarErro(e.mensagem);
        await _abrirTelaAuth(
          mensagemContexto: 'Sua sessão expirou. Faça login novamente.',
        );
        return;
      }
      _exibirSnackBarErro(e.mensagem);
    } catch (_) {
      if (!mounted || versaoAtual != _versaoCarga) return;
      _exibirSnackBarErro(
        'Não foi possível sincronizar as ocorrências no momento.',
      );
    } finally {
      if (mounted && versaoAtual == _versaoCarga) {
        setState(() {
          _carregandoOcorrencias = false;
        });
      }
    }
  }

  void _limparEstadoSensivelEmMemoria() {
    if (!mounted) return;
    setState(() {
      _posicaoUsuario = null;
      _minhasOcorrencias = const <OcorrenciaModel>[];
      _ocorrencias = _ocorrencias
          .map((OcorrenciaModel item) => item.copyWith(limparMeuVoto: true))
          .toList();
    });
  }

  void _sincronizarOcorrenciaLocal(OcorrenciaModel atualizada) {
    if (!mounted) return;
    setState(() {
      _ocorrencias = _ocorrencias
          .map(
            (OcorrenciaModel item) =>
                item.idOcorrencia == atualizada.idOcorrencia
                ? atualizada
                : item,
          )
          .toList();
      _minhasOcorrencias = _minhasOcorrencias
          .map(
            (OcorrenciaModel item) =>
                item.idOcorrencia == atualizada.idOcorrencia
                ? atualizada
                : item,
          )
          .toList();
    });
  }

  Future<bool> _abrirTelaAuth({String? mensagemContexto}) async {
    final bool? autenticado = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => AuthScreen(
          authService: _authService,
          mensagemContexto: mensagemContexto,
        ),
      ),
    );
    if (autenticado == true && mounted) {
      await _carregarDados();
      return true;
    }
    return false;
  }

  Future<void> _abrirMinhaContaOuAuth() async {
    if (!_authService.isLoggedIn) {
      await _abrirTelaAuth(
        mensagemContexto: 'Entre na sua conta para acessar seu perfil e denúncias.',
      );
      return;
    }
    final String? tokenAntes = _authService.token;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ContaScreen(
          authService: _authService,
          ocorrenciaService: _ocorrenciaService,
          onOcorrenciaAtualizada: _sincronizarOcorrenciaLocal,
          onLogoutRealizado: () async {
            _limparEstadoSensivelEmMemoria();
            await _carregarDados();
          },
        ),
      ),
    );
    if (mounted && _authService.token != tokenAntes) {
      await _carregarDados();
    }
  }

  Future<void> _abrirAjuda() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const AjudaScreen()),
    );
  }

  Future<void> _abrirContatos() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const ContatosScreen()),
    );
  }

  Future<void> _abrirSobre() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const SobreOnboardingScreen(modoPrimeiroAcesso: false),
      ),
    );
  }

  Future<void> _confirmarLogout() async {
    if (_processandoAcao) return;
    setState(() => _processandoAcao = true);

    try {
      bool dialogFechado = false;
      final bool? confirmar = await showDialog<bool>(
        context: context,
        builder: (BuildContext dialogContext) {
          return AlertDialog(
            title: const Text('Sair da conta'),
            content: const Text(
              'Deseja encerrar sua sessão atual? Você continuará podendo explorar o mapa em modo visitante.',
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () {
                  if (dialogFechado) return;
                  dialogFechado = true;
                  Navigator.of(dialogContext).pop(false);
                },
                child: const Text('Cancelar'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFDC2626),
                  foregroundColor: Colors.white,
                ),
                onPressed: () {
                  if (dialogFechado) return;
                  dialogFechado = true;
                  Navigator.of(dialogContext).pop(true);
                },
                child: const Text('Sair'),
              ),
            ],
          );
        },
      );

      if (confirmar != true) return;
      await _authService.logout();
      _limparEstadoSensivelEmMemoria();
      if (!mounted) return;
      Navigator.of(context).popUntil((Route<dynamic> r) => r.isFirst);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Sessão encerrada com sucesso.'),
            backgroundColor: EcoThemeTokens.forest,
            behavior: SnackBarBehavior.floating,
          ),
        );
      await _carregarDados();
    } finally {
      if (mounted) {
        setState(() => _processandoAcao = false);
      }
    }
  }

  Future<LatLng?> _obterLocalizacaoAtual() async {
    if (!_preferencias.usoLocalizacaoAtivo) {
      _exibirSnackBarErro(
        'O uso de localização está desativado nas Configurações do EcoMapeia.',
        acao: SnackBarAction(
          label: 'Ativar',
          textColor: Colors.white,
          onPressed: () => _atualizarUsoLocalizacao(true),
        ),
      );
      return null;
    }

    try {
      final Position posicao;
      if (widget.obterPosicaoGpsOverride != null) {
        posicao = await widget.obterPosicaoGpsOverride!();
      } else {
        final bool gpsAtivo = await Geolocator.isLocationServiceEnabled();
        if (!gpsAtivo) {
          if (mounted) {
            _exibirSnackBarErro(
              'O GPS está desativado. Ative a localização do aparelho para continuar.',
              acao: SnackBarAction(
                label: 'Configurar',
                textColor: Colors.white,
                onPressed: Geolocator.openLocationSettings,
              ),
            );
          }
          return null;
        }

        LocationPermission permissao = await Geolocator.checkPermission();
        if (permissao == LocationPermission.denied) {
          permissao = await Geolocator.requestPermission();
        }
        if (permissao == LocationPermission.denied ||
            permissao == LocationPermission.deniedForever) {
          if (mounted) {
            _exibirSnackBarErro(
              'Autorize o acesso ao GPS nas permissões do dispositivo para centralizar ou registrar focos.',
            );
          }
          return null;
        }

        posicao = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 15),
          ),
        );
      }

      final String? erroIntegridadeGps = SegurancaValidators.validarPosicaoGps(
        latitude: posicao.latitude,
        longitude: posicao.longitude,
        isMocked: posicao.isMocked,
      );
      if (erroIntegridadeGps != null) {
        if (mounted) {
          setState(() => _posicaoUsuario = null);
          _exibirSnackBarErro(erroIntegridadeGps);
        }
        return null;
      }

      final LatLng ponto = LatLng(posicao.latitude, posicao.longitude);
      if (mounted) {
        setState(() => _posicaoUsuario = ponto);
      }
      return ponto;
    } on TimeoutException {
      if (mounted) {
        _exibirSnackBarErro(
          'Não foi possível obter o sinal de GPS a tempo. Tente em local aberto.',
        );
      }
      return null;
    } catch (_) {
      if (mounted) {
        _exibirSnackBarErro('Erro ao acessar o GPS do dispositivo.');
      }
      return null;
    }
  }

  Future<LatLng?> _centralizarNoUsuario() async {
    if (_processandoAcao) return null;
    setState(() => _processandoAcao = true);
    try {
      return await _obterLocalizacaoAtual();
    } finally {
      if (mounted) {
        setState(() => _processandoAcao = false);
      }
    }
  }

  Future<void> _iniciarFluxoDenuncia() async {
    if (_adminService.configuracoes.modoManutencao) {
      _exibirSnackBarErro(
        'O registro de novas denúncias está temporariamente pausado durante a manutenção.',
      );
      return;
    }
    if (_processandoAcao) return;
    setState(() => _processandoAcao = true);

    try {
      if (!_authService.isLoggedIn) {
        final bool autenticado = await _abrirTelaAuth(
          mensagemContexto:
              'Entre ou crie sua conta gratuita para registrar uma denúncia.',
        );
        if (!autenticado || !mounted || !_authService.isLoggedIn) {
          return;
        }
      }

      final String? tokenAtual = _authService.token;
      if (tokenAtual == null || tokenAtual.isEmpty) return;

      final LatLng? pontoAtual = await _obterLocalizacaoAtual();
      if (pontoAtual == null || !mounted) return;

      XFile? fotoCapturada;
      try {
        fotoCapturada = widget.capturarFotoCameraOverride != null
            ? await widget.capturarFotoCameraOverride!()
            : await _imagePicker.pickImage(
                source: ImageSource.camera,
                imageQuality: 70,
                maxWidth: 1600,
              );
      } on PlatformException {
        if (mounted) {
          _exibirSnackBarErro(
            'Não foi possível abrir a câmera. Verifique a permissão de câmera do aplicativo.',
          );
        }
        return;
      }

      if (fotoCapturada == null || !mounted) return;

      final ResultadoNovaDenuncia? resultado =
          await showModalBottomSheet<ResultadoNovaDenuncia>(
            context: context,
            isScrollControlled: true,
            useSafeArea: true,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            builder: (BuildContext modalContext) {
              return NovaDenunciaSheet(
                latitude: pontoAtual.latitude,
                longitude: pontoAtual.longitude,
                fotoInicial: fotoCapturada!,
                ocorrenciaService: _ocorrenciaService,
                token: tokenAtual,
              );
            },
          );

      if (!mounted) return;

      if (resultado == ResultadoNovaDenuncia.sessaoExpirada) {
        await _authService.logout();
        _limparEstadoSensivelEmMemoria();
        if (!mounted) return;
        await _carregarDados();
        if (!mounted) return;
        _exibirSnackBarErro('Sua sessão expirou. Faça login novamente.');
        await _abrirTelaAuth(
          mensagemContexto:
              'Sua sessão expirou. Entre novamente para concluir sua denúncia.',
        );
        return;
      }

      if (resultado == ResultadoNovaDenuncia.enviada) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Denúncia registrada com sucesso!'),
            backgroundColor: Color(0xFF15803D),
            behavior: SnackBarBehavior.floating,
          ),
        );
        await _carregarDados();
      }
    } finally {
      if (mounted) {
        setState(() => _processandoAcao = false);
      }
    }
  }

  void _abrirDetalhesOcorrencia(OcorrenciaModel ocorrencia) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext modalContext) {
        return DetalhesOcorrenciaSheet(
          ocorrencia: ocorrencia,
          authService: _authService,
          ocorrenciaService: _ocorrenciaService,
          onOcorrenciaAtualizada: _sincronizarOcorrenciaLocal,
          onSessaoExpirada: () async {
            _limparEstadoSensivelEmMemoria();
            await _carregarDados();
            if (!mounted) return;
            await _abrirTelaAuth(
              mensagemContexto: 'Sua sessão expirou. Faça login novamente.',
            );
          },
        );
      },
    );
  }

  void _abrirPainelNotificacoes() {
    final List<OcorrenciaModel> recentes = _ocorrencias.take(5).toList();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext modalContext) {
        final double alturaMaxima =
            MediaQuery.sizeOf(modalContext).height * 0.78;
        return ConstrainedBox(
          constraints: BoxConstraints(maxHeight: alturaMaxima),
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Row(
                    children: <Widget>[
                      Icon(
                        Icons.notifications_active_rounded,
                        color: EcoThemeTokens.forest,
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Alertas e Ocorrências Recentes',
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: EcoThemeTokens.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (!_preferencias.notificacoesAtivas)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 10),
                      child: Text(
                        'As notificações estão pausadas nas Configurações.',
                        style: TextStyle(color: EcoThemeTokens.inkMuted),
                      ),
                    )
                  else if (recentes.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 10),
                      child: Text(
                        'Nenhuma nova ocorrência registrada no momento.',
                        style: TextStyle(color: EcoThemeTokens.inkMuted),
                      ),
                    )
                  else
                    ...recentes.map((OcorrenciaModel item) {
                      final CategoriaResiduo cat =
                          CategoriasResiduos.obterPorCodigo(
                            item.categoriaResiduo,
                          );
                      final Color cor = EcoThemeTokens.corDestaqueCategoria(
                        cat,
                      );
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          backgroundColor: cor.withValues(alpha: 0.16),
                          child: Icon(cat.icone, color: cor, size: 20),
                        ),
                        title: Text(
                          cat.nomeCurto,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                        subtitle: Text(
                          item.descricao,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12.5),
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () {
                          Navigator.of(modalContext).pop();
                          _abrirDetalhesOcorrencia(item);
                        },
                      );
                    }),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _atualizarNotificacoes(bool ativo) async {
    setState(() {
      _preferencias = _preferencias.copyWith(notificacoesAtivas: ativo);
    });
    await widget.configuracoesService.salvarNotificacoes(ativo);
  }

  Future<void> _atualizarUsoLocalizacao(bool ativo) async {
    setState(() {
      _preferencias = _preferencias.copyWith(usoLocalizacaoAtivo: ativo);
      if (!ativo) {
        _posicaoUsuario = null;
      }
    });
    await widget.configuracoesService.salvarUsoLocalizacao(ativo);
  }

  void _exibirSnackBarErro(String mensagem, {SnackBarAction? acao}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(mensagem),
          backgroundColor: const Color(0xFFB91C1C),
          behavior: SnackBarBehavior.floating,
          action: acao,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[_authService, _adminService]),
      builder: (BuildContext context, _) {
        if (_authService.isLoggedIn && _authService.isAdmin) {
          return AdminShellScreen(
            authService: _authService,
            ocorrenciaService: _ocorrenciaService,
            adminService: _adminService,
            pdfService: widget.adminPdfService,
            posicaoUsuario: _posicaoUsuario,
            carregandoOcorrencias: _carregandoOcorrencias,
            onCentralizarGps: _centralizarNoUsuario,
            onAtualizarOcorrencias: _carregarDados,
            onConfirmarLogout: _confirmarLogout,
          );
        }

        final List<OcorrenciaModel> ocorrenciasVisiveis = _adminService
            .aplicarSobreposicoesPublicas(_ocorrencias);
        final List<OcorrenciaModel> minhasVisiveis = _adminService
            .aplicarSobreposicoesPublicas(_minhasOcorrencias);
        final bool temNotificacoes =
            _preferencias.notificacoesAtivas && ocorrenciasVisiveis.isNotEmpty;
        final bool modoManutencao = _adminService.configuracoes.modoManutencao;

        return Scaffold(
          backgroundColor: const Color(0xFFE5F3E8),
          resizeToAvoidBottomInset: false,
          body: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final bool modoMolduraDesktop =
                  constraints.maxWidth > 560 && constraints.maxHeight >= 560;
              final double largura = modoMolduraDesktop
                  ? constraints.maxWidth.clamp(380.0, 440.0)
                  : constraints.maxWidth;
              final double altura = modoMolduraDesktop
                  ? (constraints.maxHeight - 28).clamp(0.0, 860.0)
                  : constraints.maxHeight;

              // Hierarquia única preserva IndexedStack e aba ativa ao redimensionar.
              return Container(
                width: constraints.maxWidth,
                height: constraints.maxHeight,
                decoration: modoMolduraDesktop
                    ? const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: <Color>[Color(0xFFE5F4E8), Color(0xFFD2ECDA)],
                        ),
                      )
                    : const BoxDecoration(color: Colors.white),
                alignment: Alignment.center,
                padding: modoMolduraDesktop
                    ? const EdgeInsets.all(14)
                    : EdgeInsets.zero,
                child: Container(
                  width: largura,
                  height: altura,
                  decoration: modoMolduraDesktop
                      ? BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(28),
                          boxShadow: <BoxShadow>[
                            BoxShadow(
                              color: EcoThemeTokens.forest.withValues(
                                alpha: 0.16,
                              ),
                              blurRadius: 30,
                              offset: const Offset(0, 12),
                            ),
                          ],
                        )
                      : const BoxDecoration(color: Colors.white),
                  clipBehavior: modoMolduraDesktop
                      ? Clip.antiAlias
                      : Clip.none,
                  child: Column(
                    children: <Widget>[
                      if (modoManutencao)
                        Material(
                          color: const Color(0xFFFEF3C7),
                          child: SafeArea(
                            bottom: false,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              child: Row(
                                children: <Widget>[
                                  const Icon(
                                    Icons.engineering_rounded,
                                    color: Color(0xFFB45309),
                                    size: 18,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _adminService
                                          .configuracoes
                                          .mensagemManutencao,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF92400E),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  TextButton(
                                    style: TextButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      minimumSize: Size.zero,
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    onPressed: () => _abrirTelaAuth(
                                      mensagemContexto:
                                          'Entre com uma conta administradora para gerenciar o sistema.',
                                    ),
                                    child: const Text(
                                      'Acesso Administrativo',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                        color: EcoThemeTokens.headerDark,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      Expanded(
                        child: IndexedStack(
                          index: _abaAtual,
                          children: <Widget>[
                            InicioTab(
                              ocorrencias: ocorrenciasVisiveis,
                              posicaoUsuario: _posicaoUsuario,
                              carregando: _carregandoOcorrencias,
                              processandoAcao: _processandoAcao,
                              temNotificacoes: temNotificacoes,
                              iniciaisUsuario: _authService.usuario?.iniciais,
                              onCentralizarGps: _centralizarNoUsuario,
                              onRegistrarOcorrencia: _iniciarFluxoDenuncia,
                              onSelecionarOcorrencia: _abrirDetalhesOcorrencia,
                              onAbrirNotificacoes: _abrirPainelNotificacoes,
                              onAbrirMinhaConta: _abrirMinhaContaOuAuth,
                              onAbrirAjuda: _abrirAjuda,
                              onAbrirContatos: _abrirContatos,
                              onAbrirSobre: _abrirSobre,
                              onAbrirMapaCompleto: () =>
                                  setState(() => _abaAtual = 1),
                            ),
                            MapaTab(
                              ocorrencias: ocorrenciasVisiveis,
                              posicaoUsuario: _posicaoUsuario,
                              carregando: _carregandoOcorrencias,
                              processandoAcao: _processandoAcao,
                              temNotificacoes: temNotificacoes,
                              onCentralizarGps: _centralizarNoUsuario,
                              onAtualizarOcorrencias: _carregarDados,
                              onRegistrarOcorrencia: _iniciarFluxoDenuncia,
                              onSelecionarOcorrencia: _abrirDetalhesOcorrencia,
                              onAbrirNotificacoes: _abrirPainelNotificacoes,
                            ),
                            HistoricoTab(
                              ocorrencias: ocorrenciasVisiveis,
                              minhasOcorrencias: minhasVisiveis,
                              erroMinhas: _erroMinhas,
                              estaLogado: _authService.isLoggedIn,
                              carregando: _carregandoOcorrencias,
                              onVoltarInicio: () =>
                                  setState(() => _abaAtual = 0),
                              onAtualizar: _carregarDados,
                              onSelecionarOcorrencia: _abrirDetalhesOcorrencia,
                              onAbrirAuth: _abrirTelaAuth,
                            ),
                            ConfiguracoesTab(
                              estaLogado: _authService.isLoggedIn,
                              usuario: _authService.usuario,
                              preferencias: _preferencias,
                              temNotificacoes: temNotificacoes,
                              onNotificacoesChanged: _atualizarNotificacoes,
                              onLocalizacaoChanged: _atualizarUsoLocalizacao,
                              onAbrirNotificacoes: _abrirPainelNotificacoes,
                              onAbrirPerfilOuAuth: _abrirMinhaContaOuAuth,
                              onAbrirSobre: _abrirSobre,
                              onAbrirAjuda: _abrirAjuda,
                              onConfirmarLogout: _confirmarLogout,
                            ),
                          ],
                        ),
                      ),
                      _EcoBottomNavBar(
                        indiceAtual: _abaAtual,
                        onSelecionar: (int novoIndice) {
                          setState(() {
                            _abaAtual = novoIndice;
                          });
                        },
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _EcoBottomNavBar extends StatelessWidget {
  const _EcoBottomNavBar({
    required this.indiceAtual,
    required this.onSelecionar,
  });

  final int indiceAtual;
  final ValueChanged<int> onSelecionar;

  static const List<({String rotulo, IconData icone})> _itens =
      <({String rotulo, IconData icone})>[
        (rotulo: 'Início', icone: Icons.home_rounded),
        (rotulo: 'Mapa', icone: Icons.location_on_rounded),
        (rotulo: 'Histórico', icone: Icons.history_rounded),
        (rotulo: 'Configurações', icone: Icons.settings_rounded),
      ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(color: Colors.black.withValues(alpha: 0.08)),
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: List<Widget>.generate(_itens.length, (int index) {
            final ({String rotulo, IconData icone}) item = _itens[index];
            final bool ativo = index == indiceAtual;
            return Expanded(
              child: InkWell(
                onTap: () => onSelecionar(index),
                child: Padding(
                  padding: const EdgeInsets.only(top: 8, bottom: 4),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        item.icone,
                        size: 24,
                        color: ativo
                            ? EcoThemeTokens.forest
                            : const Color(0xFF64748B),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        item.rotulo,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: ativo ? FontWeight.w800 : FontWeight.w500,
                          color: ativo
                              ? EcoThemeTokens.forest
                              : const Color(0xFF64748B),
                        ),
                      ),
                      const SizedBox(height: 5),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        height: 3,
                        width: ativo ? 44 : 0,
                        decoration: BoxDecoration(
                          color: EcoThemeTokens.forest,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}

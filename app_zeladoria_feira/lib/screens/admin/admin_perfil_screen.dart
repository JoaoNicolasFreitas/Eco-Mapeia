import 'package:material_ui/material_ui.dart';

import '../../models/admin_models.dart';
import '../../models/usuario_model.dart';
import '../../services/admin_service.dart';
import '../../services/auth_service.dart';
import '../../utils/seguranca_validators.dart';
import '../../widgets/eco_header_curvo.dart';
import '../sobre_onboarding_screen.dart';

/// Tela "Minha Conta (Admin)" fiel à imagem de referência (usada na aba Configurações do admin).
class AdminPerfilScreen extends StatefulWidget {
  const AdminPerfilScreen({
    super.key,
    required this.authService,
    required this.adminService,
    required this.onConfirmarLogout,
    this.onAbrirConfiguracoes,
    this.onVoltarTap,
    this.modoAba = false,
  });

  final AuthService authService;
  final AdminService adminService;
  final Future<void> Function() onConfirmarLogout;
  final VoidCallback? onAbrirConfiguracoes;
  final VoidCallback? onVoltarTap;
  final bool modoAba;

  @override
  State<AdminPerfilScreen> createState() => _AdminPerfilScreenState();
}

class _AdminPerfilScreenState extends State<AdminPerfilScreen> {
  Future<void> _abrirEditarPerfil() async {
    final UsuarioModel? usuario = widget.authService.usuario;
    if (usuario == null) return;

    final GlobalKey<FormState> formKey = GlobalKey<FormState>();
    final TextEditingController nomeCtrl = TextEditingController(
      text: usuario.nome,
    );
    final TextEditingController emailCtrl = TextEditingController(
      text: usuario.email,
    );
    final String emailAnterior = usuario.email;
    bool salvando = false;
    String? erro;

    final bool? salvo = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext modalContext) {
        return StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setModalState) {
            return SafeArea(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  20,
                  18,
                  20,
                  MediaQuery.viewInsetsOf(ctx).bottom + 24,
                ),
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      const Text(
                        'Editar Perfil do Administrador',
                        style: TextStyle(
                          fontSize: 17.5,
                          fontWeight: FontWeight.w800,
                          color: EcoThemeTokens.ink,
                        ),
                      ),
                      if (!widget.authService.isSessaoLocal) ...<Widget>[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFFBEB),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFFDE68A)),
                          ),
                          child: const Text(
                            'Sessão autenticada pelo servidor: esta alteração será salva localmente neste dispositivo.',
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFF92400E),
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: nomeCtrl,
                        validator: SegurancaValidators.validarNome,
                        decoration: InputDecoration(
                          labelText: 'Nome completo',
                          prefixIcon: const Icon(Icons.person_outline),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        validator: SegurancaValidators.validarEmail,
                        decoration: InputDecoration(
                          labelText: 'E-mail',
                          prefixIcon: const Icon(Icons.email_outlined),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                      if (erro != null) ...<Widget>[
                        const SizedBox(height: 10),
                        Text(
                          erro!,
                          style: const TextStyle(
                            color: Color(0xFFB91C1C),
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () =>
                                  Navigator.of(modalContext).pop(false),
                              child: const Text('Cancelar'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: EcoThemeTokens.forest,
                                foregroundColor: Colors.white,
                              ),
                              onPressed: salvando
                                  ? null
                                  : () async {
                                      if (!(formKey.currentState?.validate() ??
                                          false)) {
                                        return;
                                      }
                                      final String novoEmailNorm =
                                          SegurancaValidators.normalizarEmail(
                                            emailCtrl.text,
                                          );
                                      final bool emailDuplicado =
                                          novoEmailNorm != emailAnterior &&
                                          widget.adminService.usuarios.any(
                                            (AdminUsuario u) =>
                                                u.email == novoEmailNorm,
                                          );
                                      if (emailDuplicado) {
                                        setModalState(
                                          () => erro =
                                              'Já existe outro usuário cadastrado com este e-mail.',
                                        );
                                        return;
                                      }
                                      setModalState(() {
                                        salvando = true;
                                        erro = null;
                                      });
                                      try {
                                        await widget.authService
                                            .atualizarDadosPerfilLocal(
                                              nome: nomeCtrl.text,
                                              email: emailCtrl.text,
                                            );
                                        await widget.adminService
                                            .registrarEventoPerfil(
                                              ator: widget.authService.usuario,
                                              acao: 'EDITAR_PERFIL_ADMIN',
                                              resumo:
                                                  'Dados do perfil administrativo atualizados.',
                                              emailAnterior: emailAnterior,
                                            );
                                        if (modalContext.mounted) {
                                          Navigator.of(modalContext).pop(true);
                                        }
                                      } catch (e) {
                                        setModalState(() {
                                          salvando = false;
                                          erro = e.toString();
                                        });
                                      }
                                    },
                              child: Text(
                                salvando ? 'Salvando...' : 'Salvar alterações',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    nomeCtrl.dispose();
    emailCtrl.dispose();

    if (salvo == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Perfil atualizado com sucesso.'),
          backgroundColor: EcoThemeTokens.forest,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _abrirAlterarSenha() async {
    final GlobalKey<FormState> formKey = GlobalKey<FormState>();
    final TextEditingController atualCtrl = TextEditingController();
    final TextEditingController novaCtrl = TextEditingController();
    final TextEditingController confirmarCtrl = TextEditingController();
    bool salvando = false;
    String? erro;

    final bool? alterada = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext modalContext) {
        return StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setModalState) {
            return SafeArea(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  20,
                  18,
                  20,
                  MediaQuery.viewInsetsOf(ctx).bottom + 24,
                ),
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      const Text(
                        'Alterar Senha',
                        style: TextStyle(
                          fontSize: 17.5,
                          fontWeight: FontWeight.w800,
                          color: EcoThemeTokens.ink,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        widget.authService.isSessaoLocal
                            ? 'Use uma senha forte (mínimo 8 caracteres, maiúscula, minúscula e símbolo).'
                            : 'Sua sessão foi autenticada pelo servidor remoto. A alteração de senha remota requer endpoint dedicado no backend.',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: EcoThemeTokens.inkMuted,
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: atualCtrl,
                        obscureText: true,
                        enableSuggestions: false,
                        autocorrect: false,
                        enabled: widget.authService.isSessaoLocal,
                        validator: SegurancaValidators.validarSenhaLogin,
                        decoration: InputDecoration(
                          labelText: 'Senha atual',
                          prefixIcon: const Icon(Icons.lock_outline),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: novaCtrl,
                        obscureText: true,
                        enableSuggestions: false,
                        autocorrect: false,
                        enabled: widget.authService.isSessaoLocal,
                        validator: SegurancaValidators.validarSenhaCadastro,
                        decoration: InputDecoration(
                          labelText: 'Nova senha',
                          prefixIcon: const Icon(Icons.vpn_key_outlined),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: confirmarCtrl,
                        obscureText: true,
                        enableSuggestions: false,
                        autocorrect: false,
                        enabled: widget.authService.isSessaoLocal,
                        validator: (String? v) {
                          if (v == null || v.isEmpty) {
                            return 'Confirme a nova senha.';
                          }
                          if (v != novaCtrl.text) {
                            return 'As senhas não coincidem.';
                          }
                          return null;
                        },
                        decoration: InputDecoration(
                          labelText: 'Confirmar nova senha',
                          prefixIcon: const Icon(Icons.verified_user_outlined),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                      if (erro != null) ...<Widget>[
                        const SizedBox(height: 10),
                        Text(
                          erro!,
                          style: const TextStyle(
                            color: Color(0xFFB91C1C),
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () =>
                                  Navigator.of(modalContext).pop(false),
                              child: const Text('Cancelar'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: EcoThemeTokens.forest,
                                foregroundColor: Colors.white,
                              ),
                              onPressed:
                                  (!widget.authService.isSessaoLocal ||
                                      salvando)
                                  ? null
                                  : () async {
                                      if (!(formKey.currentState?.validate() ??
                                          false)) {
                                        return;
                                      }
                                      setModalState(() {
                                        salvando = true;
                                        erro = null;
                                      });
                                      try {
                                        await widget.authService
                                            .alterarSenhaAdmin(
                                              senhaAtual: atualCtrl.text,
                                              novaSenha: novaCtrl.text,
                                            );
                                        await widget.adminService
                                            .registrarEventoPerfil(
                                              ator: widget.authService.usuario,
                                              acao: 'ALTERAR_SENHA_ADMIN',
                                              resumo:
                                                  'Senha da conta administradora alterada.',
                                            );
                                        if (modalContext.mounted) {
                                          Navigator.of(modalContext).pop(true);
                                        }
                                      } catch (e) {
                                        setModalState(() {
                                          salvando = false;
                                          erro = e.toString();
                                        });
                                      }
                                    },
                              child: Text(
                                salvando ? 'Atualizando...' : 'Atualizar senha',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    atualCtrl.dispose();
    novaCtrl.dispose();
    confirmarCtrl.dispose();

    if (alterada == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Senha alterada com segurança.'),
          backgroundColor: EcoThemeTokens.forest,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[
        widget.authService,
        widget.adminService,
      ]),
      builder: (BuildContext context, _) {
        if (!widget.authService.isAdmin) {
          return widget.modoAba
              ? const ColoredBox(color: EcoThemeTokens.surface)
              : const Scaffold(backgroundColor: EcoThemeTokens.surface);
        }
        final UsuarioModel? usuario = widget.authService.usuario;
        final RelatorioMetricasAdmin metricas =
            widget.adminService.gerarMetricas();
        final ConfiguracoesSistemaAdmin config =
            widget.adminService.configuracoes;

        final Widget conteudo = Container(
          color: EcoThemeTokens.surface,
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 24),
            child: Column(
              children: <Widget>[
                // Cabeçalho curvo verde-floresta com folhas botânicas e avatar sobreposto (fiel à imagem)
                Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.topCenter,
                  children: <Widget>[
                    SizedBox(
                      height: 150,
                      width: double.infinity,
                      child: CustomPaint(
                        painter: _HeaderPerfilBotanicoPainter(),
                        child: SafeArea(
                          bottom: false,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                            child: Align(
                              alignment: Alignment.topCenter,
                              child: Row(
                                children: <Widget>[
                                  IconButton(
                                    tooltip: 'Voltar para Início',
                                    onPressed:
                                        widget.onVoltarTap ??
                                        () => Navigator.of(context).maybePop(),
                                    icon: const Icon(
                                      Icons.arrow_back_rounded,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const Expanded(
                                    child: Text(
                                      'Minha Conta (Admin)',
                                      textAlign: TextAlign.center,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 19.5,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.2,
                                      ),
                                    ),
                                  ),
                                  if (widget.onAbrirConfiguracoes != null)
                                    IconButton(
                                      tooltip: 'Configurações do sistema',
                                      onPressed: () {
                                        if (!widget.modoAba) {
                                          Navigator.of(context).maybePop();
                                        }
                                        widget.onAbrirConfiguracoes!.call();
                                      },
                                      icon: const Icon(
                                        Icons.settings_outlined,
                                        color: Colors.white,
                                      ),
                                    )
                                  else
                                    const SizedBox(width: 48),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 84),
                      child: Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.center,
                        children: <Widget>[
                          Container(
                            width: 100,
                            height: 100,
                            decoration: BoxDecoration(
                              color: EcoThemeTokens.mintTile,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white,
                                width: 4,
                              ),
                              boxShadow: <BoxShadow>[
                                BoxShadow(
                                  color: EcoThemeTokens.forest.withValues(
                                    alpha: 0.18,
                                  ),
                                  blurRadius: 16,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              usuario?.iniciais ?? 'AD',
                              style: const TextStyle(
                                fontSize: 32,
                                fontWeight: FontWeight.w800,
                                color: EcoThemeTokens.headerDark,
                              ),
                            ),
                          ),
                          Positioned(
                            bottom: 2,
                            right: -2,
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: EcoThemeTokens.headerDark,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 2.2,
                                ),
                              ),
                              child: const Icon(
                                Icons.verified_user_rounded,
                                size: 17,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                  child: Column(
                    children: <Widget>[
                      Text(
                        usuario?.nome ?? 'Administrador EcoMapeia',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: EcoThemeTokens.ink,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: EcoThemeTokens.forest,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            const Icon(
                              Icons.workspace_premium_rounded,
                              size: 16,
                              color: EcoThemeTokens.limeBrand,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                usuario?.rotuloPerfil ?? 'Administrador',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        usuario?.email ?? AuthService.emailAdminPadrao,
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: EcoThemeTokens.inkMuted,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: EcoThemeTokens.mintTile,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: const Color(0xFFCDE5CF)),
                        ),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: _MiniKpiPerfil(
                                icone: Icons.location_on_rounded,
                                rotulo: 'Total de Ocorrências',
                                valor: '${metricas.totalOcorrencias}',
                              ),
                            ),
                            _divisorVertical(),
                            Expanded(
                              child: _MiniKpiPerfil(
                                icone: Icons.groups_rounded,
                                rotulo: 'Usuários',
                                valor: '${metricas.totalUsuarios}',
                              ),
                            ),
                            _divisorVertical(),
                            Expanded(
                              child: _MiniKpiPerfil(
                                icone: Icons.check_circle_rounded,
                                rotulo: 'Resolvidas',
                                valor: '${metricas.resolvidas}',
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      _CardAcaoPerfil(
                        icone: Icons.person_outline_rounded,
                        titulo: 'Editar Perfil',
                        subtitulo: 'Atualize suas informações',
                        onTap: _abrirEditarPerfil,
                      ),
                      const SizedBox(height: 10),
                      _CardAcaoPerfil(
                        icone: Icons.lock_outline_rounded,
                        titulo: 'Alterar Senha',
                        subtitulo: 'Mantenha sua conta segura',
                        onTap: _abrirAlterarSenha,
                      ),
                      const SizedBox(height: 10),
                      Material(
                        color: Colors.white,
                        clipBehavior: Clip.antiAlias,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: const BorderSide(color: Color(0xFFDCE8DE)),
                        ),
                        child: SwitchListTile(
                          secondary: const CircleAvatar(
                            backgroundColor: EcoThemeTokens.mintTile,
                            child: Icon(
                              Icons.notifications_active_outlined,
                              color: EcoThemeTokens.forest,
                              size: 20,
                            ),
                          ),
                          title: const Text(
                            'Notificações do Sistema',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14.5,
                              color: EcoThemeTokens.ink,
                            ),
                          ),
                          subtitle: const Text(
                            'Receba alertas importantes',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: EcoThemeTokens.inkMuted,
                            ),
                          ),
                          activeThumbColor: EcoThemeTokens.forest,
                          value: config.notificacoesNovasOcorrencias,
                          onChanged: (bool valor) async {
                            await widget.adminService.atualizarConfiguracoes(
                              ator: widget.authService.usuario,
                              novasConfiguracoes: config.copyWith(
                                notificacoesNovasOcorrencias: valor,
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 10),
                      _CardAcaoPerfil(
                        icone: Icons.help_outline_rounded,
                        titulo: 'Sobre o EcoMapeia',
                        subtitulo: 'Versão 1.0.0',
                        onTap: () {
                          Navigator.of(context).push<void>(
                            MaterialPageRoute<void>(
                              builder: (_) => const SobreOnboardingScreen(
                                modoPrimeiroAcesso: false,
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 10),
                      _CardAcaoPerfil(
                        icone: Icons.logout_rounded,
                        titulo: 'Sair da Conta',
                        subtitulo: 'Encerrar sua sessão no sistema',
                        corIcone: const Color(0xFFDC2626),
                        corFundoIcone: const Color(0xFFFEE2E2),
                        onTap: () async {
                          await widget.onConfirmarLogout();
                          if (context.mounted &&
                              !widget.authService.isLoggedIn &&
                              !widget.modoAba) {
                            Navigator.of(context).popUntil(
                              (Route<dynamic> r) => r.isFirst,
                            );
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );

        if (widget.modoAba) {
          return conteudo;
        }
        return Scaffold(backgroundColor: EcoThemeTokens.surface, body: conteudo);
      },
    );
  }

  Widget _divisorVertical() {
    return Container(
      width: 1,
      height: 44,
      margin: const EdgeInsets.symmetric(horizontal: 6),
      color: const Color(0xFFC2DFC5),
    );
  }
}

class _MiniKpiPerfil extends StatelessWidget {
  const _MiniKpiPerfil({
    required this.icone,
    required this.rotulo,
    required this.valor,
  });

  final IconData icone;
  final String rotulo;
  final String valor;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(icone, size: 20, color: EcoThemeTokens.forest),
        const SizedBox(height: 4),
        Text(
          rotulo,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 11,
            color: EcoThemeTokens.inkMuted,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          valor,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: EcoThemeTokens.ink,
            fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _CardAcaoPerfil extends StatelessWidget {
  const _CardAcaoPerfil({
    required this.icone,
    required this.titulo,
    required this.subtitulo,
    required this.onTap,
    this.corIcone = EcoThemeTokens.forest,
    this.corFundoIcone = EcoThemeTokens.mintTile,
  });

  final IconData icone;
  final String titulo;
  final String subtitulo;
  final VoidCallback onTap;
  final Color corIcone;
  final Color corFundoIcone;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFDCE8DE)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: <Widget>[
              CircleAvatar(
                backgroundColor: corFundoIcone,
                child: Icon(icone, color: corIcone, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      titulo,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                        color: EcoThemeTokens.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitulo,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: EcoThemeTokens.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: EcoThemeTokens.inkMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Cabeçalho curvo verde-floresta com ondas e folhas botânicas sutis (Imagem 2).
class _HeaderPerfilBotanicoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;

    // Onda verde-clara de apoio
    final Paint lightWave = Paint()
      ..color = EcoThemeTokens.waveLight.withValues(alpha: 0.72)
      ..style = PaintingStyle.fill;
    final Path wavePath = Path()
      ..moveTo(0, h * 0.76)
      ..quadraticBezierTo(w * 0.25, h * 0.62, w * 0.50, h * 0.78)
      ..quadraticBezierTo(w * 0.78, h * 0.94, w, h * 0.72)
      ..lineTo(w, 0)
      ..lineTo(0, 0)
      ..close();
    canvas.drawPath(wavePath, lightWave);

    // Fundo principal verde-floresta curvo
    final Paint darkGrad = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[EcoThemeTokens.headerDark, EcoThemeTokens.forest],
      ).createShader(Rect.fromLTWH(0, 0, w, h))
      ..style = PaintingStyle.fill;
    final Path darkPath = Path()
      ..moveTo(0, h * 0.70)
      ..quadraticBezierTo(w * 0.25, h * 0.54, w * 0.52, h * 0.68)
      ..quadraticBezierTo(w * 0.78, h * 0.80, w, h * 0.62)
      ..lineTo(w, 0)
      ..lineTo(0, 0)
      ..close();
    canvas.drawPath(darkPath, darkGrad);

    // Folhas botânicas sutis na esquerda
    final Paint leafPaint = Paint()
      ..color = const Color(0xFF43A047).withValues(alpha: 0.75)
      ..style = PaintingStyle.fill;
    final Path leafLeft = Path()
      ..moveTo(w * 0.04, h * 0.92)
      ..quadraticBezierTo(w * 0.08, h * 0.54, w * 0.21, h * 0.60)
      ..quadraticBezierTo(w * 0.16, h * 0.88, w * 0.04, h * 0.92)
      ..close();
    canvas.drawPath(leafLeft, leafPaint);

    // Folhas botânicas sutis na direita
    final Paint leafRightPaint = Paint()
      ..color = const Color(0xFF2E7D32).withValues(alpha: 0.70)
      ..style = PaintingStyle.fill;
    final Path leafRight = Path()
      ..moveTo(w * 0.96, h * 0.86)
      ..quadraticBezierTo(w * 0.92, h * 0.52, w * 0.80, h * 0.62)
      ..quadraticBezierTo(w * 0.86, h * 0.82, w * 0.96, h * 0.86)
      ..close();
    canvas.drawPath(leafRight, leafRightPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

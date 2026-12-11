import 'package:material_ui/material_ui.dart';

import '../../models/admin_models.dart';
import '../../services/admin_service.dart';
import '../../services/auth_service.dart';
import '../../utils/seguranca_validators.dart';
import '../../widgets/eco_header_curvo.dart';

/// Tela "Editar Usuário" / "Cadastrar Usuário" inspirada na Imagem 2 (centro).
class AdminEditarUsuarioScreen extends StatefulWidget {
  const AdminEditarUsuarioScreen({
    super.key,
    required this.adminService,
    required this.authService,
    this.usuarioInicial,
  });

  final AdminService adminService;
  final AuthService authService;
  final AdminUsuario? usuarioInicial;

  @override
  State<AdminEditarUsuarioScreen> createState() =>
      _AdminEditarUsuarioScreenState();
}

class _AdminEditarUsuarioScreenState extends State<AdminEditarUsuarioScreen> {
  static const List<int> _coresAvatar = <int>[
    0xFF1B5E20,
    0xFF2E7D32,
    0xFF0F766E,
    0xFF2563EB,
    0xFFD97706,
    0xFF7E22CE,
    0xFF475569,
  ];

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _nomeCtrl;
  late final TextEditingController _emailCtrl;
  final TextEditingController _senhaCtrl = TextEditingController();

  late String _perfilSelecionado;
  late bool _ativo;
  late int _corAvatarValue;
  bool _ocultarSenha = true;
  bool _salvando = false;
  String? _mensagemErro;

  bool get _ehEdicao => widget.usuarioInicial != null;

  @override
  void initState() {
    super.initState();
    final AdminUsuario? u = widget.usuarioInicial;
    _nomeCtrl = TextEditingController(text: u?.nome ?? '');
    _emailCtrl = TextEditingController(text: u?.email ?? '');
    _perfilSelecionado = u?.perfil ?? 'USUARIO';
    _ativo = u?.ativo ?? true;
    _corAvatarValue = u?.corAvatarValue ?? _coresAvatar[1];
  }

  @override
  void dispose() {
    _nomeCtrl.dispose();
    _emailCtrl.dispose();
    _senhaCtrl.dispose();
    super.dispose();
  }

  void _alternarCorAvatar() {
    final int atualIdx = _coresAvatar.indexOf(_corAvatarValue);
    final int proximoIdx = (atualIdx + 1) % _coresAvatar.length;
    setState(() {
      _corAvatarValue = _coresAvatar[proximoIdx];
    });
  }

  List<String> get _permissoesPreview {
    final AdminUsuario preview = AdminUsuario(
      id: 0,
      nome: _nomeCtrl.text,
      email: _emailCtrl.text,
      perfil: _perfilSelecionado,
      ativo: _ativo,
      criadoEmIso: '',
    );
    return preview.permissoes;
  }

  Future<void> _salvar() async {
    if (_salvando) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _salvando = true;
      _mensagemErro = null;
    });

    try {
      if (_ehEdicao) {
        await widget.adminService.editarUsuario(
          ator: widget.authService.usuario,
          idUsuario: widget.usuarioInicial!.id,
          nome: _nomeCtrl.text,
          email: _emailCtrl.text,
          perfil: _perfilSelecionado,
          ativo: _ativo,
          novaSenha: _senhaCtrl.text.isEmpty ? null : _senhaCtrl.text,
          corAvatar: _corAvatarValue,
        );
      } else {
        await widget.adminService.cadastrarUsuario(
          ator: widget.authService.usuario,
          nome: _nomeCtrl.text,
          email: _emailCtrl.text,
          senha: _senhaCtrl.text,
          perfil: _perfilSelecionado,
          ativo: _ativo,
          corAvatar: _corAvatarValue,
        );
      }
      if (!mounted) return;
      Navigator.of(context).maybePop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _salvando = false;
        _mensagemErro = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.authService,
      builder: (BuildContext context, _) {
        if (!widget.authService.isAdmin) {
          return const Scaffold(backgroundColor: EcoThemeTokens.surface);
        }
        return _buildConteudo(context);
      },
    );
  }

  Widget _buildConteudo(BuildContext context) {
    final List<RegistroAuditoria> historico = _ehEdicao
        ? widget.adminService.historicoUsuario(
            widget.usuarioInicial!.id,
            widget.usuarioInicial!.email,
          )
        : const <RegistroAuditoria>[];

    final String iniciaisPreview = _nomeCtrl.text.trim().isNotEmpty
        ? _nomeCtrl.text.trim().substring(0, 1).toUpperCase()
        : 'U';

    return Scaffold(
      backgroundColor: EcoThemeTokens.surface,
      body: Column(
        children: <Widget>[
          EcoHeaderCurvo(
            tituloSimples: _ehEdicao ? 'Editar Usuário' : 'Cadastrar Usuário',
            mostrarBotaoVoltar: true,
            onVoltarTap: () => Navigator.of(context).maybePop(false),
            acaoDireitaCustom: IconButton(
              tooltip: 'Salvar alterações',
              onPressed: _salvando ? null : _salvar,
              icon: const Icon(Icons.save_outlined, color: Colors.white),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Stack(
                          clipBehavior: Clip.none,
                          children: <Widget>[
                            CircleAvatar(
                              radius: 36,
                              backgroundColor: Color(_corAvatarValue),
                              child: Text(
                                iniciaisPreview,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            Positioned(
                              bottom: -2,
                              right: -2,
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: EcoThemeTokens.forest,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 2,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.palette_outlined,
                                  size: 14,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                backgroundColor: EcoThemeTokens.mintTile,
                                foregroundColor: EcoThemeTokens.forest,
                                side: const BorderSide(
                                  color: Color(0xFFC2DFC5),
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(24),
                                ),
                              ),
                              onPressed: _salvando ? null : _alternarCorAvatar,
                              icon: const Icon(
                                Icons.camera_alt_outlined,
                                size: 18,
                              ),
                              label: const Text('Alterar Foto'),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    TextFormField(
                      controller: _nomeCtrl,
                      enabled: !_salvando,
                      textCapitalization: TextCapitalization.words,
                      maxLength: SegurancaValidators.limiteMaximoNome,
                      onChanged: (_) => setState(() {}),
                      validator: SegurancaValidators.validarNome,
                      decoration: _decoracaoCampo(
                        label: 'Nome Completo',
                        icone: Icons.person_outline,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _emailCtrl,
                      enabled: !_salvando,
                      keyboardType: TextInputType.emailAddress,
                      autocorrect: false,
                      enableSuggestions: false,
                      maxLength: SegurancaValidators.limiteMaximoEmail,
                      validator: SegurancaValidators.validarEmail,
                      decoration: _decoracaoCampo(
                        label: 'E-mail',
                        icone: Icons.email_outlined,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _senhaCtrl,
                      enabled: !_salvando,
                      obscureText: _ocultarSenha,
                      autocorrect: false,
                      enableSuggestions: false,
                      maxLength: SegurancaValidators.limiteMaximoSenha,
                      validator: (String? valor) {
                        if (_ehEdicao && (valor == null || valor.isEmpty)) {
                          return null;
                        }
                        return SegurancaValidators.validarSenhaCadastro(valor);
                      },
                      decoration: _decoracaoCampo(
                        label: _ehEdicao
                            ? 'Nova senha (opcional)'
                            : 'Senha de acesso',
                        icone: Icons.lock_outline,
                        suffix: IconButton(
                          tooltip: _ocultarSenha
                              ? 'Mostrar senha'
                              : 'Ocultar senha',
                          onPressed: () =>
                              setState(() => _ocultarSenha = !_ocultarSenha),
                          icon: Icon(
                            _ocultarSenha
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _perfilSelecionado,
                      decoration: _decoracaoCampo(
                        label: 'Perfil de Acesso',
                        icone: Icons.verified_user_outlined,
                      ),
                      items: const <DropdownMenuItem<String>>[
                        DropdownMenuItem<String>(
                          value: 'USUARIO',
                          child: Text('Usuário Comum'),
                        ),
                        DropdownMenuItem<String>(
                          value: 'MODERADOR',
                          child: Text('Moderador'),
                        ),
                        DropdownMenuItem<String>(
                          value: 'ADMIN',
                          child: Text('Administrador'),
                        ),
                      ],
                      onChanged: _salvando
                          ? null
                          : (String? valor) {
                              if (valor != null) {
                                setState(() => _perfilSelecionado = valor);
                              }
                            },
                    ),
                    const SizedBox(height: 12),
                    Material(
                      color: Colors.white,
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: const BorderSide(color: Color(0xFFDCE8DE)),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 4,
                        ),
                        child: SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text(
                            'Status da Conta',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: EcoThemeTokens.ink,
                            ),
                          ),
                          subtitle: Text(
                            _ativo ? 'Ativo' : 'Inativo (login bloqueado)',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: _ativo
                                  ? EcoThemeTokens.forest
                                  : const Color(0xFFDC2626),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          activeThumbColor: EcoThemeTokens.forest,
                          value: _ativo,
                          onChanged: _salvando
                              ? null
                              : (bool v) => setState(() => _ativo = v),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: EcoThemeTokens.mintTile,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFCDE5CF)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const Row(
                            children: <Widget>[
                              Icon(
                                Icons.shield_outlined,
                                size: 18,
                                color: EcoThemeTokens.forest,
                              ),
                              SizedBox(width: 8),
                              Text(
                                'Permissões',
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                  color: EcoThemeTokens.ink,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          ..._permissoesPreview.map((String perm) {
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 3),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  const Icon(
                                    Icons.check_circle_rounded,
                                    size: 16,
                                    color: EcoThemeTokens.forest,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      perm,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: EcoThemeTokens.ink,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                    if (_ehEdicao) ...<Widget>[
                      const SizedBox(height: 14),
                      Material(
                        color: Colors.white,
                        clipBehavior: Clip.antiAlias,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: const BorderSide(color: Color(0xFFDCE8DE)),
                        ),
                        child: ExpansionTile(
                          title: Text(
                            'Histórico de atividades (${historico.length})',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: EcoThemeTokens.ink,
                            ),
                          ),
                          childrenPadding: const EdgeInsets.fromLTRB(
                            14,
                            0,
                            14,
                            12,
                          ),
                          children: historico.isEmpty
                              ? const <Widget>[
                                  Padding(
                                    padding: EdgeInsets.symmetric(vertical: 6),
                                    child: Text(
                                      'Nenhuma atividade administrativa registrada para este usuário.',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: EcoThemeTokens.inkMuted,
                                      ),
                                    ),
                                  ),
                                ]
                              : historico
                                    .take(8)
                                    .map(
                                      (RegistroAuditoria reg) => ListTile(
                                        dense: true,
                                        contentPadding: EdgeInsets.zero,
                                        title: Text(
                                          reg.resumo,
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        subtitle: Text(
                                          '${reg.dataHoraFormatada} • ${reg.autorNome}',
                                          style: const TextStyle(fontSize: 11.5),
                                        ),
                                      ),
                                    )
                                    .toList(),
                        ),
                      ),
                    ],
                    if (_mensagemErro != null) ...<Widget>[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFFCA5A5)),
                        ),
                        child: Text(
                          _mensagemErro!,
                          style: const TextStyle(
                            color: Color(0xFF991B1B),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              foregroundColor: EcoThemeTokens.ink,
                              side: const BorderSide(color: Color(0xFFC2DFC5)),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(24),
                              ),
                            ),
                            onPressed: _salvando
                                ? null
                                : () => Navigator.of(context).maybePop(false),
                            icon: const Icon(Icons.close, size: 18),
                            label: const Text('Cancelar'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              backgroundColor: EcoThemeTokens.ctaDark,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(24),
                              ),
                            ),
                            onPressed: _salvando ? null : _salvar,
                            icon: const Icon(Icons.check, size: 18),
                            label: Text(
                              _salvando ? 'Salvando...' : 'Salvar Alterações',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _decoracaoCampo({
    required String label,
    required IconData icone,
    Widget? suffix,
  }) {
    return InputDecoration(
      labelText: label,
      counterText: '',
      filled: true,
      fillColor: Colors.white,
      prefixIcon: Icon(icone, color: EcoThemeTokens.inkMuted),
      suffixIcon: suffix,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFDCE8DE)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFDCE8DE)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: EcoThemeTokens.forest, width: 1.6),
      ),
    );
  }
}

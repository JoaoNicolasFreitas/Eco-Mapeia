import 'package:material_ui/material_ui.dart';

import '../../models/admin_models.dart';
import '../../services/admin_service.dart';
import '../../services/auth_service.dart';
import '../eco_header_curvo.dart';

class AdminCategoriaEditorSheet extends StatefulWidget {
  const AdminCategoriaEditorSheet({
    super.key,
    required this.adminService,
    required this.authService,
    this.categoriaInicial,
  });

  final AdminService adminService;
  final AuthService authService;
  final CategoriaResiduoEditavel? categoriaInicial;

  @override
  State<AdminCategoriaEditorSheet> createState() =>
      _AdminCategoriaEditorSheetState();
}

class _AdminCategoriaEditorSheetState extends State<AdminCategoriaEditorSheet> {
  static const List<Color> _coresDisponiveis = <Color>[
    Color(0xFFDC2626),
    Color(0xFFF59E0B),
    Color(0xFF2563EB),
    Color(0xFF7E22CE),
    Color(0xFF16A34A),
    Color(0xFF0D9488),
    Color(0xFFEA580C),
    Color(0xFF475569),
    Color(0xFFDB2777),
  ];

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _codigoCtrl;
  late final TextEditingController _nomeCurtoCtrl;
  late final TextEditingController _tituloCtrl;
  late final TextEditingController _descricaoCtrl;

  late int _corSelecionada;
  late int _iconeSelecionado;
  late bool _altoRisco;
  bool _salvando = false;
  String? _erro;

  bool get _ehEdicao => widget.categoriaInicial != null;
  bool get _ehPadraoSistema => widget.categoriaInicial?.padraoSistema ?? false;

  @override
  void initState() {
    super.initState();
    final CategoriaResiduoEditavel? inicial = widget.categoriaInicial;
    _codigoCtrl = TextEditingController(text: inicial?.codigo ?? '');
    _nomeCurtoCtrl = TextEditingController(text: inicial?.nomeCurto ?? '');
    _tituloCtrl = TextEditingController(text: inicial?.titulo ?? '');
    _descricaoCtrl = TextEditingController(text: inicial?.descricao ?? '');
    _corSelecionada = inicial?.corValue ?? const Color(0xFF16A34A).toARGB32();
    _iconeSelecionado =
        inicial?.iconeCodePoint ?? Icons.recycling_rounded.codePoint;
    _altoRisco = inicial?.altoRisco ?? false;
  }

  @override
  void dispose() {
    _codigoCtrl.dispose();
    _nomeCurtoCtrl.dispose();
    _tituloCtrl.dispose();
    _descricaoCtrl.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    if (_salvando) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _salvando = true;
      _erro = null;
    });

    try {
      final CategoriaResiduoEditavel categoria = CategoriaResiduoEditavel(
        codigo: _ehPadraoSistema
            ? widget.categoriaInicial!.codigo
            : _codigoCtrl.text.trim().toUpperCase(),
        nomeCurto: _nomeCurtoCtrl.text.trim(),
        titulo: _tituloCtrl.text.trim(),
        descricao: _descricaoCtrl.text.trim(),
        corValue: _corSelecionada,
        iconeCodePoint: _iconeSelecionado,
        altoRisco: _altoRisco,
        padraoSistema: _ehPadraoSistema,
      );
      await widget.adminService.salvarCategoria(
        ator: widget.authService.usuario,
        categoria: categoria,
        edicao: _ehEdicao,
      );
      if (!mounted) return;
      Navigator.of(context).maybePop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _erro = e.toString();
        _salvando = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          MediaQuery.viewInsetsOf(context).bottom + 24,
        ),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                _ehEdicao ? 'Editar Categoria' : 'Nova Categoria de Resíduo',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: EcoThemeTokens.ink,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _ehPadraoSistema
                    ? 'Categoria oficial NBR 10.004: você pode ajustar apresentação, ícone e cor; o código permanece protegido.'
                    : 'Defina identificação, cor e ícone para classificar ocorrências no painel.',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: EcoThemeTokens.inkMuted,
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _codigoCtrl,
                enabled: !_ehPadraoSistema && !_ehEdicao && !_salvando,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(
                  labelText: 'Código único (ex: PODA_URBANA)',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                validator: (String? v) {
                  if (v == null || v.trim().length < 3) {
                    return 'Informe um código com ao menos 3 caracteres.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nomeCurtoCtrl,
                enabled: !_salvando,
                decoration: InputDecoration(
                  labelText: 'Nome curto',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                validator: (String? v) =>
                    (v == null || v.trim().length < 2) ? 'Informe o nome curto.' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _tituloCtrl,
                enabled: !_salvando,
                decoration: InputDecoration(
                  labelText: 'Título completo',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                validator: (String? v) => (v == null || v.trim().length < 3)
                    ? 'Informe o título completo.'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descricaoCtrl,
                enabled: !_salvando,
                maxLines: 2,
                maxLength: 220,
                decoration: InputDecoration(
                  labelText: 'Descrição e exemplos',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Cor de destaque',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: EcoThemeTokens.ink,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: _coresDisponiveis.map((Color cor) {
                  final bool selecionada = _corSelecionada == cor.toARGB32();
                  return InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: _salvando
                        ? null
                        : () => setState(() => _corSelecionada = cor.toARGB32()),
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: cor,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: selecionada
                              ? EcoThemeTokens.ink
                              : Colors.transparent,
                          width: 2.5,
                        ),
                      ),
                      child: selecionada
                          ? const Icon(Icons.check, color: Colors.white, size: 18)
                          : null,
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              const Text(
                'Ícone',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: EcoThemeTokens.ink,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: AdminIconesCatalogo.disponiveis.map((IconData icon) {
                  final bool selecionado = _iconeSelecionado == icon.codePoint;
                  return InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: _salvando
                        ? null
                        : () => setState(
                            () => _iconeSelecionado = icon.codePoint,
                          ),
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: selecionado
                            ? Color(_corSelecionada).withValues(alpha: 0.16)
                            : EcoThemeTokens.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: selecionado
                              ? Color(_corSelecionada)
                              : const Color(0xFFDCE8DE),
                          width: selecionado ? 1.8 : 1,
                        ),
                      ),
                      child: Icon(
                        icon,
                        size: 20,
                        color: selecionado
                            ? Color(_corSelecionada)
                            : EcoThemeTokens.inkMuted,
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 10),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Alto risco sanitário / EPI',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: EcoThemeTokens.ink,
                  ),
                ),
                activeThumbColor: EcoThemeTokens.forest,
                value: _altoRisco,
                onChanged: _salvando
                    ? null
                    : (bool v) => setState(() => _altoRisco = v),
              ),
              if (_erro != null) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  _erro!,
                  style: const TextStyle(
                    color: Color(0xFFB91C1C),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _salvando
                          ? null
                          : () => Navigator.of(context).maybePop(false),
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
                      onPressed: _salvando ? null : _salvar,
                      child: const Text('Salvar categoria'),
                    ),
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

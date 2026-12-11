import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/ocorrencia_model.dart';
import '../../services/admin_pdf_service.dart';
import '../../services/admin_service.dart';
import '../../services/auth_service.dart';
import '../../services/ocorrencia_service.dart';
import '../../widgets/admin/admin_ocorrencia_detalhes_sheet.dart';
import '../../widgets/eco_header_curvo.dart';
import '../tabs/mapa_tab.dart';
import 'admin_dashboard_tab.dart';
import 'admin_gestao_tab.dart';
import 'admin_perfil_screen.dart';
import 'admin_relatorios_tab.dart';

/// Shell principal do Painel Administrativo (4 abas inferiores: Início, Mapa, Relatórios, Admin).
class AdminShellScreen extends StatefulWidget {
  const AdminShellScreen({
    super.key,
    required this.authService,
    required this.ocorrenciaService,
    required this.adminService,
    required this.onConfirmarLogout,
    this.pdfService = const AdminPdfService(),
    this.posicaoUsuario,
    this.carregandoOcorrencias = false,
    this.onCentralizarGps,
    this.onAtualizarOcorrencias,
    this.abaInicial = 3,
  });

  final AuthService authService;
  final OcorrenciaService ocorrenciaService;
  final AdminService adminService;
  final Future<void> Function() onConfirmarLogout;
  final AdminPdfService pdfService;
  final LatLng? posicaoUsuario;
  final bool carregandoOcorrencias;
  final Future<LatLng?> Function()? onCentralizarGps;
  final Future<void> Function()? onAtualizarOcorrencias;
  final int abaInicial;

  @override
  State<AdminShellScreen> createState() => _AdminShellScreenState();
}

class _AdminShellScreenState extends State<AdminShellScreen> {
  late int _abaAtual;
  AdminSecaoGestao _secaoGestao = AdminSecaoGestao.usuarios;

  @override
  void initState() {
    super.initState();
    _abaAtual = widget.abaInicial.clamp(0, 3);
  }

  Future<void> _atualizarDados() async {
    if (widget.onAtualizarOcorrencias != null) {
      await widget.onAtualizarOcorrencias!();
    }
  }

  void _abrirPerfilAdmin() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => AdminPerfilScreen(
          authService: widget.authService,
          adminService: widget.adminService,
          onConfirmarLogout: widget.onConfirmarLogout,
          onAbrirConfiguracoes: () {
            if (!mounted) return;
            setState(() {
              _abaAtual = 3;
              _secaoGestao = AdminSecaoGestao.configuracoes;
            });
          },
        ),
      ),
    );
  }

  void _abrirDetalhesOcorrenciaAdmin(OcorrenciaModel ocorrencia) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => AdminOcorrenciaDetalhesSheet(
        ocorrencia: ocorrencia,
        adminService: widget.adminService,
        authService: widget.authService,
        onVerNoMapa: () {
          if (!mounted) return;
          setState(() => _abaAtual = 1);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[
        widget.authService,
        widget.adminService,
      ]),
      builder: (BuildContext context, _) {
        final List<OcorrenciaModel> ocorrenciasAdmin =
            widget.adminService.ocorrencias;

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
                      Expanded(
                        child: IndexedStack(
                          index: _abaAtual,
                          children: <Widget>[
                            AdminDashboardTab(
                              adminService: widget.adminService,
                              authService: widget.authService,
                              carregando: widget.carregandoOcorrencias,
                              onAtualizar: _atualizarDados,
                              onAbrirPerfil: _abrirPerfilAdmin,
                              onIrParaGestao: (AdminSecaoGestao secao) {
                                setState(() {
                                  _secaoGestao = secao;
                                  _abaAtual = 3;
                                });
                              },
                              onIrParaRelatorios: () =>
                                  setState(() => _abaAtual = 2),
                              onAbrirOcorrencia: _abrirDetalhesOcorrenciaAdmin,
                            ),
                            MapaTab(
                              ocorrencias: ocorrenciasAdmin,
                              posicaoUsuario: widget.posicaoUsuario,
                              carregando: widget.carregandoOcorrencias,
                              processandoAcao: false,
                              temNotificacoes:
                                  widget
                                      .adminService
                                      .configuracoes
                                      .notificacoesNovasOcorrencias &&
                                  ocorrenciasAdmin.isNotEmpty,
                              onCentralizarGps:
                                  widget.onCentralizarGps ??
                                  () async => widget.posicaoUsuario,
                              onAtualizarOcorrencias: _atualizarDados,
                              onRegistrarOcorrencia: () async {
                                setState(() {
                                  _secaoGestao = AdminSecaoGestao.ocorrencias;
                                  _abaAtual = 3;
                                });
                              },
                              onSelecionarOcorrencia:
                                  _abrirDetalhesOcorrenciaAdmin,
                              onAbrirNotificacoes: () {
                                setState(() {
                                  _secaoGestao = AdminSecaoGestao.ocorrencias;
                                  _abaAtual = 3;
                                });
                              },
                            ),
                            AdminRelatoriosTab(
                              adminService: widget.adminService,
                              authService: widget.authService,
                              pdfService: widget.pdfService,
                              onVoltarInicio: () =>
                                  setState(() => _abaAtual = 0),
                            ),
                            AdminGestaoTab(
                              adminService: widget.adminService,
                              authService: widget.authService,
                              secaoAtiva: _secaoGestao,
                              onSecaoChanged: (AdminSecaoGestao nova) =>
                                  setState(() => _secaoGestao = nova),
                              onAtualizar: _atualizarDados,
                              onAbrirPerfil: _abrirPerfilAdmin,
                              onIrParaRelatorios: () =>
                                  setState(() => _abaAtual = 2),
                              onAbrirOcorrencia: _abrirDetalhesOcorrenciaAdmin,
                            ),
                          ],
                        ),
                      ),
                      _AdminBottomNavBar(
                        indiceAtual: _abaAtual,
                        onSelecionar: (int novoIndice) {
                          setState(() => _abaAtual = novoIndice);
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

class _AdminBottomNavBar extends StatelessWidget {
  const _AdminBottomNavBar({
    required this.indiceAtual,
    required this.onSelecionar,
  });

  final int indiceAtual;
  final ValueChanged<int> onSelecionar;

  static const List<({String rotulo, IconData icone})> _itens =
      <({String rotulo, IconData icone})>[
        (rotulo: 'Início', icone: Icons.home_rounded),
        (rotulo: 'Mapa', icone: Icons.location_on_rounded),
        (rotulo: 'Relatórios', icone: Icons.bar_chart_rounded),
        (rotulo: 'Admin', icone: Icons.settings_rounded),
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

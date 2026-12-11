import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/categorias_residuos.dart';
import '../models/admin_models.dart';
import '../models/ocorrencia_model.dart';
import '../models/usuario_model.dart';
import '../utils/seguranca_validators.dart';
import 'auth_service.dart';

class AdminService extends ChangeNotifier {
  AdminService({this.authService});

  static const String _keyUsuarios = 'admin_usuarios_v1';
  static const String _keyCategorias = 'admin_categorias_v1';
  static const String _keyConfig = 'admin_config_v1';
  static const String _keyOverlays = 'admin_ocorrencias_overlay_v1';
  static const String _keyAuditoria = 'admin_auditoria_v1';

  final AuthService? authService;

  bool _inicializado = false;
  List<OcorrenciaModel> _ocorrenciasApi = const <OcorrenciaModel>[];
  List<AdminUsuario> _usuarios = const <AdminUsuario>[];
  List<CategoriaResiduoEditavel> _categorias =
      const <CategoriaResiduoEditavel>[];
  ConfiguracoesSistemaAdmin _configuracoes = const ConfiguracoesSistemaAdmin();
  Map<int, OcorrenciaSobreposicaoAdmin> _overlays =
      <int, OcorrenciaSobreposicaoAdmin>{};
  List<RegistroAuditoria> _auditoria = const <RegistroAuditoria>[];

  bool get inicializado => _inicializado;
  List<AdminUsuario> get usuarios => List<AdminUsuario>.unmodifiable(_usuarios);
  List<CategoriaResiduoEditavel> get categorias =>
      List<CategoriaResiduoEditavel>.unmodifiable(_categorias);
  ConfiguracoesSistemaAdmin get configuracoes => _configuracoes;
  List<RegistroAuditoria> get auditoria =>
      List<RegistroAuditoria>.unmodifiable(_auditoria);

  List<OcorrenciaModel> get ocorrencias {
    final List<OcorrenciaModel> base = _ocorrenciasApi.isNotEmpty
        ? _ocorrenciasApi
        : _ocorrenciasDemonstracao;
    return aplicarSobreposicoesPublicas(base);
  }

  List<OcorrenciaModel> aplicarSobreposicoesPublicas(
    List<OcorrenciaModel> ocorrenciasApi,
  ) {
    if (_overlays.isEmpty) {
      return List<OcorrenciaModel>.unmodifiable(ocorrenciasApi);
    }
    final List<OcorrenciaModel> resultado = <OcorrenciaModel>[];
    for (final OcorrenciaModel item in ocorrenciasApi) {
      final OcorrenciaSobreposicaoAdmin? ov = _overlays[item.idOcorrencia];
      if (ov == null) {
        resultado.add(item);
        continue;
      }
      if (ov.excluida) continue;
      resultado.add(
        item.copyWith(
          statusColeta:
              (ov.statusColeta != null && ov.statusColeta!.trim().isNotEmpty)
              ? ov.statusColeta
              : item.statusColeta,
        ),
      );
    }
    return List<OcorrenciaModel>.unmodifiable(resultado);
  }

  Future<void> inicializar({
    List<OcorrenciaModel> ocorrenciasApi = const <OcorrenciaModel>[],
  }) async {
    _ocorrenciasApi = List<OcorrenciaModel>.from(ocorrenciasApi);
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    _usuarios = _carregarUsuarios(prefs);
    _categorias = _carregarCategorias(prefs);
    _configuracoes = _carregarConfiguracoes(prefs);
    _overlays = _carregarOverlays(prefs);
    _auditoria = _carregarAuditoria(prefs);
    _inicializado = true;
    notifyListeners();
  }

  void sincronizarOcorrenciasApi(List<OcorrenciaModel> ocorrenciasApi) {
    _ocorrenciasApi = List<OcorrenciaModel>.from(ocorrenciasApi);
    notifyListeners();
  }

  OcorrenciaSobreposicaoAdmin? obterSobreposicao(int idOcorrencia) =>
      _overlays[idOcorrencia];

  CategoriaResiduoEditavel obterCategoriaPorCodigo(String codigo) {
    final String norm = codigo.trim().toUpperCase();
    for (final CategoriaResiduoEditavel c in _categorias) {
      if (c.codigo.toUpperCase() == norm) return c;
    }
    final CategoriaResiduo fallbackOficial =
        CategoriasResiduos.obterPorCodigo(norm);
    return CategoriaResiduoEditavel(
      codigo: norm.isEmpty ? 'OUTRO' : norm,
      nomeCurto: fallbackOficial.nomeCurto,
      titulo: fallbackOficial.titulo,
      descricao: fallbackOficial.exemplos,
      corValue: fallbackOficial.cor.toARGB32(),
      iconeCodePoint: fallbackOficial.icone.codePoint,
      altoRisco: fallbackOficial.altoRisco,
      padraoSistema: false,
    );
  }

  bool isStatusResolvida(String status) {
    final String s = status.trim().toUpperCase();
    return s.contains('RESOLVID') ||
        s.contains('RECOLHID') ||
        s.contains('COLETAD') ||
        s.contains('CONCLUID') ||
        s.contains('CONCLUÍD');
  }

  bool isStatusInvalidada(String status) {
    final String s = status.trim().toUpperCase();
    return s.contains('INVALID') || s.contains('CANCEL');
  }

  Future<void> resolverOcorrencia({
    required UsuarioModel? ator,
    required int idOcorrencia,
    String? observacao,
  }) async {
    final UsuarioModel admin = _exigirAdmin(ator);
    if (idOcorrencia <= 0) {
      throw const AdminValidationException('Identificador de ocorrência inválido.');
    }

    final String obsLimpa = SegurancaValidators.sanitizarDescricaoOcorrencia(
      observacao ?? '',
    );
    _overlays[idOcorrencia] = OcorrenciaSobreposicaoAdmin(
      idOcorrencia: idOcorrencia,
      statusColeta: 'RESOLVIDA',
      excluida: false,
      atualizadaEmIso: DateTime.now().toIso8601String(),
      atualizadaPor: admin.nome,
    );
    await _persistirOverlays();

    await _registrarAuditoria(
      ator: admin,
      acao: 'RESOLVER_OCORRENCIA',
      entidadeTipo: 'OCORRENCIA',
      entidadeId: idOcorrencia.toString(),
      resumo: 'Ocorrência #$idOcorrencia marcada como resolvida.',
      justificativa: obsLimpa.isEmpty ? null : obsLimpa,
    );
    notifyListeners();
  }

  Future<void> invalidarOcorrencia({
    required UsuarioModel? ator,
    required int idOcorrencia,
    required String justificativa,
  }) async {
    final UsuarioModel admin = _exigirAdmin(ator);
    if (idOcorrencia <= 0) {
      throw const AdminValidationException('Identificador de ocorrência inválido.');
    }

    final String justLimpa = SegurancaValidators.sanitizarDescricaoOcorrencia(
      justificativa,
    );
    if (justLimpa.isEmpty) {
      throw const AdminValidationException(
        'Informe uma justificativa obrigatória para invalidar a denúncia.',
      );
    }

    _overlays[idOcorrencia] = OcorrenciaSobreposicaoAdmin(
      idOcorrencia: idOcorrencia,
      statusColeta: 'INVALIDADA',
      excluida: false,
      justificativaInvalidacao: justLimpa,
      atualizadaEmIso: DateTime.now().toIso8601String(),
      atualizadaPor: admin.nome,
    );
    await _persistirOverlays();

    await _registrarAuditoria(
      ator: admin,
      acao: 'INVALIDAR_OCORRENCIA',
      entidadeTipo: 'OCORRENCIA',
      entidadeId: idOcorrencia.toString(),
      resumo: 'Ocorrência #$idOcorrencia invalidada pela moderação.',
      justificativa: justLimpa,
    );
    notifyListeners();
  }

  Future<void> excluirOcorrencia({
    required UsuarioModel? ator,
    required int idOcorrencia,
    String? motivo,
  }) async {
    final UsuarioModel admin = _exigirAdmin(ator);
    if (idOcorrencia <= 0) {
      throw const AdminValidationException('Identificador de ocorrência inválido.');
    }

    final String motivoLimpo = SegurancaValidators.sanitizarDescricaoOcorrencia(
      motivo ?? '',
    );
    _overlays[idOcorrencia] = OcorrenciaSobreposicaoAdmin(
      idOcorrencia: idOcorrencia,
      statusColeta: 'EXCLUIDA',
      excluida: true,
      justificativaInvalidacao: motivoLimpo.isEmpty ? null : motivoLimpo,
      atualizadaEmIso: DateTime.now().toIso8601String(),
      atualizadaPor: admin.nome,
    );
    await _persistirOverlays();

    await _registrarAuditoria(
      ator: admin,
      acao: 'EXCLUIR_OCORRENCIA',
      entidadeTipo: 'OCORRENCIA',
      entidadeId: idOcorrencia.toString(),
      resumo: 'Ocorrência #$idOcorrencia excluída por duplicidade ou uso indevido.',
      justificativa: motivoLimpo.isEmpty ? null : motivoLimpo,
    );
    notifyListeners();
  }

  Future<AdminUsuario> cadastrarUsuario({
    required UsuarioModel? ator,
    required String nome,
    required String email,
    required String senha,
    required String perfil,
    required bool ativo,
    int corAvatar = 0xFF2E7D32,
  }) async {
    final UsuarioModel admin = _exigirAdmin(ator);

    final String nomeLimpo = SegurancaValidators.sanitizarLinhaUnica(nome);
    final String? erroNome = SegurancaValidators.validarNome(nomeLimpo);
    if (erroNome != null) {
      throw AdminValidationException(erroNome);
    }

    final String emailNorm = SegurancaValidators.normalizarEmail(email);
    final String? erroEmail = SegurancaValidators.validarEmail(emailNorm);
    if (erroEmail != null) {
      throw AdminValidationException(erroEmail);
    }

    final String? erroSenha = SegurancaValidators.validarSenhaCadastro(senha);
    if (erroSenha != null) {
      throw AdminValidationException(erroSenha);
    }

    if (_usuarios.any((AdminUsuario u) => u.email == emailNorm)) {
      throw const AdminValidationException(
        'Já existe um usuário cadastrado com este e-mail.',
      );
    }

    final int proximoId = _usuarios.isEmpty
        ? 1
        : _usuarios
                  .map((AdminUsuario u) => u.id)
                  .reduce((int a, int b) => a > b ? a : b) +
              1;
    final String perfilNorm = UsuarioModel.normalizarPerfil(perfil);
    final AdminUsuario novo = AdminUsuario(
      id: proximoId,
      nome: nomeLimpo,
      email: emailNorm,
      perfil: perfilNorm,
      ativo: ativo,
      criadoEmIso: DateTime.now().toIso8601String(),
      corAvatarValue: corAvatar,
    );

    _usuarios = <AdminUsuario>[novo, ..._usuarios];
    await _persistirUsuarios();

    if (authService != null) {
      await authService!.sincronizarCredencialLocal(
        idUsuario: novo.id,
        nome: novo.nome,
        email: novo.email,
        perfil: novo.perfil,
        ativo: novo.ativo,
        senhaPlaintext: senha,
      );
    }

    await _registrarAuditoria(
      ator: admin,
      acao: 'CRIAR_USUARIO',
      entidadeTipo: 'USUARIO',
      entidadeId: novo.id.toString(),
      resumo:
          'Usuário ${novo.nome} (${novo.email}) cadastrado como ${novo.rotuloPerfil}.',
    );
    notifyListeners();
    return novo;
  }

  Future<AdminUsuario> editarUsuario({
    required UsuarioModel? ator,
    required int idUsuario,
    required String nome,
    required String email,
    required String perfil,
    required bool ativo,
    String? novaSenha,
    int? corAvatar,
  }) async {
    final UsuarioModel admin = _exigirAdmin(ator);

    final int idx = _usuarios.indexWhere((AdminUsuario u) => u.id == idUsuario);
    if (idx < 0) {
      throw const AdminValidationException('Usuário não encontrado.');
    }
    final AdminUsuario atual = _usuarios[idx];

    final String nomeLimpo = SegurancaValidators.sanitizarLinhaUnica(nome);
    final String? erroNome = SegurancaValidators.validarNome(nomeLimpo);
    if (erroNome != null) {
      throw AdminValidationException(erroNome);
    }

    final String emailNorm = SegurancaValidators.normalizarEmail(email);
    final String? erroEmail = SegurancaValidators.validarEmail(emailNorm);
    if (erroEmail != null) {
      throw AdminValidationException(erroEmail);
    }

    if (_usuarios.any(
      (AdminUsuario u) => u.id != idUsuario && u.email == emailNorm,
    )) {
      throw const AdminValidationException(
        'Já existe outro usuário cadastrado com este e-mail.',
      );
    }

    if (novaSenha != null && novaSenha.isNotEmpty) {
      final String? erroSenha = SegurancaValidators.validarSenhaCadastro(
        novaSenha,
      );
      if (erroSenha != null) {
        throw AdminValidationException(erroSenha);
      }
    }

    final String perfilNorm = UsuarioModel.normalizarPerfil(perfil);
    final bool estaEditandoPropriaConta = atual.email == admin.email;
    if (estaEditandoPropriaConta && (!ativo || perfilNorm != 'ADMIN')) {
      throw const AdminValidationException(
        'Você não pode desativar ou remover o perfil Administrador da própria conta.',
      );
    }

    final int adminsAtivosRestantes = _usuarios.where((AdminUsuario u) {
      if (u.id == idUsuario) return false;
      return u.isAdmin && u.ativo;
    }).length;
    if (atual.isAdmin &&
        atual.ativo &&
        (perfilNorm != 'ADMIN' || !ativo) &&
        adminsAtivosRestantes == 0) {
      throw const AdminValidationException(
        'O sistema precisa manter pelo menos um Administrador ativo.',
      );
    }

    final AdminUsuario atualizado = atual.copyWith(
      nome: nomeLimpo,
      email: emailNorm,
      perfil: perfilNorm,
      ativo: ativo,
      corAvatarValue: corAvatar ?? atual.corAvatarValue,
    );

    final List<AdminUsuario> copia = List<AdminUsuario>.from(_usuarios);
    copia[idx] = atualizado;
    _usuarios = copia;
    await _persistirUsuarios();

    if (authService != null) {
      await authService!.sincronizarCredencialLocal(
        idUsuario: atualizado.id,
        nome: atualizado.nome,
        email: atualizado.email,
        perfil: atualizado.perfil,
        ativo: atualizado.ativo,
        senhaPlaintext: novaSenha,
        emailAnterior: atual.email,
      );
    }

    String acao = 'EDITAR_USUARIO';
    final List<String> mudancas = <String>[];
    if (atual.perfil != atualizado.perfil) {
      acao = 'ALTERAR_PERFIL';
      mudancas.add('perfil para ${atualizado.rotuloPerfil}');
    }
    if (atual.ativo != atualizado.ativo) {
      acao = 'ALTERAR_STATUS_USUARIO';
      mudancas.add(atualizado.ativo ? 'conta ativada' : 'conta desativada');
    }
    if (mudancas.isEmpty) {
      mudancas.add('dados cadastrais atualizados');
    }

    await _registrarAuditoria(
      ator: admin,
      acao: acao,
      entidadeTipo: 'USUARIO',
      entidadeId: atualizado.id.toString(),
      resumo:
          'Usuário ${atualizado.nome} (${atualizado.email}): ${mudancas.join(', ')}.',
    );
    notifyListeners();
    return atualizado;
  }

  Future<void> excluirUsuario({
    required UsuarioModel? ator,
    required int idUsuario,
  }) async {
    final UsuarioModel admin = _exigirAdmin(ator);
    final int idx = _usuarios.indexWhere((AdminUsuario u) => u.id == idUsuario);
    if (idx < 0) {
      throw const AdminValidationException('Usuário não encontrado.');
    }
    final AdminUsuario alvo = _usuarios[idx];

    if (alvo.email == admin.email) {
      throw const AdminValidationException(
        'Você não pode excluir a própria conta administradora.',
      );
    }

    final int adminsAtivosRestantes = _usuarios.where((AdminUsuario u) {
      if (u.id == idUsuario) return false;
      return u.isAdmin && u.ativo;
    }).length;
    if (alvo.isAdmin && alvo.ativo && adminsAtivosRestantes == 0) {
      throw const AdminValidationException(
        'Não é possível excluir o único Administrador ativo do sistema.',
      );
    }

    _usuarios = _usuarios.where((AdminUsuario u) => u.id != idUsuario).toList();
    await _persistirUsuarios();

    if (authService != null) {
      await authService!.removerCredencialLocal(alvo.email);
    }

    await _registrarAuditoria(
      ator: admin,
      acao: 'EXCLUIR_USUARIO',
      entidadeTipo: 'USUARIO',
      entidadeId: alvo.id.toString(),
      resumo: 'Usuário ${alvo.nome} (${alvo.email}) excluído do sistema.',
    );
    notifyListeners();
  }

  Future<CategoriaResiduoEditavel> salvarCategoria({
    required UsuarioModel? ator,
    required CategoriaResiduoEditavel categoria,
    required bool edicao,
  }) async {
    final UsuarioModel admin = _exigirAdmin(ator);

    final String codigoNorm = SegurancaValidators.sanitizarLinhaUnica(
      categoria.codigo,
    ).toUpperCase().replaceAll(RegExp(r'[^A-Z0-9_]'), '_');
    final String nomeCurto = SegurancaValidators.sanitizarLinhaUnica(
      categoria.nomeCurto,
    );
    final String titulo = SegurancaValidators.sanitizarLinhaUnica(
      categoria.titulo,
    );
    final String descricao = SegurancaValidators.sanitizarDescricaoOcorrencia(
      categoria.descricao,
    );

    if (codigoNorm.length < 3) {
      throw const AdminValidationException(
        'Informe um código válido com pelo menos 3 caracteres.',
      );
    }
    if (nomeCurto.length < 2 || titulo.length < 3) {
      throw const AdminValidationException(
        'Informe o nome curto e o título completo da categoria.',
      );
    }

    final int idxExistente = _categorias.indexWhere(
      (CategoriaResiduoEditavel c) => c.codigo == codigoNorm,
    );

    if (!edicao && idxExistente >= 0) {
      throw const AdminValidationException(
        'Já existe uma categoria cadastrada com este código.',
      );
    }

    final CategoriaResiduoEditavel salva = CategoriaResiduoEditavel(
      codigo: codigoNorm,
      nomeCurto: nomeCurto,
      titulo: titulo,
      descricao: descricao.isEmpty
          ? 'Categoria configurada no Painel Administrativo.'
          : descricao,
      corValue: categoria.corValue,
      iconeCodePoint: categoria.iconeCodePoint,
      altoRisco: categoria.altoRisco,
      padraoSistema: edicao && idxExistente >= 0
          ? _categorias[idxExistente].padraoSistema
          : false,
    );

    final List<CategoriaResiduoEditavel> copia =
        List<CategoriaResiduoEditavel>.from(_categorias);
    if (edicao && idxExistente >= 0) {
      copia[idxExistente] = salva;
    } else {
      copia.add(salva);
    }
    _categorias = copia;
    await _persistirCategorias();

    await _registrarAuditoria(
      ator: admin,
      acao: edicao ? 'EDITAR_CATEGORIA' : 'CRIAR_CATEGORIA',
      entidadeTipo: 'CATEGORIA',
      entidadeId: salva.codigo,
      resumo: edicao
          ? 'Categoria ${salva.titulo} (${salva.codigo}) atualizada.'
          : 'Nova categoria ${salva.titulo} (${salva.codigo}) cadastrada.',
    );
    notifyListeners();
    return salva;
  }

  Future<void> removerCategoria({
    required UsuarioModel? ator,
    required String codigo,
  }) async {
    final UsuarioModel admin = _exigirAdmin(ator);
    final String norm = codigo.trim().toUpperCase();
    final int idx = _categorias.indexWhere(
      (CategoriaResiduoEditavel c) => c.codigo == norm,
    );
    if (idx < 0) {
      throw const AdminValidationException('Categoria não encontrada.');
    }
    final CategoriaResiduoEditavel alvo = _categorias[idx];
    if (alvo.padraoSistema) {
      throw const AdminValidationException(
        'As 5 categorias oficiais ABNT NBR 10.004 são protegidas e não podem ser removidas.',
      );
    }

    _categorias = _categorias
        .where((CategoriaResiduoEditavel c) => c.codigo != norm)
        .toList();
    await _persistirCategorias();

    await _registrarAuditoria(
      ator: admin,
      acao: 'EXCLUIR_CATEGORIA',
      entidadeTipo: 'CATEGORIA',
      entidadeId: alvo.codigo,
      resumo: 'Categoria customizada ${alvo.titulo} (${alvo.codigo}) removida.',
    );
    notifyListeners();
  }

  Future<void> atualizarConfiguracoes({
    required UsuarioModel? ator,
    required ConfiguracoesSistemaAdmin novasConfiguracoes,
  }) async {
    final UsuarioModel admin = _exigirAdmin(ator);
    final bool mudouManutencao =
        _configuracoes.modoManutencao != novasConfiguracoes.modoManutencao;

    _configuracoes = novasConfiguracoes.copyWith();
    await _persistirConfiguracoes();

    await _registrarAuditoria(
      ator: admin,
      acao: mudouManutencao ? 'MODO_MANUTENCAO' : 'ATUALIZAR_CONFIG_SISTEMA',
      entidadeTipo: 'SISTEMA',
      entidadeId: 'config_sistema',
      resumo: mudouManutencao
          ? (_configuracoes.modoManutencao
                ? 'Modo de manutenção ativado para usuários cidadãos.'
                : 'Modo de manutenção desativado.')
          : 'Parâmetros gerais e preferências do sistema atualizados.',
    );
    notifyListeners();
  }

  Future<void> registrarEventoPerfil({
    required UsuarioModel? ator,
    required String acao,
    required String resumo,
    String? emailAnterior,
  }) async {
    final UsuarioModel admin = _exigirAdmin(ator);
    final String emailBusca = SegurancaValidators.normalizarEmail(
      emailAnterior ?? admin.email,
    );
    // Sincroniza nome/e-mail no diretório apenas para o e-mail real do admin
    final int idx = _usuarios.indexWhere(
      (AdminUsuario u) => u.email == emailBusca,
    );
    if (idx >= 0) {
      final List<AdminUsuario> copia = List<AdminUsuario>.from(_usuarios);
      copia[idx] = copia[idx].copyWith(nome: admin.nome, email: admin.email);
      _usuarios = copia;
      await _persistirUsuarios();
    }

    await _registrarAuditoria(
      ator: admin,
      acao: acao,
      entidadeTipo: 'PERFIL',
      entidadeId: admin.idUsuario.toString(),
      resumo: resumo,
    );
    notifyListeners();
  }

  List<RegistroAuditoria> historicoOcorrencia(int idOcorrencia) {
    final String alvo = idOcorrencia.toString();
    return _auditoria
        .where(
          (RegistroAuditoria r) =>
              r.entidadeTipo == 'OCORRENCIA' && r.entidadeId == alvo,
        )
        .toList();
  }

  List<RegistroAuditoria> historicoUsuario(int idUsuario, String email) {
    final String idStr = idUsuario.toString();
    final String emailNorm = SegurancaValidators.normalizarEmail(email);
    return _auditoria
        .where(
          (RegistroAuditoria r) =>
              (r.entidadeTipo == 'USUARIO' && r.entidadeId == idStr) ||
              r.autorEmail == emailNorm,
        )
        .toList();
  }

  List<OcorrenciaModel> filtrarOcorrenciasPorPeriodo({
    DateTime? inicio,
    DateTime? fim,
  }) {
    final List<OcorrenciaModel> todas = ocorrencias;
    if (inicio == null && fim == null) return todas;

    final DateTime? inicioDia = inicio != null
        ? DateTime(inicio.year, inicio.month, inicio.day)
        : null;
    final DateTime? fimDia = fim != null
        ? DateTime(fim.year, fim.month, fim.day, 23, 59, 59)
        : null;

    return todas.where((OcorrenciaModel item) {
      final DateTime? data = parseDataOcorrencia(item.dataHoraRegistro);
      if (data == null) return true;
      if (inicioDia != null && data.isBefore(inicioDia)) return false;
      if (fimDia != null && data.isAfter(fimDia)) return false;
      return true;
    }).toList();
  }

  RelatorioMetricasAdmin gerarMetricas({DateTime? inicio, DateTime? fim}) {
    final List<OcorrenciaModel> filtradas = filtrarOcorrenciasPorPeriodo(
      inicio: inicio,
      fim: fim,
    );

    int resolvidas = 0;
    int invalidadas = 0;
    int pendentes = 0;
    final Map<String, int> porCategoria = <String, int>{};
    final Map<String, int> totalPorRegiao = <String, int>{};
    final Map<String, int> resolvidasPorRegiao = <String, int>{};
    final Map<String, int> porDia = <String, int>{};

    for (final OcorrenciaModel item in filtradas) {
      final bool res = isStatusResolvida(item.statusColeta);
      final bool inv = isStatusInvalidada(item.statusColeta);
      if (res) {
        resolvidas++;
      } else if (inv) {
        invalidadas++;
      } else {
        pendentes++;
      }

      final String cod = item.categoriaResiduo.trim().toUpperCase();
      porCategoria[cod] = (porCategoria[cod] ?? 0) + 1;

      final String regiao = inferirRegiao(item);
      totalPorRegiao[regiao] = (totalPorRegiao[regiao] ?? 0) + 1;
      if (res) {
        resolvidasPorRegiao[regiao] = (resolvidasPorRegiao[regiao] ?? 0) + 1;
      }

      final DateTime? data = parseDataOcorrencia(item.dataHoraRegistro);
      final String rotuloDia = data != null
          ? '${data.day.toString().padLeft(2, '0')}/${data.month.toString().padLeft(2, '0')}'
          : 'Recente';
      porDia[rotuloDia] = (porDia[rotuloDia] ?? 0) + 1;
    }

    final int total = filtradas.length;
    final List<ItemCategoriaRelatorio> categoriasRel =
        porCategoria.entries.map((MapEntry<String, int> entry) {
          final CategoriaResiduoEditavel cat = obterCategoriaPorCodigo(
            entry.key,
          );
          final double pct = total == 0 ? 0.0 : (entry.value / total) * 100.0;
          return ItemCategoriaRelatorio(
            codigo: cat.codigo,
            nome: cat.nomeCurto,
            corValue: cat.corValue,
            quantidade: entry.value,
            percentual: pct,
          );
        }).toList()..sort(
          (ItemCategoriaRelatorio a, ItemCategoriaRelatorio b) =>
              b.quantidade.compareTo(a.quantidade),
        );

    final List<ItemRegiaoRelatorio> regioesRel =
        totalPorRegiao.entries.map((MapEntry<String, int> entry) {
          return ItemRegiaoRelatorio(
            regiao: entry.key,
            quantidade: entry.value,
            resolvidas: resolvidasPorRegiao[entry.key] ?? 0,
          );
        }).toList()..sort(
          (ItemRegiaoRelatorio a, ItemRegiaoRelatorio b) =>
              b.quantidade.compareTo(a.quantidade),
        );

    final List<PontoEvolucaoAdmin> evolucao = porDia.entries
        .map(
          (MapEntry<String, int> e) =>
              PontoEvolucaoAdmin(rotulo: e.key, valor: e.value),
        )
        .toList();

    final int ativos = _usuarios.where((AdminUsuario u) => u.ativo).length;
    final int novosPeriodo = _usuarios.where((AdminUsuario u) {
      if (inicio == null && fim == null) return true;
      final DateTime? criado = DateTime.tryParse(u.criadoEmIso);
      if (criado == null) return true;
      if (inicio != null && criado.isBefore(inicio)) return false;
      if (fim != null &&
          criado.isAfter(DateTime(fim.year, fim.month, fim.day, 23, 59, 59))) {
        return false;
      }
      return true;
    }).length;

    final double taxaResolucao = total == 0
        ? 0.0
        : (resolvidas / total) * 100.0;

    return RelatorioMetricasAdmin(
      totalOcorrencias: total,
      pendentes: pendentes,
      resolvidas: resolvidas,
      invalidadas: invalidadas,
      totalUsuarios: _usuarios.length,
      usuariosAtivos: ativos,
      novosUsuariosPeriodo: novosPeriodo,
      taxaResolucaoPercentual: taxaResolucao,
      evolucao: evolucao,
      categorias: categoriasRel,
      regioes: regioesRel,
    );
  }

  static String inferirRegiao(OcorrenciaModel item) {
    final String desc = item.descricao.toLowerCase();
    const Map<String, String> palavrasRegiao = <String, String>{
      'centro': 'Centro',
      'getúlio vargas': 'Centro / Av. Getúlio Vargas',
      'getulio vargas': 'Centro / Av. Getúlio Vargas',
      'marechal deodoro': 'Centro / Comércio',
      'kalilândia': 'Kalilândia',
      'kalilandia': 'Kalilândia',
      'tomba': 'Tomba',
      'mangabeira': 'Mangabeira',
      'papagaio': 'Papagaio',
      'sim': 'SIM',
      'santa mônica': 'Santa Mônica',
      'santa monica': 'Santa Mônica',
      'brasilia': 'Brasília',
      'brasília': 'Brasília',
      'muchila': 'Muchila',
      'feira x': 'Feira X',
      'sobradinho': 'Sobradinho',
    };
    for (final MapEntry<String, String> entry in palavrasRegiao.entries) {
      final RegExp padrao = RegExp(
        '(^|[^a-z0-9à-ÿ])${RegExp.escape(entry.key)}(\$|[^a-z0-9à-ÿ])',
      );
      if (padrao.hasMatch(desc)) return entry.value;
    }

    if (item.latitude >= -12.255 && item.longitude >= -38.958) {
      return 'Zona Norte / Leste';
    }
    if (item.latitude < -12.255 && item.longitude >= -38.958) {
      return 'Zona Sul / Leste';
    }
    if (item.latitude >= -12.255 && item.longitude < -38.958) {
      return 'Zona Norte / Oeste';
    }
    return 'Zona Sul / Oeste';
  }

  static DateTime? parseDataOcorrencia(String raw) {
    final String texto = raw.trim();
    if (texto.isEmpty) return null;

    final DateTime? iso = DateTime.tryParse(texto);
    if (iso != null) return iso;

    final RegExpMatch? br = RegExp(
      r'(\d{2})/(\d{2})/(\d{4})(?:[^\d]+(\d{2}):(\d{2}))?',
    ).firstMatch(texto);
    if (br != null) {
      final int dia = int.tryParse(br.group(1)!) ?? 1;
      final int mes = int.tryParse(br.group(2)!) ?? 1;
      final int ano = int.tryParse(br.group(3)!) ?? 2026;
      final int hora = int.tryParse(br.group(4) ?? '0') ?? 0;
      final int min = int.tryParse(br.group(5) ?? '0') ?? 0;
      return DateTime(ano, mes, dia, hora, min);
    }
    return null;
  }

  UsuarioModel _exigirAdmin(UsuarioModel? ator) {
    if (ator == null || !ator.isAdmin) {
      throw const AdminPermissionException();
    }
    return ator;
  }

  Future<void> _registrarAuditoria({
    required UsuarioModel ator,
    required String acao,
    required String entidadeTipo,
    required String entidadeId,
    required String resumo,
    String? justificativa,
  }) async {
    final RegistroAuditoria registro = RegistroAuditoria(
      id: '${DateTime.now().microsecondsSinceEpoch}_${_auditoria.length}',
      dataHoraIso: DateTime.now().toIso8601String(),
      autorId: ator.idUsuario,
      autorNome: ator.nome.isEmpty ? 'Administrador' : ator.nome,
      autorEmail: ator.email,
      acao: acao,
      entidadeTipo: entidadeTipo,
      entidadeId: entidadeId,
      resumo: resumo,
      justificativa: justificativa,
    );
    _auditoria = <RegistroAuditoria>[registro, ..._auditoria];
    await _persistirAuditoria();
  }

  List<AdminUsuario> _carregarUsuarios(SharedPreferences prefs) {
    final String? raw = prefs.getString(_keyUsuarios);
    if (raw != null && raw.trim().isNotEmpty) {
      try {
        final dynamic decoded = jsonDecode(raw);
        if (decoded is List<dynamic> && decoded.isNotEmpty) {
          return decoded
              .whereType<Map<String, dynamic>>()
              .map(AdminUsuario.fromJson)
              .toList();
        }
      } catch (_) {}
    }
    return _usuariosIniciais;
  }

  List<CategoriaResiduoEditavel> _carregarCategorias(SharedPreferences prefs) {
    final String? raw = prefs.getString(_keyCategorias);
    if (raw != null && raw.trim().isNotEmpty) {
      try {
        final dynamic decoded = jsonDecode(raw);
        if (decoded is List<dynamic> && decoded.isNotEmpty) {
          return decoded
              .whereType<Map<String, dynamic>>()
              .map(CategoriaResiduoEditavel.fromJson)
              .toList();
        }
      } catch (_) {}
    }
    return CategoriasResiduos.todas
        .map(CategoriaResiduoEditavel.fromCatalogoOficial)
        .toList();
  }

  ConfiguracoesSistemaAdmin _carregarConfiguracoes(SharedPreferences prefs) {
    final String? raw = prefs.getString(_keyConfig);
    if (raw != null && raw.trim().isNotEmpty) {
      try {
        final dynamic decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          return ConfiguracoesSistemaAdmin.fromJson(decoded);
        }
      } catch (_) {}
    }
    return const ConfiguracoesSistemaAdmin();
  }

  Map<int, OcorrenciaSobreposicaoAdmin> _carregarOverlays(
    SharedPreferences prefs,
  ) {
    final String? raw = prefs.getString(_keyOverlays);
    if (raw != null && raw.trim().isNotEmpty) {
      try {
        final dynamic decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          final Map<int, OcorrenciaSobreposicaoAdmin> mapa =
              <int, OcorrenciaSobreposicaoAdmin>{};
          decoded.forEach((String k, dynamic v) {
            final int? id = int.tryParse(k);
            if (id != null && v is Map<String, dynamic>) {
              mapa[id] = OcorrenciaSobreposicaoAdmin.fromJson(v);
            }
          });
          return mapa;
        }
      } catch (_) {}
    }
    return <int, OcorrenciaSobreposicaoAdmin>{};
  }

  List<RegistroAuditoria> _carregarAuditoria(SharedPreferences prefs) {
    final String? raw = prefs.getString(_keyAuditoria);
    if (raw != null && raw.trim().isNotEmpty) {
      try {
        final dynamic decoded = jsonDecode(raw);
        if (decoded is List<dynamic>) {
          return decoded
              .whereType<Map<String, dynamic>>()
              .map(RegistroAuditoria.fromJson)
              .toList();
        }
      } catch (_) {}
    }
    return const <RegistroAuditoria>[];
  }

  Future<void> _persistirUsuarios() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _keyUsuarios,
      jsonEncode(_usuarios.map((AdminUsuario u) => u.toJson()).toList()),
    );
  }

  Future<void> _persistirCategorias() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _keyCategorias,
      jsonEncode(
        _categorias.map((CategoriaResiduoEditavel c) => c.toJson()).toList(),
      ),
    );
  }

  Future<void> _persistirConfiguracoes() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyConfig, jsonEncode(_configuracoes.toJson()));
  }

  Future<void> _persistirOverlays() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final Map<String, dynamic> serializado = <String, dynamic>{
      for (final MapEntry<int, OcorrenciaSobreposicaoAdmin> e
          in _overlays.entries)
        e.key.toString(): e.value.toJson(),
    };
    await prefs.setString(_keyOverlays, jsonEncode(serializado));
  }

  Future<void> _persistirAuditoria() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _keyAuditoria,
      jsonEncode(_auditoria.map((RegistroAuditoria r) => r.toJson()).toList()),
    );
  }

  static final List<AdminUsuario> _usuariosIniciais = <AdminUsuario>[
    const AdminUsuario(
      id: 1,
      nome: AuthService.nomeAdminPadrao,
      email: AuthService.emailAdminPadrao,
      perfil: 'ADMIN',
      ativo: true,
      criadoEmIso: '2026-12-01T09:00:00.000',
      corAvatarValue: 0xFF1B5E20,
      totalOcorrencias: 14,
    ),
    const AdminUsuario(
      id: 2,
      nome: 'Maria Silva',
      email: 'maria@email.com',
      perfil: 'USUARIO',
      ativo: true,
      criadoEmIso: '2026-12-02T10:30:00.000',
      corAvatarValue: 0xFF2E7D32,
      totalOcorrencias: 8,
    ),
    const AdminUsuario(
      id: 3,
      nome: 'Carlos Souza',
      email: 'carlos@email.com',
      perfil: 'MODERADOR',
      ativo: true,
      criadoEmIso: '2026-12-04T15:15:00.000',
      corAvatarValue: 0xFF0F766E,
      totalOcorrencias: 11,
    ),
    const AdminUsuario(
      id: 4,
      nome: 'Ana Oliveira',
      email: 'ana@email.com',
      perfil: 'USUARIO',
      ativo: true,
      criadoEmIso: '2026-12-06T08:45:00.000',
      corAvatarValue: 0xFFD97706,
      totalOcorrencias: 5,
    ),
    const AdminUsuario(
      id: 5,
      nome: 'Lucas Pereira',
      email: 'lucas@email.com',
      perfil: 'USUARIO',
      ativo: false,
      criadoEmIso: '2026-12-07T16:20:00.000',
      corAvatarValue: 0xFF64748B,
      totalOcorrencias: 2,
    ),
  ];

  static const List<OcorrenciaModel> _ocorrenciasDemonstracao =
      <OcorrenciaModel>[
        OcorrenciaModel(
          idOcorrencia: 1001,
          latitude: -12.2564,
          longitude: -38.9560,
          categoriaResiduo: 'ENTULHO',
          descricao: 'Restos de obra e móveis descartados na Av. Getúlio Vargas, Centro',
          dataHoraRegistro: '03/12/2026 09:30',
          statusColeta: 'PENDENTE',
          fotos: <String>[],
        ),
        OcorrenciaModel(
          idOcorrencia: 1002,
          latitude: -12.2632,
          longitude: -38.9478,
          categoriaResiduo: 'BIOLOGICO',
          descricao: 'Resíduos hospitalares próximos ao canal do bairro Kalilândia',
          dataHoraRegistro: '05/12/2026 14:15',
          statusColeta: 'PENDENTE',
          fotos: <String>[],
        ),
        OcorrenciaModel(
          idOcorrencia: 1003,
          latitude: -12.2485,
          longitude: -38.9670,
          categoriaResiduo: 'ORGANICO',
          descricao: 'Acúmulo de lixo domiciliar na Rua Marechal Deodoro',
          dataHoraRegistro: '07/12/2026 11:00',
          statusColeta: 'RESOLVIDA',
          fotos: <String>[],
        ),
        OcorrenciaModel(
          idOcorrencia: 1004,
          latitude: -12.2710,
          longitude: -38.9612,
          categoriaResiduo: 'SUCATA',
          descricao: 'Carcaça metálica e pneus velhos no bairro Tomba',
          dataHoraRegistro: '08/12/2026 16:40',
          statusColeta: 'RESOLVIDA',
          fotos: <String>[],
        ),
        OcorrenciaModel(
          idOcorrencia: 1005,
          latitude: -12.2420,
          longitude: -38.9380,
          categoriaResiduo: 'ELETRONICO',
          descricao: 'Monitores e placas eletrônicas descartadas no bairro SIM',
          dataHoraRegistro: '09/12/2026 10:20',
          statusColeta: 'PENDENTE',
          fotos: <String>[],
        ),
        OcorrenciaModel(
          idOcorrencia: 1006,
          latitude: -12.2590,
          longitude: -38.9410,
          categoriaResiduo: 'ENTULHO',
          descricao: 'Entulho de reforma em terreno baldio em Santa Mônica',
          dataHoraRegistro: '10/12/2026 08:50',
          statusColeta: 'INVALIDADA',
          fotos: <String>[],
        ),
      ];
}

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config/api_config.dart';
import '../models/usuario_model.dart';
import '../utils/seguranca_validators.dart';

class AuthApiException implements Exception {
  const AuthApiException(this.mensagem, {this.statusCode});

  final String mensagem;
  final int? statusCode;

  bool get isNaoAutorizado => statusCode == 401;

  @override
  String toString() => mensagem;
}

class AuthService extends ChangeNotifier {
  AuthService({http.Client? client, FlutterSecureStorage? secureStorage})
    : _client = client ?? http.Client(),
      _ownsClient = client == null,
      _secureStorage = secureStorage ?? const FlutterSecureStorage();

  static const String emailAdminPadrao = 'admin@ecomapeia.com.br';
  static const String senhaAdminPadrao = 'Admin@2026';
  static const String nomeAdminPadrao = 'João Nicolas Freitas';

  static const String _keyToken = 'access_token';
  static const String _keyIdUsuario = 'id_usuario';
  static const String _keyNome = 'nome';
  static const String _keyEmail = 'email';
  static const String _keyPerfil = 'perfil';
  static const String _keyAtivo = 'ativo';
  static const String _keyCredenciaisLocais = 'local_users_credentials_v1';
  static const String _prefixoTokenLocalAdmin = 'local_admin_';
  static const String _prefixoTokenLocalUser = 'local_user_';

  final http.Client _client;
  final bool _ownsClient;
  final FlutterSecureStorage _secureStorage;

  UsuarioModel? _usuario;
  String? _token;
  bool _sessaoCarregada = false;

  UsuarioModel? get usuario => _usuario;
  String? get token => _token;
  bool get sessaoCarregada => _sessaoCarregada;
  bool get isLoggedIn =>
      _token != null && _token!.trim().isNotEmpty && _usuario != null;
  bool get isAdmin => isLoggedIn && (_usuario?.isAdmin ?? false);
  bool get isSessaoLocal {
    final String t = (_token ?? '').trim();
    return t.startsWith(_prefixoTokenLocalAdmin) ||
        t.startsWith(_prefixoTokenLocalUser);
  }

  Future<void> carregarSessao({bool validarNoServidor = true}) async {
    await _limparResiduosTextoPuroLegado();

    try {
      final String? tokenSalvo = await _secureStorage.read(key: _keyToken);
      final String? idSalvoStr = await _secureStorage.read(key: _keyIdUsuario);
      final String? nomeSalvo = await _secureStorage.read(key: _keyNome);
      final String? emailSalvo = await _secureStorage.read(key: _keyEmail);
      final String? perfilSalvo = await _secureStorage.read(key: _keyPerfil);
      final String? ativoSalvo = await _secureStorage.read(key: _keyAtivo);

      final String emailNormalizado = SegurancaValidators.normalizarEmail(
        emailSalvo ?? '',
      );

      if (tokenSalvo != null &&
          tokenSalvo.trim().isNotEmpty &&
          SegurancaValidators.validarEmail(emailNormalizado) == null) {
        final Map<String, Map<String, dynamic>> credenciaisLocais =
            await _lerCredenciaisLocais();
        final Map<String, dynamic>? registroLocal =
            credenciaisLocais[emailNormalizado];
        final bool ativoSalvoBool = ativoSalvo == null
            ? true
            : ativoSalvo.trim().toLowerCase() != 'false';
        final bool ativoLocal =
            registroLocal == null || registroLocal['ativo'] != false;

        if (!ativoSalvoBool || !ativoLocal) {
          await logout();
        } else {
          String perfilFinal = UsuarioModel.normalizarPerfil(perfilSalvo);
          if (registroLocal != null &&
              UsuarioModel.normalizarPerfil(registroLocal['perfil']) ==
                  'ADMIN') {
            perfilFinal = 'ADMIN';
          }
          _token = tokenSalvo.trim();
          _usuario = UsuarioModel(
            idUsuario: int.tryParse((idSalvoStr ?? '').trim()) ?? 0,
            nome: SegurancaValidators.sanitizarLinhaUnica(nomeSalvo ?? ''),
            email: emailNormalizado,
            perfil: perfilFinal,
            ativo: true,
          );
        }
      } else {
        _token = null;
        _usuario = null;
      }
    } on PlatformException {
      _token = null;
      _usuario = null;
      try {
        await _secureStorage.deleteAll();
      } catch (_) {}
    }

    _sessaoCarregada = true;
    notifyListeners();

    if (validarNoServidor && isLoggedIn && !isSessaoLocal) {
      await atualizarPerfil(ignorarErroRede: true);
    }
  }

  Future<void> login({required String email, required String senha}) async {
    final String emailNormalizado = SegurancaValidators.normalizarEmail(email);
    final String? erroEmail = SegurancaValidators.validarEmail(
      emailNormalizado,
    );
    if (erroEmail != null) {
      throw AuthApiException(erroEmail, statusCode: 400);
    }

    final String? erroSenha = SegurancaValidators.validarSenhaLogin(senha);
    if (erroSenha != null) {
      throw AuthApiException(erroSenha, statusCode: 400);
    }

    final Map<String, Map<String, dynamic>> credenciaisLocais =
        await _lerCredenciaisLocais();
    final Map<String, dynamic>? registroLocal =
        credenciaisLocais[emailNormalizado];

    if (registroLocal != null && registroLocal['ativo'] == false) {
      throw const AuthApiException(
        'Esta conta está desativada. Contate um administrador.',
        statusCode: 403,
      );
    }

    try {
      await _autenticar(
        uri: ApiConfig.authLoginUri,
        payload: <String, dynamic>{
          'email': emailNormalizado,
          'senha': senha,
        },
        erroPadrao: 'E-mail ou senha inválidos.',
        registroLocalSobreposicao: registroLocal,
      );
      return;
    } on AuthApiException catch (e) {
      final bool podeTentarLocal =
          registroLocal != null &&
          (e.statusCode == null ||
              e.statusCode == 401 ||
              e.statusCode == 404 ||
              e.statusCode == 500 ||
              e.statusCode == 502 ||
              e.statusCode == 503);
      if (!podeTentarLocal) {
        rethrow;
      }

      if (_verificarSenhaLocal(registroLocal, senha)) {
        await _abrirSessaoLocal(registroLocal);
        return;
      }
      rethrow;
    }
  }

  Future<void> cadastrar({
    required String nome,
    required String email,
    required String senha,
  }) async {
    final String? erroNome = SegurancaValidators.validarNome(nome);
    if (erroNome != null) {
      throw AuthApiException(erroNome, statusCode: 400);
    }

    final String emailNormalizado = SegurancaValidators.normalizarEmail(email);
    final String? erroEmail = SegurancaValidators.validarEmail(
      emailNormalizado,
    );
    if (erroEmail != null) {
      throw AuthApiException(erroEmail, statusCode: 400);
    }

    final String? erroSenha = SegurancaValidators.validarSenhaCadastro(senha);
    if (erroSenha != null) {
      throw AuthApiException(erroSenha, statusCode: 400);
    }

    await _autenticar(
      uri: ApiConfig.authCadastroUri,
      payload: <String, dynamic>{
        'nome': SegurancaValidators.sanitizarLinhaUnica(nome),
        'email': emailNormalizado,
        'senha': senha,
      },
      erroPadrao: 'Não foi possível criar sua conta.',
    );
  }

  Future<void> sincronizarCredencialLocal({
    required int idUsuario,
    required String nome,
    required String email,
    required String perfil,
    required bool ativo,
    String? senhaPlaintext,
    String? emailAnterior,
  }) async {
    final String emailNormalizado = SegurancaValidators.normalizarEmail(email);
    final String? erroEmail = SegurancaValidators.validarEmail(
      emailNormalizado,
    );
    if (erroEmail != null) {
      throw AuthApiException(erroEmail, statusCode: 400);
    }

    final String nomeSanitizado = SegurancaValidators.sanitizarLinhaUnica(nome);
    final String? erroNome = SegurancaValidators.validarNome(nomeSanitizado);
    if (erroNome != null) {
      throw AuthApiException(erroNome, statusCode: 400);
    }

    if (senhaPlaintext != null && senhaPlaintext.isNotEmpty) {
      final String? erroSenha = SegurancaValidators.validarSenhaCadastro(
        senhaPlaintext,
      );
      if (erroSenha != null) {
        throw AuthApiException(erroSenha, statusCode: 400);
      }
    }

    final Map<String, Map<String, dynamic>> mapa =
        await _lerCredenciaisLocais();
    final String? emailAntigoNorm =
        emailAnterior != null && emailAnterior.trim().isNotEmpty
        ? SegurancaValidators.normalizarEmail(emailAnterior)
        : null;

    final Map<String, dynamic>? existente =
        (emailAntigoNorm != null ? mapa[emailAntigoNorm] : null) ??
        mapa[emailNormalizado];

    if (emailAntigoNorm != null && emailAntigoNorm != emailNormalizado) {
      mapa.remove(emailAntigoNorm);
    }

    final String salt;
    final String senhaHash;
    if (senhaPlaintext != null && senhaPlaintext.isNotEmpty) {
      salt = _gerarSalt(emailNormalizado, idUsuario);
      senhaHash = _gerarHashSenha(salt, senhaPlaintext);
    } else if (existente != null &&
        existente['salt'] is String &&
        existente['senha_hash'] is String) {
      salt = existente['salt'] as String;
      senhaHash = existente['senha_hash'] as String;
    } else {
      salt = '';
      senhaHash = '';
    }

    final String perfilNorm = UsuarioModel.normalizarPerfil(perfil);
    mapa[emailNormalizado] = <String, dynamic>{
      'id_usuario': idUsuario,
      'nome': nomeSanitizado,
      'email': emailNormalizado,
      'perfil': perfilNorm,
      'ativo': ativo,
      'salt': salt,
      'senha_hash': senhaHash,
    };

    await _salvarCredenciaisLocais(mapa);

    if (_usuario != null &&
        (_usuario!.email == emailNormalizado ||
            (emailAntigoNorm != null && _usuario!.email == emailAntigoNorm))) {
      if (!ativo) {
        await logout();
        return;
      }
      final UsuarioModel atualizado = _usuario!.copyWith(
        nome: nomeSanitizado,
        email: emailNormalizado,
        perfil: perfilNorm,
        ativo: ativo,
      );
      await _salvarSessaoSegura(token: _token!, usuario: atualizado);
      _usuario = atualizado;
      notifyListeners();
    }
  }

  Future<void> removerCredencialLocal(String email) async {
    final String emailNormalizado = SegurancaValidators.normalizarEmail(email);
    if (emailNormalizado.isEmpty) return;
    final Map<String, Map<String, dynamic>> mapa =
        await _lerCredenciaisLocais();
    if (mapa.remove(emailNormalizado) != null) {
      await _salvarCredenciaisLocais(mapa);
    }
  }

  Future<void> atualizarDadosPerfilLocal({
    required String nome,
    required String email,
  }) async {
    final UsuarioModel? atual = _usuario;
    final String? tokenAtual = _token;
    if (!isLoggedIn || atual == null || tokenAtual == null) {
      throw const AuthApiException(
        'Faça login novamente para editar seu perfil.',
        statusCode: 401,
      );
    }

    final String nomeSanitizado = SegurancaValidators.sanitizarLinhaUnica(nome);
    final String? erroNome = SegurancaValidators.validarNome(nomeSanitizado);
    if (erroNome != null) {
      throw AuthApiException(erroNome, statusCode: 400);
    }

    final String emailNormalizado = SegurancaValidators.normalizarEmail(email);
    final String? erroEmail = SegurancaValidators.validarEmail(
      emailNormalizado,
    );
    if (erroEmail != null) {
      throw AuthApiException(erroEmail, statusCode: 400);
    }

    final String emailAnterior = atual.email;
    if (emailNormalizado != emailAnterior) {
      final Map<String, Map<String, dynamic>> existentes =
          await _lerCredenciaisLocais();
      if (existentes.containsKey(emailNormalizado)) {
        throw const AuthApiException(
          'Já existe outra conta cadastrada com este e-mail.',
          statusCode: 409,
        );
      }
    }

    final UsuarioModel atualizado = atual.copyWith(
      nome: nomeSanitizado,
      email: emailNormalizado,
    );

    if (isSessaoLocal) {
      await sincronizarCredencialLocal(
        idUsuario: atualizado.idUsuario,
        nome: atualizado.nome,
        email: atualizado.email,
        perfil: atualizado.perfil,
        ativo: atualizado.ativo,
        emailAnterior: emailAnterior,
      );
      return;
    }

    await _salvarSessaoSegura(token: tokenAtual, usuario: atualizado);
    _usuario = atualizado;
    notifyListeners();
  }

  Future<void> alterarSenhaAdmin({
    required String senhaAtual,
    required String novaSenha,
  }) async {
    final UsuarioModel? atual = _usuario;
    if (!isLoggedIn || atual == null) {
      throw const AuthApiException(
        'Autenticação necessária para alterar a senha.',
        statusCode: 401,
      );
    }

    if (!isSessaoLocal) {
      throw const AuthApiException(
        'A alteração de senha de contas autenticadas pelo servidor requer endpoint dedicado no backend.',
        statusCode: 501,
      );
    }

    final String? erroNovaSenha = SegurancaValidators.validarSenhaCadastro(
      novaSenha,
    );
    if (erroNovaSenha != null) {
      throw AuthApiException(erroNovaSenha, statusCode: 400);
    }

    final Map<String, Map<String, dynamic>> mapa =
        await _lerCredenciaisLocais();
    final Map<String, dynamic>? registro = mapa[atual.email];
    if (registro == null || !_verificarSenhaLocal(registro, senhaAtual)) {
      throw const AuthApiException(
        'A senha atual informada está incorreta.',
        statusCode: 400,
      );
    }

    final String salt = _gerarSalt(atual.email, atual.idUsuario);
    registro['salt'] = salt;
    registro['senha_hash'] = _gerarHashSenha(salt, novaSenha);
    mapa[atual.email] = registro;
    await _salvarCredenciaisLocais(mapa);
  }

  Future<void> _autenticar({
    required Uri uri,
    required Map<String, dynamic> payload,
    required String erroPadrao,
    Map<String, dynamic>? registroLocalSobreposicao,
  }) async {
    try {
      final http.Response response = await _client
          .post(
            uri,
            headers: const <String, String>{
              'Accept': 'application/json',
              'Content-Type': 'application/json; charset=utf-8',
            },
            body: jsonEncode(payload),
          )
          .timeout(ApiConfig.timeout);

      final String bodyUtf8 = utf8.decode(response.bodyBytes);

      if (response.statusCode != 200 && response.statusCode != 201) {
        throw AuthApiException(
          _extrairMensagemErro(
            bodyUtf8,
            fallback: erroPadrao,
            statusCode: response.statusCode,
          ),
          statusCode: response.statusCode,
        );
      }

      final dynamic decoded = jsonDecode(bodyUtf8);
      if (decoded is! Map<String, dynamic>) {
        throw const AuthApiException(
          'Resposta inesperada recebida do servidor de autenticação.',
        );
      }

      final String tokenRecebido = SegurancaValidators.sanitizarLinhaUnica(
        decoded['access_token']?.toString() ?? '',
      );
      final dynamic usuarioRaw = decoded['usuario'];

      if (tokenRecebido.isEmpty || usuarioRaw is! Map<String, dynamic>) {
        throw const AuthApiException(
          'Dados de sessão incompletos retornados pelo servidor.',
        );
      }

      UsuarioModel novoUsuario = UsuarioModel.fromJson(usuarioRaw);
      if (registroLocalSobreposicao != null &&
          !novoUsuario.isAdmin &&
          UsuarioModel.normalizarPerfil(registroLocalSobreposicao['perfil']) ==
              'ADMIN') {
        novoUsuario = novoUsuario.copyWith(perfil: 'ADMIN');
      }
      if (!novoUsuario.ativo) {
        throw const AuthApiException(
          'Esta conta está desativada. Contate um administrador.',
          statusCode: 403,
        );
      }

      await _salvarSessaoSegura(token: tokenRecebido, usuario: novoUsuario);
      _token = tokenRecebido;
      _usuario = novoUsuario;
      _sessaoCarregada = true;
      notifyListeners();
    } on AuthApiException {
      rethrow;
    } on TimeoutException {
      throw const AuthApiException(
        'Tempo limite esgotado ao conectar ao servidor. Tente novamente.',
      );
    } on SocketException {
      throw const AuthApiException(
        'Sem conexão com a internet ou servidor indisponível no momento.',
      );
    } on http.ClientException {
      throw const AuthApiException(
        'Falha na comunicação com o servidor. Verifique sua conexão.',
      );
    } on FormatException {
      throw const AuthApiException(
        'Não foi possível interpretar a resposta do servidor.',
      );
    }
  }

  Future<void> _abrirSessaoLocal(Map<String, dynamic> registro) async {
    final UsuarioModel usuarioLocal = UsuarioModel.fromJson(registro);
    final String prefixo = usuarioLocal.isAdmin
        ? _prefixoTokenLocalAdmin
        : _prefixoTokenLocalUser;
    final String tokenLocal =
        '$prefixo${usuarioLocal.idUsuario}_${DateTime.now().millisecondsSinceEpoch}';
    await _salvarSessaoSegura(token: tokenLocal, usuario: usuarioLocal);
    _token = tokenLocal;
    _usuario = usuarioLocal;
    _sessaoCarregada = true;
    notifyListeners();
  }

  Future<void> atualizarPerfil({bool ignorarErroRede = false}) async {
    final String? tokenAtual = _token;
    if (tokenAtual == null || tokenAtual.trim().isEmpty || isSessaoLocal) {
      return;
    }

    try {
      final http.Response response = await _client
          .get(
            ApiConfig.authMeUri,
            headers: <String, String>{
              'Accept': 'application/json',
              'Authorization': 'Bearer ${tokenAtual.trim()}',
            },
          )
          .timeout(ApiConfig.timeout);

      final String bodyUtf8 = utf8.decode(response.bodyBytes);

      if (response.statusCode == 401) {
        await logout();
        if (!ignorarErroRede) {
          throw const AuthApiException(
            'Sua sessão expirou. Faça login novamente.',
            statusCode: 401,
          );
        }
        return;
      }

      if (response.statusCode != 200) {
        if (ignorarErroRede) return;
        throw AuthApiException(
          _extrairMensagemErro(
            bodyUtf8,
            fallback: 'Não foi possível atualizar os dados do perfil.',
            statusCode: response.statusCode,
          ),
          statusCode: response.statusCode,
        );
      }

      final dynamic decoded = jsonDecode(bodyUtf8);
      if (decoded is Map<String, dynamic>) {
        UsuarioModel perfilAtualizado = UsuarioModel.fromJson(decoded);
        final Map<String, Map<String, dynamic>> credenciaisLocais =
            await _lerCredenciaisLocais();
        final Map<String, dynamic>? registroLocal =
            credenciaisLocais[perfilAtualizado.email];

        if (!perfilAtualizado.ativo ||
            (registroLocal != null && registroLocal['ativo'] == false)) {
          await logout();
          return;
        }
        if (registroLocal != null &&
            !perfilAtualizado.isAdmin &&
            UsuarioModel.normalizarPerfil(registroLocal['perfil']) == 'ADMIN') {
          perfilAtualizado = perfilAtualizado.copyWith(perfil: 'ADMIN');
        }

        await _salvarSessaoSegura(
          token: tokenAtual.trim(),
          usuario: perfilAtualizado,
        );
        _usuario = perfilAtualizado;
        notifyListeners();
      }
    } on AuthApiException {
      rethrow;
    } catch (_) {
      if (!ignorarErroRede) {
        throw const AuthApiException(
          'Não foi possível sincronizar os dados do seu perfil.',
        );
      }
    }
  }

  Future<void> logout() async {
    _token = null;
    _usuario = null;
    try {
      await _secureStorage.delete(key: _keyToken);
      await _secureStorage.delete(key: _keyIdUsuario);
      await _secureStorage.delete(key: _keyNome);
      await _secureStorage.delete(key: _keyEmail);
      await _secureStorage.delete(key: _keyPerfil);
      await _secureStorage.delete(key: _keyAtivo);
    } catch (_) {}
    await _limparResiduosTextoPuroLegado();
    notifyListeners();
  }

  Future<void> _salvarSessaoSegura({
    required String token,
    required UsuarioModel usuario,
  }) async {
    await _secureStorage.write(key: _keyToken, value: token);
    await _secureStorage.write(
      key: _keyIdUsuario,
      value: usuario.idUsuario.toString(),
    );
    await _secureStorage.write(key: _keyNome, value: usuario.nome);
    await _secureStorage.write(key: _keyEmail, value: usuario.email);
    await _secureStorage.write(key: _keyPerfil, value: usuario.perfil);
    await _secureStorage.write(
      key: _keyAtivo,
      value: usuario.ativo ? 'true' : 'false',
    );
    await _limparResiduosTextoPuroLegado();
  }

  Future<Map<String, Map<String, dynamic>>> _lerCredenciaisLocais() async {
    final Map<String, Map<String, dynamic>> mapa =
        <String, Map<String, dynamic>>{};
    try {
      final String? raw = await _secureStorage.read(key: _keyCredenciaisLocais);
      if (raw != null && raw.trim().isNotEmpty) {
        final dynamic decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          decoded.forEach((String k, dynamic v) {
            if (v is Map<String, dynamic>) {
              mapa[SegurancaValidators.normalizarEmail(k)] =
                  Map<String, dynamic>.from(v);
            }
          });
        }
      }
    } catch (_) {}

    final bool possuiAlgumAdmin = mapa.values.any(
      (Map<String, dynamic> item) =>
          UsuarioModel.normalizarPerfil(item['perfil']) == 'ADMIN',
    );
    if (!possuiAlgumAdmin) {
      final String salt = _gerarSalt(emailAdminPadrao, 1);
      mapa[emailAdminPadrao] = <String, dynamic>{
        'id_usuario': 1,
        'nome': nomeAdminPadrao,
        'email': emailAdminPadrao,
        'perfil': 'ADMIN',
        'ativo': true,
        'salt': salt,
        'senha_hash': _gerarHashSenha(salt, senhaAdminPadrao),
      };
      await _salvarCredenciaisLocais(mapa);
    }
    return mapa;
  }

  Future<void> _salvarCredenciaisLocais(
    Map<String, Map<String, dynamic>> mapa,
  ) async {
    try {
      await _secureStorage.write(
        key: _keyCredenciaisLocais,
        value: jsonEncode(mapa),
      );
    } catch (_) {}
  }

  static String _gerarSalt(String emailNormalizado, int idUsuario) =>
      'ecomapeia_v1_${emailNormalizado}_$idUsuario';

  static String _gerarHashSenha(String salt, String senha) =>
      sha256.convert(utf8.encode('$salt::$senha')).toString();

  static bool _verificarSenhaLocal(
    Map<String, dynamic> registro,
    String senhaInformada,
  ) {
    final String salt = registro['salt']?.toString() ?? '';
    final String hashSalvo = registro['senha_hash']?.toString() ?? '';
    if (salt.isEmpty || hashSalvo.isEmpty) return false;
    return _gerarHashSenha(salt, senhaInformada) == hashSalvo;
  }

  Future<void> _limparResiduosTextoPuroLegado() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.remove(_keyToken);
      await prefs.remove(_keyIdUsuario);
      await prefs.remove(_keyNome);
      await prefs.remove(_keyEmail);
      await prefs.remove(_keyPerfil);
      await prefs.remove(_keyAtivo);
      await prefs.remove(_keyCredenciaisLocais);
    } catch (_) {}
  }

  @override
  void dispose() {
    if (_ownsClient) {
      _client.close();
    }
    super.dispose();
  }

  static String _extrairMensagemErro(
    String bodyUtf8, {
    required String fallback,
    int? statusCode,
  }) {
    if (statusCode != null && statusCode >= 500) {
      return SegurancaValidators.sanitizarMensagemServidor(
        null,
        fallback: fallback,
        statusCode: statusCode,
      );
    }
    if (bodyUtf8.trim().isEmpty) return fallback;
    try {
      final dynamic decoded = jsonDecode(bodyUtf8);
      if (decoded is Map<String, dynamic>) {
        final dynamic raw =
            decoded['mensagem'] ?? decoded['detail'] ?? decoded['erro'];
        if (raw is String && raw.trim().isNotEmpty) {
          return SegurancaValidators.sanitizarMensagemServidor(
            raw,
            fallback: fallback,
            statusCode: statusCode,
          );
        }
        if (raw is List && raw.isNotEmpty) {
          final dynamic primeiro = raw.first;
          if (primeiro is Map<String, dynamic> && primeiro['msg'] is String) {
            return SegurancaValidators.sanitizarMensagemServidor(
              primeiro['msg'] as String,
              fallback: fallback,
              statusCode: statusCode,
            );
          }
        }
      }
    } on FormatException {
      return fallback;
    }
    return fallback;
  }
}

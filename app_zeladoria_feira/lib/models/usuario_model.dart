import '../utils/seguranca_validators.dart';

class UsuarioModel {
  const UsuarioModel({
    required this.idUsuario,
    required this.nome,
    required this.email,
    this.perfil = 'USUARIO',
    this.ativo = true,
  });

  final int idUsuario;
  final String nome;
  final String email;
  final String perfil;
  final bool ativo;

  static String normalizarPerfil(dynamic raw, {dynamic isAdminFlag}) {
    if (isAdminFlag == true ||
        isAdminFlag?.toString().trim().toLowerCase() == 'true') {
      return 'ADMIN';
    }
    final String valor = SegurancaValidators.sanitizarLinhaUnica(
      raw?.toString() ?? '',
    ).toUpperCase();
    if (valor == 'ADMIN' || valor == 'ADMINISTRADOR') {
      return 'ADMIN';
    }
    if (valor == 'MODERADOR') {
      return 'MODERADOR';
    }
    return 'USUARIO';
  }

  static bool _parseBool(dynamic value, {bool fallback = true}) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      final String normalizado = value.trim().toLowerCase();
      if (normalizado == 'true' || normalizado == '1' || normalizado == 'ativo') {
        return true;
      }
      if (normalizado == 'false' ||
          normalizado == '0' ||
          normalizado == 'inativo') {
        return false;
      }
    }
    return fallback;
  }

  bool get isAdmin => perfil.toUpperCase() == 'ADMIN';

  String get rotuloPerfil {
    switch (perfil.toUpperCase()) {
      case 'ADMIN':
        return 'Administrador';
      case 'MODERADOR':
        return 'Moderador';
      default:
        return 'Usuário Comum';
    }
  }

  factory UsuarioModel.fromJson(Map<String, dynamic> json) {
    final dynamic rawPerfil =
        json['perfil'] ??
        json['role'] ??
        json['tipo_usuario'] ??
        json['nivel_acesso'];
    return UsuarioModel(
      idUsuario: _parseInt(json['id_usuario']),
      nome: SegurancaValidators.sanitizarLinhaUnica(
        json['nome']?.toString() ?? '',
      ),
      email: SegurancaValidators.normalizarEmail(
        json['email']?.toString() ?? '',
      ),
      perfil: normalizarPerfil(rawPerfil, isAdminFlag: json['is_admin']),
      ativo: _parseBool(json['ativo'], fallback: true),
    );
  }

  UsuarioModel copyWith({
    int? idUsuario,
    String? nome,
    String? email,
    String? perfil,
    bool? ativo,
  }) {
    return UsuarioModel(
      idUsuario: idUsuario ?? this.idUsuario,
      nome: nome ?? this.nome,
      email: email ?? this.email,
      perfil: perfil != null ? normalizarPerfil(perfil) : this.perfil,
      ativo: ativo ?? this.ativo,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id_usuario': idUsuario,
      'nome': nome,
      'email': email,
      'perfil': perfil,
      'ativo': ativo,
    };
  }

  String get iniciais {
    final List<String> partes = nome
        .trim()
        .split(RegExp(r'\s+'))
        .where((String parte) => parte.isNotEmpty)
        .toList();
    if (partes.isEmpty) {
      return email.isNotEmpty ? email.substring(0, 1).toUpperCase() : 'U';
    }
    if (partes.length == 1) {
      return partes.first.substring(0, 1).toUpperCase();
    }
    final String primeira = partes.first.substring(0, 1).toUpperCase();
    final String ultima = partes.last.substring(0, 1).toUpperCase();
    return '$primeira$ultima';
  }

  static int _parseInt(dynamic value) {
    if (value is int) return value;
    if (value is num && value.isFinite) return value.toInt();
    if (value is String) return int.tryParse(value.trim()) ?? 0;
    return 0;
  }
}

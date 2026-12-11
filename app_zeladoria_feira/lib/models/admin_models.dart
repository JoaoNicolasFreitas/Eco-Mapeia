import 'package:material_ui/material_ui.dart';

import '../constants/categorias_residuos.dart';
import '../utils/seguranca_validators.dart';
import 'usuario_model.dart';

class AdminPermissionException implements Exception {
  const AdminPermissionException([
    this.mensagem =
        'Acesso negado: esta operação exige perfil de Administrador.',
  ]);

  final String mensagem;

  @override
  String toString() => mensagem;
}

class AdminValidationException implements Exception {
  const AdminValidationException(this.mensagem);

  final String mensagem;

  @override
  String toString() => mensagem;
}

/// Catálogo seguro de ícones Material (constantes para preservar tree-shaking no release).
class AdminIconesCatalogo {
  AdminIconesCatalogo._();

  static const List<IconData> disponiveis = <IconData>[
    Icons.biotech,
    Icons.weekend,
    Icons.directions_car,
    Icons.memory,
    Icons.delete_sweep,
    Icons.park_rounded,
    Icons.recycling_rounded,
    Icons.science_rounded,
    Icons.construction_rounded,
    Icons.local_hospital_rounded,
    Icons.battery_alert_rounded,
    Icons.water_drop_rounded,
    Icons.warning_amber_rounded,
  ];

  static final Map<int, IconData> _porCodePoint = <int, IconData>{
    for (final IconData icon in disponiveis) icon.codePoint: icon,
  };

  static IconData resolver(int codePoint) =>
      _porCodePoint[codePoint] ?? Icons.warning_amber_rounded;
}

class AdminUsuario {
  const AdminUsuario({
    required this.id,
    required this.nome,
    required this.email,
    required this.perfil,
    required this.ativo,
    required this.criadoEmIso,
    this.corAvatarValue = 0xFF2E7D32,
    this.totalOcorrencias = 0,
  });

  final int id;
  final String nome;
  final String email;
  final String perfil;
  final bool ativo;
  final String criadoEmIso;
  final int corAvatarValue;
  final int totalOcorrencias;

  bool get isAdmin => perfil.toUpperCase() == 'ADMIN';
  Color get corAvatar => Color(corAvatarValue);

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

  String get iniciais {
    final List<String> partes = nome
        .trim()
        .split(RegExp(r'\s+'))
        .where((String p) => p.isNotEmpty)
        .toList();
    if (partes.isEmpty) {
      return email.isNotEmpty ? email.substring(0, 1).toUpperCase() : 'U';
    }
    if (partes.length == 1) {
      return partes.first.substring(0, 1).toUpperCase();
    }
    return '${partes.first.substring(0, 1).toUpperCase()}${partes.last.substring(0, 1).toUpperCase()}';
  }

  List<String> get permissoes {
    switch (perfil.toUpperCase()) {
      case 'ADMIN':
        return const <String>[
          'Acesso total ao Painel Administrativo',
          'Gerenciar ocorrências, usuários e categorias',
          'Exportar relatórios e consultar auditoria',
          'Alterar configurações e modo de manutenção',
        ];
      case 'MODERADOR':
        return const <String>[
          'Registrar e validar ocorrências',
          'Analisar denúncias e propor moderação',
          'Consultar relatórios operacionais',
        ];
      default:
        return const <String>[
          'Registrar Ocorrências',
          'Visualizar Histórico',
          'Acessar Guias Ambientais',
        ];
    }
  }

  AdminUsuario copyWith({
    int? id,
    String? nome,
    String? email,
    String? perfil,
    bool? ativo,
    String? criadoEmIso,
    int? corAvatarValue,
    int? totalOcorrencias,
  }) {
    return AdminUsuario(
      id: id ?? this.id,
      nome: nome ?? this.nome,
      email: email ?? this.email,
      perfil: perfil != null ? UsuarioModel.normalizarPerfil(perfil) : this.perfil,
      ativo: ativo ?? this.ativo,
      criadoEmIso: criadoEmIso ?? this.criadoEmIso,
      corAvatarValue: corAvatarValue ?? this.corAvatarValue,
      totalOcorrencias: totalOcorrencias ?? this.totalOcorrencias,
    );
  }

  factory AdminUsuario.fromJson(Map<String, dynamic> json) {
    return AdminUsuario(
      id: _parseInt(json['id']),
      nome: SegurancaValidators.sanitizarLinhaUnica(
        json['nome']?.toString() ?? '',
      ),
      email: SegurancaValidators.normalizarEmail(
        json['email']?.toString() ?? '',
      ),
      perfil: UsuarioModel.normalizarPerfil(json['perfil']),
      ativo: json['ativo'] != false,
      criadoEmIso:
          json['criado_em_iso']?.toString() ??
          DateTime.now().toIso8601String(),
      corAvatarValue: _parseInt(json['cor_avatar_value'], fallback: 0xFF2E7D32),
      totalOcorrencias: _parseInt(json['total_ocorrencias']),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'nome': nome,
      'email': email,
      'perfil': perfil,
      'ativo': ativo,
      'criado_em_iso': criadoEmIso,
      'cor_avatar_value': corAvatarValue,
      'total_ocorrencias': totalOcorrencias,
    };
  }
}

class CategoriaResiduoEditavel {
  const CategoriaResiduoEditavel({
    required this.codigo,
    required this.nomeCurto,
    required this.titulo,
    required this.descricao,
    required this.corValue,
    required this.iconeCodePoint,
    required this.altoRisco,
    required this.padraoSistema,
  });

  final String codigo;
  final String nomeCurto;
  final String titulo;
  final String descricao;
  final int corValue;
  final int iconeCodePoint;
  final bool altoRisco;
  final bool padraoSistema;

  Color get cor => Color(corValue);
  IconData get icone => AdminIconesCatalogo.resolver(iconeCodePoint);

  factory CategoriaResiduoEditavel.fromCatalogoOficial(CategoriaResiduo cat) {
    final int corOficial;
    switch (cat.codigo.toUpperCase()) {
      case 'BIOLOGICO':
        corOficial = 0xFFDC2626;
      case 'ENTULHO':
        corOficial = 0xFFF59E0B;
      case 'SUCATA':
        corOficial = 0xFF2563EB;
      case 'ELETRONICO':
        corOficial = 0xFF7E22CE;
      case 'ORGANICO':
      default:
        corOficial = 0xFF16A34A;
    }
    return CategoriaResiduoEditavel(
      codigo: cat.codigo,
      nomeCurto: cat.nomeCurto,
      titulo: cat.titulo,
      descricao: cat.exemplos,
      corValue: corOficial,
      iconeCodePoint: cat.icone.codePoint,
      altoRisco: cat.altoRisco,
      padraoSistema: true,
    );
  }

  CategoriaResiduoEditavel copyWith({
    String? codigo,
    String? nomeCurto,
    String? titulo,
    String? descricao,
    int? corValue,
    int? iconeCodePoint,
    bool? altoRisco,
    bool? padraoSistema,
  }) {
    return CategoriaResiduoEditavel(
      codigo: codigo ?? this.codigo,
      nomeCurto: nomeCurto ?? this.nomeCurto,
      titulo: titulo ?? this.titulo,
      descricao: descricao ?? this.descricao,
      corValue: corValue ?? this.corValue,
      iconeCodePoint: iconeCodePoint ?? this.iconeCodePoint,
      altoRisco: altoRisco ?? this.altoRisco,
      padraoSistema: padraoSistema ?? this.padraoSistema,
    );
  }

  factory CategoriaResiduoEditavel.fromJson(Map<String, dynamic> json) {
    return CategoriaResiduoEditavel(
      codigo: SegurancaValidators.sanitizarLinhaUnica(
        json['codigo']?.toString() ?? '',
      ).toUpperCase(),
      nomeCurto: SegurancaValidators.sanitizarLinhaUnica(
        json['nome_curto']?.toString() ?? '',
      ),
      titulo: SegurancaValidators.sanitizarLinhaUnica(
        json['titulo']?.toString() ?? '',
      ),
      descricao: SegurancaValidators.sanitizarDescricaoOcorrencia(
        json['descricao']?.toString() ?? '',
      ),
      corValue: _parseInt(json['cor_value'], fallback: 0xFF16A34A),
      iconeCodePoint: _parseInt(
        json['icone_code_point'],
        fallback: Icons.recycling_rounded.codePoint,
      ),
      altoRisco: json['alto_risco'] == true,
      padraoSistema: json['padrao_sistema'] == true,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'codigo': codigo,
      'nome_curto': nomeCurto,
      'titulo': titulo,
      'descricao': descricao,
      'cor_value': corValue,
      'icone_code_point': iconeCodePoint,
      'alto_risco': altoRisco,
      'padrao_sistema': padraoSistema,
    };
  }
}

class RegistroAuditoria {
  const RegistroAuditoria({
    required this.id,
    required this.dataHoraIso,
    required this.autorId,
    required this.autorNome,
    required this.autorEmail,
    required this.acao,
    required this.entidadeTipo,
    required this.entidadeId,
    required this.resumo,
    this.justificativa,
  });

  final String id;
  final String dataHoraIso;
  final int autorId;
  final String autorNome;
  final String autorEmail;
  final String acao;
  final String entidadeTipo;
  final String entidadeId;
  final String resumo;
  final String? justificativa;

  String get dataHoraFormatada {
    final DateTime? parsed = DateTime.tryParse(dataHoraIso);
    if (parsed == null) return dataHoraIso;
    final DateTime local = parsed.toLocal();
    final String d = local.day.toString().padLeft(2, '0');
    final String m = local.month.toString().padLeft(2, '0');
    final String y = local.year.toString();
    final String h = local.hour.toString().padLeft(2, '0');
    final String min = local.minute.toString().padLeft(2, '0');
    return '$d/$m/$y $h:$min';
  }

  factory RegistroAuditoria.fromJson(Map<String, dynamic> json) {
    return RegistroAuditoria(
      id: json['id']?.toString() ?? '',
      dataHoraIso:
          json['data_hora_iso']?.toString() ??
          DateTime.now().toIso8601String(),
      autorId: _parseInt(json['autor_id']),
      autorNome: SegurancaValidators.sanitizarLinhaUnica(
        json['autor_nome']?.toString() ?? '',
      ),
      autorEmail: SegurancaValidators.normalizarEmail(
        json['autor_email']?.toString() ?? '',
      ),
      acao: json['acao']?.toString() ?? '',
      entidadeTipo: json['entidade_tipo']?.toString() ?? 'SISTEMA',
      entidadeId: json['entidade_id']?.toString() ?? '',
      resumo: SegurancaValidators.sanitizarDescricaoOcorrencia(
        json['resumo']?.toString() ?? '',
      ),
      justificativa: json['justificativa']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'data_hora_iso': dataHoraIso,
      'autor_id': autorId,
      'autor_nome': autorNome,
      'autor_email': autorEmail,
      'acao': acao,
      'entidade_tipo': entidadeTipo,
      'entidade_id': entidadeId,
      'resumo': resumo,
      'justificativa': justificativa,
    };
  }
}

class ConfiguracoesSistemaAdmin {
  const ConfiguracoesSistemaAdmin({
    this.notificacoesNovasOcorrencias = true,
    this.notificacoesAltoRisco = true,
    this.modoManutencao = false,
    this.mensagemManutencao =
        'O EcoMapeia está passando por manutenção programada. Voltaremos em breve.',
    this.limiteCaracteresDescricao = 255,
    this.intervaloAtualizacaoSegundos = 60,
    this.raioMonitoramentoKm = 10,
  });

  final bool notificacoesNovasOcorrencias;
  final bool notificacoesAltoRisco;
  final bool modoManutencao;
  final String mensagemManutencao;
  final int limiteCaracteresDescricao;
  final int intervaloAtualizacaoSegundos;
  final int raioMonitoramentoKm;

  // Políticas de segurança inegociáveis (OWASP MASVS / LGPD / AGENTS.md)
  bool get exigirJustificativaInvalidacao => true;
  bool get bloqueioFakeGpsAtivo => true;
  bool get exigirSenhaForte => true;
  bool get auditoriaAtiva => true;

  ConfiguracoesSistemaAdmin copyWith({
    bool? notificacoesNovasOcorrencias,
    bool? notificacoesAltoRisco,
    bool? modoManutencao,
    String? mensagemManutencao,
    int? limiteCaracteresDescricao,
    int? intervaloAtualizacaoSegundos,
    int? raioMonitoramentoKm,
  }) {
    return ConfiguracoesSistemaAdmin(
      notificacoesNovasOcorrencias:
          notificacoesNovasOcorrencias ?? this.notificacoesNovasOcorrencias,
      notificacoesAltoRisco:
          notificacoesAltoRisco ?? this.notificacoesAltoRisco,
      modoManutencao: modoManutencao ?? this.modoManutencao,
      mensagemManutencao: mensagemManutencao ?? this.mensagemManutencao,
      limiteCaracteresDescricao: (limiteCaracteresDescricao ??
              this.limiteCaracteresDescricao)
          .clamp(100, 255),
      intervaloAtualizacaoSegundos: (intervaloAtualizacaoSegundos ??
              this.intervaloAtualizacaoSegundos)
          .clamp(15, 300),
      raioMonitoramentoKm:
          (raioMonitoramentoKm ?? this.raioMonitoramentoKm).clamp(1, 50),
    );
  }

  factory ConfiguracoesSistemaAdmin.fromJson(Map<String, dynamic> json) {
    return ConfiguracoesSistemaAdmin(
      notificacoesNovasOcorrencias:
          json['notificacoes_novas_ocorrencias'] != false,
      notificacoesAltoRisco: json['notificacoes_alto_risco'] != false,
      modoManutencao: json['modo_manutencao'] == true,
      mensagemManutencao:
          SegurancaValidators.sanitizarDescricaoOcorrencia(
            json['mensagem_manutencao']?.toString() ?? '',
          ).isEmpty
          ? 'O EcoMapeia está passando por manutenção programada. Voltaremos em breve.'
          : SegurancaValidators.sanitizarDescricaoOcorrencia(
              json['mensagem_manutencao'].toString(),
            ),
      limiteCaracteresDescricao: _parseInt(
        json['limite_caracteres_descricao'],
        fallback: 255,
      ).clamp(100, 255),
      intervaloAtualizacaoSegundos: _parseInt(
        json['intervalo_atualizacao_segundos'],
        fallback: 60,
      ).clamp(15, 300),
      raioMonitoramentoKm: _parseInt(
        json['raio_monitoramento_km'],
        fallback: 10,
      ).clamp(1, 50),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'notificacoes_novas_ocorrencias': notificacoesNovasOcorrencias,
      'notificacoes_alto_risco': notificacoesAltoRisco,
      'modo_manutencao': modoManutencao,
      'mensagem_manutencao': mensagemManutencao,
      'limite_caracteres_descricao': limiteCaracteresDescricao,
      'intervalo_atualizacao_segundos': intervaloAtualizacaoSegundos,
      'raio_monitoramento_km': raioMonitoramentoKm,
    };
  }
}

class OcorrenciaSobreposicaoAdmin {
  const OcorrenciaSobreposicaoAdmin({
    required this.idOcorrencia,
    this.statusColeta,
    this.excluida = false,
    this.justificativaInvalidacao,
    this.atualizadaEmIso,
    this.atualizadaPor,
  });

  final int idOcorrencia;
  final String? statusColeta;
  final bool excluida;
  final String? justificativaInvalidacao;
  final String? atualizadaEmIso;
  final String? atualizadaPor;

  factory OcorrenciaSobreposicaoAdmin.fromJson(Map<String, dynamic> json) {
    return OcorrenciaSobreposicaoAdmin(
      idOcorrencia: _parseInt(json['id_ocorrencia']),
      statusColeta: json['status_coleta']?.toString(),
      excluida: json['excluida'] == true,
      justificativaInvalidacao: json['justificativa_invalidacao']?.toString(),
      atualizadaEmIso: json['atualizada_em_iso']?.toString(),
      atualizadaPor: json['atualizada_por']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id_ocorrencia': idOcorrencia,
      'status_coleta': statusColeta,
      'excluida': excluida,
      'justificativa_invalidacao': justificativaInvalidacao,
      'atualizada_em_iso': atualizadaEmIso,
      'atualizada_por': atualizadaPor,
    };
  }
}

class PontoEvolucaoAdmin {
  const PontoEvolucaoAdmin({required this.rotulo, required this.valor});

  final String rotulo;
  final int valor;
}

class ItemCategoriaRelatorio {
  const ItemCategoriaRelatorio({
    required this.codigo,
    required this.nome,
    required this.corValue,
    required this.quantidade,
    required this.percentual,
  });

  final String codigo;
  final String nome;
  final int corValue;
  final int quantidade;
  final double percentual;

  Color get cor => Color(corValue);
}

class ItemRegiaoRelatorio {
  const ItemRegiaoRelatorio({
    required this.regiao,
    required this.quantidade,
    required this.resolvidas,
  });

  final String regiao;
  final int quantidade;
  final int resolvidas;
}

class RelatorioMetricasAdmin {
  const RelatorioMetricasAdmin({
    required this.totalOcorrencias,
    required this.pendentes,
    required this.resolvidas,
    required this.invalidadas,
    required this.totalUsuarios,
    required this.usuariosAtivos,
    required this.novosUsuariosPeriodo,
    required this.taxaResolucaoPercentual,
    required this.evolucao,
    required this.categorias,
    required this.regioes,
  });

  final int totalOcorrencias;
  final int pendentes;
  final int resolvidas;
  final int invalidadas;
  final int totalUsuarios;
  final int usuariosAtivos;
  final int novosUsuariosPeriodo;
  final double taxaResolucaoPercentual;
  final List<PontoEvolucaoAdmin> evolucao;
  final List<ItemCategoriaRelatorio> categorias;
  final List<ItemRegiaoRelatorio> regioes;
}

int _parseInt(dynamic value, {int fallback = 0}) {
  if (value is int) return value;
  if (value is num && value.isFinite) return value.toInt();
  if (value is String) return int.tryParse(value.trim()) ?? fallback;
  return fallback;
}

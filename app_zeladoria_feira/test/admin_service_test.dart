import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app_zeladoria_feira/models/admin_models.dart';
import 'package:app_zeladoria_feira/models/ocorrencia_model.dart';
import 'package:app_zeladoria_feira/models/usuario_model.dart';
import 'package:app_zeladoria_feira/services/admin_service.dart';
import 'package:app_zeladoria_feira/services/auth_service.dart';

const UsuarioModel _adminAtor = UsuarioModel(
  idUsuario: 1,
  nome: 'João Nicolas Freitas',
  email: 'admin@ecomapeia.com.br',
  perfil: 'ADMIN',
);

const UsuarioModel _usuarioComum = UsuarioModel(
  idUsuario: 2,
  nome: 'Maria Silva',
  email: 'maria@email.com',
  perfil: 'USUARIO',
);

const List<OcorrenciaModel> _ocorrenciasExemplo = <OcorrenciaModel>[
  OcorrenciaModel(
    idOcorrencia: 101,
    latitude: -12.2564,
    longitude: -38.9560,
    categoriaResiduo: 'ENTULHO',
    descricao: 'Entulho acumulado na Av. Getúlio Vargas, Centro',
    dataHoraRegistro: '05/12/2026 10:00',
    statusColeta: 'PENDENTE',
    fotos: <String>[],
  ),
  OcorrenciaModel(
    idOcorrencia: 102,
    latitude: -12.2640,
    longitude: -38.9480,
    categoriaResiduo: 'BIOLOGICO',
    descricao: 'Seringas descartadas no bairro Kalilândia',
    dataHoraRegistro: '08/12/2026 14:30',
    statusColeta: 'PENDENTE',
    fotos: <String>[],
  ),
  OcorrenciaModel(
    idOcorrencia: 103,
    latitude: -12.2480,
    longitude: -38.9700,
    categoriaResiduo: 'ORGANICO',
    descricao: 'Sacos de lixo orgânico na Rua Marechal Deodoro',
    dataHoraRegistro: '10/12/2026 09:15',
    statusColeta: 'RESOLVIDA',
    fotos: <String>[],
  ),
];

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
  });

  group('Controle de permissoes (isAdmin)', () {
    test(
      'bloqueia visitante (null) e usuario comum em todas as mutacoes administrativas',
      () async {
        final AdminService service = AdminService();
        await service.inicializar(ocorrenciasApi: _ocorrenciasExemplo);

        for (final UsuarioModel? atorInvalido in <UsuarioModel?>[
          null,
          _usuarioComum,
        ]) {
          await expectLater(
            () => service.resolverOcorrencia(
              ator: atorInvalido,
              idOcorrencia: 101,
            ),
            throwsA(isA<AdminPermissionException>()),
          );
          await expectLater(
            () => service.invalidarOcorrencia(
              ator: atorInvalido,
              idOcorrencia: 101,
              justificativa: 'Foto sem evidência',
            ),
            throwsA(isA<AdminPermissionException>()),
          );
          await expectLater(
            () => service.excluirOcorrencia(
              ator: atorInvalido,
              idOcorrencia: 101,
            ),
            throwsA(isA<AdminPermissionException>()),
          );
          await expectLater(
            () => service.cadastrarUsuario(
              ator: atorInvalido,
              nome: 'Novo Usuário',
              email: 'novo@email.com',
              senha: 'Senha@2026',
              perfil: 'USUARIO',
              ativo: true,
            ),
            throwsA(isA<AdminPermissionException>()),
          );
          await expectLater(
            () => service.atualizarConfiguracoes(
              ator: atorInvalido,
              novasConfiguracoes: service.configuracoes.copyWith(
                modoManutencao: true,
              ),
            ),
            throwsA(isA<AdminPermissionException>()),
          );
        }
      },
    );
  });

  group('Moderacao de ocorrencias e auditoria', () {
    test(
      'resolve, invalida (exigindo justificativa nao vazia) e exclui ocorrencias com historico',
      () async {
        final AdminService service = AdminService();
        await service.inicializar(ocorrenciasApi: _ocorrenciasExemplo);

        // Justificativa em branco deve ser rejeitada (Review Focus #3)
        await expectLater(
          () => service.invalidarOcorrencia(
            ator: _adminAtor,
            idOcorrencia: 101,
            justificativa: '    ',
          ),
          throwsA(isA<AdminValidationException>()),
        );
        expect(service.historicoOcorrencia(101), isEmpty);

        // Resolver
        await service.resolverOcorrencia(
          ator: _adminAtor,
          idOcorrencia: 101,
          observacao: 'Equipe municipal recolheu o entulho.',
        );
        expect(
          service.ocorrencias
              .firstWhere((OcorrenciaModel o) => o.idOcorrencia == 101)
              .statusColeta,
          'RESOLVIDA',
        );

        // Invalidar com justificativa válida
        await service.invalidarOcorrencia(
          ator: _adminAtor,
          idOcorrencia: 102,
          justificativa: 'Denúncia duplicada e fora do perímetro informado.',
        );
        expect(
          service.ocorrencias
              .firstWhere((OcorrenciaModel o) => o.idOcorrencia == 102)
              .statusColeta,
          'INVALIDADA',
        );
        final List<RegistroAuditoria> hist102 = service.historicoOcorrencia(102);
        expect(hist102, hasLength(1));
        expect(
          hist102.first.justificativa,
          'Denúncia duplicada e fora do perímetro informado.',
        );
        expect(hist102.first.autorEmail, _adminAtor.email);

        // Excluir oculta tanto no painel quanto nas sobreposições públicas
        await service.excluirOcorrencia(
          ator: _adminAtor,
          idOcorrencia: 103,
          motivo: 'Conteúdo impróprio.',
        );
        expect(
          service.ocorrencias.any((OcorrenciaModel o) => o.idOcorrencia == 103),
          isFalse,
        );
        final List<OcorrenciaModel> publicas =
            service.aplicarSobreposicoesPublicas(_ocorrenciasExemplo);
        expect(publicas.any((OcorrenciaModel o) => o.idOcorrencia == 103), isFalse);
        expect(
          publicas
              .firstWhere((OcorrenciaModel o) => o.idOcorrencia == 101)
              .statusColeta,
          'RESOLVIDA',
        );
      },
    );
  });

  group('Gerenciamento de usuarios e protecoes', () {
    test(
      'cadastra, edita, sincroniza AuthService e impede autoexclusao ou remocao do ultimo admin',
      () async {
        final AuthService auth = AuthService(
          client: MockClient((_) async => http.Response('{}', 401)),
        );
        final AdminService service = AdminService(authService: auth);
        await service.inicializar(ocorrenciasApi: _ocorrenciasExemplo);

        // Não pode excluir a si mesmo nem desativar/rebaixar o único admin (Review Focus #1)
        final AdminUsuario adminPrincipal = service.usuarios.firstWhere(
          (AdminUsuario u) => u.email == AuthService.emailAdminPadrao,
        );
        await expectLater(
          () => service.excluirUsuario(
            ator: _adminAtor,
            idUsuario: adminPrincipal.id,
          ),
          throwsA(isA<AdminValidationException>()),
        );
        await expectLater(
          () => service.editarUsuario(
            ator: _adminAtor,
            idUsuario: adminPrincipal.id,
            nome: adminPrincipal.nome,
            email: adminPrincipal.email,
            perfil: 'USUARIO',
            ativo: true,
          ),
          throwsA(isA<AdminValidationException>()),
        );
        await expectLater(
          () => service.editarUsuario(
            ator: _adminAtor,
            idUsuario: adminPrincipal.id,
            nome: adminPrincipal.nome,
            email: adminPrincipal.email,
            perfil: 'ADMIN',
            ativo: false,
          ),
          throwsA(isA<AdminValidationException>()),
        );

        // Cadastra novo usuário e verifica login local funcionando
        final AdminUsuario criado = await service.cadastrarUsuario(
          ator: _adminAtor,
          nome: 'Fernanda Costa',
          email: 'fernanda@ecomapeia.com.br',
          senha: 'Fernanda@2026',
          perfil: 'MODERADOR',
          ativo: true,
        );
        expect(criado.perfil, 'MODERADOR');

        await auth.login(
          email: 'fernanda@ecomapeia.com.br',
          senha: 'Fernanda@2026',
        );
        expect(auth.isLoggedIn, isTrue);
        await auth.logout();

        // E-mail duplicado deve ser bloqueado
        await expectLater(
          () => service.cadastrarUsuario(
            ator: _adminAtor,
            nome: 'Outra Fernanda',
            email: 'fernanda@ecomapeia.com.br',
            senha: 'Fernanda@2026',
            perfil: 'USUARIO',
            ativo: true,
          ),
          throwsA(isA<AdminValidationException>()),
        );

        // Histórico de atividades registra criação
        expect(
          service.historicoUsuario(criado.id, criado.email),
          isNotEmpty,
        );

        // Exclusão de usuário comum/moderador funciona
        await service.excluirUsuario(ator: _adminAtor, idUsuario: criado.id);
        expect(
          service.usuarios.any((AdminUsuario u) => u.id == criado.id),
          isFalse,
        );
      },
    );
  });

  group('Gerenciamento de categorias, configuracoes e relatorios', () {
    test(
      'protege as 5 categorias NBR 10.004 e suporta CRUD de categoria customizada com fallback',
      () async {
        final AdminService service = AdminService();
        await service.inicializar(ocorrenciasApi: _ocorrenciasExemplo);

        expect(service.categorias, hasLength(5));

        // Não permite excluir categoria padrão do sistema
        await expectLater(
          () => service.removerCategoria(ator: _adminAtor, codigo: 'BIOLOGICO'),
          throwsA(isA<AdminValidationException>()),
        );

        // Cadastra categoria customizada
        final CategoriaResiduoEditavel custom = CategoriaResiduoEditavel(
          codigo: 'PODA_URBANA',
          nomeCurto: 'Podas',
          titulo: 'Podas e Galhos Urbanos',
          descricao: 'Restos de poda de árvores em vias públicas.',
          corValue: const Color(0xFF0D9488).toARGB32(),
          iconeCodePoint: Icons.park_rounded.codePoint,
          altoRisco: false,
          padraoSistema: false,
        );
        await service.salvarCategoria(
          ator: _adminAtor,
          categoria: custom,
          edicao: false,
        );
        expect(
          service.categorias.any(
            (CategoriaResiduoEditavel c) => c.codigo == 'PODA_URBANA',
          ),
          isTrue,
        );

        // Remove categoria customizada e garante fallback seguro (Review Focus #4)
        await service.removerCategoria(ator: _adminAtor, codigo: 'PODA_URBANA');
        final CategoriaResiduoEditavel fallback =
            service.obterCategoriaPorCodigo('PODA_URBANA');
        expect(fallback.codigo, 'PODA_URBANA');
      },
    );

    test(
      'mantem invariantes de seguranca travados ON, persiste configuracoes e gera metricas/regioes',
      () async {
        final AdminService service = AdminService();
        await service.inicializar(ocorrenciasApi: _ocorrenciasExemplo);

        await service.atualizarConfiguracoes(
          ator: _adminAtor,
          novasConfiguracoes: service.configuracoes.copyWith(
            modoManutencao: true,
            mensagemManutencao: 'Manutenção programada até 22h.',
            notificacoesNovasOcorrencias: false,
            raioMonitoramentoKm: 15,
            limiteCaracteresDescricao: 220,
          ),
        );

        expect(service.configuracoes.modoManutencao, isTrue);
        expect(service.configuracoes.bloqueioFakeGpsAtivo, isTrue);
        expect(service.configuracoes.exigirSenhaForte, isTrue);
        expect(service.configuracoes.exigirJustificativaInvalidacao, isTrue);
        expect(service.configuracoes.auditoriaAtiva, isTrue);

        final RelatorioMetricasAdmin metricas = service.gerarMetricas();
        expect(metricas.totalOcorrencias, 3);
        expect(metricas.pendentes, 2);
        expect(metricas.resolvidas, 1);
        expect(metricas.categorias, isNotEmpty);
        expect(metricas.regioes, isNotEmpty);

        // Restaura persistência em nova instância
        final AdminService recarregado = AdminService();
        await recarregado.inicializar(ocorrenciasApi: _ocorrenciasExemplo);
        expect(recarregado.configuracoes.modoManutencao, isTrue);
        expect(
          recarregado.configuracoes.mensagemManutencao,
          'Manutenção programada até 22h.',
        );
        expect(recarregado.auditoria, isNotEmpty);
      },
    );
  });
}

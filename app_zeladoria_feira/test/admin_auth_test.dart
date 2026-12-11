import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app_zeladoria_feira/models/usuario_model.dart';
import 'package:app_zeladoria_feira/services/auth_service.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
  });

  group('UsuarioModel perfil e status', () {
    test('reconhece perfil ADMIN via perfil, role, tipo_usuario e is_admin', () {
      final UsuarioModel porPerfil = UsuarioModel.fromJson(<String, dynamic>{
        'id_usuario': 1,
        'nome': 'João Admin',
        'email': 'joao@ecomapeia.com.br',
        'perfil': 'ADMIN',
      });
      final UsuarioModel porRole = UsuarioModel.fromJson(<String, dynamic>{
        'id_usuario': 2,
        'nome': 'Maria Admin',
        'email': 'maria@ecomapeia.com.br',
        'role': 'administrador',
      });
      final UsuarioModel porFlag = UsuarioModel.fromJson(<String, dynamic>{
        'id_usuario': 3,
        'nome': 'Carlos Admin',
        'email': 'carlos@ecomapeia.com.br',
        'is_admin': true,
      });
      final UsuarioModel comum = UsuarioModel.fromJson(<String, dynamic>{
        'id_usuario': 4,
        'nome': 'Ana Cidadã',
        'email': 'ana@feira.br',
      });

      expect(porPerfil.isAdmin, isTrue);
      expect(porPerfil.rotuloPerfil, 'Administrador');
      expect(porRole.isAdmin, isTrue);
      expect(porFlag.isAdmin, isTrue);
      expect(comum.isAdmin, isFalse);
      expect(comum.perfil, 'USUARIO');
      expect(comum.ativo, isTrue);
      expect(comum.rotuloPerfil, 'Usuário Comum');
    });
  });

  group('AuthService login admin hibrido e credenciais locais seguras', () {
    test(
      'autentica conta admin local padrao quando API falha e persiste apenas em FlutterSecureStorage',
      () async {
        final MockClient apiOffline = MockClient((_) async {
          return http.Response('{"detail":"Não encontrado"}', 401);
        });
        const FlutterSecureStorage storage = FlutterSecureStorage();
        final AuthService auth = AuthService(
          client: apiOffline,
          secureStorage: storage,
        );

        await auth.login(
          email: AuthService.emailAdminPadrao,
          senha: AuthService.senhaAdminPadrao,
        );

        expect(auth.isLoggedIn, isTrue);
        expect(auth.isAdmin, isTrue);
        expect(auth.isSessaoLocal, isTrue);
        expect(auth.usuario?.email, AuthService.emailAdminPadrao);
        expect(await storage.read(key: 'perfil'), 'ADMIN');

        final SharedPreferences prefs = await SharedPreferences.getInstance();
        expect(prefs.getString('access_token'), isNull);
        expect(prefs.getString('local_users_credentials_v1'), isNull);

        // Recarrega sessão persistida sem derrubar por /auth/me
        final AuthService authRecarregado = AuthService(
          client: apiOffline,
          secureStorage: storage,
        );
        await authRecarregado.carregarSessao(validarNoServidor: true);
        expect(authRecarregado.isLoggedIn, isTrue);
        expect(authRecarregado.isAdmin, isTrue);
        expect(authRecarregado.isSessaoLocal, isTrue);
      },
    );

    test(
      'reconhece perfil ADMIN vindo do backend HTTP 200 com isSessaoLocal false',
      () async {
        final MockClient apiAdmin = MockClient((_) async {
          return http.Response.bytes(
            utf8.encode(
              jsonEncode(<String, dynamic>{
                'access_token': 'jwt_real_admin_123',
                'usuario': <String, dynamic>{
                  'id_usuario': 99,
                  'nome': 'Gestor Municipal',
                  'email': 'gestor@feira.ba.gov.br',
                  'perfil': 'ADMIN',
                  'ativo': true,
                },
              }),
            ),
            200,
          );
        });

        final AuthService auth = AuthService(client: apiAdmin);
        await auth.login(
          email: 'gestor@feira.ba.gov.br',
          senha: 'Password@123',
        );

        expect(auth.isLoggedIn, isTrue);
        expect(auth.isAdmin, isTrue);
        expect(auth.isSessaoLocal, isFalse);

        // Alterar senha em sessão JWT real informa necessidade de endpoint no servidor
        await expectLater(
          () => auth.alterarSenhaAdmin(
            senhaAtual: 'Password@123',
            novaSenha: 'NovaSenha@2026',
          ),
          throwsA(
            isA<AuthApiException>().having(
              (AuthApiException e) => e.mensagem,
              'mensagem',
              contains('servidor'),
            ),
          ),
        );
      },
    );

    test(
      'sincroniza usuario local, promove a admin e bloqueia login de conta desativada mesmo com API 200',
      () async {
        final MockClient api200 = MockClient((_) async {
          return http.Response.bytes(
            utf8.encode(
              jsonEncode(<String, dynamic>{
                'access_token': 'jwt_remoto_usuario',
                'usuario': <String, dynamic>{
                  'id_usuario': 50,
                  'nome': 'Carlos Souza',
                  'email': 'carlos@ecomapeia.com.br',
                },
              }),
            ),
            200,
          );
        });
        final MockClient api401 = MockClient(
          (_) async => http.Response('{"detail":"Credenciais inválidas"}', 401),
        );

        final AuthService authGerenciador = AuthService(client: api401);
        await authGerenciador.sincronizarCredencialLocal(
          idUsuario: 50,
          nome: 'Carlos Souza',
          email: 'carlos@ecomapeia.com.br',
          perfil: 'ADMIN',
          ativo: true,
          senhaPlaintext: 'Carlos@2026',
        );

        // Login local funciona com a senha forte criada
        final AuthService authLoginLocal = AuthService(client: api401);
        await authLoginLocal.login(
          email: 'carlos@ecomapeia.com.br',
          senha: 'Carlos@2026',
        );
        expect(authLoginLocal.isLoggedIn, isTrue);
        expect(authLoginLocal.isAdmin, isTrue);

        // Desativa a conta -> deve bloquear login mesmo se API retornar 200
        await authGerenciador.sincronizarCredencialLocal(
          idUsuario: 50,
          nome: 'Carlos Souza',
          email: 'carlos@ecomapeia.com.br',
          perfil: 'ADMIN',
          ativo: false,
        );

        final AuthService authBloqueado = AuthService(client: api200);
        await expectLater(
          () => authBloqueado.login(
            email: 'carlos@ecomapeia.com.br',
            senha: 'Carlos@2026',
          ),
          throwsA(
            isA<AuthApiException>().having(
              (AuthApiException e) => e.statusCode,
              'statusCode',
              403,
            ),
          ),
        );
        expect(authBloqueado.isLoggedIn, isFalse);
      },
    );

    test(
      'atualiza perfil e senha do admin local validando senha atual e forca da nova senha',
      () async {
        final MockClient apiOffline = MockClient(
          (_) async => http.Response('{"detail":"offline"}', 401),
        );
        final AuthService auth = AuthService(client: apiOffline);
        await auth.login(
          email: AuthService.emailAdminPadrao,
          senha: AuthService.senhaAdminPadrao,
        );

        await auth.atualizarDadosPerfilLocal(
          nome: 'João Nicolas Freitas',
          email: 'joao.admin@ecomapeia.com.br',
        );
        expect(auth.usuario?.nome, 'João Nicolas Freitas');
        expect(auth.usuario?.email, 'joao.admin@ecomapeia.com.br');

        // Senha atual errada falha
        await expectLater(
          () => auth.alterarSenhaAdmin(
            senhaAtual: 'Errada@123',
            novaSenha: 'NovaForte@2026',
          ),
          throwsA(isA<AuthApiException>()),
        );

        // Nova senha fraca falha
        await expectLater(
          () => auth.alterarSenhaAdmin(
            senhaAtual: AuthService.senhaAdminPadrao,
            novaSenha: 'fraca',
          ),
          throwsA(isA<AuthApiException>()),
        );

        // Troca válida funciona e permite novo login com a nova senha
        await auth.alterarSenhaAdmin(
          senhaAtual: AuthService.senhaAdminPadrao,
          novaSenha: 'NovaForte@2026',
        );
        await auth.logout();

        await auth.login(
          email: 'joao.admin@ecomapeia.com.br',
          senha: 'NovaForte@2026',
        );
        expect(auth.isLoggedIn, isTrue);
        expect(auth.isAdmin, isTrue);
      },
    );
  });
}

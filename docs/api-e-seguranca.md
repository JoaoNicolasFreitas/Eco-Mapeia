# Integração de API REST e Segurança (OWASP MASVS & LGPD)

Este documento consolida o contrato HTTP consumido pelo aplicativo e os controles obrigatórios de segurança e privacidade.

## Contrato da API REST (AWS EC2 + Amazon S3)

Configuração centralizada em `app_zeladoria_feira/lib/config/api_config.dart`:

- **Base URL:** `http://18.217.178.170:8000`
- **Timeout padrão:** `20 segundos`
- **Decodificação obrigatória:** `utf8.decode(response.bodyBytes)` para preservar acentuação em português.

| Método | Endpoint | Autenticação | Uso no Aplicativo |
| :--- | :--- | :--- | :--- |
| `POST` | `/auth/cadastro` | Pública | Cadastro enxuto (nome, e-mail, senha forte) |
| `POST` | `/auth/login` | Pública | Autenticação e obtenção de JWT Bearer |
| `GET` | `/auth/me` | `Bearer <jwt>` | Sincronização silenciosa de sessão na inicialização |
| `GET` | `/ocorrencias` | Opcional (`Bearer`) | Lista pública de focos (com `meu_voto` quando autenticado) |
| `GET` | `/ocorrencias/minhas` | `Bearer <jwt>` | Histórico pessoal (Conta e aba Histórico → Minhas) |
| `POST` | `/ocorrencias` | `Bearer <jwt>` | Registro de denúncia (`multipart/form-data` com foto para S3) |
| `POST` | `/ocorrencias/{id}/validacao` | `Bearer <jwt>` | Validação comunitária (`lixo_presente: bool`) |

### Tratamento Obrigatório de Respostas HTTP

- **`HTTP 401` (Sessão expirada/inválida):** limpar imediatamente o `FlutterSecureStorage`, zerar estado sensível em memória (`_posicaoUsuario`, `_minhasOcorrencias`, `meuVoto`), recarregar ocorrências públicas e oferecer reautenticação.
- **`HTTP 409` (Conflito em validação):** bloquear nova votação e informar que o usuário já validou aquela ocorrência.
- **`HTTP >= 500`:** mascarar detalhes técnicos (SQL, stack traces, exceções internas) via `SegurancaValidators` antes de exibir mensagem ao usuário.

## Controles de Segurança (OWASP MASVS)

| Controle | Implementação no Código |
| :--- | :--- |
| **Armazenamento Criptografado (`MASVS-STORAGE`)** | Sessão JWT, perfil de acesso e credenciais locais administrativas/usuários (hash SHA-256 com salt em `local_users_credentials_v1`) são persistidos exclusivamente em `FlutterSecureStorage` (Android Keystore AES-GCM) em `AuthService`, com expurgo automático de chaves legadas em texto puro. `SharedPreferences` armazena apenas preferências e dados administrativos não sensíveis (`onboarding_visto_v1`, `pref_notificacoes_v1`, `pref_uso_localizacao_v1`, `admin_*_v1`). |
| **Controle de Acesso e Auditoria Administrativa** | Todas as mutações em `AdminService` verificam estritamente `ator != null && ator.isAdmin` (lançando `AdminPermissionException`), registram autor/e-mail/data-hora/justificativa em `RegistroAuditoria`, exigem justificativa obrigatória para invalidação, bloqueiam autoexclusão ou desativação do último administrador ativo e impedem login de contas desativadas (`ativo == false`). |
| **Hardening Android** | `android:allowBackup="false"` e `android:fullBackupContent="false"` em `AndroidManifest.xml`. |
| **Integridade Geográfica (Anti-Fake GPS)** | `SegurancaValidators.validarPosicaoGps` bloqueia `position.isMocked == true`, coordenadas `(0.0, 0.0)` e valores fora da faixa `[-90..90] / [-180..180]`. |
| **Integridade de Upload** | `SegurancaValidators` valida existência física, tamanho `> 0 B` e `<= 5 MB`, extensões permitidas (`.jpg`, `.jpeg`, `.png`, `.webp`), whitelist de categorias e limite de 255 caracteres na descrição. |
| **Validação de Entrada e Campos Sensíveis** | Limites estritos para nome (`3–120`), e-mail (`<= 180`, normalizado em minúsculas), senha (`<= 128`) com `obscureText: true`, `enableSuggestions: false` e `autocorrect: false`. |
| **Links e Imagens Externas** | Whitelist estrita para esquemas `tel:` e `mailto:` no `url_launcher` e validação de URLs remotas (`urlImagemRemotaSegura`) antes de renderizar fotos S3. |
| **Concorrência / Double-Tap** | Guardas booleanas (`_processandoAcao`, `_concluindo`, `dialogFechado`) previnem envios duplicados, múltiplos modais ou pops indevidos. |

## Nota sobre Execução Web (Chrome)

- O app foi projetado primariamente para **Android**; arquivos em `services/` e `utils/seguranca_validators.dart` importam `dart:io` (ex.: validação física de `File` no upload de fotos).
- No Chrome Web, a exploração visual (onboarding, 4 abas, mapa, busca, histórico, configurações e telas auxiliares) funciona normalmente; uploads nativos de arquivo e requisições diretas à API EC2 dependem de suporte web/CORS do servidor.

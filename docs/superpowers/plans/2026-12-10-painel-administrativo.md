# Painel Administrativo do EcoMapeia 1.0 — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Construir o Painel Administrativo completo do EcoMapeia 1.0 (8 módulos, exportação PDF, gráficos próprios, auditoria e gestão de usuários integrada ao login local), ativado automaticamente quando uma conta administradora autentica no aplicativo.

**Architecture:** Shell administrativo isolado (`AdminShellScreen` com 4 abas: `Início`, `Mapa`, `Relatórios`, `Admin`) montado automaticamente pelo `EcoMapeiaShellScreen` quando `authService.isLoggedIn && authService.isAdmin`. Toda mutação administrativa passa por um `AdminService` (`ChangeNotifier`) com guarda estrita `isAdmin`, persistência local híbrida (`SharedPreferences` para dados não sensíveis, `FlutterSecureStorage` com hash SHA-256 para sessão e credenciais locais) e trilha automática de auditoria.

**Tech Stack:** Flutter/Dart (`^3.13.0`), `material_ui`, `flutter_map`, `flutter_secure_storage`, `shared_preferences`, `crypto`, `pdf`, `printing`, `CustomPainter`.

**Spec:** [`docs/superpowers/specs/2026-12-10-painel-administrativo-design.md`](../specs/2026-12-10-painel-administrativo-design.md)

## Global Constraints

- Preservar 100% dos testes existentes (`security_test.dart`, `eco_mapeia_shell_test.dart`, `widget_test.dart`, etc.) e o Modo Visitante + regra anti-viés no fluxo cidadão.
- Nunca gravar JWT ou senha/credencial em `SharedPreferences`; toda sessão e credencial local fica exclusivamente em `FlutterSecureStorage` (OWASP MASVS-STORAGE).
- Todas as mutações em `AdminService` exigem `ator != null && ator.isAdmin` (lançam `AdminPermissionException` caso contrário) e registram `RegistroAuditoria`.
- Invalidação de ocorrência exige justificativa não vazia; as 5 categorias oficiais NBR 10.004 (`padraoSistema == true`) têm `codigo` imutável e não podem ser excluídas.
- Políticas de segurança (`bloqueioFakeGpsAtivo`, `exigirSenhaForte`, `exigirJustificativaInvalidacao`, `auditoriaAtiva`) permanecem sempre ativas/protegidas; apenas notificações, parâmetros operacionais e `modoManutencao` são mutáveis.
- Zero `RenderFlex overflow` em `320×568` com `textScaler: 1.5` e no frame desktop `1280×800`; compatível com Android, Chrome Web e `flutter test` (sem chamadas `dart:io` desprotegidas).
- Vocabulário ativo em português claro (sentence case; evitar ALL-CAPS em rótulos de UI).

## Review Focus

1. **Bloqueio do último administrador ativo / autoexclusão:** impedir que o administrador logado exclua a própria conta, desative a própria conta ou rebaixe o último `ADMIN` ativo do sistema (testado na Task 2).
2. **Conta desativada tentando logar (mesmo se a API retornar 200 ou offline):** `AuthService.login()` deve rejeitar e-mail marcado como `ativo == false` no diretório local antes de abrir sessão (testado na Task 1).
3. **Justificativa em branco / apenas espaços ao invalidar ocorrência:** `AdminService.invalidarOcorrencia()` deve rejeitar strings vazias ou só com espaços e não gravar alteração nem auditoria parcial (testado na Task 2).
4. **Remoção de categoria customizada ainda referenciada por ocorrências:** `AdminService` e `AdminCharts` / `AdminGestaoTab` devem renderizar fallback seguro sem crash e manter soma percentual coerente (testado nas Tasks 2 e 3).
5. **Layout compacto `320×568` com `TextScaler.linear(1.5)` e troca rápida de sessão (Admin → Logout → Cidadão):** nenhuma tela administrativa pode estourar largura/altura, e após logout nenhum estado/widget admin pode permanecer acessível (testado na Task 6).

---

### Task 1: Perfil de Acesso e Credenciais Locais Criptografadas (`UsuarioModel` & `AuthService`)

**Files:**
- Modify: `app_zeladoria_feira/pubspec.yaml` (adicionar `crypto: ^3.0.6`, `pdf: ^3.11.3`, `printing: ^5.14.2`)
- Modify: `app_zeladoria_feira/lib/models/usuario_model.dart`
- Modify: `app_zeladoria_feira/lib/services/auth_service.dart`
- Test: `app_zeladoria_feira/test/admin_auth_test.dart`

**Interfaces:**
- Consumes: `SegurancaValidators` (`lib/utils/seguranca_validators.dart`), `FlutterSecureStorage`, `ApiConfig`.
- Produces:
  - `UsuarioModel`: construtor retrocompatível com `String perfil = 'USUARIO'`, `bool ativo = true`; getters `bool get isAdmin`, `String get rotuloPerfil`; método `UsuarioModel copyWith(...)`.
  - `AuthService`:
    - `static const String emailAdminPadrao = 'admin@ecomapeia.com.br'`
    - `static const String senhaAdminPadrao = 'Admin@2026'`
    - `bool get isAdmin`
    - `bool get isSessaoLocal`
    - `Future<void> sincronizarCredencialLocal({required int idUsuario, required String nome, required String email, required String perfil, required bool ativo, String? senhaPlaintext, String? emailAnterior})`
    - `Future<void> removerCredencialLocal(String email)`
    - `Future<void> atualizarDadosPerfilLocal({required String nome, required String email})`
    - `Future<void> alterarSenhaAdmin({required String senhaAtual, required String novaSenha})`

- [ ] **Step 1: Atualizar `pubspec.yaml` e rodar `flutter pub get`**

Adicionar em `dependencies:` de `app_zeladoria_feira/pubspec.yaml`:
- `crypto: ^3.0.6`
- `pdf: ^3.11.3`
- `printing: ^5.14.2`

Run: `cd app_zeladoria_feira; flutter pub get`
Expected: resolução limpa com exit code 0.

- [ ] **Step 2: Escrever testes que falham em `app_zeladoria_feira/test/admin_auth_test.dart`**

```dart
// Casos obrigatórios:
// 1. UsuarioModel.fromJson reconhece perfil 'ADMIN', role 'administrador' e is_admin: true; default é 'USUARIO' e ativo: true.
// 2. AuthService.login aceita credencial admin local padrão ('admin@ecomapeia.com.br' / 'Admin@2026') quando API falha/401, persiste perfil no FlutterSecureStorage (nunca em SharedPreferences) e seta isAdmin == true e isSessaoLocal == true.
// 3. AuthService.login reconhece perfil 'ADMIN' retornado via HTTP 200 da API EC2 com isSessaoLocal == false.
// 4. AuthService.sincronizarCredencialLocal cria usuário local, permite login com senha forte, promove a ADMIN e bloqueia login quando ativo == false (Review Focus #2).
// 5. AuthService.atualizarDadosPerfilLocal e alterarSenhaAdmin atualizam dados/hash no FlutterSecureStorage e bloqueiam senha fraca ou senha atual incorreta.
// 6. AuthService.alterarSenhaAdmin lança AuthApiException explicativa em sessão JWT real (isSessaoLocal == false).
```

- [ ] **Step 3: Rodar o teste para confirmar falha inicial**

Run: `cd app_zeladoria_feira; flutter test test/admin_auth_test.dart`
Expected: FAIL (novos campos/métodos ainda não existem).

- [ ] **Step 4: Implementar `UsuarioModel` e `AuthService`**

- Em `lib/models/usuario_model.dart`:
  - Adicionar `this.perfil = 'USUARIO'` e `this.ativo = true`, mantendo todos os parâmetros existentes intactos.
  - Em `fromJson`: ler `perfil` a partir de `json['perfil'] ?? json['role'] ?? json['tipo_usuario'] ?? json['nivel_acesso']`, ou `'ADMIN'` se `json['is_admin'] == true`; normalizar em maiúsculas (`'ADMINISTRADOR'` → `'ADMIN'`, `'MODERADOR'` → `'MODERADOR'`, demais → `'USUARIO'`). Ler `ativo` (`json['ativo'] ?? true`).
  - Implementar `isAdmin`, `rotuloPerfil` (`'Administrador'`, `'Moderador'`, `'Usuário Comum'`) e `copyWith`.
- Em `lib/services/auth_service.dart`:
  - Persistir `_keyPerfil = 'perfil'` e `_keyAtivo = 'ativo'` no `FlutterSecureStorage` (e remover em `logout()` e `_limparResiduosTextoPuroLegado()`).
  - Armazenar credenciais locais em `FlutterSecureStorage` sob `_keyCredenciaisLocais = 'local_users_credentials_v1'` (mapa e-mail normalizado → `{id_usuario, nome, email, perfil, ativo, salt, senha_hash}` com SHA-256 via `package:crypto`). Garantir semente da conta admin padrão (`admin@ecomapeia.com.br` / `Admin@2026`) na primeira leitura caso ainda não exista nenhuma conta admin local configurada.
  - Em `login()`: antes de efetivar sessão, verificar se existe registro local com `ativo == false` (lançar `AuthApiException('Esta conta está desativada. Contate um administrador.', statusCode: 403)`). Tentar API REST primeiro; se a API retornar 200, mesclar eventual perfil local mais recente; se a API retornar erro 401/404 ou falhar por rede/timeout e existir credencial local correspondente com senha válida e `ativo == true`, abrir sessão local com token `'local_admin_<id>'` (se admin) ou `'local_user_<id>'`.
  - Em `atualizarPerfil()`: retornar silenciosamente se `isSessaoLocal == true` (evita 401 indevido no `/auth/me`).
  - Implementar `sincronizarCredencialLocal`, `removerCredencialLocal`, `atualizarDadosPerfilLocal` e `alterarSenhaAdmin`.

- [ ] **Step 5: Rodar testes novos e de segurança**

Run: `cd app_zeladoria_feira; flutter test test/admin_auth_test.dart test/security_test.dart`
Expected: PASS (0 falhas).

- [ ] **Step 6: Commit**

```powershell
git add app_zeladoria_feira/pubspec.yaml app_zeladoria_feira/pubspec.lock app_zeladoria_feira/lib/models/usuario_model.dart app_zeladoria_feira/lib/services/auth_service.dart app_zeladoria_feira/test/admin_auth_test.dart
git commit -m "feat(auth): suportar perfil admin e credenciais locais criptografadas"
```

---

### Task 2: Modelos e Serviço Administrativo Híbrido (`AdminModels` & `AdminService`)

**Files:**
- Create: `app_zeladoria_feira/lib/models/admin_models.dart`
- Create: `app_zeladoria_feira/lib/services/admin_service.dart`
- Test: `app_zeladoria_feira/test/admin_service_test.dart`

**Interfaces:**
- Consumes: `UsuarioModel`, `OcorrenciaModel`, `CategoriasResiduos`, `AuthService`, `SegurancaValidators`, `SharedPreferences`.
- Produces:
  - `AdminPermissionException implements Exception`
  - `AdminValidationException implements Exception`
  - `AdminUsuario`, `CategoriaResiduoEditavel`, `RegistroAuditoria`, `ConfiguracoesSistemaAdmin`, `OcorrenciaSobreposicaoAdmin`, `PontoEvolucaoAdmin`, `ItemCategoriaRelatorio`, `ItemRegiaoRelatorio`, `RelatorioMetricasAdmin`
  - `AdminService extends ChangeNotifier`:
    - `Future<void> inicializar({List<OcorrenciaModel> ocorrenciasApi = const []})`
    - `void sincronizarOcorrenciasApi(List<OcorrenciaModel> ocorrenciasApi)`
    - `List<OcorrenciaModel> aplicarSobreposicoesPublicas(List<OcorrenciaModel> ocorrenciasApi)`
    - `List<OcorrenciaModel> get ocorrencias` (excluindo removidas, aplicando status/sobrescritas; usa semente ilustrativa apenas se API vazia e sem itens)
    - `List<AdminUsuario> get usuarios`
    - `List<CategoriaResiduoEditavel> get categorias`
    - `List<RegistroAuditoria> get auditoria`
    - `ConfiguracoesSistemaAdmin get configuracoes`
    - `Future<void> resolverOcorrencia({required UsuarioModel? ator, required int idOcorrencia, String? observacao})`
    - `Future<void> invalidarOcorrencia({required UsuarioModel? ator, required int idOcorrencia, required String justificativa})`
    - `Future<void> excluirOcorrencia({required UsuarioModel? ator, required int idOcorrencia, String? motivo})`
    - `Future<AdminUsuario> cadastrarUsuario({required UsuarioModel? ator, required String nome, required String email, required String senha, required String perfil, required bool ativo, int corAvatar})`
    - `Future<AdminUsuario> editarUsuario({required UsuarioModel? ator, required int idUsuario, required String nome, required String email, required String perfil, required bool ativo, String? novaSenha, int? corAvatar})`
    - `Future<void> excluirUsuario({required UsuarioModel? ator, required int idUsuario})`
    - `Future<CategoriaResiduoEditavel> salvarCategoria({required UsuarioModel? ator, required CategoriaResiduoEditavel categoria, required bool edicao})`
    - `Future<void> removerCategoria({required UsuarioModel? ator, required String codigo})`
    - `Future<void> atualizarConfiguracoes({required UsuarioModel? ator, required ConfiguracoesSistemaAdmin novasConfiguracoes})`
    - `Future<void> registrarEventoPerfil({required UsuarioModel? ator, required String acao, required String resumo})`
    - `List<RegistroAuditoria> historicoOcorrencia(int idOcorrencia)`
    - `List<RegistroAuditoria> historicoUsuario(int idUsuario, String email)`
    - `RelatorioMetricasAdmin gerarMetricas({DateTime? inicio, DateTime? fim})`
    - `CategoriaResiduoEditavel obterCategoriaPorCodigo(String codigo)`

- [ ] **Step 1: Escrever testes que falham em `app_zeladoria_feira/test/admin_service_test.dart`**

```dart
// Casos obrigatórios:
// 1. Bloqueio de permissão: visitante (null) e usuário comum ('USUARIO') recebem AdminPermissionException em todas as mutações (resolver, invalidar, excluir, CRUD usuário/categoria, config).
// 2. Moderação de ocorrências: resolver muda status para 'RESOLVIDA' e grava auditoria; invalidar exige justificativa não vazia (Review Focus #3 — rejeita '   ') e grava justificativa na auditoria; excluir oculta da lista e de aplicarSobreposicoesPublicas e grava auditoria.
// 3. Gestão de usuários: cadastrar valida nome/e-mail/senha forte, sincroniza AuthService e impede e-mail duplicado; editar altera perfil/status; excluir bloqueia autoexclusão e desativação/rebaixamento do último admin ativo (Review Focus #1).
// 4. Gestão de categorias: inicializa com as 5 NBR 10.004 (padraoSistema == true), impede excluir categoria padrão ou alterar seu codigo; cria/edita/remove categoria customizada mantendo fallback seguro em obterCategoriaPorCodigo e gerarMetricas (Review Focus #4).
// 5. Configurações do sistema: persiste modoManutencao, notificações e parâmetros (limiteCaracteresDescricao 100..255, raioMonitoramentoKm), mantendo sempre true os 4 invariantes de segurança mesmo se passados false.
// 6. Relatórios e persistência: gerarMetricas calcula totais, pendentes, resolvidas, invalidadas, percentuais por categoria, série temporal e agrupamento por região; recarregar nova instância de AdminService restaura tudo do SharedPreferences.
```

- [ ] **Step 2: Rodar o teste para confirmar falha inicial**

Run: `cd app_zeladoria_feira; flutter test test/admin_service_test.dart`
Expected: FAIL (arquivos ainda não criados).

- [ ] **Step 3: Implementar `lib/models/admin_models.dart` e `lib/services/admin_service.dart`**

- Definir modelos imutáveis com `fromJson`/`toJson`/`copyWith` e sanitização via `SegurancaValidators`.
- Em `ConfiguracoesSistemaAdmin`, garantir que `bloqueioFakeGpsAtivo`, `exigirSenhaForte`, `exigirJustificativaInvalidacao` e `auditoriaAtiva` retornem sempre `true` no construtor/fromJson.
- Em `AdminService`, persistir cada bloco em `SharedPreferences` (`admin_usuarios_v1`, `admin_categorias_v1`, `admin_config_v1`, `admin_ocorrencias_overlay_v1`, `admin_auditoria_v1`), vincular opcionalmente `AuthService?` para sincronizar credenciais locais ao criar/editar/excluir usuários, e calcular métricas/regiões determinísticas (extraindo bairro/avenida da descrição ou quadrante de Feira de Santana).

- [ ] **Step 4: Rodar testes para confirmar aprovação**

Run: `cd app_zeladoria_feira; flutter test test/admin_service_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```powershell
git add app_zeladoria_feira/lib/models/admin_models.dart app_zeladoria_feira/lib/services/admin_service.dart app_zeladoria_feira/test/admin_service_test.dart
git commit -m "feat(admin): criar modelos e servico administrativo hibrido com auditoria"
```

---

### Task 3: Exportação de Relatório em PDF e Gráficos CustomPainter (`AdminPdfService` & `AdminCharts`)

**Files:**
- Create: `app_zeladoria_feira/lib/services/admin_pdf_service.dart`
- Create: `app_zeladoria_feira/lib/widgets/admin/admin_charts.dart`
- Test: `app_zeladoria_feira/test/admin_pdf_and_charts_test.dart`

**Interfaces:**
- Consumes: `RelatorioMetricasAdmin`, `OcorrenciaModel`, `UsuarioModel`, `EcoThemeTokens`, `package:pdf`, `package:printing`.
- Produces:
  - `typedef PdfDeliveryCallback = Future<void> Function(Uint8List bytes, String filename);`
  - `class AdminPdfService`:
    - `const AdminPdfService({PdfDeliveryCallback? onEntregarPdf})`
    - `Future<Uint8List> gerarPdfBytes({required RelatorioMetricasAdmin metricas, required List<OcorrenciaModel> ocorrencias, required String periodoRotulo, required String nomeAdministrador})`
    - `Future<Uint8List> exportarRelatorio({required RelatorioMetricasAdmin metricas, required List<OcorrenciaModel> ocorrencias, required String periodoRotulo, required String nomeAdministrador})`
  - `class AdminEvolucaoLineChart extends StatelessWidget` (recebe `List<PontoEvolucaoAdmin> pontos`)
  - `class AdminCategoriasPieChart extends StatelessWidget` (recebe `List<ItemCategoriaRelatorio> itens`)

- [ ] **Step 1: Escrever testes que falham em `app_zeladoria_feira/test/admin_pdf_and_charts_test.dart`**

```dart
// Casos obrigatórios:
// 1. AdminPdfService.gerarPdfBytes retorna Uint8List não vazio iniciando com cabeçalho '%PDF-' (bytes [0x25, 0x50, 0x44, 0x46, 0x2D]).
// 2. AdminPdfService.exportarRelatorio invoca callback onEntregarPdf com nome de arquivo terminando em '.pdf' e bytes válidos, inclusive quando ocorrencias está vazia.
// 3. AdminEvolucaoLineChart e AdminCategoriasPieChart renderizam sem overflow com dados reais, com lista vazia e com categoria customizada/fallback em largura 320px (Review Focus #4).
```

- [ ] **Step 2: Rodar o teste para confirmar falha inicial**

Run: `cd app_zeladoria_feira; flutter test test/admin_pdf_and_charts_test.dart`
Expected: FAIL.

- [ ] **Step 3: Implementar `lib/services/admin_pdf_service.dart` e `lib/widgets/admin/admin_charts.dart`**

- `AdminPdfService`: monta `pw.MultiPage` com cabeçalho verde-floresta `#1B5E20` (`EcoMapeia 1.0 — Relatório Administrativo`), período, administrador emissor, grade de KPIs, tabela de categorias mais reportadas (com %), tabela de ocorrências por região e tabela resumida das ocorrências do período. Quando `onEntregarPdf == null`, usa `Printing.sharePdf(bytes: bytes, filename: filename)`.
- `AdminCharts`:
  - `AdminEvolucaoLineChart`: gráfico de linha verde-floresta `#1B5E20` com pontos circulares, gradiente suave verde abaixo da curva, eixo Y numérico e rótulos de data no eixo X (fiel à Imagem 2).
  - `AdminCategoriasPieChart`: pizza colorida em `CustomPainter` ao lado de legenda com ponto colorido, nome da categoria e percentual com `FontFeature.tabularFigures()`, usando layout responsivo (`Row` ou quebra limpa em telas muito estreitas).

- [ ] **Step 4: Rodar testes para confirmar aprovação**

Run: `cd app_zeladoria_feira; flutter test test/admin_pdf_and_charts_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```powershell
git add app_zeladoria_feira/lib/services/admin_pdf_service.dart app_zeladoria_feira/lib/widgets/admin/admin_charts.dart app_zeladoria_feira/test/admin_pdf_and_charts_test.dart
git commit -m "feat(admin): implementar exportacao de relatorios PDF e graficos nativos"
```

---

### Task 4: Modais e Telas Secundárias Administrativas

**Files:**
- Create: `app_zeladoria_feira/lib/widgets/admin/admin_ocorrencia_detalhes_sheet.dart`
- Create: `app_zeladoria_feira/lib/widgets/admin/admin_categoria_editor_sheet.dart`
- Create: `app_zeladoria_feira/lib/screens/admin/admin_perfil_screen.dart`
- Create: `app_zeladoria_feira/lib/screens/admin/admin_editar_usuario_screen.dart`
- Test: `app_zeladoria_feira/test/admin_secondary_screens_test.dart`

**Interfaces:**
- Consumes: `AdminService`, `AuthService`, `EcoHeaderCurvo`, `EcoThemeTokens`, `SegurancaValidators`, `SobreOnboardingScreen`.
- Produces:
  - `AdminOcorrenciaDetalhesSheet({required OcorrenciaModel ocorrencia, required AdminService adminService, required AuthService authService, VoidCallback? onVerNoMapa})`
  - `AdminCategoriaEditorSheet({required AdminService adminService, required AuthService authService, CategoriaResiduoEditavel? categoriaInicial})`
  - `AdminPerfilScreen({required AuthService authService, required AdminService adminService, required Future<void> Function() onConfirmarLogout})`
  - `AdminEditarUsuarioScreen({required AdminService adminService, required AuthService authService, AdminUsuario? usuarioInicial})`

- [ ] **Step 1: Escrever testes que falham em `app_zeladoria_feira/test/admin_secondary_screens_test.dart`**

```dart
// Casos obrigatórios:
// 1. AdminOcorrenciaDetalhesSheet exibe foto/fallback, coordenadas GPS, descrição, categoria, histórico de alterações e permite Resolver, Invalidar (bloqueando envio se justificativa vazia) e Excluir com confirmação.
// 2. AdminCategoriaEditorSheet bloqueia edição do código em categoria padrão NBR 10.004 e permite criar nova categoria com cor/ícone personalizados.
// 3. AdminPerfilScreen exibe 'Minha Conta (Admin)', badge 'Administrador', 3 KPIs, abre edição de perfil, alteração de senha com validação forte, switch de notificações, 'Sobre o EcoMapeia' e 'Sair da Conta'.
// 4. AdminEditarUsuarioScreen exige senha forte ao criar novo usuário, atualiza dinamicamente o card 'Permissões' ao trocar 'Perfil de Acesso' (Usuário Comum / Moderador / Administrador), permite alternar 'Status da Conta' e exibe histórico de atividades na edição.
```

- [ ] **Step 2: Rodar o teste para confirmar falha inicial**

Run: `cd app_zeladoria_feira; flutter test test/admin_secondary_screens_test.dart`
Expected: FAIL.

- [ ] **Step 3: Implementar os 2 bottom sheets e as 2 telas seguindo o plano `frontend-design` e a Imagem 2**

- `AdminOcorrenciaDetalhesSheet`: `SafeArea` + `SingleChildScrollView`, carrossel de fotos filtradas por `SegurancaValidators.urlImagemRemotaSegura`, card de GPS com botão opcional `Ver no mapa`, botões de moderação (`Marcar como resolvida`, `Invalidar denúncia` abrindo campo obrigatório de justificativa, `Excluir denúncia` com `AlertDialog` de confirmação) e seção `Histórico de alterações` (`adminService.historicoOcorrencia(id)`).
- `AdminCategoriaEditorSheet`: formulário validado (título, nome curto, código, descrição, paleta de 8+ cores incluindo as 5 NBR 10.004, grade de 10+ ícones Material e switch `Alto risco sanitário`).
- `AdminPerfilScreen`: visual fiel à Imagem 2 (esquerda) — cabeçalho curvo com voltar/engrenagem e folhagens, avatar central com badge escudo, nome, pílula verde com coroa `Administrador`, e-mail, faixa menta `#E6F4E7` com 3 KPIs (`Total de Ocorrências`, `Usuários`, `Resolvidas`), cartões de ação (`Editar Perfil` modal, `Alterar Senha` modal com checklist forte e aviso em sessão JWT real, `Notificações do Sistema` switch ligado ao `AdminService`, `Sobre o EcoMapeia`, `Sair da Conta`).
- `AdminEditarUsuarioScreen`: visual fiel à Imagem 2 (centro) — cabeçalho curvo com voltar + ícone salvar, avatar + `Alterar Cor/Avatar`, campos `Nome Completo`, `E-mail`, `Senha` (obrigatória no cadastro com `obscureText: true`, `enableSuggestions: false`, `autocorrect: false`; opcional na edição), dropdown `Perfil de Acesso`, switch `Status da Conta`, card `#E6F4E7` `Permissões` reativo ao perfil, histórico de atividades na edição, rodapé `Cancelar` e `Salvar Alterações`.

- [ ] **Step 4: Rodar testes para confirmar aprovação**

Run: `cd app_zeladoria_feira; flutter test test/admin_secondary_screens_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```powershell
git add app_zeladoria_feira/lib/widgets/admin/ app_zeladoria_feira/lib/screens/admin/admin_perfil_screen.dart app_zeladoria_feira/lib/screens/admin/admin_editar_usuario_screen.dart app_zeladoria_feira/test/admin_secondary_screens_test.dart
git commit -m "feat(admin): implementar perfil admin, edicao de usuarios, categorias e moderacao"
```

---

### Task 5: Abas Administrativas (`AdminDashboardTab`, `AdminRelatoriosTab`, `AdminGestaoTab`)

**Files:**
- Create: `app_zeladoria_feira/lib/screens/admin/admin_dashboard_tab.dart`
- Create: `app_zeladoria_feira/lib/screens/admin/admin_relatorios_tab.dart`
- Create: `app_zeladoria_feira/lib/screens/admin/admin_gestao_tab.dart`
- Test: `app_zeladoria_feira/test/admin_tabs_test.dart`

**Interfaces:**
- Consumes: `AdminService`, `AuthService`, `AdminPdfService`, `AdminCharts`, `AdminOcorrenciaDetalhesSheet`, `AdminCategoriaEditorSheet`, `AdminEditarUsuarioScreen`, `EcoHeaderCurvo`, `EcoThemeTokens`.
- Produces:
  - `enum AdminSecaoGestao { usuarios, ocorrencias, categorias, configuracoes, auditoria }`
  - `AdminDashboardTab({required AdminService adminService, required AuthService authService, required bool carregando, required Future<void> Function() onAtualizar, required VoidCallback onAbrirPerfil, required ValueChanged<AdminSecaoGestao> onIrParaGestao, required VoidCallback onIrParaRelatorios, required ValueChanged<OcorrenciaModel> onAbrirOcorrencia})`
  - `AdminRelatoriosTab({required AdminService adminService, required AuthService authService, required AdminPdfService pdfService, required VoidCallback onVoltarInicio})`
  - `AdminGestaoTab({required AdminService adminService, required AuthService authService, required AdminSecaoGestao secaoAtiva, required ValueChanged<AdminSecaoGestao> onSecaoChanged, required Future<void> Function() onAtualizar, required VoidCallback onAbrirPerfil, required VoidCallback onIrParaRelatorios, required ValueChanged<OcorrenciaModel> onAbrirOcorrencia})`

- [ ] **Step 1: Escrever testes que falham em `app_zeladoria_feira/test/admin_tabs_test.dart`**

```dart
// Casos obrigatórios:
// 1. AdminDashboardTab exibe KPIs (Ocorrências, Pendentes, Resolvidas, Invalidadas, Usuários), gráficos de evolução/categorias e lista de denúncias pendentes.
// 2. AdminRelatoriosTab exibe abas 'Geral' / 'Ocorrências' / 'Usuários', seletor de período, grade 2x2 de KPIs, gráficos, ocorrências por região e aciona AdminPdfService ao tocar em 'Exportar Relatório (PDF)'.
// 3. AdminGestaoTab reproduz a Imagem 1 ('Painel Administrativo', 'Visão Geral do Sistema', pílulas Usuários/Ocorrências/Categorias/Configurações/Auditoria, busca/filtro/paginação de usuários, 'Ações Rápidas'), alterna entre todas as 5 seções e exibe selo de proteção nos controles de segurança e toggle de Modo de Manutenção.
```

- [ ] **Step 2: Rodar o teste para confirmar falha inicial**

Run: `cd app_zeladoria_feira; flutter test test/admin_tabs_test.dart`
Expected: FAIL.

- [ ] **Step 3: Implementar as 3 abas administrativas**

- `AdminDashboardTab`: cabeçalho curvo `EcoMapeia / Dashboard Administrativo` com atalho `Admin v`, banner sutil se *Modo de Manutenção* ativo, bloco de KPIs completos (incluindo *Invalidadas* e taxa de resolução), gráficos (`AdminEvolucaoLineChart` e `AdminCategoriasPieChart`), fila prioritária de ocorrências pendentes/alto risco e ações rápidas.
- `AdminRelatoriosTab`: fiel à Imagem 2 (direita) — cabeçalho curvo `Relatórios` + ícone calendário, segmentador `Geral | Ocorrências | Usuários`, seletor de período (presets *Últimos 7 dias*, *Últimos 30 dias*, *Todos* + `showDateRangePicker`), grade 2×2 de KPIs, `AdminEvolucaoLineChart`, `AdminCategoriasPieChart`, card `Ocorrências por Região` (barras horizontais proporcionais), detalhes específicos por sub-aba e botão CTA full-width `#14532D` `Exportar Relatório (PDF)` com estado de carregamento e feedback em `SnackBar`.
- `AdminGestaoTab`: fiel à Imagem 1 — cabeçalho curvo `EcoMapeia / Painel Administrativo` + botão `Admin v` (abre `AdminPerfilScreen`), card menta `#E6F4E7` `Visão Geral do Sistema` (4 KPIs), faixa horizontal rolável de pílulas (`Usuários`, `Ocorrências`, `Categorias`, `Configurações`, `Auditoria`), card branco principal adaptativo à pílula ativa:
  - **Usuários:** `Gerenciar Usuários` + botão `Atualizar`, busca por nome/e-mail + filtro (perfil/status), itens com avatar/nome/email/pílula de perfil/ponto de status/botões editar e excluir, paginação `Página X de Y` (5 por página).
  - **Ocorrências:** filtros por status (`Todas`, `Pendentes`, `Resolvidas`, `Invalidadas`) e categoria, busca, lista paginada abrindo `AdminOcorrenciaDetalhesSheet`.
  - **Categorias:** lista das 5 NBR 10.004 + customizadas com cor/ícone/tag *Alto Risco* / *Padrão*, botão `+ Nova Categoria`, editar e remover (protegendo padrões).
  - **Configurações:** notificações, parâmetros gerais (limite descrição, atualização, raio km), bloco `Segurança` com os 4 controles obrigatórios protegidos com cadeado OWASP/LGPD, `Modo de Manutenção` com switch + campo de mensagem, e card `Informações da Aplicação` (versão 1.0.0, modo híbrido).
  - **Auditoria:** busca + filtro por entidade (`Todas`, `Ocorrência`, `Usuário`, `Categoria`, `Sistema`, `Perfil`), timeline com autor, e-mail, data/hora, ação e justificativa destacada.
  - Rodapé fixo no scroll: card `#E6F4E7` `Ações Rápidas` (`Cadastrar Usuário`, `Gerenciar Categorias`, `Ver Relatórios`).

- [ ] **Step 4: Rodar testes para confirmar aprovação**

Run: `cd app_zeladoria_feira; flutter test test/admin_tabs_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```powershell
git add app_zeladoria_feira/lib/screens/admin/admin_dashboard_tab.dart app_zeladoria_feira/lib/screens/admin/admin_relatorios_tab.dart app_zeladoria_feira/lib/screens/admin/admin_gestao_tab.dart app_zeladoria_feira/test/admin_tabs_test.dart
git commit -m "feat(admin): implementar abas de dashboard, relatorios e gestao administrativa"
```

---

### Task 6: Shell Administrativo e Integração Pós-Login (`AdminShellScreen`, `EcoMapeiaShellScreen` & `HistoricoTab`)

**Files:**
- Create: `app_zeladoria_feira/lib/screens/admin/admin_shell_screen.dart`
- Modify: `app_zeladoria_feira/lib/screens/eco_mapeia_shell_screen.dart`
- Modify: `app_zeladoria_feira/lib/screens/tabs/historico_tab.dart`
- Test: `app_zeladoria_feira/test/admin_panel_widget_test.dart`

**Interfaces:**
- Consumes: `AuthService`, `OcorrenciaService`, `AdminService`, `AdminPdfService`, `AdminDashboardTab`, `MapaTab`, `AdminRelatoriosTab`, `AdminGestaoTab`, `AdminPerfilScreen`, `AdminOcorrenciaDetalhesSheet`.
- Produces:
  - `AdminShellScreen({required AuthService authService, required OcorrenciaService ocorrenciaService, required AdminService adminService, AdminPdfService? pdfService, LatLng? posicaoUsuario, Future<LatLng?> Function()? onCentralizarGps, Future<void> Function()? onAtualizarOcorrencias, required Future<void> Function() onConfirmarLogout})`
  - `EcoMapeiaShellScreen`: parâmetro opcional retrocompatível `AdminService? adminService` e `AdminPdfService? adminPdfService`.

- [ ] **Step 1: Escrever testes ponta a ponta que falham em `app_zeladoria_feira/test/admin_panel_widget_test.dart`**

```dart
// Casos obrigatórios:
// 1. Login com conta administradora no EcoMapeiaShellScreen redireciona automaticamente para AdminShellScreen (exibindo barra inferior Início / Mapa / Relatórios / Admin).
// 2. Navegação completa entre as 4 abas do AdminShellScreen e abertura de Minha Conta (Admin).
// 3. Moderação de ocorrência no painel (Resolver / Invalidar com justificativa) -> Sair da Conta -> retorno automático ao EcoMapeiaShellScreen cidadão refletindo o status atualizado no Histórico (continuidade no dispositivo).
// 4. Ativar Modo de Manutenção no painel -> Sair da Conta -> cidadão vê banner/aviso de manutenção com botão 'Acesso Administrativo'.
// 5. Responsividade e acessibilidade: renderiza todas as abas admin sem overflow em 320x568 com TextScaler.linear(1.5) e em 1280x800 (Review Focus #5).
```

- [ ] **Step 2: Rodar o teste para confirmar falha inicial**

Run: `cd app_zeladoria_feira; flutter test test/admin_panel_widget_test.dart`
Expected: FAIL.

- [ ] **Step 3: Implementar `AdminShellScreen` e integrar em `EcoMapeiaShellScreen` e `HistoricoTab`**

- `AdminShellScreen`:
  - Mesma moldura responsiva mobile/desktop do `EcoMapeiaShellScreen` (`maxWidth: 440`, `maxHeight: 860` em desktop, full-screen no mobile).
  - `IndexedStack` com 4 abas: `Início` (`AdminDashboardTab`), `Mapa` (`MapaTab` conectado às ocorrências do `AdminService` e abrindo `AdminOcorrenciaDetalhesSheet`), `Relatórios` (`AdminRelatoriosTab`), `Admin` (`AdminGestaoTab`).
  - Barra inferior de 4 itens (`Início`, `Mapa`, `Relatórios`, `Admin`) com indicador verde `#1B5E20` de `3px` fiel às imagens.
  - Sincroniza `AdminService` com `ListenableBuilder` e garante proteção contra double-tap ao encerrar sessão.
- `EcoMapeiaShellScreen`:
  - Cria ou recebe `AdminService` (vinculado ao `_authService`) e o inicializa em `_inicializar()`, sincronizando ocorrências carregadas da API e aplicando `aplicarSobreposicoesPublicas`.
  - No `build`, dentro de `ListenableBuilder(listenable: Listenable.merge([_authService, _adminService]))`:
    - Se `_authService.isLoggedIn && _authService.isAdmin`, renderiza `AdminShellScreen`.
    - Caso contrário, renderiza o shell cidadão normal; se `_adminService.configuracoes.modoManutencao == true`, exibe faixa de manutenção no topo com mensagem configurada, bloqueio amigável de novas denúncias e atalho `"Acesso Administrativo"` que abre `AuthScreen`.
- `HistoricoTab`:
  - Atualizar verificação de status concluído para aceitar `'RESOLVID'` (cobrindo `RESOLVIDO` e `RESOLVIDA`) e renderizar badge cinza-ardósia para `'INVALIDADA'`.

- [ ] **Step 4: Rodar testes ponta a ponta e regressão completa**

Run: `cd app_zeladoria_feira; flutter test test/admin_panel_widget_test.dart test/eco_mapeia_shell_test.dart test/security_test.dart`
Expected: PASS (0 falhas).

- [ ] **Step 5: Commit**

```powershell
git add app_zeladoria_feira/lib/screens/admin/admin_shell_screen.dart app_zeladoria_feira/lib/screens/eco_mapeia_shell_screen.dart app_zeladoria_feira/lib/screens/tabs/historico_tab.dart app_zeladoria_feira/test/admin_panel_widget_test.dart
git commit -m "feat(admin): integrar AdminShellScreen no fluxo pos-login e modo manutencao"
```

---

### Task 7: Verificação Global e Atualização da Documentação

**Files:**
- Modify: `AGENTS.md`
- Modify: `docs/arquitetura.md`
- Modify: `docs/api-e-seguranca.md`
- Modify: `docs/desenvolvimento-e-testes.md`

**Interfaces:**
- Consumes: Todos os módulos das Tasks 1–6.
- Produces: Documentação sincronizada e suíte completa validada com `flutter analyze` e `flutter test`.

- [ ] **Step 1: Rodar análise estática e toda a suíte de testes**

Run: `cd app_zeladoria_feira; flutter analyze`
Expected: `No issues found!`

Run: `cd app_zeladoria_feira; flutter test`
Expected: Todos os testes passando (`All tests passed!`).

- [ ] **Step 2: Atualizar documentação técnica do repositório**

- Atualizar `AGENTS.md` (Mapa de Arquivos seção 3 e Mapa da Documentação seção 4 incluindo a nova spec/plano do Painel Administrativo).
- Atualizar `docs/arquitetura.md` (fluxo `EcoMapeiaShellScreen` ↔ `AdminShellScreen`, `lib/screens/admin/`, `lib/widgets/admin/`, `AdminService`, `AdminPdfService`).
- Atualizar `docs/api-e-seguranca.md` (credenciais locais criptografadas em `FlutterSecureStorage`, guarda `isAdmin`, trilha de auditoria e políticas protegidas).
- Atualizar `docs/desenvolvimento-e-testes.md` (novas suítes de testes administrativas e credencial local de demonstração TCC).

- [ ] **Step 3: Revalidar `flutter analyze` e `flutter test` após edição documental**

Run: `cd app_zeladoria_feira; flutter analyze; flutter test`
Expected: 0 issues, todos os testes passando.

- [ ] **Step 4: Commit**

```powershell
git add AGENTS.md docs/arquitetura.md docs/api-e-seguranca.md docs/desenvolvimento-e-testes.md
git commit -m "docs: atualizar arquitetura, seguranca e testes com Painel Administrativo"
```

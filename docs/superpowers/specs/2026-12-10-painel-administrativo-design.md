# Design — Painel Administrativo do EcoMapeia 1.0

**Data:** 2026-12-10  
**Escopo:** Projeto (8 módulos administrativos + controle de acesso + camada híbrida API/local + exportação PDF)  
**Referências visuais:**
- Imagem 1: `Painel Administrativo` (cabeçalho curvo verde-floresta com atalho `Admin v`, card *Visão Geral do Sistema*, pílulas de seção, *Gerenciar Usuários* com busca/filtro/paginação, *Ações Rápidas* e barra inferior de 4 abas)
- Imagem 2: `Minha Conta (Admin)`, `Editar Usuário` e `Relatórios` (perfil com escudo/coroa e KPIs, formulário de edição com permissões e status, relatórios com período, gráficos de linha e pizza e botão *Exportar Relatório (PDF)*)

---

## 1. Intenção e Propósito

Oferecer aos gestores públicos e administradores do **EcoMapeia 1.0** um ambiente dedicado de monitoramento, moderação, gestão cadastral, análise estatística e auditoria das denúncias de descarte irregular de resíduos sólidos.

Ao autenticar com uma conta de perfil **Administrador** na tela de login (`AuthScreen`), o usuário é direcionado automaticamente ao **Painel Administrativo (`AdminShellScreen`)**, sem precisar navegar pelo fluxo cidadão. Ao encerrar a sessão, retorna imediatamente ao modo visitante no shell cidadão (`EcoMapeiaShellScreen`).

---

## 2. Objetivos, Não-Objetivos, Anti-Objetivos e Restrições

### Objetivos
- **Redirecionamento automático pós-login:** reconhecer conta administradora em `UsuarioModel`/`AuthService` e apresentar o `AdminShellScreen` imediatamente após login ou restauração de sessão.
- **Cobertura completa das 8 áreas administrativas:**
  1. **Dashboard administrativo principal:** total de ocorrências, pendentes, resolvidas, invalidadas, usuários cadastrados, gráficos e atalhos rápidos.
  2. **Gerenciamento de ocorrências:** listagem completa, visualização de fotos S3 e localização GPS (incluindo destaque no mapa), descrição e categoria, filtros por status e categoria, ações de **Resolver**, **Invalidar** (com justificativa obrigatória), **Excluir** (com confirmação) e consulta ao **histórico de alterações** da ocorrência.
  3. **Gerenciamento de usuários:** cadastrar, listar com paginação (`Página X de Y`), buscar por nome ou e-mail, filtrar por perfil/status, editar informações cadastrais, alterar nível de acesso (`Administrador`, `Moderador`, `Usuário Comum`), ativar/desativar contas, excluir usuários (com bloqueio contra autoexclusão) e consultar histórico de atividades.
  4. **Gerenciamento de categorias:** CRUD completo (nome, código, descrição, ícone, cor e flag de alto risco), pré-populado com as 5 categorias oficiais ABNT NBR 10.004 (`Biológico / Perigoso`, `Entulho / Volumosos`, `Sucata / Metais`, `Eletrônico`, `Orgânico / Domiciliar`).
  5. **Relatórios e estatísticas:** filtro por abas (`Geral`, `Ocorrências`, `Usuários`) e por intervalo de datas, KPIs do período, gráfico de evolução temporal, gráfico de pizza por categoria, distribuição de ocorrências por região/bairro, taxa de resolução e **exportação real em PDF**.
  6. **Configurações do sistema:** notificações administrativas, informações da aplicação, parâmetros gerais (limite de descrição, auto-atualização, raio de monitoramento), opções de segurança (justificativa obrigatória, anti-Fake GPS, senha forte, auditoria) e **modo de manutenção** com aviso no app cidadão.
  7. **Perfil do administrador (`Minha Conta (Admin)`):** visualizar dados, editar nome e e-mail, alterar senha com validação forte, consultar nível de acesso e permissões, encerrar sessão.
  8. **Auditoria e segurança:** registro automático de toda ação administrativa (ator, e-mail, ação, entidade alvo, data/hora, justificativa/detalhes), consulta filtrável por tipo/autor e verificação estrita de permissão `isAdmin`.
- **Camada híbrida preparada para backend:** consumir ocorrências reais da API EC2 (`http://18.217.178.170:8000`) quando acessíveis e persistir estado administrativo (moderações, diretório de usuários, categorias, configurações e auditoria) localmente com `SharedPreferences` (dados não sensíveis) e `FlutterSecureStorage` (sessão JWT e credenciais locais de usuários/admin), mantendo contratos limpos para plugar rotas `/admin/*` futuras sem refatorar telas.
- **Integração entre *Gerenciar Usuários* e `AuthScreen` (decisão do usuário):** usuários criados, promovidos, desativados (`ativo = false`) ou excluídos no painel afetam diretamente o login local na tela `AuthScreen` (contas inativas são bloqueadas; contas promovidas a `Administrador` passam a abrir o `AdminShellScreen`).

- **Não-Objetivos:**
  - Não implementar ou alterar o servidor backend Python/AWS EC2 neste ciclo.
  - Não enviar notificações push remotas (FCM/APNs); o controle de notificações atua nos alertas in-app e preferências persistidas.
  - Não alterar a whitelist da API cidadã (`SegurancaValidators.categoriasPermitidas` / 5 códigos NBR 10.004 no envio de denúncias) nem quebrar fluxos/testes do modo cidadão/visitante (apenas aplicar detecção de admin, banner de modo manutenção e sobreposições locais de moderação quando existirem).

### Anti-Objetivos (o que seria uma falha mesmo funcionando tecnicamente)
- Expor qualquer tela, botão ou ação administrativa para usuários comuns ou visitantes.
- Quebrar a regra **anti-viés** no fluxo cidadão (contadores públicos de votos nunca aparecem para cidadãos; indicadores quantitativos existem apenas no painel administrativo restrito).
- Armazenar token JWT ou senha administrativa em texto puro no `SharedPreferences` (violação OWASP MASVS-STORAGE).
- Permitir invalidação de denúncia sem justificativa ou exclusão sem registro em auditoria.
- Causar `RenderFlex overflow` em telas compactas (`320×568` com fonte `1.5x`) ou ao redimensionar no Chrome Web (`1280×800`).

### Restrições
- **Segurança & LGPD:** respeitar `SegurancaValidators` (limites de nome/e-mail/senha, sanitização, validação de URL de foto S3, sem pedir CPF/telefone no cadastro de usuários).
- **Compatibilidade Web + Android:** toda exportação de PDF e persistência deve funcionar em Android, Chrome Web e `flutter test` sem quebrar em chamadas `dart:io` ou canais nativos ausentes.
- **Testes existentes:** todos os testes atuais (`security_test.dart`, `eco_mapeia_shell_test.dart`, `widget_test.dart`, etc.) devem continuar passando sem regressões.

---

## 3. Abordagens Consideradas

| Abordagem | Trade-offs | Decisão |
| :--- | :--- | :--- |
| **A. Shell Administrativo dedicado (`AdminShellScreen`) ativado no login** | Isola completamente estado, rotas e navegação do administrador (`Início`, `Mapa`, `Relatórios`, `Admin`) do `EcoMapeiaShellScreen` cidadão (909 linhas). Garante zero vazamento de UI admin para visitantes, facilita testes unitários/widget dedicados e espelha exatamente as 2 imagens de referência. Exige um segundo shell compartilhando `AuthService` e `OcorrenciaService`. | **Escolhida pelo usuário** |
| **B. Estender `EcoMapeiaShellScreen` com abas condicionais** | Menos arquivos de shell, porém acopla fluxos cidadão e administrativo num único arquivo extenso, elevando risco de regressão nos testes existentes. | Descartada |
| **C. Painel Admin aberto por botão dentro de Configurações** | Mantém o admin no app cidadão após login, contrariando o requisito de direcionamento imediato ao sistema administrativo. | Descartada |

---

## 4. Plano Visual (`frontend-design` — Passos 1 e 2)

### Passo 1 — Sistema de Tokens, Tipografia, Layout e Princípios

#### Paleta Base (6 tokens nomeados, integrados a `EcoThemeTokens`)
- `ecoHeaderDark` `#10491E` — topo do cabeçalho curvo administrativo e botões primários de alta hierarquia.
- `ecoForest` `#1B5E20` — abas ativas, pílula selecionada, switches, bordas de foco e ações de confirmação.
- `ecoLimeBrand` `#84E157` — destaque da marca `Mapeia` no topo e acento positivo sutil nos gráficos.
- `ecoMintPanel` `#E6F4E7` — card de destaque *Visão Geral do Sistema*, faixa *Ações Rápidas* e tiles de permissões.
- `ecoSurface` `#F3F7F3` — fundo das telas administrativas (contrasta com cards brancos `#FFFFFF` de borda `#DCE8DE`).
- `ecoInk` `#163A24` / `ecoInkMuted` `#4B6354` — tipografia principal e auxiliar com contraste AA/AAA.
- **Acentos semânticos de moderação:** Resolvida `#16A34A`, Pendente `#D97706`, Invalidada `#64748B`, Alto Risco / Excluir `#DC2626`.

#### Tipografia
- Família do ecossistema Material 3 do app (consistente com `EcoMapeiaApp`), diferenciada por escala, peso e ritmo sem depender de fontes externas pesadas:
  - Título de cabeçalho: `21–22px`, `w800`, `letterSpacing: -0.4` (`Eco` branco + `Mapeia` `#84E157`, subtítulo `12px` `w500` branco 88%).
  - KPI numérico: `20–22px`, `w800`, `fontFeatures: [FontFeature.tabularFigures()]` para alinhamento perfeito em colunas.
  - Títulos de seção/card: `16–17px`, `w800`, `#163A24` (sem caixas ALL-CAPS genéricas).
  - Corpo e metadados: `13–14px` (`w500`/`w400`), `#4B6354`, linhas curtas (`< 65` caracteres).
  - Rótulos de status/perfil: `11.5–12px`, `w700` em sentence case (`Administrador`, `Usuário Comum`, `Resolvida`, `Pendente`, `Invalidada`).

#### Conceito de Layout e Wireframes ASCII

Responsividade: ocupa 100% da largura no mobile (`<= 560px`) e utiliza a moldura mobile proporcional centralizada do EcoMapeia (`maxWidth: 440px`, `maxHeight: 860px`) no Chrome Desktop, preservando a estética exata das 2 referências e evitando distorção dos cartões. Alinhamento predominantemente à esquerda em listas/formulários e centralizado nos valores de KPI e perfil.

**Aba 4 — Painel Admin (Imagem 1):**
```text
+------------------------------------------+
| [Logo] EcoMapeia              [Shield]   |
|        Painel Administrativo   Admin v   |
|  ~~~~~ onda verde-clara ~~~~~~~~~~~~~~   |
+------------------------------------------+
| [Card #E6F4E7: Visão Geral do Sistema]   |
|  128 Ocorr. | 2.845 Usu. | 112 Res. | 16 |
+------------------------------------------+
| (Usuários) (Ocorrências) (Categorias)... |
|          ... (Configurações) (Auditoria) |
+------------------------------------------+
| [Card Branco: Gerenciar Usuários] [Atz.] |
| [ Q Buscar por nome ou e-mail... ] [Flt] |
| ---------------------------------------- |
| (Av) João Nicolas   [Admin]   [Edit][Del]|
|      joao@email.com • Ativo              |
| (Av) Maria Silva    [Usuário] [Edit][Del]|
|      maria@email.com • Ativo             |
|       (<-)   Página 1 de 1   (->)        |
+------------------------------------------+
| [Card #E6F4E7: Ações Rápidas]            |
| [+ Cadastrar] [Categorias] [Relatórios]  |
+------------------------------------------+
|  Início   |   Mapa   | Relatórios |Admin |
+------------------------------------------+
```

**Aba 3 — Relatórios (Imagem 2, direita):**
```text
+------------------------------------------+
| [<-]         Relatórios            [Cal] |
|  ~~~~~ onda verde-clara ~~~~~~~~~~~~~~   |
+------------------------------------------+
|  ( Geral )  ( Ocorrências ) ( Usuários ) |
| [ 📅  01/12/2025 - 31/12/2025        v ] |
+------------------------------------------+
| [ Total Ocorr.  ]   [ Resolvidas       ] |
| [     128       ]   [      112         ] |
| [ Pendentes     ]   [ Novos Usuários   ] |
| [      16       ]   [      241         ] |
+------------------------------------------+
| [ Evolução das Ocorrências             ] |
|   150 |              .-*---*             |
|   100 |       .--*--'                    |
|    50 |  *---'                           |
|     0 +-----------------------------     |
|        1/12   8/12   15/12  22/12 31/12  |
+------------------------------------------+
| [ Categorias Mais Reportadas           ] |
|    (  Pizza  )  • Entulho     32%        |
|    (  Chart  )  • Orgânico    28%        |
|                 • Sucata      22%        |
| [ Ocorrências por Região (Barras)      ] |
+------------------------------------------+
| [      ⬇ Exportar Relatório (PDF)      ] |
+------------------------------------------+
```

**Telas Modais / Empilhadas — Minha Conta (Admin) e Editar Usuário (Imagem 2):**
- **Minha Conta (Admin):** cabeçalho curvo com folhas, avatar central com badge de escudo, nome + pílula verde-floresta com coroa `Administrador`, e-mail, faixa de 3 KPIs (`Total de Ocorrências`, `Usuários`, `Resolvidas`), lista de ações (`Editar Perfil`, `Alterar Senha`, `Notificações do Sistema` switch, `Sobre o EcoMapeia`, `Sair da Conta`).
- **Editar / Cadastrar Usuário:** cabeçalho curvo com voltar e botão salvar, avatar com ação `Alterar Foto` (seletor de cor/avatar ou foto), campos `Nome Completo`, `E-mail`, **campo `Senha` (obrigatório ao cadastrar novo usuário e opcional na edição para redefinição, validado por `SegurancaValidators.validarSenhaCadastro` e salvo exclusivamente no `FlutterSecureStorage`)**, dropdown `Perfil de Acesso`, switch `Status da Conta`, card `#E6F4E7` `Permissões` (atualizado dinamicamente conforme o perfil escolhido), seção colapsável `Histórico de Atividades do Usuário`, rodapé `Cancelar` + `Salvar Alterações`.

#### Princípios de Design
- **Identidade cívico-botânica contínua:** o administrador reconhece imediatamente o EcoMapeia (cabeçalho curvo, verde-floresta, superfícies menta), mas com densidade operacional mais limpa e sinalização clara de autoridade (badge escudo/coroa).
- **Um ponto de destaque por tela:** no Dashboard/Admin é o bloco *Visão Geral do Sistema*; nos Relatórios é a dupla de gráficos + CTA de exportação PDF; no Perfil é o cartão de identidade administrativa. O restante permanece contido, com divisores sutis e hierarquia clara.
- **Vocabulário direto e operacional:** verbos ativos em português claro (*Marcar como resolvida*, *Invalidar denúncia*, *Salvar alterações*, *Exportar relatório (PDF)*); estados vazios sempre indicam o próximo passo; validações explicam exatamente o que falta.

### Passo 2 — Autocrítica do Plano Visual contra Defaults Genéricos
- **Ajuste 1 (evitar "SaaS-card kit" uniforme):** em vez de colocar todos os blocos em cards brancos idênticos com sombra cinza pesada, usamos contraste estrutural deliberado: **blocos de resumo e atalhos** usam superfície menta `#E6F4E7` sem sombra pesada, enquanto **áreas de trabalho interativas** (tabelas/listas, formulários e gráficos) usam fundo branco `#FFFFFF` com borda sutil `#DCE8DE` e elevação mínima.
- **Ajuste 2 (evitar excesso de abas/sub-menus escondidos):** a Imagem 1 tem 4 pílulas horizontais (`Usuários`, `Ocorrências`, `Categorias`, `Configurações`); adicionamos `Auditoria` na mesma faixa rolável horizontal e ligamos o botão `Admin v` do topo diretamente a `Minha Conta (Admin)` + atalho rápido de troca de seção, mantendo toda ação administrativa a no máximo 2 toques.
- **Ajuste 3 (preservar legibilidade em `320×568` e `1.5x`):** os 4 KPIs da *Visão Geral do Sistema* e os itens de usuário com ações (editar/excluir) adaptam o layout com `Wrap`/quebra responsiva quando a largura é reduzida ou a escala de texto é ampliada, evitando truncamento ilegível.

---

## 5. Arquitetura Técnica e Fluxo de Dados

### 5.1 Controle de Acesso e Autenticação (`UsuarioModel` & `AuthService`)

- **`UsuarioModel` (`lib/models/usuario_model.dart`):**
  - Novos campos com valores padrão retrocompatíveis:
    - `perfil` (`String`, padrão `'USUARIO'`; parsing aceita `perfil`, `role`, `tipo_usuario`, `nivel_acesso` ou `is_admin == true`).
    - `ativo` (`bool`, padrão `true`).
  - Getter `bool get isAdmin`: retorna `true` para `'ADMIN'` ou `'ADMINISTRADOR'`.
  - Getter `String get rotuloPerfil`: `'Administrador'`, `'Moderador'` ou `'Usuário Comum'`.
- **`AuthService` (`lib/services/auth_service.dart`):**
  - Persiste `perfil` e `ativo` no `FlutterSecureStorage` (e limpa no `logout` e no expurgo legado do `SharedPreferences`).
  - **Credenciais locais criptografadas (`FlutterSecureStorage`):** mantém um mapa JSON criptografado em `FlutterSecureStorage` (chave `local_users_credentials_v1`, nunca gravado em `SharedPreferences`) associando e-mail normalizado a `{id_usuario, nome, email, perfil, ativo, senha_hash}` (com hash SHA-256 + salt ou comparação segura de hash via `dart:convert`/algoritmo determinístico sem texto puro), pré-populado com a conta administradora inicial de demonstração TCC (`admin@ecomapeia.com.br` / `Admin@2026`).
  - **Login híbrido integrado ao Gerenciamento de Usuários:**
    1. Se o e-mail pertencer a uma conta local marcada como `ativo == false` no diretório administrativo, bloqueia o login imediatamente com mensagem clara (*"Esta conta está desativada. Contate um administrador."*).
    2. Tenta normalmente `POST /auth/login` para a API EC2; se o servidor responder `200`, aplica o perfil/status mais recente (respeitando `perfil: "ADMIN"` / `is_admin: true` do servidor ou promoção administrativa local para o mesmo e-mail).
    3. Se o servidor retornar erro de credenciais/não encontrado ou estiver indisponível e o e-mail existir nas credenciais locais do `FlutterSecureStorage`, valida a senha contra o registro local; se válido e `ativo == true`, cria sessão local segura (`token` com prefixo `local_session_` / `local_admin_`), pulando `/auth/me` na restauração.
    4. Contas inexistentes localmente continuam 100% no fluxo REST original, preservando integralmente todos os testes de `security_test.dart`.
  - **Escopo de permissões (`Moderador` vs `Administrador` — decisão de arquitetura):** na v1.0, o acesso ao `AdminShellScreen` e todas as mutações em `AdminService` são estritamente protegidos por `isAdmin` (`'ADMIN'` / `'ADMINISTRADOR'`). O perfil `Moderador` pode ser atribuído no cadastro/edição de usuários (exibindo suas permissões previstas no card `Permissões`), ficando pronto para RBAC granular futuro no backend.
  - **Sessão JWT real vs Sessão Local em `Minha Conta (Admin)` (decisão de arquitetura):**
    - `atualizarDadosPerfilLocal({required String nome, required String email})`: atualiza os dados no `FlutterSecureStorage` e sincroniza o diretório de usuários (em sessão JWT real da API EC2, exibe aviso informativo de que a alteração é local até que o backend exponha endpoint de perfil).
    - `alterarSenhaAdmin({required String senhaAtual, required String novaSenha})`: valida com `SegurancaValidators.validarSenhaCadastro` e atualiza a credencial criptografada em sessões locais; em sessão JWT real da API EC2, informa que a troca de senha depende de endpoint dedicado no servidor.

### 5.2 Roteamento Automático (`EcoMapeiaShellScreen` ↔ `AdminShellScreen`)

```mermaid
flowchart TD
    A["EcoMapeiaApp / main.dart"] --> B["Onboarding Gate"]
    B --> C["EcoMapeiaShellScreen"]
    C --> D{"authService.isLoggedIn\n&& authService.isAdmin?"}
    D -- "Não (Visitante / Cidadão)" --> E["4 Abas Cidadãs\n(Início | Mapa | Histórico | Config.)\n+ Banner se Modo Manutenção ativo"]
    D -- "Sim (Administrador)" --> F["AdminShellScreen\n(Início | Mapa | Relatórios | Admin)"]
    E -- "Login via AuthScreen\ncom conta Admin" --> D
    F -- "Sair da Conta\n(authService.logout)" --> D
```

- **Acesso ao Modo Manutenção:** quando o administrador ativa *Modo de Manutenção*, o `EcoMapeiaShellScreen` exibe um aviso claro ao cidadão/visitante com bloqueio de novos registros, preservando um botão **"Acesso Administrativo"** que abre `AuthScreen` para que um admin possa entrar e desativar a manutenção.

### 5.3 Modelos Administrativos (`lib/models/admin_models.dart`)

- **`AdminUsuario`:** `id`, `nome`, `email`, `perfil` (`ADMIN` | `MODERADOR` | `USUARIO`), `ativo`, `criadoEm`, `corAvatar` (ou `fotoPath`), `totalOcorrencias`.
- **`CategoriaResiduoEditavel`:** `codigo`, `nomeCurto`, `titulo`, `descricao`, `corValue`, `iconeCodePoint`, `altoRisco`, `padraoSistema`. Inicializada a partir de `CategoriasResiduos.todas` (as 5 oficiais NBR 10.004).
- **`RegistroAuditoria`:** `id`, `dataHoraIso`, `autorId`, `autorNome`, `autorEmail`, `acao` (`RESOLVER_OCORRENCIA`, `INVALIDAR_OCORRENCIA`, `EXCLUIR_OCORRENCIA`, `CRIAR_USUARIO`, `EDITAR_USUARIO`, `ALTERAR_PERFIL`, `ALTERAR_STATUS_USUARIO`, `EXCLUIR_USUARIO`, `CRIAR_CATEGORIA`, `EDITAR_CATEGORIA`, `EXCLUIR_CATEGORIA`, `ATUALIZAR_CONFIG_SISTEMA`, `MODO_MANUTENCAO`, `EDITAR_PERFIL_ADMIN`, `ALTERAR_SENHA_ADMIN`), `entidadeTipo` (`OCORRENCIA` | `USUARIO` | `CATEGORIA` | `SISTEMA` | `PERFIL`), `entidadeId`, `resumo`, `justificativa`.
- **`ConfiguracoesSistemaAdmin`:**
  - **Editáveis em tempo de execução:** `notificacoesNovasOcorrencias`, `notificacoesAltoRisco`, `modoManutencao`, `mensagemManutencao`, `limiteCaracteresDescricao` (faixa 100–255 para respeitar limite da API), `intervaloAtualizacaoSegundos`, `raioMonitoramentoKm` (usado nos parâmetros e relatórios de proximidade/região).
  - **Políticas de segurança protegidas (somente leitura / sempre ativas — decisão de arquitetura alinhada a `AGENTS.md` e `security_test.dart`):** `exigirJustificativaInvalidacao = true`, `bloqueioFakeGpsAtivo = true`, `exigirSenhaForte = true`, `auditoriaAtiva = true`. Exibidas na seção *Opções de Segurança* com selo de proteção OWASP/LGPD para impedir desativação acidental de controles obrigatórios.
- **`OcorrenciaSobreposicaoAdmin`:** armazena alterações administrativas sobre ocorrências vindas da API (`statusColeta`: `PENDENTE` | `EM_ANALISE` | `RESOLVIDA` | `INVALIDADA`, `excluida`, `justificativaInvalidacao`, `atualizadaEm`, `atualizadaPor`) para que o painel reflita instantaneamente as ações mesmo sem rotas `/admin/*` no backend.
  - **Continuidade Admin → Cidadão no mesmo dispositivo (decisão de arquitetura):** `EcoMapeiaShellScreen` aplica sobreposições locais existentes (ocultando excluídas e refletindo `RESOLVIDA`/`INVALIDADA` em `HistoricoTab`/`DetalhesOcorrenciaSheet`), sem alterar em nada o comportamento quando não houver sobreposições gravadas.
- **Regras de proteção para Categorias (`CategoriaResiduoEditavel` — decisão de arquitetura):**
  - As 5 categorias oficiais ABNT NBR 10.004 (`padraoSistema == true`) permitem editar título, descrição, cor e ícone no painel, porém têm `codigo` imutável e são protegidas contra exclusão.
  - Categorias customizadas criadas pelo administrador ficam no escopo do Painel Administrativo (listas, filtros, gráficos e catálogo admin), mantendo a whitelist cidadã (`SegurancaValidators.categoriasPermitidas`) intacta para compatibilidade com o `POST /ocorrencias` da API EC2. Se uma categoria customizada referenciada por ocorrências for removida, o painel exige confirmação e exibe fallback seguro sem falhas.

### 5.4 Serviço Administrativo Híbrido (`lib/services/admin_service.dart`)

- `AdminService extends ChangeNotifier`:
  - **Guarda de autorização em toda operação mutável:** recebe o ator (`UsuarioModel? ator`) e lança `AdminPermissionException` caso `ator == null || !ator.isAdmin`.
  - **Sincronização híbrida de ocorrências:** mescla as ocorrências reais carregadas via `OcorrenciaService.listarOcorrencias` com sobreposições/exclusões locais (e um conjunto semente realista de fallback apenas quando a API estiver offline e não houver ocorrências carregadas, permitindo demonstrar gráficos e filtros mesmo sem internet).
  - **Persistência local:** grava/carrega usuários, categorias, configurações do sistema, sobreposições de ocorrências e log de auditoria em `SharedPreferences` sob chaves versionadas (`admin_usuarios_v1`, `admin_categorias_v1`, `admin_config_v1`, `admin_ocorrencias_overlay_v1`, `admin_auditoria_v1`).
  - **Trilha de auditoria automática:** toda mutação bem-sucedida gera imediatamente um `RegistroAuditoria` com timestamp atual, ator, resumo legível e justificativa (quando aplicável), consultável tanto globalmente na aba **Auditoria** quanto filtrada por ocorrência (histórico da denúncia) ou por usuário (histórico de atividades).
  - **Métricas & Relatórios computados:**
    - Totais (total, pendentes, resolvidas, invalidadas, usuários cadastrados, ativos, taxa de resolução).
    - Filtros por período (`DateTimeRange`), categoria, status e região (extração inteligente de bairro/via da descrição ou quadrante geográfico de Feira de Santana/localidade).
    - Séries prontas para gráfico de evolução temporal e distribuição percentual por categoria.

### 5.5 Exportação de Relatório em PDF (`lib/services/admin_pdf_service.dart`)

- Usa o pacote `pdf` para gerar documento PDF estruturado (`Uint8List`) contendo:
  - Cabeçalho institucional EcoMapeia (título, período filtrado, data/hora de geração e administrador responsável).
  - Resumo executivo (KPIs: Total, Resolvidas, Pendentes, Invalidadas, Taxa de Resolução, Usuários).
  - Tabela de distribuição por categoria de resíduo (quantidade e %).
  - Tabela de ocorrências por região.
  - Lista resumida das ocorrências do período (ID, categoria, status, data, descrição).
- Entrega desacoplada via callback/adapter (`printing` → `Printing.sharePdf` no Android/Web), permitindo testes unitários diretos do binário `%PDF` sem dependência de canais nativos.

### 5.6 Mapa de Arquivos Previstos

- **Modificar:**
  - `app_zeladoria_feira/pubspec.yaml` (adicionar `pdf` e `printing`)
  - `app_zeladoria_feira/lib/models/usuario_model.dart` (campos `perfil`, `ativo`, `isAdmin`, `rotuloPerfil`)
  - `app_zeladoria_feira/lib/services/auth_service.dart` (persistência segura de perfil, login admin híbrido, edição de perfil e troca de senha)
  - `app_zeladoria_feira/lib/screens/eco_mapeia_shell_screen.dart` (roteamento automático para `AdminShellScreen` quando `isAdmin`, e aviso de modo manutenção para cidadãos)
- **Criar:**
  - `app_zeladoria_feira/lib/models/admin_models.dart`
  - `app_zeladoria_feira/lib/services/admin_service.dart`
  - `app_zeladoria_feira/lib/services/admin_pdf_service.dart`
  - `app_zeladoria_feira/lib/widgets/admin/admin_charts.dart` (gráfico de linha/área e gráfico de pizza em `CustomPainter`)
  - `app_zeladoria_feira/lib/widgets/admin/admin_ocorrencia_detalhes_sheet.dart` (fotos, GPS, resolver, invalidar com justificativa, excluir, histórico de alterações)
  - `app_zeladoria_feira/lib/widgets/admin/admin_categoria_editor_sheet.dart` (criar/editar categoria com seletor de ícone e cor)
  - `app_zeladoria_feira/lib/screens/admin/admin_shell_screen.dart` (shell de 4 abas: Início, Mapa, Relatórios, Admin)
  - `app_zeladoria_feira/lib/screens/admin/admin_dashboard_tab.dart` (Aba 1: Dashboard principal com KPIs, gráficos, pendências e atalhos)
  - `app_zeladoria_feira/lib/screens/admin/admin_relatorios_tab.dart` (Aba 3: Relatórios + período + regiões + Exportar PDF)
  - `app_zeladoria_feira/lib/screens/admin/admin_gestao_tab.dart` (Aba 4: Painel da Imagem 1 com pílulas `Usuários | Ocorrências | Categorias | Configurações | Auditoria` + *Ações Rápidas*)
  - `app_zeladoria_feira/lib/screens/admin/admin_perfil_screen.dart` (Minha Conta Admin — Imagem 2)
  - `app_zeladoria_feira/lib/screens/admin/admin_editar_usuario_screen.dart` (Cadastrar / Editar Usuário — Imagem 2)
  - `app_zeladoria_feira/test/admin_service_test.dart`
  - `app_zeladoria_feira/test/admin_panel_widget_test.dart`
- **Documentação a atualizar ao final:**
  - `AGENTS.md`, `docs/arquitetura.md`, `docs/api-e-seguranca.md`, `docs/desenvolvimento-e-testes.md`.

---

## 6. Decisões Deixadas para a Implementação (Builder)

- Paleta exata dos ícones/cores opcionais oferecidos no seletor de categorias (desde que inclua as 5 cores e ícones oficiais da NBR 10.004).
- Quantidade padrão de itens por página na listagem de usuários/ocorrências (sugestão: `5` itens por página, igual à densidade da Imagem 1).
- Micro-layout responsivo interno dos gráficos e quebras de linha em `320×568` com fonte `1.5x` (validado em testes de widget sem overflow).
- Dados iniciais ilustrativos da lista de usuários no modo local (compatíveis com as imagens de referência, sem dados pessoais reais sensíveis).

# AGENTS.md — Guia Central do Projeto EcoMapeia 1.0

Guia enxuto de orientação para agentes de desenvolvimento. Consulte este arquivo antes de editar código e siga os links do mapa de documentação para detalhes aprofundados.

---

## 1. Objetivo do Projeto

O **EcoMapeia 1.0** é um aplicativo móvel colaborativo em **Flutter/Dart (Material 3)** voltado à **Cidadania Digital**, **Informação Geográfica Voluntária (VGI)** e **zeladoria participativa** para mapear focos de descarte irregular de resíduos sólidos em ambientes urbanos.

**Problemas que resolve:**
- Dá visibilidade pública georreferenciada a pontos de descarte irregular que obstruem drenagem e favorecem vetores sanitários.
- Protege moradores, garis e catadores com educação ambiental (**Saúde Única**) e alertas de alto risco (**ABNT NBR 10.004**).
- Permite registro rápido em **3 cliques** (GPS automático + foto + categoria) e validação comunitária sem viés, apoiando o acionamento do poder público (`156`).

---

## 2. Contexto do Produto Original (EcoMapeia 1.0)

> Este projeto é um aplicativo cívico/acadêmico de zeladoria urbana (TCC — UNIFAN, `br.edu.unifan.tcc.app_zeladoria_feira`), não uma loja virtual.

- **Identidade:** marca `EcoMapeia` (pino + folha, verde-floresta `#1B5E20` / `#10491E`, destaque `#84E157`, superfícies claras `#F3F7F3` / `#E6F4E7`).
- **Acesso e Privacidade:** abertura livre em **Modo Visitante**; login/cadastro sob demanda apenas com nome, e-mail e senha forte (**LGPD**); sessão JWT criptografada via `FlutterSecureStorage` (**OWASP MASVS**).
- **Categorias oficiais (seleção manual, ABNT NBR 10.004 & PNRS):** `BIOLOGICO` (*Perigoso* — alto risco), `ENTULHO` (*Entulho*), `SUCATA` (*Sucata*), `ELETRONICO` (*Eletrônico* — alto risco) e `ORGANICO` (*Orgânico*).
- **Validação Anti-Viés:** somente usuários logados validam se o foco permanece ou foi recolhido; **nunca** exibir contadores públicos de votos ou porcentagens.
- **Regras completas de domínio:** consulte [`docs/dominio-e-regras.md`](docs/dominio-e-regras.md).

---

## 3. Mapa de Arquivos

```text
tcc-ecomapeia/
├── AGENTS.md                                  # Este guia central para agentes
├── README.md                                  # Visão geral pública do repositório
├── .agents/skills/tdd-bugfix-e-desenvolvimento/
│   └── SKILL.md                               # Skill obrigatória de TDD (bugs e features)
├── docs/                                      # Documentação técnica estruturada + specs/planos
├── releases/                                  # Pacotes APK locais (ignorados no Git) e notas
└── app_zeladoria_feira/                       # Módulo principal Flutter (Android / Web)
    ├── pubspec.yaml                           # Dependências e registro de assets
    ├── assets/
    │   ├── icon/ecomapeia_logo.png            # Logo oficial
    │   └── onboarding/                        # Ilustrações dos 3 slides (Sobre / Onboarding)
    ├── lib/
    │   ├── main.dart                          # Entrypoint + gate inicial de onboarding
    │   ├── config/api_config.dart             # Endpoints REST (AWS EC2) e timeout
    │   ├── constants/categorias_residuos.dart # 5 categorias NBR 10.004 e textos educativos
    │   ├── models/                            # OcorrenciaModel, UsuarioModel (com perfil/status) e admin_models
    │   ├── services/                          # AuthService, OcorrenciaService, AdminService, AdminPdfService, OnboardingService, ConfiguracoesService
    │   ├── utils/seguranca_validators.dart    # Anti-Fake GPS, limites de upload e sanitização
    │   ├── screens/
    │   │   ├── eco_mapeia_shell_screen.dart   # Shell principal de 4 abas (cidadão) e roteamento automático admin
    │   │   ├── admin/                         # Painel Administrativo (AdminShellScreen, Dashboard, Relatórios, Gestão, Perfil, Usuários)
    │   │   ├── sobre_onboarding_screen.dart   # Carrossel de 3 slides (1º acesso e "Sobre o EcoMapeia")
    │   │   ├── tabs/                          # inicio_tab, mapa_tab, historico_tab, configuracoes_tab
    │   │   ├── auth_screen.dart               # Login e cadastro LGPD com checklist de senha forte
    │   │   ├── conta_screen.dart              # Perfil do cidadão e histórico pessoal
    │   │   ├── ajuda_screen.dart              # Guia educativo de resíduos e Saúde Única
    │   │   ├── contatos_screen.dart           # Canais públicos (156) e suporte
    │   │   └── mapa_principal_screen.dart     # Tela legada preservada para compatibilidade de testes
    │   └── widgets/                           # EcoHeaderCurvo, NovaDenunciaSheet, DetalhesOcorrenciaSheet, AppDrawer e widgets/admin/
    ├── test/                                  # Suítes unitárias, de widgets e segurança (AppSec)
    └── vault/tcc/                             # Base acadêmica Obsidian do TCC
```

---

## 4. Mapa da Documentação

| Arquivo | Finalidade |
| :--- | :--- |
| [`README.md`](README.md) | Apresentação geral do projeto, tecnologias e compilação |
| [`app_zeladoria_feira/README.md`](app_zeladoria_feira/README.md) | Resumo rápido do módulo Flutter e comandos de CLI |
| [`docs/dominio-e-regras.md`](docs/dominio-e-regras.md) | Contexto do produto, identidade visual, ABNT NBR 10.004, Saúde Única, PNRS e regras de negócio |
| [`docs/arquitetura.md`](docs/arquitetura.md) | Camadas `lib/`, fluxo Onboarding → 4 Abas, estado compartilhado e responsividade |
| [`docs/api-e-seguranca.md`](docs/api-e-seguranca.md) | Contrato REST (AWS EC2 / S3), tratamento `401`/`409` e controles OWASP MASVS & LGPD |
| [`docs/desenvolvimento-e-testes.md`](docs/desenvolvimento-e-testes.md) | Setup, comandos (`analyze`, `test`, `chrome`, `apk`), mapa da suíte de testes e política documental |
| [`.agents/skills/tdd-bugfix-e-desenvolvimento/SKILL.md`](.agents/skills/tdd-bugfix-e-desenvolvimento/SKILL.md) | Skill especializada de TDD para correção de bugs e novas funcionalidades |
| [`docs/superpowers/specs/`](docs/superpowers/specs/2026-12-10-painel-administrativo-design.md) | Especificações de design aprovadas (Onboarding, Shell de 4 Abas e Painel Administrativo) |
| [`docs/superpowers/plans/`](docs/superpowers/plans/2026-12-10-painel-administrativo.md) | Planos de implementação correspondentes às specs |
| [`app_zeladoria_feira/vault/tcc/00 - EcoMapeia (MOC).md`](app_zeladoria_feira/vault/tcc/00%20-%20EcoMapeia%20(MOC).md) | Índice (MOC) do cofre acadêmico Obsidian do TCC |
| [`releases/README.md`](releases/README.md) | Instruções sobre geração e armazenamento local de APKs |

---

## 5. Regras Gerais para os Agentes

### Desenvolvimento e Qualidade
1. **Leia antes de agir:** consulte este `AGENTS.md` e a documentação pertinente antes de modificar qualquer arquivo.
2. **Sem suposições:** inspecione o código real antes de propor ou aplicar alterações; nunca invente endpoints, campos ou regras.
3. **Simplicidade e aderência:** priorize soluções diretas, modulares e compatíveis com a arquitetura existente (`EcoMapeiaShellScreen`, `SegurancaValidators`, `EcoThemeTokens`).
4. **TDD obrigatório para bugs (e preferencial em features):** nunca corrija um erro sem antes compreendê-lo e reproduzi-lo em teste que falha. Use a skill [`.agents/skills/tdd-bugfix-e-desenvolvimento/SKILL.md`](.agents/skills/tdd-bugfix-e-desenvolvimento/SKILL.md).
5. **Validação real antes de concluir:** toda alteração exige execução e conferência de `flutter analyze` e `flutter test` nos módulos impactados.
6. **Segurança e privacidade inegociáveis:** preserve Modo Visitante, regra anti-viés, `FlutterSecureStorage`, anti-Fake GPS (`isMocked`) e minimização LGPD.
7. **Sem arquivos desnecessários:** não duplique responsabilidades nem commite artefatos temporários (`devtools_options.yaml`, `GeneratedPluginRegistrant.swift`, mockups soltos em `web/`).

### Manutenção Contínua da Documentação
- Ao criar, alterar ou remover qualquer funcionalidade, regra ou arquivo relevante, atualize o documento correspondente em `docs/`.
- Ao criar ou remover um arquivo `.md`, atualize o **Mapa da Documentação** (seção 4) e o **Mapa de Arquivos** (seção 3) deste arquivo.
- Remova referências obsoletas imediatamente e evite duplicar textos longos aqui — mantenha o `AGENTS.md` enxuto como índice central.

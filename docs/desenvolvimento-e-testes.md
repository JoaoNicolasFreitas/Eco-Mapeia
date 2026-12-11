# Desenvolvimento, Testes e Manutenção da Documentação

Guia prático de execução, validação automatizada e governança documental do projeto **EcoMapeia 1.0**.

## Pré-requisitos e Comandos Principais

Execute os comandos dentro do diretório `app_zeladoria_feira/`:

```powershell
# 1. Instalar dependências
flutter pub get

# 2. Análise estática (deve retornar 0 issues)
flutter analyze

# 3. Executar suíte de testes
flutter test

# 4. Executar no navegador Chrome (preview web)
flutter run -d chrome

# 5. Compilar APK de release Android
flutter build apk --release --build-name=1.0 --build-number=1
```

> **Observação de SDK:** o projeto originalmente foi gerado com Flutter `3.50.x` / Dart `3.14.0` e está configurado na branch `Joao` com `sdk: ^3.13.0` para compatibilidade com Flutter `3.47.2` / Dart `3.13.2`.

## Mapa da Suíte de Testes (`app_zeladoria_feira/test/`)

| Arquivo de Teste | Cobertura |
| :--- | :--- |
| `test/onboarding_service_test.dart` | Leitura e persistência da flag `onboarding_visto_v1` em `SharedPreferences` |
| `test/sobre_onboarding_screen_test.dart` | Fluxo dos 3 slides, `Pular`/`Começar`, modo `Sobre` (`Fechar`/`Voltar ao Mapa`), `EcoMapeiaApp` gate inicial, responsividade `320×568` + fonte `2.0x`, modo paisagem e redimensionamento |
| `test/configuracoes_service_test.dart` | Persistência de preferências (`Notificações` e `Uso de Localização`) e `nomeCurto` das 5 categorias |
| `test/eco_mapeia_shell_test.dart` | Navegação das 4 abas, busca/filtros, abas `Todas`/`Minhas`/`Validadas`, switches, modais em `320×568` + fonte `1.5x`, guarda de double-tap e redimensionamento |
| `test/ocorrencia_service_test.dart` | Modelos (`UsuarioModel`, `OcorrenciaModel`), UTF-8, `Bearer` token, multipart e conflito `HTTP 409` |
| `test/security_test.dart` | Controles OWASP MASVS: limites de entrada, campos de senha, Fake GPS (`isMocked`), upload seguro e proteção contra double-tap |
| `test/admin_auth_test.dart` | Perfis de acesso (`UsuarioModel`), login administrativo híbrido, credenciais locais criptografadas em `FlutterSecureStorage`, bloqueio de conta inativa e troca de senha |
| `test/admin_service_test.dart` | Guarda `isAdmin`, moderação de ocorrências com justificativa obrigatória, CRUD de usuários/categorias (proteção NBR 10.004 e último admin), configurações, métricas/regiões e auditoria |
| `test/admin_pdf_and_charts_test.dart` | Geração de PDF binário válido (`%PDF-`), callback de entrega e gráficos nativos (`AdminEvolucaoLineChart`, `AdminCategoriasPieChart`) em largura compacta |
| `test/admin_secondary_screens_test.dart` | Modais de moderação de ocorrências e editor de categorias, tela `Minha Conta (Admin)` e tela `Cadastrar/Editar Usuário` |
| `test/admin_tabs_test.dart` | Abas `AdminDashboardTab`, `AdminRelatoriosTab` (incluindo exportação PDF) e `AdminGestaoTab` (5 pílulas de gestão) |
| `test/admin_panel_widget_test.dart` | Fluxo ponta a ponta: login admin → redirecionamento automático ao `AdminShellScreen` → moderação + Modo de Manutenção → logout → continuidade no modo cidadão + zero overflow em `320×568` (`1.5x`) e `1280×800` |
| `test/admin_review_fixes_test.dart` | Regressões de segurança e estabilidade da revisão final: isolamento de token local contra 401 EC2, fechamento de rotas admin no logout, preservação de promoção local em `/auth/me`, proteção contra colisão de ID/e-mail, badges `RESOLVIDA`/`INVALIDADA`, fronteiras de região e diálogo scrollável em `320×568` (`1.5x`) |
| `test/widget_test.dart` | Testes legados de `MapaPrincipalScreen`, `DetalhesOcorrenciaSheet`, `NovaDenunciaSheet`, `AuthScreen`, `AjudaScreen`, `ContatosScreen` e `ContaScreen` |

> **Credencial administrativa local (demonstração TCC / modo híbrido):** quando o backend EC2 não possuir conta com `perfil: "ADMIN"`, o aplicativo reconhece a credencial inicial `admin@ecomapeia.com.br` / `Admin@2026` (armazenada com hash SHA-256 no `FlutterSecureStorage` e editável via *Minha Conta (Admin)*).

> **Nota de ambiente (Flutter 3.47.2):** em `flutter test` completo, 2 testes pré-existentes de telas não alteradas (`AjudaScreen` em `widget_test.dart` e `NovaDenunciaSheet` em `security_test.dart`) falham por incompatibilidade de asserção/rótulo sob esta versão do SDK. Ao alterar qualquer código, execute os testes específicos do módulo alterado e verifique se nenhuma nova regressão foi introduzida na suíte completa.

## Fluxo Obrigatório de TDD

Para qualquer bugfix ou nova funcionalidade, siga a Skill especializada do projeto em [`.agents/skills/tdd-bugfix-e-desenvolvimento/SKILL.md`](../.agents/skills/tdd-bugfix-e-desenvolvimento/SKILL.md):
1. Identificação → 2. Reprodução em teste → 3. Falha confirmada (RED) → 4. Correção mínima (GREEN) → 5. Validação → 6. Regressão (`flutter analyze` + `flutter test`) → 7. Atualização da documentação.

## Regras de Manutenção da Documentação

1. **Sincronização obrigatória:** sempre que uma funcionalidade, tela, serviço, endpoint ou regra de negócio for criada, alterada ou removida, atualize imediatamente o arquivo correspondente em `docs/`.
2. **Registro no Mapa:** ao criar ou remover qualquer arquivo `.md` relevante, atualize o **Mapa da Documentação** no [`AGENTS.md`](../AGENTS.md).
3. **Zero duplicação:** evite copiar explicações longas no `AGENTS.md`; detalhe em `docs/` e referencie a partir do `AGENTS.md`.
4. **Sem referências mortas:** remova ou atualize referências a arquivos, classes ou fluxos que deixarem de existir.
5. **Base factual:** documente apenas o que existe no código-fonte ou nas normas adotadas pelo projeto — nunca invente endpoints, telas ou regras.

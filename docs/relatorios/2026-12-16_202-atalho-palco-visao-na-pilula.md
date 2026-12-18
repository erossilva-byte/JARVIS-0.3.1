# Bloco 202 — Atalho do palco e da visão na pílula (2026-12-16)

Fase 4 do roteiro: a sugestão extra **“atalho do palco/visão”** da pílula do
topo ganha dois botões no painel expandido — **Palco** e **Visão** — que abrem
as telas já existentes sem passar pela voz.

As telas `TelaJarvis.palco` e `TelaJarvis.visao` já existem e abrem por voz
(`AbrirTela.abrir`). O caminho novo reaproveita o mesmo trilho: o botão manda o
Android abrir o app com `JarvisAbrirTela.EXTRA_TELA`; o `MainActivity` já
traduz essa chave em intenção `tela`, e o app abre a página certa.

## O que foi feito

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| catálogo | núcleo | `AtalhoDaPilula`: ids `abrirPalco`/`abrirVisao`, rótulos “Palco”/“Visão”, chaves `palco`/`visao`; `telaDoJarvis` confere a chave no catálogo `TelaJarvis`; `porId` e `ids` | `core/atalho_da_pilula.dart` |
| pílula | núcleo | `TipoDeAcaoDaPilula.abrirTela`; `AcaoDaPilula.de` devolve `abrirTela` para os ids dos atalhos e expõe `AcaoDaPilula.idsDosAtalhos` | `core/acoes_da_pilula.dart` |
| execução | serviço | `AcoesDaPilulaService.receber` confirma o toque de tela sem virar comando, tarefa ou fala (quem abre a página é a intenção do Android) | `services/acoes_da_pilula_service.dart` |
| Android | Android | linha “Palco” e “Visão” no painel; `abrirTelaDoJarvis(chave)` abre o `MainActivity` com `JarvisAbrirTela.EXTRA_TELA`, `NEW_TASK` e `SINGLE_TOP`; o id vai também pelo canal `aoAcao` | `android/JarvisIlha.kt` |
| testes | Dart puro | novo `tool/atalho_da_pilula_test.dart`: ids, rótulos, chaves, catálogo de telas e ação da pílula | `tool/atalho_da_pilula_test.dart` |
| testes | Dart puro | 4 verificações novas em `tool/acoes_da_pilula_test.dart` | `tool/acoes_da_pilula_test.dart` |
| testes | Flutter | 1 teste novo em `test/acoes_da_pilula_service_test.dart`: os dois atalhos são reconhecidos sem comando nem fala | `test/acoes_da_pilula_service_test.dart` |

## Verificações

- `dart run --enable-asserts tool/atalho_da_pilula_test.dart`: OK.
- `dart run --enable-asserts tool/acoes_da_pilula_test.dart`: OK.
- `flutter test test/acoes_da_pilula_service_test.dart`: OK (18 testes).
- `flutter analyze --no-pub`: limpo.
- Suíte Flutter completa: OK.
- `python3 tests/test_dart_core.py`: OK.
- Contratos 202, 201, 200, 197, 193, `test_sistema_android`,
  `test_acessibilidade`, preflitos Android/interface e `test_ci_flutter`: OK.
- CHANGELOG intacto (`## 2.2.0`).

## Limites

- Nada foi rodado em aparelho físico; o Kotlin (`JarvisIlha`) não compila neste
  ambiente. O toque nos botões foi conferido por contrato e pela leitura do
  código, não por toque real.
- O atalho abre as telas pelo mesmo caminho da intenção do sistema; se o app
  não estiver com o motor ativo, o Android abre o app e a intenção é consumida
  na abertura (`intencaoInicial`). Se o Android não aceitar o `startActivity`
  (sem atividade), nada abre e não há aviso na tela.
- O palco abre vazio (sem assunto inicial) e a visão abre a página normal; a
  pílula não passa pedido de pesquisa nem tipo de palco.
- Nada foi commitado.

# Bloco 194 — A pílula mostra o estado real do aparelho (2026-12-15)

Fase 4 do roteiro: a pílula do topo mostra hora, estado do áudio, estado do
JARVIS (ouvindo/pausado/erro), modo ativo (azul no JARVIS, vermelho no ULTRON),
bateria, faixa e os quatro botões com o rótulo certo.

O bloco 154 ligou a pílula ao Flutter, mas declarou nos limites que o retrato
ainda era de fachada: bateria `?`, áudio “quieto”, fase de escuta fixa em
`idle` e botões sempre no estado de ligar. Lia-se apenas a persona e a hora.

## O que foi feito

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| leitura das fontes | núcleo | `LeituraDaPilula.deFontes`: bateria (só 0–100), carregando, sessão de mídia (`tocando`, título, artista, posição), lanterna e mudo (`volume <= 0`); fonte ausente ou inválida fica nula/silêncio/falsa, sem número inventado | `core/leitura_da_pilula.dart` |
| retrato com os botões | núcleo | `PilulaViva.montar` aceita `lanternaAcesa`, `musicaTocando` e `mudo`; `mudou` reenvia o retrato quando um desses estados muda o rótulo do toque | `core/pilula_viva.dart` |
| leitura no serviço | serviço | `PilulaService` ganha `lerAparelho`, `lerMidia` e `lerComandos` (padrão `AparelhoService.status`, `AparelhoService.midiaAtual`, `ExecutorComandosAndroid.estado`) e a fase real do `jarvisKwsController`; `lerRetrato()` lê as três fontes em separado e cai para o valor honesto se uma falhar; `iniciar` e `atualizar` usam a leitura | `services/pilula_service.dart` |
| testes | Dart puro | 39 verificações: bateria, carregamento, faixa, posição, artista, pausada, sem título, fontes ausentes, bateria fora da faixa, rótulos dos botões e `mudou` | `tool/leitura_da_pilula_test.dart` |
| testes | Flutter | 3 novos testes: retrato com bateria/faixa/botões reais, reenvio quando o aparelho muda e queda honesta quando todas as fontes falham | `test/pilula_service_test.dart` |

## Verificações

- `dart run --enable-asserts tool/leitura_da_pilula_test.dart`: 39 verificações, 0 falhas.
- `flutter test test/pilula_service_test.dart`: 12 testes OK.
- `flutter analyze --no-pub`: limpo.
- Suíte Flutter completa: 814 testes OK.
- `python3 tests/test_dart_core.py`: OK (inclui o teste puro novo).
- Contratos 194, 193, 192, 191, 190, 154, 150, testes de timbre e personalidade
  Flutter, preflitos Android e interface e `test_ci_flutter`: OK.
- CHANGELOG intacto (`## 2.2.0`).

## Limites

- Nada foi rodado em aparelho físico: a bateria, a sessão de mídia e a escuta
  foram exercitadas com fontes falsas; a leitura real depende da ponte Android.
- Ainda não entram no retrato: tela bloqueada, microfone/câmera em uso e app em
  foco (para esconder em vídeo/jogo). A tela bloqueada o Android já confere no
  desenho; as outras duas precisam de fonte que ainda não existe.
- A duração da faixa não é informada pela sessão lida hoje; a barra de progresso
  fica em zero em vez de inventar tempo.
- O relógio de atualização continua de 30 s: bateria e faixa andam a cada tique,
  não em tempo real.
- “Mudo” é o volume de mídia em zero; o modo silencioso do aparelho (toque) não
  muda o botão.
- Nada foi commitado.

# Bloco 205 — Estado de áudio falando/ouvindo na pílula (2026-12-16)

Fase 4 do roteiro: o conteúdo da pílula pede **estado de áudio** (falando,
ouvindo, tocando música ou quieto). Os estados `falando` e `ouvindo` existiam
no enum desde o bloco 150, mas a leitura só produzia `tocando` ou `silencio`;
a pílula nunca mostrava “falando” nem “ouvindo”.

## O que foi feito

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| prioridade | núcleo | `audioDaPilula(falando:, ouvindo:, tocando:)`: falando > ouvindo > tocando > silêncio | `core/audio_da_pilula.dart` |
| leitura | núcleo | `LeituraDaPilula.deFontes` recebe `falando` e `ouvindo` e usa a regra; a faixa continua lida mesmo com fala por cima | `core/leitura_da_pilula.dart` |
| fala | serviço | `FalaJarvis` mantém contador de falas ativas: `falando` verdadeiro enquanto fala (voz externa ou do aparelho), falso no fim e em `parar`; `aoMudarFala` avisa o começo e o fim | `services/fala_jarvis.dart` |
| captura | serviço | `KwsController.capturando` fica verdadeiro no acordar da palavra e no status “Ouvindo…”, e falso em “Processando…”, resultado, erro ou falha; espelha em `EstadoVoz.microfoneAberto` (que também segura a fala para não se auto-ativar) | `services/kws_controller.dart` |
| pílula | serviço | `PilulaService` lê `FalaJarvis.falando` e `EstadoVoz.microfoneAberto` (injetores `falando`/`ouvindo`), passa à leitura e pede `atualizar()` imediato quando a fala ou a captura mudam, sem esperar o relógio de 30 s | `services/pilula_service.dart` |
| testes | Dart puro | novo `tool/audio_da_pilula_test.dart` | `tool/audio_da_pilula_test.dart` |
| testes | Flutter | novo `test/audio_da_pilula_test.dart`: 4 testes (fala, parar, captura KWS e retrato da pílula com música) | `test/audio_da_pilula_test.dart` |

## Verificações

- `dart run --enable-asserts tool/audio_da_pilula_test.dart`: OK.
- `flutter test test/audio_da_pilula_test.dart test/fala_jarvis_test.dart test/kws_controller_test.dart test/pilula_service_test.dart`: OK.
- `flutter analyze --no-pub`: limpo.
- Suíte Flutter completa e `python3 tests/test_dart_core.py`: resultados no fechamento.
- Contratos 205 e vizinhos, preflitos e `test_ci_flutter`: OK.
- CHANGELOG intacto (`## 2.2.0`).

## Limites

- Nada foi rodado em aparelho físico; o desenho no Kotlin já usa `audioTexto`
  que chega no mapa, e foi conferido por contrato.
- `falando` cobre a fala de resposta (`FalaJarvis.falar` e `falarEmFluxo`). Com
  a voz externa em fluxo, o estado vale enquanto o MP3 toca; com a voz local em
  fila (`falarEmFila`), vale o retorno do canal, que pode encerrar antes do
  fim do áudio no aparelho.
- `ouvindo` vem dos eventos do KWS (acordar e reconhecimento do comando). Se o
  Android matar o serviço no meio da captura sem mandar resultado nem erro, o
  estado só volta a falso na próxima leitura que disser captura fechada.
- O relógio de atualização da pílula continua em 30 s; a fala e a captura
  pedem atualização imediata, mas a bateria e a faixa seguem no tique.
- Nada foi commitado.

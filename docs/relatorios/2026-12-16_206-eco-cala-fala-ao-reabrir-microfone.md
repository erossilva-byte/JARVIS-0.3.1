# Bloco 206 — Eco: calar a fala quando o microfone reabre (2026-12-16)

Fase 3 do roteiro: “Eco: cancelar o TTS quando o microfone reabre (barge-in
já existe; amarrar ao foco)”. O anti-eco existente só olhava o microfone
**antes** de falar (`planejarFala` espera o microfone fechar). Se a palavra de
ativação acorda no meio de uma resposta, o TTS continuava falando por cima da
captura do comando — e o JARVIS podia ouvir a própria voz.

## O que foi feito

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| regra | núcleo | `capturaAbriu(antesCapturando:, capturando:)` só é verdadeiro na transição fechada → aberta; `deveCalarFalaNaCaptura(falando:, capturando:, jaEstavaCapturando:)` exige fala ativa nessa abertura | `core/eco_da_fala.dart` |
| captura | serviço | `KwsController._definirCaptura` guarda o estado anterior, aplica a regra com `FalaJarvis.falando` e chama `pararFala` uma vez por abertura; status “Ouvindo…” repetido com a captura já aberta não cala de novo; `dispose` zera a captura | `services/kws_controller.dart` |
| parar fala | serviço | `pararFala` injetável (teste); padrão `FalaJarvis().parar()` com falha engolida quando não há canal de voz | `services/kws_controller.dart` |
| testes | Dart puro | novo `tool/eco_da_fala_test.dart`: transição e regra (9 verificações) | `tool/eco_da_fala_test.dart` |
| testes | Flutter | novo `test/eco_da_fala_test.dart`: 3 testes (acordar cala o TTS, status repetido não cala de novo, sem fala não chama parar) | `test/eco_da_fala_test.dart` |

## Verificações

- `dart run --enable-asserts tool/eco_da_fala_test.dart`: OK.
- `flutter test test/eco_da_fala_test.dart test/kws_controller_test.dart test/fala_jarvis_test.dart test/audio_da_pilula_test.dart`: OK.
- `flutter analyze --no-pub`: limpo.
- Suíte Flutter completa e `python3 tests/test_dart_core.py`: resultados no fechamento.
- Contratos 206 e vizinhos, preflitos e `test_ci_flutter`: OK.
- CHANGELOG intacto (`## 2.2.0`).

## Limites

- Nada foi rodado em aparelho físico. A parada real do TTS e do MP3 externo
  depende do canal de voz do Android; aqui foi exercitada com vozes falsas.
- O gancho vive na captura do KWS (acordar e status “Ouvindo…”). Se outra tela
  abrir o microfone sem passar pelo `KwsController`, o eco não é calado por
  esta regra.
- A voz de segundo plano do Android (`KwsForegroundService`) tem o próprio
  caminho de calar ao virar o aparelho; este bloco cobre a fala do Flutter.
- Nada foi commitado.

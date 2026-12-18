# Bloco 208 — Perda de foco de áudio pausa a fala (2026-12-17)

Fase 3 do roteiro: “AUDIOFOCUS_LOSS para pausar a própria fala quando outra
coisa assume”. O listener de `JarvisFocoAudio` só contava a perda (`perdas`) e
a fala do JARVIS continuava por cima de ligação, outro assistente ou player que
tomou o foco do som.

## O que foi feito

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| regra | núcleo | `MudancaDeFoco` (`ganho`, `perda`, `perdaTemporaria`, `perdaParaAbaixar`, `outra`) e `AcaoNaMudancaDeFoco` (`nada`, `pausar`); perda definitiva ou temporária pausa; abaixar, ganho e desconhecida não; `pausaAFalaNaMudancaDeFoco` | `core/perda_de_foco.dart` |
| aviso | Android | `definirAvisoDePerda(aviso)`; na perda incrementa `perdas`, zera `comFoco` e `pedido` (para o próximo `pedir` voltar a pedir o foco) e chama o aviso; `AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK` não pausa | `android/JarvisFocoAudio.kt` |
| fala | Android | `JarvisVoz` registra o aviso no `init`; `pausarPorPerdaDeFoco` para TTS e MP3, limpa as frases ativas, solta o foco e avisa quem esperava o fim; `shutdown` limpa o aviso | `android/JarvisVoz.kt` |
| testes | Dart puro | novo `tool/perda_de_foco_test.dart`: 15 verificações | `tool/perda_de_foco_test.dart` |
| testes | Flutter | novo `test/perda_de_foco_test.dart`: 3 testes da regra | `test/perda_de_foco_test.dart` |

## Verificações

- `dart run --enable-asserts tool/perda_de_foco_test.dart`: 15 OK.
- `flutter test test/perda_de_foco_test.dart`: 3 OK.
- `flutter analyze --no-pub`: limpo.
- Contrato 208 e vizinhos, preflitos Android/interface: OK.
- Suíte Flutter completa: 859 testes OK.
- `python3 tests/test_dart_core.py`: OK (com o teste puro da perda de foco).
- CHANGELOG intacto (`## 2.2.0`).

## Limites

- A pausa é um “parar”: o TextToSpeech do Android não tem pausa/retomada, então
  a frase interrompida não continua de onde parou. O MP3 externo também para.
- `AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK` não muda o volume do JARVIS: o Android
  abaixa o stream sozinho; só a perda definitiva ou temporária para a fala.
- Kotlin não compila neste ambiente; a lógica nativa foi conferida por leitura
  e por contrato, não por execução em aparelho.
- Nada foi rodado em aparelho físico; nada foi commitado.

# Bloco 160 — Fase 6: confirmação sonora distinta por conjunto

Data: 2026-12-10. Sem bump de versão: o CHANGELOG só ganha seção na publicação.

## O que faltava na Fase 6

O roteiro pede que a ativação confirme por som — e que a confirmação seja
**distinta por conjunto**, para a pessoa saber qual assistente acordou antes de
falar. Até o bloco 159 o app era mudo na ativação: nenhum tom, e a tela também
não dizia ao ouvido o que esperar.

Restam na fase, para os próximos blocos: o teste de 50 falas em aparelho real e
a gravação dos conjuntos como arquivos empacotados.

## O que este bloco entrega

- **Desenho no núcleo** (`core/confirmacao_ativacao.dart`):
  - JARVIS: dois bipes de 70 ms, com 80 ms de pausa — 220 ms no total;
  - ULTRON: um alerta de 110 ms, sem repetição;
  - `distintas()`, `duracaoTotal`, `cabeNoTempo` (limite de 400 ms),
    `descricao` e `de(persona)`. Dart puro, sem sorteio.
- **Som no Android** (`KwsForegroundService.kt`): `tocarConfirmacao()` toca
  `TONE_PROP_BEEP` duas vezes no JARVIS e `TONE_CDMA_ABBR_ALERT` uma vez no
  ULTRON. O `ToneGenerator` é criado na primeira confirmação e liberado no
  `onDestroy`.
- **Ordem certa**: o som vem **depois** do filtro de disparo cruzado (não
  confirma palavra do conjunto errado) e **antes** de abrir o microfone.
- **Falha de som nunca cala a escuta**: os `try/catch` engolem o erro. Sem
  `ToneGenerator`, o aviso fica mudo e a conversa continua.
- **Tela de ativação**: a seção do ULTRON mostra "um toque curto e grave, sem
  repetição", com chave `hotword-ultron-confirmacao`.

## Testes

- `tool/confirmacao_ativacao_test.dart` — 24 verificações de desenho, contagem
  de toques, pausa, duração, validade, descrição e estabilidade. Registrado em
  `tests/test_dart_core.py`.
- `test/hotword_ultron_card_test.dart` — confere o texto e a chave da
  confirmação na seção.
- `tests/test_bloco_160.py` — este contrato, em `npm run test:all`.

## Limites, ditos sem enfeite

- **Nada tocou em aparelho físico.** Não medi o volume nem se o tom sai audível
  por cima da música. O contrato prende código e ordem, não som.
- **`ToneGenerator` não escolhe frequência.** O tom é o do sistema; os nomes
  "grave" e "agudo" descrevem o tom escolhido, não uma medida. Se o aparelho
  não tiver `TONE_CDMA_ABBR_ALERT`, a confirmação do ULTRON pode sair igual à
  do JARVIS — o contrato não consegue prever isso.
- **Não há ajuste para desligar o som.** Quem usa fone no silencioso ainda ouve
  o bipe, porque o canal é `STREAM_MUSIC`. Um ajuste fica para outro bloco.
- **A confirmação não diz qual linha disparou.** Ela diz o modo, não a variante
  do ULTRON.

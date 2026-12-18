# Bloco 156 — Fase 6: palavra de ativação por modo

Data: 2026-12-09. Sem bump de versão: o CHANGELOG só ganha seção na publicação.

## O que a Fase 6 pede

Um conjunto de ativação **por modo**, com regra dura: só um conjunto armado por
vez. No ULTRON, "Jarvis" não acorda; no JARVIS, "Ultron" não acorda. O ULTRON
tem limiar próprio (palavra curta confunde) e a troca de persona precisa rearmar
o detector sem deixá-lo surdo.

## O que este bloco entrega

- **`core/hotword_por_modo.dart`** — o conjunto do ULTRON com três linhas que o
  vocabulário do modelo aceita: `▁ UL T RO N`, `▁ U T RO N`, `▁ AL T RO N`.
  Cada linha fecha a palavra letra a letra.
- **Um conjunto por vez** — `linhasArmadas` escolhe o conjunto da persona em
  vigor. Se o conjunto do ULTRON ainda não estiver gravado, ele arma o do JARVIS
  em vez de ficar mudo, e `completo` diz que falta o conjunto próprio.
- **Guarda cruzada** — `aceita` recusa a palavra do outro modo. A guarda segue o
  conjunto realmente armado, inclusive na queda.
- **Limiar próprio** — o ULTRON soma dez pontos à sensibilidade escolhida, preso
  em 0–100.
- **Chaves separadas** — `jarvis.hotword.linhas.ultron` para o ULTRON;
  `jarvis.hotword.linhas` continua sendo do JARVIS. A persona fica em
  `jarvis.persona.modo`, a mesma que o app já grava.
- **`services/hotword_modo_service.dart`** — rearme na troca: grava o conjunto do modo, garante a
  chave da persona e pede `aplicarHotword` ao detector. Devolve `(gravou,
  rearmou)` para ninguém prometer uma escuta que não existe. A conversa e o
  serviço de troca chamam esse caminho depois do takeover.
- **Android `KwsForegroundService`** — lê a persona e escolhe o conjunto;
  filtra o disparo cruzado em `aceitaNoModo`; usa `sensibilidadeDoModo` no motor;
  o diagnóstico conta as frases do conjunto armado.

## Testes

- `tool/hotword_modo_test.dart` — 54 verificações em Dart puro: tokens contra o
  `tokens.txt` (modelo ou referência), palavra fechada letra a letra, três
  variantes, conjuntos distintos, guarda cruzada nas duas direções, queda para o
  JARVIS, chaves, limiar e avisos.
- `test/hotword_modo_service_test.dart` — 6 testes com ponte falsa: grava o
  ULTRON sem tocar no JARVIS, grava o JARVIS sem apagar o ULTRON, aplica e
  rearma, ponte caída não vira promessa, falha ao gravar não tenta rearmar e o
  conjunto atual segue a persona.
- `tests/test_bloco_156.py` — este contrato, em `npm run test:all`.

## Limites, ditos sem enfeite

- **Nada rodado em aparelho físico.** Os tokens foram conferidos contra o
  vocabulário versionado, não contra o modelo baixado; o Kotlin não foi
  compilado nem o microfone aberto. A taxa de falso positivo e falso negativo do
  roteiro (50 falas por modo, com TV ligada) **não foi medida** — é a próxima
  conferência, e só o aparelho responde.
- **O log de disparos (últimos 20, com confiança) não existe neste bloco.** É a
  outra metade do item de calibração da Fase 6.
- **A tela de ativação ainda mostra o conjunto do JARVIS.** O serviço e o motor
  já trabalham por modo; a tela ganhar a seção do ULTRON fica para o próximo
  bloco.
- **Sem o conjunto do ULTRON gravado, o detector cai para o do JARVIS.** É
  melhor ouvir do que ficar surdo, mas nesse estado o ULTRON acorda com
  "Jarvis" — a queda é dita no relatório e em `completo`, não escondida.

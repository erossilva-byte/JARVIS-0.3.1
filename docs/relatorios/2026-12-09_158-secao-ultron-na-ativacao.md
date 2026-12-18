# Bloco 158 — Fase 6: seção do ULTRON na tela de ativação

Data: 2026-12-09. Sem bump de versão: o CHANGELOG só ganha seção na publicação.

## O que faltava

O bloco 156 armou o conjunto do ULTRON e o bloco 157 registrou os disparos. A
tela de ativação, porém, continuava mostrando só o conjunto do JARVIS: a pessoa
não via quais palavras o ULTRON escuta, nem se aquele conjunto está no ar.

## O que este bloco entrega

- **Estado no núcleo** (`core/hotword_por_modo.dart`) — `armadoAgora`,
  `estadoDoConjunto` (**armado agora** / **em espera**), `motivoDoEstado` e
  `resumoDoConjunto` (linhas e limiar). A regra fica no núcleo, não no desenho.
- **Seção na tela** (`services/hotword_ultron_card.dart`) — cartão vermelho do
  ULTRON com:
  - o estado do conjunto e o motivo ("JARVIS está no comando; este conjunto fica
    dormindo até a troca de modo");
  - as três linhas com a dica de pronúncia (Ultron, Utron, Altron);
  - o resumo "3 linha(s) · limiar 85% com a sensibilidade padrão";
  - o aviso de que só um conjunto fica armado por vez e que o do JARVIS continua
    guardado.
- **Sem interruptor**: o conjunto segue o modo e a troca rearma o detector. Um
  switch aqui prometeria uma escuta que o modo não permite; o teste de widget
  confere que não existe `Switch`.
- **Tela de voz** — a seção entra depois do cartão de disparos e antes das
  frases do JARVIS.

## Testes

- `test/hotword_ultron_card_test.dart` — 5 testes de widget: em espera com o
  JARVIS, as três linhas com dica, armado com o ULTRON, ausência de interruptor
  e leitura da persona ativa quando ninguém passa persona.
- `tool/hotword_modo_test.dart` — mais 8 verificações: `armadoAgora` nas duas
  direções, rótulos "armado agora"/"em espera", motivo citando a palavra
  recusada, motivo em espera citando quem está no comando e o resumo com linhas
  e limiar.
- `tests/test_bloco_158.py` — este contrato, em `npm run test:all`.

## Limites, ditos sem enfeite

- **Nada rodado em aparelho físico.** A seção foi vista em teste de widget; a
  escuta real do ULTRON continua sem medição.
- **Não dá para escolher quais linhas do ULTRON ligar.** O conjunto é fixo e o
  teste de tokens garante que cada linha fecha a palavra; uma seleção por
  variante, como a do JARVIS, fica para outro bloco.
- **A seção não mostra a confiança nem o histórico.** Os disparos ficam no
  cartão do bloco 157; aqui só o estado do conjunto.
- **Com o ULTRON sem conjunto próprio gravado, a tela diz "armado agora"** se o
  modo é ULTRON, mesmo quando o motor caiu para o conjunto do JARVIS. A queda é
  dita em `completo` no núcleo, mas a seção ainda não mostra esse aviso — é o
  próximo ajuste.

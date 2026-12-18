# Bloco 165 — Fase 7: continuidade da resposta longa

Data: 2026-12-10. Sem bump de versão: o CHANGELOG só ganha seção na publicação.

## O que faltava na Fase 7

A tabela da fase pede o `ResponseContinuityService` do ULTRON: não perder a
resposta quando o app vai para o segundo plano. No JARVIS o texto já fica
escrito na conversa, mas a **fala** é cortada no limite do plano (1800
caracteres normal, 600 em economia, 320 no modo essencial). Quem estava ouvindo
perdia o resto sem aviso, e ao voltar ao app nada oferecia continuar.

## O que este bloco entrega

- **Regras no núcleo** (`core/continuidade_resposta.dart`):
  - **de onde parou** — o trecho que a voz falou é localizado no texto completo;
    sem certeza da posição, nada é guardado (nada de resto inventado);
  - **validade** — 20 minutos; depois disso o resto não interessa e o registro
    é apagado;
  - **partes** — o restante é dividido em trechos de até 300 caracteres,
    cortando em pausa, para a voz econômica não cortar de novo;
  - **resumo e amostra** — “interrompida há 5 min · 3 parte(s) · voz” e a
    primeira frase do resto;
  - **JSON** — texto, falado, hora e origem; registro inválido é descartado.
- **Fala** (`fala_jarvis.dart`): passa a guardar `ultimoFalado`, o trecho que
  realmente saiu — nas duas formas de falar (resposta inteira e em fluxo).
- **Conversa** (`voice_conversation_page.dart`): depois de falar, compara o
  texto com o trecho falado e grava o resto. Falha de armazenamento não muda a
  conversa nem apaga o texto.
- **Armazenamento** (`services/continuidade_resposta_store.dart`): chave
  `jarvis.resposta.continuidade`, JSON, um pendente por vez; expirado ou
  ilegível devolve `null`.
- **Cartão** (`services/continuidade_resposta_card.dart`): “Resposta
  interrompida”, resumo, amostra, “Continuar de onde parou” (fala as partes e
  limpa) e “Descartar”. Sem voz, o pendente fica guardado e o cartão diz.
- **Tela** (`segundo_plano_page.dart`): o cartão aparece no fim da tela de
  segundo plano, que é onde a pessoa volta depois de sair do app.

## Testes

- `tool/continuidade_resposta_test.dart` — 45 verificações: de onde parou,
  reticências do recorte, validade de 20 minutos, partes (limite, pausa e texto
  preservado), resumo, amostra, `comMaisFalado` e JSON.
- `test/continuidade_resposta_card_test.dart` — 6 testes de widget: sem
  pendente, com pendente, continuar fala as partes e limpa, falha de voz
  mantém guardado, descartar apaga e expirado não aparece.
- `tests/test_bloco_165.py` — este contrato, em `npm run test:all`.

## Limites, ditos sem enfeite

- **Não continua sozinho.** O cartão espera o toque em “Continuar de onde
  parou”; nada fala no segundo plano sem pedido. O roteiro fala em serviço; o
  que existe aqui é o estado guardado e o botão.
- **Só a fala é retomada.** O texto nunca se perde — ele já estava na conversa;
  o que este bloco recupera é o áudio que o limite cortou.
- **Um pendente por vez.** Uma resposta nova cortada substitui a anterior.
- **Depende de a síntese do aparelho responder.** Sem voz, o pendente fica
  guardado e pode ser ouvido depois; não há promessa de áudio.
- **Nada rodado em aparelho físico.** Nenhuma fala real foi cortada e retomada;
  os testes usam texto e voz de mentira.

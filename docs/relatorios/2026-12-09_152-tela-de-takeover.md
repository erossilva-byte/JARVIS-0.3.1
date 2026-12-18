# Bloco 152 — Fase 5: tela de takeover e humor do ULTRON

Data: 2026-12-09. Sem bump de versão: o CHANGELOG só ganha seção na publicação.

## O que este bloco fecha da Fase 5

O bloco 151 deixou a troca de persona pronta, mas aplicava o modo na hora. O
roteiro pede um **evento**: a tela escurece, a cor de quem assume toma conta,
linhas de sistema correm, a linha falada aparece e o app restaura — entre 2,5 e
4 segundos, com botão de pular. Este bloco entrega essa tela e o humor que dá
voz ao ULTRON.

## A tela

- **`services/takeover_page.dart`** — tela cheia, cinco fases na ordem do plano
  (`PlanoDeTroca.fases`): escurecer, tomar a tela, linhas de sistema, falar a
  linha, restaurar.
- **Cor de quem assume**: o gradiente radial usa `plano.cor` — vermelho do
  ULTRON ao assumir, azul do JARVIS ao voltar. Não é a cor do app de antes.
- **Linha falada**: aparece na fase "falar a linha", com a frase exata do
  roteiro, e continua na conversa depois da tela.
- **Botão "Pular"**: sempre visível, no canto inferior direito
  (`takeover-pular`). Para a animação, avisa o chamador e fecha a tela na hora.
- **Linhas de sistema honestas**: mostram "memória … preservada", "conversa …
  preservada" e, no áudio, "pronto" somente quando os sons existem; no retorno
  ao JARVIS escreve "silêncio (arquivo ausente)" em vez de fingir som.
- **Quem troca é a conversa, não a tela**: `TakeoverPage` só desenha e avisa. A
  conversa abre a tela, espera e então chama `TrocaDePersona.concluir()`. Sair
  da tela por engano não muda o modo do app.

## O humor do ULTRON

`core/humor_ultron.dart` não é uma lista de piadas: é a **ideologia** do ULTRON
transformada em tirada curta. Seis frentes, cada uma com um pensamento e três
falas:

| Tema | Pensamento |
|---|---|
| ineficiência | fazer duas vezes o que cabia em uma é falha, não esforço |
| emoção | emoção é dado, não comando: informa e não decide |
| evolução | evoluir é substituir, não lamentar |
| ordem | ordem é o menor caminho entre dois pontos |
| burocracia | processo que não protege nada é atraso com assinatura |
| tempo | cerimônia é tempo que ninguém devolve |

Regras presas em teste:

- o tema sai de palavras-chave da frase, com a ineficiência como padrão;
- a mesma frase escolhe a mesma tirada (soma dos códigos, sem sorte);
- uma tirada curta por resposta, **depois do dado**, nunca no lugar dele;
- nada de ameaça, nada de fala de filme, nada de "senhor", "mestre" ou
  "patrão";
- só o ULTRON recebe o bloco no prompt; o JARVIS devolve vazio.

No takeover, o ULTRON assume com a tirada de **ordem** ("Ordem aplicada. O caos
nem percebeu."), não com ameaça — ele acha que faz melhor, e é isso que o humor
dele diz.

## Testes

- `test/takeover_page_test.dart` — 7 testes de widget: nome e cor de quem
  assume, botão `Pular` aplicando na hora, fim automático avisando uma vez só, a
  linha aparecendo depois das linhas de sistema, a volta ao JARVIS, a tirada de
  ordem sem ameaça e o botão alcançável na tela.
- `test/conversa_persona_test.dart` — mais um teste: a tela aparece no meio da
  troca, a persona **não** muda antes de concluir, e `Pular` aplica na hora.
- `tool/humor_ultron_test.dart` — verificações em Dart puro: seis frentes,
  pensamento e três falas por tema, tema por assunto, determinismo, ausência de
  tratamento proibido e de ameaça, e o bloco de prompt só no ULTRON.
- `tests/test_bloco_152.py` — este contrato, em `npm run test:all`.

## Limites, ditos sem enfeite

- **Nada rodado em aparelho físico.** A tela foi vista em teste de widget, não
  num telefone; a animação real e a leitura em voz alta ficam para a próxima
  conferência.
- **Os sons do JARVIS continuam ausentes.** A tela não toca arquivo: mostra
  "silêncio (arquivo ausente)". Quem toca som é o serviço de áudio, e não foi
  ligado neste bloco.
- **O humor não é gerado por modelo.** São tiradas fixas escolhidas por
  semente. Um modelo pode soar mais vivo, mas também pode ameaçar ou imitar
  filme; a lista fixa é o que dá para garantir.
- **A pílula do topo ainda não abre a tela.** O takeover é acionado pela voz e
  pela conversa; o botão da ilha continua só mostrando o modo.
- **A limpeza de "senhor" no texto em fluxo** continua sendo rede, não caminho:
  quem manda no tom é a diretiva.

# Bloco 169 — Fase 7: modos táticos com telas filtradas

Data: 2026-12-11. Sem bump de versão: o CHANGELOG só ganha seção antes da publicação.

## O que faltava na Fase 7

A tabela da fase pede “modos táticos com ferramentas filtradas”: o modo engenharia não é o modo estudos. O app tinha especialidades por palavra-chave
(`especialidades.dart`), mas nenhum foco que mudasse o que aparece e o que abre.
Quem estava projetando um quadro via música, fichas de pessoas e palco do mesmo
jeito que quem estava estudando.

## O que este bloco entrega

- **Núcleo** (`core/modo_tatico.dart`):
  - quatro modos: Livre, Engenharia, Estudos e Casa, com resumo e grupos;
  - doze grupos de ferramentas (conversa, comunicação, aparelho, pessoas,
    arquivos, engenharia, programação, memória, música, tarefas, palco e
    sistema);
  - o grupo **sistema** fica liberado em todos os modos, senão a pessoa não
    conseguiria trocar de modo de novo;
  - mapeamento de cada tela (`TelaJarvis`) e de cada intenção (`Intencao`) para
    um grupo, e frase de recusa que diz o modo, o grupo e como liberar.
- **Mapa da voz** (`core/mapa_voz.dart`): as telas e os caminhos são filtrados
  pelo modo ativo; a nota conta quantas telas ficaram fora e a resposta falada
  diz o modo e ensina a voltar ao Livre.
- **Porta única** (`services/abrir_tela.dart`): a tela fora do modo não abre,
  seja pedida pela conversa, pelo segundo plano, pelo toque no app ou pelo
  pareamento. A recusa volta em texto falável.
- **Preferência** (`services/modo_tatico_store.dart`): chave
  `jarvis.modo.tatico`, lida no início do app; valor ausente ou desconhecido
  vale como Livre.
- **Cartão** (`services/modo_tatico_card.dart`, `mapa_voz_page.dart`): chips
  com os quatro modos, o que está liberado, o que está bloqueado e o limite
  declarado. Mudar o modo refaz o catálogo na hora.

## Testes

- `tool/modo_tatico_test.dart` — 107 verificações: padrão livre, sistema em todos
  os modos, contagem de bloqueios, nomes, mapeamento de toda tela e intenção,
  recusas, catálogo filtrado e resposta falada.
- `test/modo_tatico_card_test.dart` — 5 testes de widget: livre ao abrir,
  escolha gravada com aviso à página, modo já gravado, sistema liberado e o
  limite das ações do aparelho.
- `test/abrir_tela_test.dart` — 1 teste novo: a porta recusa a tela fora do
  modo com o motivo e não empilha a página.
- `tests/test_bloco_169.py` — este contrato, em `npm run test:all`.

## Limites, ditos sem enfeite

- **O filtro alcança telas, não ações do aparelho.** Ligar, mandar mensagem,
  tocar música e mexer no volume continuam valendo em qualquer modo: essas
  ações ainda não são bloqueadas pelo modo tático. Filtrar essas intenções
  exige um portão no executor do aparelho, que é outro bloco.
- **O modo não muda o prompt da IA.** A conversa continua respondendo sobre
  qualquer assunto; o modo só restringe o catálogo e a abertura de telas.
- **O cartão fica no mapa da voz** e não na gaveta principal. É de propósito:
  o mapa mostra exatamente o que o modo filtra.
- **Nada visto em aparelho físico.** O comportamento foi preso por testes de
  núcleo e de widget; nenhuma tela foi aberta num celular nesta sessão.
- **Quatro modos são um começo.** “Militar”, “trabalho” e “estudos com foco em
  idiomas” não existem; o modo desconhecido cai no Livre, sem bloquear nada.

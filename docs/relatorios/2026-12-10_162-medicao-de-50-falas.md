# Bloco 162 — Fase 6: medição de 50 falas por modo

Data: 2026-12-10. Sem bump de versão: o CHANGELOG só ganha seção na publicação.

## O que faltava na Fase 6

O aceite da fase pede **50 falas por modo em ambiente com TV ligada**, medindo
falso positivo e falso negativo por conjunto. O app tinha o detector, os dois
conjuntos e o registro de disparos — mas nenhum lugar para anotar as tentativas.
Sem isso, a medição dependia de papel e caneta, e o resultado nunca entrava no
aparelho.

Com este bloco, a fase tem todos os instrumentos. O que resta é a medição de
verdade, em aparelho físico, com a voz de quem usa.

## O que este bloco entrega

- **Núcleo** (`core/medicao_ativacao.dart`):
  - `FalaMedida` (persona, acordou, hora) com JSON e descarte de registro
    corrompido;
  - `MedicaoDaAtivacao` com total, acertos, taxa por persona, alvo de 50,
    limite de 200 tentativas, `porcentagemDe` e `resumoDe`;
  - taxa `null` quando não há tentativa — "sem medição" não é "0%".
- **Armazenamento** (`services/medicao_ativacao_store.dart`), com limite de
  duas centenas de tentativas guardadas: chave
  `jarvis.hotword.medicao`, JSON em lista. Registro inválido é descartado. Há
  `registrar` e `limpar`.
- **Cartão na tela de ativação** (`services/medicao_ativacao_card.dart`):
  progresso até 50, resumo ("3 de 50 tentativas · 2 acerto(s) · 66.7%"), botões
  **Acordou** e **Não acordou**, e **Recomeçar**. A tentativa entra no modo em
  vigor.
- **Honestidade na tela**: o cartão diz que o app não adivinha o que a pessoa
  falou e que falso positivo fica no registro de disparos, não nesta conta.

## Testes

- `tool/medicao_ativacao_test.dart` — 32 verificações: sem tentativa, contagem,
  taxa, separação por persona, alvo de 50, teto e JSON inválido. Registrado em
  `tests/test_dart_core.py`.
- `test/medicao_ativacao_card_test.dart` — 6 testes de widget: estado vazio,
  três toques com 66.7%, persona em vigor, recomeçar, medição já gravada e
  50 tentativas completas.
- `tests/test_bloco_162.py` — este contrato, em `npm run test:all`.

## Limites, ditos sem enfeite

- **A medição é manual.** Quem decide "acordou" é a pessoa, não o app. Isso é
  honesto, mas abre espaço para engano e para esquecimento de anotar.
- **Nada rodado em aparelho físico.** Não houve nenhuma das 50 falas reais; o
  teste usa tentativas sintéticas. A taxa de acerto do ULTRON e do JARVIS
  continua sem número.
- **Falso positivo não é medido aqui.** O registro de disparos conta os
  acordares, mas não sabe quantos foram sem ninguém falar; separar isso exige
  escuta contínua com marcação, que é outro bloco.
- **A TV ligada não é simulada.** O ambiente do aceite (TV, ruído de casa) só
  existe no aparelho.

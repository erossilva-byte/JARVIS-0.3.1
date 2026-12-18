# Bloco 163 — Fase 7: triagem de notificações

Data: 2026-12-10. Sem bump de versão: o CHANGELOG só ganha seção na publicação.

## O que faltava na Fase 7

A tabela da fase começa pela triagem de notificações do ULTRON: VIP, palavra
chave, urgência, silenciar remetente, modo noturno e “falar só o urgente”. O
JARVIS guardava as notificações e lia tudo, em ordem, sem critério. Faltava a
regra que separa ruído de urgência.

## O que este bloco entrega

- **Regras no núcleo** (`core/triagem_notificacoes.dart`):
  - **silenciado** — app ou remetente na lista nunca é falado, nem com palavra
    de urgência;
  - **urgente** — app VIP ou palavra de urgência (`urgente`, `agora`, `ligar`,
    `hospital`…, sem acento e sem caixa);
  - **modo noturno** — entre 22h e 7h, só o urgente passa;
  - **só urgente** — de dia também, só o urgente passa;
  - **normal** — o resto, falado quando nenhuma regra o cala.
- **Decisão explícita**: a triagem escolhe o que vira voz; a lista na tela fica
  inteira. Nada é apagado.
- **Armazenamento** (`services/triagem_notificacoes_store.dart`): chave
  `jarvis.notificacoes.triagem`, JSON; registro inválido volta ao padrão — e
  lista de palavras vazia não deixa a triagem calada sem querer.
- **Cartão** (`services/triagem_notificacoes_card.dart`): interruptores de modo
  noturno e só urgente, resumo (“2 para falar · 1 calada · modo noturno”) e o
  aviso de período noturno.
- **Leitura em voz alta** (`aparelho_page.dart`): “Ler em voz alta” passa pela
  triagem. Sem nada para falar, a tela diz que a triagem calou tudo, em vez de
  fingir que leu.

## Testes

- `tool/triagem_notificacoes_test.dart` — 34 verificações: horário da noite,
  urgência com e sem acento, VIP, silenciado vencendo urgência, listas, JSON e
  resumo. Registrado em `tests/test_dart_core.py`.
- `test/triagem_notificacoes_card_test.dart` — 6 testes de widget: padrão,
  gravação dos dois interruptores, resumo com e sem silenciado e regras já
  carregadas.
- `tests/test_bloco_163.py` — este contrato, em `npm run test:all`.

## Limites, ditos sem enfeite

- **A triagem olha app e texto, não o contato.** “Ana” silenciada casa com o
  nome no título, mas não com o número; conversa de grupo com o nome no meio do
  texto pode escapar.
- **As listas não têm editor na tela.** VIP, palavras e silenciados ficam no
  padrão do núcleo; os interruptores são os dois únicos ajustes. Editar as
  listas fica para outro bloco.
- **Nada rodado em aparelho físico.** Nenhuma notificação real passou pela
  triagem. As palavras padrão são um palpite razoável, não medida.
- **A leitura em voz alta tem limite de cinco**, como antes; a triagem só tira
  o que está calado, não aumenta a fila.

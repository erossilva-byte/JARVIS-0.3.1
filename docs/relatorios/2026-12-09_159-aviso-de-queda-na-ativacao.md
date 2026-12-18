# Bloco 159 — Fase 6: aviso da queda na tela de ativação

Data: 2026-12-09. Sem bump de versão: o CHANGELOG só ganha seção na publicação.

## O problema

O bloco 158 mostrou a seção do ULTRON, mas com um furo dito no relatório: com o
modo ULTRON e sem as linhas dele gravadas no aparelho, o detector cai para o
conjunto do JARVIS — e a tela continuava dizendo "armado agora". Nesse estado,
"Jarvis" ainda acorda. A tela prometia uma escuta que não existia.

## O que este bloco entrega

- **Regra no núcleo** (`core/hotword_por_modo.dart`):
  - `quedaParaJarvis(emVigor, conjuntoUltronGravado)` — verdadeiro só no modo
    ULTRON sem conjunto gravado;
  - `avisoDeQueda` — texto explícito: o conjunto do ULTRON não está gravado e
    "Jarvis" ainda acorda até a próxima gravação;
  - `conjuntoArmado` — diz qual conjunto o detector está ouvindo de fato;
  - `estadoComQueda` — o rótulo vira **caiu para o JARVIS**.
- **Verificação no serviço** (`hotword_modo_service.dart`) — `conjuntoUltronGravado`
  lê `jarvis.hotword.linhas.ultron`. Falha de preferência devolve `false`: é
  melhor avisar do possível do que prometer o confirmado.
- **Seção corrigida** (`hotword_ultron_card.dart`) — o cartão virou stateful,
  lê a preferência, mostra o estado "caiu para o JARVIS" e um bloco de aviso em
  vermelho com `hotword-ultron-queda`. O valor pode ser injetado no teste.
  Sem queda, nada de aviso; no modo JARVIS, nada de aviso.
- **Ícones honestos** — na queda, as linhas do ULTRON aparecem dormindo, não
  com o ícone de escuta.

## Testes

- `test/hotword_ultron_card_test.dart` — agora com 9 testes: em espera, três
  linhas, armado, sem switch, persona ativa, **queda com aviso**, sem aviso com
  conjunto gravado, sem aviso no JARVIS e leitura real das preferências.
- `tool/hotword_modo_test.dart` — mais 9 verificações de `quedaParaJarvis`,
  `avisoDeQueda`, `estadoComQueda` e `conjuntoArmado`, total de 71.
- `tests/test_bloco_159.py` — este contrato, em `npm run test:all`.

## Limites, ditos sem enfeite

- **Nada rodado em aparelho físico.** A queda foi simulada pela preferência; o
  motor de verdade não rodou. O aviso é sobre o que está gravado, não sobre o
  que o detector confirmou em tempo de execução.
- **O aviso some quando a gravação acontece**, mas a tela não se atualiza
  sozinha: é preciso reabrir a seção. Não há ouvinte de preferência neste bloco.
- **A queda do ULTRON continua acontecendo de propósito.** O código prefere
  ouvir com o conjunto do JARVIS a ficar surdo; a correção é o aviso, não o
  silêncio.
- **Nada muda no registro de disparos.** Os disparos na queda continuam
  gravados com o conjunto ULTRON (o modo em vigor), e o cartão do bloco 157
  mostra isso. Cruzar disparo com conjunto realmente armado fica para outro
  bloco.

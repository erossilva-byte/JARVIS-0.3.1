# Bloco 157 — Fase 6: registro dos últimos 20 disparos

Data: 2026-12-09. Sem bump de versão: o CHANGELOG só ganha seção na publicação.

## O que a Fase 6 pedia

O bloco 156 armou o conjunto do ULTRON e a guarda cruzada. Faltava a outra
metade do item de calibração: um registro local dos **20 últimos disparos**, com
hora, palavra, confiança e conjunto armado, para medir falso positivo e falso
negativo sem adivinhar.

## O que este bloco entrega

- **`core/registro_ativacao.dart`** — `DisparoDaAtivacao` com momento, palavra
  legível, conjunto e confiança; `RegistroDeDisparos` com o teto de 20, o mais
  novo na frente, leitura saneada (item inválido é descartado, não inventado) e
  um resumo por conjunto.
- **Confiança honesta** — o sherpa-onnx entrega a palavra detectada, não uma
  nota de certeza. O campo existe e mostra "não informada" quando o motor não
  manda número; o registro não finge 0,99.
- **`services/registro_ativacao_store.dart`** — grava a lista em JSON na chave
  `jarvis.hotword.disparos`. JSON corrompido devolve lista vazia; falha de
  preferência devolve `false` e não derruba a escuta.
- **Controlador de voz** — cada ativação entra no registro com a palavra legível
  (JARVIS ou ULTRON) e o conjunto que estava armado (`PersonaAtiva`).
  `HotwordDoModo.nomeAmigavel` conhece os dois conjuntos; sem ele, o registro
  gravaria a linha de tokens.
- **Tela de voz** — cartão "Últimos disparos da palavra de ativação" com hora,
  palavra, conjunto, confiança e botão de limpar (apaga só o registro).

## Testes

- `tool/registro_ativacao_test.dart` — 26 verificações em Dart puro: teto de 20,
  ordem, hora, conjunto, confiança ausente/presa, mapa e leitura saneada, resumo
  por conjunto.
- `test/registro_ativacao_store_test.dart` — 6 testes: grava e lê na ordem, para
  em 20, JSON corrompido, JSON que não é lista, limpar preserva outras chaves e
  item inválido no meio não apaga os válidos.
- `test/disparos_ativacao_card_test.dart` — 3 testes de widget: estado vazio,
  hora/palavra/conjunto/confiança na tela e limpar voltando ao vazio.
- `test/registro_ativacao_wiring_test.dart` — 2 testes: ativação vira disparo com
  a palavra legível e o conjunto JARVIS; no ULTRON, conjunto do ULTRON.
- `tests/test_bloco_157.py` — este contrato, em `npm run test:all`.

## Limites, ditos sem enfeite

- **Nada rodado em aparelho físico.** O registro foi exercitado com preferências
  simuladas; o microfone não foi aberto e o motor não rodou. A contagem real de
  falso positivo/negativo continua sem medição.
- **A confiança nunca chega preenchida hoje.** O motor não expõe nota; o campo
  fica "não informada" até o sherpa-onnx oferecer esse número. O registro não
  substitui a nota pelo limiar: seria mentira.
- **O registro é local e sem envio.** Nada sai do aparelho; não há exportação
  nem gráfico neste bloco.
- **Não há filtro por período.** São os 20 mais recentes, como o roteiro pede;
  histórico maior, com 7/14/30 dias, é outro item.

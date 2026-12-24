# Fechamento da Fase 5 — Proatividade e aviso ao abrir (3.11.0)

Data: 2026-12-24
Versão: 3.11.0 (versionCode 311000)
Status do build: pendente (nenhum APK 3.11.0 compilado)

## O que foi fechado

- Versão alinhada em 3.11.0 / 311000: `VERSAO.json`, `flutter_app/pubspec.yaml`,
  `package.json`, `package-lock.json`, `app.js`, `index.html`, `LEIA-ME.md`,
  `MODO-OFFLINE.md`, `backup_service.dart`, `ci/conferir_versao.py` e o
  workflow de release (`android-v3.11.0`).
- `CHANGELOG.md` com a seção `## 3.11.0` no topo, preservando o histórico 3.10.0
  e anteriores.
- `docs/FASE-5-PROATIVIDADE-AVISO-AO-ABRIR.md` atualizado para a versão de
  fechamento.
- Testes que fixam a versão atual (Python) atualizados para 3.11.0/311000.
- `tests/test_fase_5.py` passa a exigir 3.11.0/311000 com build pendente,
  CHANGELOG abrindo em `## 3.11.0` e o relatório de fechamento.
- `VERSAO.json` com status/notas do briefing (sem repetição, offline com cache,
  conta ausente avisada, sem envio automático, cache fora do backup).

## Verificações executadas

- Testes Dart puros da Fase 5 (`briefing_test`, `briefing_coletor_test`,
  `ferramentas_fase5_test`): OK.
- `tests/test_fase_5.py`, `tests/test_fase_4.py`, `tests/test_fase_3.py` e
  `tests/test_bloco_117.py`: OK.
- `ci/conferir_versao.py`: OK — 3.11.0 (versionCode 311000).
- Testes Python do `test:all` executados neste ambiente (contratos de
  Dart/Flutter e Node/jsdom ficaram de fora): todos passaram.

## Não verificado (limites honestos)

- Sem Flutter/Android SDK: não houve compilação Kotlin/Java, `flutter analyze`,
  `flutter test` nem build de APK.
- Sem `node_modules`: os testes Node que dependem de `jsdom` não rodaram.
- Sem conta Google real nem projeto Google Cloud: o briefing em rede, o cartão
  na home, a tela Ajustes ▸ Avisar ao abrir e a notificação nativa
  (`JarvisBriefing.kt`) não foram exercitados em aparelho.
- A coleta roda ao abrir/retomar o app, não com o app fechado; o resumo é
  extrativo local, sem IA; a detecção de chamada ativa não foi incluída.
- O modelo KWS pt-BR e o TTS pt-BR seguem pendentes (Fase 3 como
  infraestrutura, URL/SHA-256 vazios). O build 3.11.0 fica `pendente`.

## Patch

- `files/fase-5.patch` — cobre a implementação e o fechamento da Fase 5;
  incremental sobre `files/fase-4-fechamento.patch` (sequência completa:
  Fases 0–1, 2A–2F, 3 e 4, mais este).

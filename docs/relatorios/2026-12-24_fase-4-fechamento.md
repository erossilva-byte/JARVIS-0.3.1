# Fechamento da Fase 4 — Gmail, agenda e notícias (3.10.0)

Data: 2026-12-24
Versão: 3.10.0 (versionCode 310000)
Status do build: pendente (nenhum APK 3.10.0 compilado)

## O que foi fechado

- Versão alinhada em 3.10.0 / 310000: `VERSAO.json`, `flutter_app/pubspec.yaml`,
  `package.json`, `package-lock.json`, `app.js`, `index.html`, `LEIA-ME.md`,
  `MODO-OFFLINE.md`, `backup_service.dart`, `ci/conferir_versao.py` e o
  workflow de release (`android-v3.10.0`).
- `CHANGELOG.md` com a seção `## 3.10.0` no topo, preservando o histórico 3.9.0
  e anteriores.
- `docs/FASE-4-GMAIL-AGENDA-NOTICIAS.md` atualizado para a versão de fechamento.
- Testes que fixam a versão atual (Python) atualizados para 3.10.0/310000.
- `tests/test_fase_4.py` passa a exigir 3.10.0/310000 com build pendente e o
  relatório de fechamento.
- `tests/test_bloco_117.py` declara as telas sem caminho de voz (`conta_google`,
  `minha_voz`, `pessoas_voz`) com motivo, como o contrato exige.
- `prepare_android_sistema.py` copia também as classes Kotlin das Fases 2, 3 e
  4 (`DetectorHibrido.kt`, `JarvisAsrLocal.kt`, `JarvisAsrNuvem.kt`,
  `JarvisDetectorHibrido.kt`, `JarvisLocutor.kt`, `LocutorFase3.kt`,
  `JarvisTtsLocal.kt`, `JarvisPortaoVoz.kt`, `JarvisContaGoogle.kt`,
  `JarvisGmail.kt`, `JarvisAgendaGoogle.kt`).
- `kws_settings_page.dart` troca o ternário fixo JARVIS/ULTRON por
  `persona.curto`.
- `tests/test_bloco_160.py` verifica o tom depois do filtro/locutor e antes de
  o microfone ser aberto (`handler.postDelayed`), como o fluxo atual faz.

## Verificações executadas

- 211 testes Python do `test:all` executados: todos passaram (os contratos de
  Dart/Flutter e os testes Node com jsdom ficaram de fora neste ambiente).
- `tests/test_fase_4.py`: OK.
- `ci/conferir_versao.py`: OK — 3.10.0 (versionCode 310000).
- Testes Dart puros novos da Fase 4: `conta_google_test`, `gmail_test`,
  `agenda_google_test`, `noticias_manchetes_test`, `ferramentas_fase4_test`:
  todos OK.
- Testes Dart puros da Fase 3: `locutor_fase3_test`, `detector_hibrido_test`,
  `tts_local_test`, `modelo_kws_ptbr_test`: todos OK.

## Não verificado (limites honestos)

- Sem Flutter/Android SDK: não houve compilação Kotlin/Java, `flutter analyze`,
  `flutter test` nem build de APK.
- Sem `node_modules`: os testes Node que dependem de `jsdom` não rodaram.
- Sem conta Google real nem projeto Google Cloud: o fluxo OAuth, leitura real
  do Gmail, agenda/tarefas e notícias em rede não foram exercitados em aparelho.
- O modelo KWS pt-BR e o TTS pt-BR seguem pendentes (Fase 3 como
  infraestrutura, URL/SHA-256 vazios). O build 3.10.0 fica `pendente`.

## Patch

- `files/fase-4-fechamento.patch` (incremental sobre `files/fase-4.patch`).

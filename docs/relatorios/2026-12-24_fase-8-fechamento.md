# Fechamento da Fase 8 — Segurança, qualidade e medição do agente (3.15.0)

Data: 2026-12-24
Versão: 3.15.0 (versionCode 315000)
Status do build: pendente (nenhum APK 3.15.0 compilado)

## O que foi fechado

- Versão alinhada em 3.15.0 / 315000: `VERSAO.json`, `flutter_app/pubspec.yaml`,
  `package.json`, `package-lock.json`, `app.js`, `index.html`, `LEIA-ME.md`,
  `MODO-OFFLINE.md`, `backup_service.dart`, `ci/conferir_versao.py` e o
  workflow de release (`android-v3.15.0`).
- `CHANGELOG.md` com a seção `## 3.15.0` no topo, preservando o histórico 3.13.0
  e anteriores.
- `docs/FASE-8-SEGURANCA-QUALIDADE-MEDICAO.md` atualizado para a versão de fechamento.
- Testes que fixam a versão atual (Python) atualizados para 3.15.0/315000.
- `tests/test_fase_8.py` passa a exigir o núcleo, as cópias, o serviço, o teste
  puro e a documentação da Fase 8.
- Núcleo puro `seguranca_qualidade_medicao.dart` com níveis de risco e confirmação,
  detecção de injeção de prompt, guarda SSRF, limitador de taxa, auditoria,
  guardrail, revisão de privacidade, painel de diagnóstico, medição e avaliador
  de rotas/ferramentas; cópias equivalentes e serviço da Fase 8.

## Verificações executadas

- Testes Dart puros da Fase 8 (`seguranca_qualidade_medicao_test` e aliases):
  OK.
- Testes Dart puros das Fases 7 (`memoria_fts_test`, `memoria_fatos_test`,
  `acessibilidade_objetivo_test`, `canais_remotos_test`, `mcp_test`): OK.
- `tests/test_fase_8.py`, `tests/test_fase_7.py`, `tests/test_fase_6.py`,
  `tests/test_fase_5.py`, `tests/test_fase_4.py`: OK.
- `tests/test_dart_core.py`: OK (exceto `arquivos_test.dart` por falta de
  `package:path` no ambiente, pré-existente e não relacionado à Fase 8).
- `ci/conferir_versao.py`: OK — 3.15.0 (versionCode 315000).
- `node tests/test_sandbox_pc.js`: a verificar.

## Não verificado (limites honestos)

- Sem Flutter/Android SDK: não houve compilação Kotlin/Java, `flutter analyze`,
  `flutter test`, widget tests nem build de APK. Os arquivos Flutter novos da
  Fase 8 (`seguranca_qualidade_medicao.dart`, cópias e serviços) não foram
  compilados pela ferramenta do Flutter aqui.
- Sem aparelho físico: medições, diagnóstico e testes de aparelho não foram
  exercitados.
- O build 3.15.0 fica `pendente`. O modelo KWS pt-BR e o TTS pt-BR seguem
  pendentes (Fase 3 como infraestrutura).

## Patch

- `files/fase-8.patch` — cobre a implementação e o fechamento da Fase 8;
  incremental sobre `files/fase-7.patch` (sequência completa: Fases 0–1,
  2A–2F, 3, 4, 5, 6, 7 e 8).

# Fechamento da Fase 6 — Imagens na conversa (3.13.0)

Data: 2026-12-24
Versão: 3.13.0 (versionCode 313000)
Status do build: pendente (nenhum APK 3.13.0 compilado)

## O que foi fechado

- Versão alinhada em 3.13.0 / 313000: `VERSAO.json`, `flutter_app/pubspec.yaml`,
  `package.json`, `package-lock.json`, `app.js`, `index.html`, `LEIA-ME.md`,
  `MODO-OFFLINE.md`, `backup_service.dart`, `ci/conferir_versao.py` e o
  workflow de release (`android-v3.13.0`).
- `CHANGELOG.md` com a seção `## 3.13.0` no topo, preservando o histórico 3.11.0
  e anteriores.
- `docs/FASE-6-IMAGENS-NA-CONVERSA.md` atualizado para a versão de fechamento.
- Testes que fixam a versão atual (Python) atualizados para 3.13.0/313000.
- `tests/test_fase_6.py` passa a exigir 3.13.0/313000 com build pendente,
  CHANGELOG abrindo em `## 3.13.0`, relatório de fechamento, `pubspec.yaml`
  e `package.json` na versão nova.
- `VERSAO.json` com status/notas das imagens na conversa (blocos com migração,
  anexo com miniatura local fora do backup, consentimento da visão, imagem
  antiga não reenviada, cartões do palco com cache de 24 h, imagem ampliada em
  diálogo sem página nova).

## Verificações executadas

- Testes Dart puros da Fase 6 (`anexo_test`, `mensagem_blocos_test`,
  `palco_chat_test`): OK.
- Testes Dart puros relacionados (`conversa_test`, `pessoas_conversa_test`,
  `palco_test`): OK.
- `tests/test_fase_6.py`, `tests/test_fase_5.py`, `tests/test_fase_4.py` e
  `tests/test_bloco_117.py`: OK.
- `ci/conferir_versao.py`: OK — 3.13.0 (versionCode 313000).
- Testes Python do `test:all` executados neste ambiente (contratos de
  Dart/Flutter e Node/jsdom ficaram de fora): resultado na conversa.

## Não verificado (limites honestos)

- Sem Flutter/Android SDK: não houve compilação Kotlin/Java, `flutter analyze`,
  `flutter test`, widget tests nem build de APK. Os arquivos Flutter novos
  (`anexo_store.dart`, `anexo_service.dart`, `bloco_conversa.dart`,
  `compositor_anexo.dart`) e as alterações em `palco_service.dart`,
  `conversa_store.dart` e `voice_conversation_page.dart` não foram compilados
  pela ferramenta do Flutter aqui.
- Sem `node_modules`: os testes Node que dependem de `jsdom` não rodaram.
- Sem aparelho: galeria, câmera, permissões de foto, miniaturas em disco,
  análise real pela visão e cartões do palco no chat não foram exercitados
  fisicamente.
- O provedor de conversa continua só texto: imagem vai pela visão. Com mais de
  uma imagem, a análise usa o primeiro anexo. O modelo KWS pt-BR e o TTS pt-BR
  seguem pendentes (Fase 3 como infraestrutura). O build 3.13.0 fica
  `pendente`.

## Patch

- `files/fase-6.patch` — cobre a implementação e o fechamento da Fase 6;
  incremental sobre `files/fase-5.patch` (sequência completa: Fases 0–1,
  2A–2F, 3, 4, 5 e 6).

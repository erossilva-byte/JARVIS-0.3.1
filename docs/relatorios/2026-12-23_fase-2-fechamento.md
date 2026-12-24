# Fechamento da Fase 2 — versão 3.8.0 (2026-12-23)

Data: 2026-12-23. Versão: **3.8.0**, versionCode **308000**.

## O que foi fechado

A Fase 2 do roteiro (escuta) fica completa com os blocos implementados em
`repos/jarvis-nova` e documentados em seus relatórios próprios:

- **2A + 2F** — `docs/relatorios/2026-12-23_fase-2-escuta-2a-e-2f.md` (KWS
  mais forte: pré-roll, vida máxima, reciclagem, boosting do ULTRON; métricas
  e diagnóstico de escuta).
- **2B** — `docs/relatorios/2026-12-23_fase-2-escuta-2b-locutor.md`
  (reconhecimento de locutor no aparelho, cifrado com Keystore).
- **2C** — `docs/relatorios/2026-12-23_fase-2-escuta-2c-pessoas.md`
  (identificação entre pessoas, "quem falou").
- **2D** — `docs/relatorios/2026-12-23_fase-2-escuta-2d-hibrida.md`
  (detector híbrido do ULTRON, porta de energia, grafias).
- **2E (local)** — `docs/relatorios/2026-12-23_fase-2-escuta-2e-stt-local.md`
  (STT local Whisper tiny int8, SHA-256, script de download).
- **2E (nuvem)** — `docs/relatorios/2026-12-23_fase-2-escuta-2e-nuvem-groq.md`
  (caminho explícito na nuvem via Groq, aviso aceito, chave existente, sem
  fallback silencioso).

## Versão

- `VERSAO.json`: `version` 3.8.0, `versionCode` 308000, `versao` 3.8.0.
- `flutter_app/pubspec.yaml`: `version: 3.8.0+308000`.
- `package.json` / `package-lock.json`: 3.8.0.
- `app.js`: `VERSAO_APP = '3.8.0'`.
- `index.html`: chips `v3.8.0`.
- `LEIA-ME.md`, `MODO-OFFLINE.md`, `backup_service.dart`,
  `.github/workflows/flutter-release-apk.yml`, `ci/conferir_versao.py`: 3.8.0.
- `build.resultado` permanece `pendente`: nenhum APK 3.8.0 foi compilado nem
  testado em aparelho.

## Verificações

- Contratos Python da Fase 2 (`tests/test_fase_2.py`) e contratos vizinhos
  rodados anteriormente passaram.
- Dart puro: `tool/nuvem_escuta_test.dart` e `tool/motor_escuta_test.dart`
  passaram; `dart analyze` em `core/nuvem_escuta.dart` e `core/motor_escuta.dart`
  sem problemas.
- Sem Flutter/Android SDK: compilação Kotlin/Java (incluindo
  `JarvisAsrNuvem`, `JarvisPonteIa`), `flutter analyze`, `flutter test` e
  build do APK não rodaram.
- Sem chave/rede para a Groq: chamada real, cota, latência e precisão em
  pt-BR não medidos.
- Sem aparelho: captura de voz na nuvem, ponte com app fechado (motor sem
  tela) e retomada após retirar o aceite com motor `nuvem` gravado não
  testados.

## Limites

- A precisão acústica em voz real pt-BR continua pendente de medição; modelo
  pt-BR/detector híbrido ficam para a Fase 3.
- Nenhum commit nem push foi feito no clone; as mudanças estão não commitadas
  e o patch final está em `files/`.

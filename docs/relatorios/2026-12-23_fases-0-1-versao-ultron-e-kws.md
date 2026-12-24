# Fases 0 e 1 do roteiro — versão/Release, ULTRON e motor KWS (3.7.1)

Data: 2026-12-23. Versão: **3.7.1**, versionCode **307100**.

## Fase 0 — versão, Release, legado e documentação

- **Versão**: antes o repositório dizia 2.2.0, mas o Release `android-v3.7.0`
  (22/12/2026) publicou um APK com versionCode 307000 sem fonte correspondente.
  A versão sobe para 3.7.1/307100 (maior que 307000) em `VERSAO.json`,
  `flutter_app/pubspec.yaml`, `package.json`, `package-lock.json`, `app.js`,
  `index.html`, `LEIA-ME.md`, `CHANGELOG.md` e no padrão de backup do app.
  `VERSAO.json.build.resultado` fica `pendente`: nada foi compilado.
- **Esteira**: `.github/workflows/flutter-release-apk.yml` agora dispara com
  tag `android-v*` (a convenção real das tags Android) e confere a tag com
  `ci/conferir_versao.py`, que aceita `android-vX.Y.Z`, `vX.Y.Z` e `X.Y.Z` e
  recusa outros prefixos. `release-pc.yml` continua com `v*`.
- **Escopo do legado**: registrado no `LEIA-ME.md` — APK = Flutter; núcleo
  web/Electron/Capacitor é legado; PC atual = `platforms/desktop/`.
- **Documentação**: `MODO-OFFLINE.md` (título 1.1.0 → 3.7.1), inventário de
  funções e textos de versão dos testes atualizados.

## Fase 1 — ULTRON e KWS

- **Token do ALTRON**: `sherpa-onnx-cli text2token` (sherpa-onnx 1.13.8,
  modelo GigaSpeech 3.3M) devolve `ALTRON → ▁A L T RO N`; o asset e
  `variantesUltron.altron` usam essa linha. Fixture em
  `flutter_app/test/fixtures/kws/hotwords_esperadas.json`, gerada e conferida
  por `tools/gerar_fixture_hotwords.py`.
- **Sensibilidade**: `ajusteDeSensibilidadeUltron = -10` no Dart e
  `LIMIAR_EXTRA_ULTRON = -10` no Kotlin. No `JarvisKwsEngine` sensibilidade
  maior = limiar menor (mais permissivo); por isso -10 deixa o ULTRON mais
  exigente (65% no lugar de 75% com a base padrão).
- **Guarda tolerante**: Dart (`ConjuntoDeAtivacao.aceita` e
  `HotwordDoModo.aceita`) e Kotlin (`aceitaNoModo`) normalizam a palavra
  (sem acento, maiúsculas, sem `▁`/espaços) e aceitam igualdade exata ou
  distância de edição ≤ 1 para alvos com 5+ letras (`ULTRO` ≈ `ULTRON`), sem
  cruzar os conjuntos (`JARVIS`, `ALTRON`, `UTRON` continuam separados).
- **Motor sem fallback silencioso**: `JarvisKwsEngine.runLoop` lança
  `IllegalStateException` quando o modo manda linhas de hotword e
  `gravarPalavrasChave` retorna 0 (o detector não inicia com outro conjunto).
  O construtor legado sem linhas do modo continua usando o `keywords.txt` de
  fábrica.
- **Aviso de queda**: `KwsForegroundService.estaUsandoConjuntoDoJarvis` marca
  quando ULTRON está sem conjunto próprio; `onState` troca o texto da
  notificação para avisar que está ouvindo o conjunto do JARVIS.

## Testes e limites

- Contratos atualizados: `test_bloco_156`, `test_bloco_161`, `test_bloco_142`,
  `test_conferir_versao`, `test_bloco_135/136/143` e os testes Dart de
  hotword/cartão/serviço. Novo contrato: `tests/test_fases_0_1.py`.
- Rodaram aqui apenas os testes Python/Node possíveis no ambiente. Dart,
  Flutter, Gradle e aparelho físico **não** rodaram: a compilação e a precisão
  acústica do ULTRON em voz real continuam pendentes. A solução completa
  (modelo pt-BR/detector híbrido) é das Fases 2 e 3.

# Fase 2 — bloco 2B: reconhecimento de locutor (`JarvisLocutor`)

Data: 2026-12-23
Base: `main` com Fases 0/1 e Fase 2 (2A + 2F) aplicadas, **sem commit**.

## Sonda do AAR (primeiro passo do 2B)

- AAR baixado: `sherpa-onnx-1.13.8.aar`, SHA-256
  `633c24321e06b1fe79feafa03ea16cbc0f8a286641e2da3559bac91bdb13bd96`
  (o mesmo de `baixar_sherpa.py`).
- Classes encontradas em `classes.jar`:
  `com.k2fsa.sherpa.onnx.SpeakerEmbeddingExtractor`,
  `SpeakerEmbeddingExtractorConfig`, `SpeakerEmbeddingManager` e
  `SpeakerRecognition`.
- Métodos do extrator: `createStream()`, `acceptWaveform`, `inputFinished`,
  `compute(OnlineStream): FloatArray`, `dim()`, `release()`. O `OnlineStream`
  expõe `acceptWaveform`, `inputFinished` e `release`.
- Modelo escolhido:
  `3dspeaker_speech_campplus_sv_zh_en_16k-common_advanced.onnx`
  (28.281.165 bytes, SHA-256
  `53cab20ba8f2eb2f6e2d89ecc18e88ef3222169b61b4419cbc13666744a4574b`,
  licença Apache-2.0 — registrado em `docs/LICENCAS-DOS-MODELOS.md`).
  O modelo é multilíngue chinês/inglês; a precisão com voz brasileira só pode
  ser medida em aparelho.

## O que foi implementado

- **`flutter_app/android/JarvisLocutor.kt`** (novo):
  `disponivel`, `motivoIndisponivel`, `temPerfil`, `estado`, `cadastrar`,
  `esquecer`, `cancelarCadastro`, `definirLimiar`, `verificar(pcm, taxa)`,
  `comparar(vetorA, vetorB)` e `decidir(similaridade, limiar)`.
  O vetor é calculado no aparelho, normalizado e guardado com AES-256-GCM e
  chave do Android Keystore no arquivo nativo `jarvis_locutor` (fora do backup
  do Flutter). O modelo é copiado dos assets para `filesDir/locutor/` com
  conferência de SHA-256. `verificar` devolve `COMPATIVEL`, `DIFERENTE`,
  `INCONCLUSIVO` ou `DESLIGADO`; erro/margem curta não acorda.
- **`JarvisKwsEngine.java`**: `trechoParaLocutor()` devolve o anel de pré-roll
  de 400 ms em PCM 16 bits para a verificação no disparo.
- **`KwsForegroundService.kt`**: no `onDetected`, só verifica quando
  `JarvisLocutor.ligadoDe(...)` e há perfil. A verificação acontece antes do
  tom e do acordar; `diferente`/`inconclusivo` descarta sem tocar tom, avisa
  "Disparo rejeitado pelo locutor", emite `locutor_rejeitado` e reagenda a
  escuta em 400 ms. Expõe `ultimoResultadoLocutor` e `recusasLocutor`.
  Ações de risco já confirmadas no fundo (`executarTela`) recusam com
  "Não reconheci sua voz para essa ação." quando o perfil ligado não passou
  pelo locutor.
- **`MainActivity.kt`**: canal `com.jarvis.nova/locutor` (`estado`, `capturar`,
  `cancelarCadastro`, `cadastrar`, `esquecer`, `definirLimiar`, `testar`);
  `statusMap()` inclui `locutor` e `locutorRecusas`.
- **Dart puro `lib/core/locutor.dart`**: `ResultadoLocutor`, `RegraLocutor`
  (limiar 0,62, faixa 0,35–0,90, margem 0,08, passo 0,02, cosseno normalizado,
  decisão pela margem, textos de consentimento e "esquecer", aviso de que não
  é autenticação).
- **`lib/services/locutor_service.dart`**: canal e preferências
  `jarvis.locutor.ligado` / `jarvis.locutor.limiar`; canal ausente devolve
  estado honesto (`disponivel: false`, `temPerfil: false`), sem fingir perfil.
- **`lib/services/minha_voz_page.dart`**: tela "Minha voz" com consentimento,
  cadastro em 3 frases com RMS/duração, teste falado com similaridade,
  limiar, "Esquecer minha voz" e aviso de não autenticação. Acesso pelo cartão
  novo em `KwsSettingsPage`.
- **Métricas (2F)**: `KwsStatus` ganhou `locutor`/`locutorRecusas`; o
  controlador registra `locutor_rejeitado` como amostra `sem_comando`; os
  disparos aceitos levam o último resultado do locutor.
- **Ferramentas**: `tools/baixar_modelo_locutor.py` (download + SHA-256),
  `prepare_android_kws.py` copia `JarvisLocutor.kt` e exige o asset do modelo,
  os cinco workflows Android baixam o modelo antes do Gradle.
- **Contratos e testes**: `tests/test_fase_2.py` (seção 2B),
  `flutter_app/tool/locutor_test.dart`, `flutter_app/test/minha_voz_page_test.dart`,
  `flutter_app/test/locutor_service_test.dart`; `tests/test_dart_core.py`
  inclui o teste puro do locutor; `tests/test_kws_android.py` adaptado para o
  asset do locutor.

## Verificado neste ambiente

- `python3 tests/test_fase_2.py` (contrato 2A + 2B + 2F)
- `python3 tests/test_kws_android.py`
- `python3 tests/test_kws_pipeline.py`
- `python3 tests/test_sensibilidade_ativacao_flutter.py`
- `python3 tests/test_pessoas_privacidade.py`
- `python3 tests/test_fases_0_1.py`
- `python3 tests/test_bloco_156.py`, `python3 tests/test_bloco_161.py`
- `python3 tests/test_hotword_portugues.py`, `tests/test_voice_profile.py`,
  `tests/test_voz_ui.py`
- `python3 tests/test_conferir_versao.py`, `tests/test_release_readiness.py`,
  `tests/test_bloco_142.py`, `tests/test_bloco_143.py`
- `python3 tests/test_dart_core.py` (avisa que o Dart não está instalado;
  o teste puro foi rodado direto com um Dart SDK temporário em `/tmp`)
- Dart puro: `dart --enable-asserts tool/locutor_test.dart` passou com
  Dart SDK 3.14.5 temporário; `dart analyze lib/core/locutor.dart` sem avisos;
  `dart format --output=none` analisou a sintaxe dos arquivos Dart alterados.
- Script do modelo: `python3 tools/baixar_modelo_locutor.py <pasta>` conferiu
  o SHA-256 do arquivo baixado (28.281.165 bytes) sem erro.

## Não verificado (sem SDK)

- Compilação Kotlin/Java e `flutter analyze`/`flutter test`: não há Flutter
  nem Android SDK neste ambiente. Os testes de widget/serviço
  (`minha_voz_page_test.dart`, `locutor_service_test.dart`) foram escritos,
  mas não executados.
- Aparelho físico: com uma voz cadastrada, "Jarvis"/"Ultron" ditos pelo dono
  acordam; outra pessoa, TV/rádio (30 min) e o TTS (20 respostas) não acordam;
  "Esquecer minha voz" volta ao comportamento sem locutor; 3 aparelhos/vozes.
  Esses números ficam pendentes até a medição em aparelho.
- A precisão do modelo CAM++ com voz brasileira e o limiar bom por pessoa não
  foram medidos; o limiar padrão (0,62) é ponto de partida, ajustável na tela.
- O teste em aparelho do cadastro (3 frases, RMS) e do modelo de 28 MB no APK
  precisa de build Android.

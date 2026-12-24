# Fase 2 — bloco 2E: motor de transcrição explícito e ASR local

Data: 2026-12-23
Base: `main` com Fases 0/1 e Fase 2 (2A + 2F + 2B + 2C + 2D) aplicadas, **sem commit**.

## O que foi implementado

- **`flutter_app/lib/core/motor_escuta.dart`** (novo, Dart puro): três motores
  explícitos — `android_offline` (padrão), `local` (Whisper quantizado no APK)
  e `nuvem` (Groq). Cada um tem rótulo, descrição e aviso próprio. `local` e
  `android_offline` dizem “Nada sai do aparelho”; `nuvem` avisa que “o áudio
  sai do aparelho e vai para a nuvem (Groq)”. Id inválido vira o padrão, nunca
  a nuvem. `podeNuvem` exige aviso aceito e chave configurada.
  `MotorEscutaGuardado` grava e lê a escolha e o aceite por um armazenamento
  abstrato (testável sem Flutter).
- **`flutter_app/lib/services/escuta_config_service.dart`** (novo): usa
  `SharedPreferences` para `jarvis.escuta.motor` e
  `jarvis.escuta.nuvem.aceita` (fora do backup). Expõe `carregar`, `definir`,
  `nuvemAceita`, `aceitarNuvem` e `motivoIndisponivel`, que traduz o estado
  real do Android (`pacote offline pt-BR ausente`, `modelo local não baixado`,
  nuvem indisponível) em texto. Nunca troca de motor em silêncio.
- **`flutter_app/lib/services/kws_bridge.dart`**: `KwsStatus` ganhou
  `motorEscuta`, `offlineDisponivel`, `offlineMotivo`, `localDisponivel`,
  `localMotivo`, `nuvemDisponivel` e `nuvemMotivo`, com padrões seguros.
- **`flutter_app/lib/services/kws_settings_page.dart`**: cartão
  `EscutaMotorCard` (“Transcrição do comando”) com escolha explícita, motor em
  uso, estado real de cada motor, descrição e aviso. Escolher motor
  indisponível não grava: mostra o motivo. Escolher um disponível grava e
  chama `aplicarHotword()` para rearmar. O cartão antigo de escuta híbrida
  continua ao lado.
- **`flutter_app/android/JarvisAsrLocal.kt`** (2D/2E):
  - SHA-256 e tamanho dos três arquivos do Whisper tiny int8 (encoder
    `whisper-encoder.onnx`, decoder `whisper-decoder.onnx`, `tokens.txt`),
    iguais aos de `tools/baixar_modelo_asr.py`.
  - A cópia dos assets vai para `.part`, confere tamanho e SHA-256 e só então
    troca o arquivo. Um modelo instalado sem marcador é conferido antes de
    valer; o marcador `modelo.ok` evita repetir o hash a cada consulta.
  - Modelo ausente ou corrompido fica indisponível com motivo explícito
    (`MOTIVO_AUSENTE` / `MOTIVO_CORROMPIDO`); não há troca para a nuvem.
- **`flutter_app/android/JarvisEscutaFundo.kt`**: a escuta do comando lê
  `flutter.jarvis.escuta.motor` e escolhe o caminho:
  - `android_offline`: o reconhecimento offline do Android de hoje, intocado;
  - `local`: captura PCM 16 kHz mono com `AudioRecord`, `PortaoDeEnergia`,
    pré-roll de 2 s, corte em 1,2 s de silêncio e tetra de 20 s, depois
    `JarvisAsrLocal.transcrever`; o mesmo `Listener` recebe o texto ou o erro;
  - `nuvem`: indisponível, com `MOTIVO_NUVEM` (“Nenhum áudio sai do
    aparelho”). Não há caminho de transcrição na nuvem neste app.
  - `motivoIndisponivel()` devolve o motivo real do motor escolhido.
- **`flutter_app/android/KwsForegroundService.kt`**: chave nativa
  `flutter.jarvis.escuta.motor` (padrão `android_offline`), leitura
  `motorEscutaDe`, estados `offlineDisponivel`/`offlineMotivo`,
  `localDisponivel`/`localMotivo` e `MOTIVO_NUVEM`. O comando em segundo plano
  usa `escutaComando.motivoIndisponivel()` quando o motor escolhido não pode
  rodar.
- **`flutter_app/android/MainActivity.kt`**: o comando com o app aberto segue
  o mesmo motor. `local` usa a captura local de `JarvisEscutaFundo` (`ouvirLocal`)
  com `AudioRecord`/portão/Whisper local e devolve `command_result` com
  `engine: Modelo local (sherpa-onnx Whisper)`. Sem modelo, emite
  `command_error` com o motivo. `nuvem` emite `command_error` com
  `MOTIVO_NUVEM`. O caminho `android_offline` ficou igual. `statusMap()` expõe
  `motorEscuta`, `offlineDisponivel`, `offlineMotivo`, `localDisponivel`,
  `localMotivo`, `nuvemDisponivel` (falso) e `nuvemMotivo`.
- **`tools/baixar_modelo_asr.py`** (novo): baixa
  `sherpa-onnx-whisper-tiny.tar.bz2` do release `asr-models` do
  k2-fsa/sherpa-onnx, confere tamanho e SHA-256 do pacote e extrai
  `tiny-encoder.int8.onnx` → `whisper-encoder.onnx`,
  `tiny-decoder.int8.onnx` → `whisper-decoder.onnx` e `tiny-tokens.txt` →
  `tokens.txt` em `android/app/src/main/assets/asr/`, conferindo cada arquivo
  de novo. `--conferir` confere o que já está instalado, sem rede. Licença:
  MIT (Whisper, OpenAI; conversão sherpa-onnx).
- **CI**: `ci.yml` (2 lugares), `flutter-ci.yml`, `flutter-native.yml`,
  `flutter-apk-teste.yml` e `flutter-release-apk.yml` chamam
  `tools/baixar_modelo_asr.py android/app` junto do modelo de locutor.
- **`docs/LICENCAS-DOS-MODELOS.md`**: linha do Whisper tiny int8 com origem,
  licença, script, hashes e tamanhos; observação sobre a verificação no
  aparelho e no CI.

## Testes

- **`flutter_app/tool/motor_escuta_test.dart`** (novo, puro): 78 verificações —
  enum/ids, id inválido → padrão (nunca nuvem), avisos por motor, nuvem só com
  aviso aceito e chave, persistência e recarga, valor quebrado na preferência,
  retirada do aceite, falha de preferência sem lançar.
- **`flutter_app/test/kws_sensibilidade_page_test.dart`**: três testes novos —
  o cartão mostra o estado real de cada motor (pacote offline ausente, modelo
  local não baixado, nuvem indisponível); escolher motor indisponível não grava
  nem rearma; escolher o modelo local disponível grava e rearma o detector.
- **`tests/test_fase_2.py`**: seção 2E confere motores e avisos, ausência de
  troca silenciosa, nuvem fora do backup, hashes iguais entre Kotlin, script e
  documentação, modelos baixados no CI, ramos dos comandos (app aberto e
  segundo plano), ausência de rede/`groq`/`internet` nos caminhos novos, campos
  de status, cartão e testes registrados.

## O que foi verificado

- `tool/motor_escuta_test.dart` passou com Dart 3.14.5 temporário (78
  verificações). `dart analyze` do núcleo novo sem problemas.
- `python3 tests/test_fase_2.py` passou (2A + 2B + 2C + 2D + 2E + 2F).
- `tools/baixar_modelo_asr.py --conferir` passou com os arquivos baixados de
  verdade em pasta temporária, e falhou (código 1) com arquivo alterado.
- Contratos Python existentes rodados após a mudança.
- O patch aplica limpo sobre a base anterior (3.7.0 + Fases 0/1 + Fase 2 2A/2F
  + 2B + 2C + 2D) e reproduz a árvore do clone.

## O que NÃO foi verificado (honesto)

- Sem Flutter/Android SDK: compilação Kotlin/Java (inclui `AudioRecord`,
  `MessageDigest`, `JarvisEscutaFundo` local e os três testes de widget),
  `flutter analyze`, `flutter test` e build do APK **não rodaram**.
- Sem aparelho: o critério de aceite — em modo avião, com o modelo local
  instalado, o comando pós-ativação transcrito no aparelho; erro explícito sem
  pacote offline; nuvem só com aviso aceito e chave — **não foi medido**. A
  precisão em pt-BR do Whisper tiny int8, o tempo de transcrição e o consumo
  de CPU/bateria só se medem em aparelho.
- O modelo baixado tem ~103 MB (encoder 12,9 MB + decoder 89,9 MB + tokens
  0,8 MB), além dos 28 MB do locutor; o tamanho final do APK não foi medido.
  Fluxos de download do CI não rodaram aqui.
- Sem caminho de transcrição na nuvem no app: a opção `nuvem` existe na escolha
  e na regra de consentimento, mas fica indisponível com motivo — nenhum áudio
  é enviado. Para ativá-la seria preciso um bloco próprio com o provedor,
  consentimento e chave já existentes.

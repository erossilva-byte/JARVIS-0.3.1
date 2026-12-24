# Fase 2 — bloco 2D: detector híbrido do ULTRON (portão + ASR local + grafias + locutor)

Data: 2026-12-23
Base: `main` com Fases 0/1 e Fase 2 (2A + 2F + 2B + 2C) aplicadas, **sem commit**.

## O que foi implementado

- **`flutter_app/android/JarvisPortaoVoz.kt`** (novo): `class PortaoDeEnergia(taxa: Int = 16000)`
  com RMS adaptativo, `abriu`, `fechou()`, `temFala(bloco: ShortArray)` e
  `silencioMs`. Abertura a 3× o ruído aprendido, fechamento a 1,8× (histerese),
  piso entre 0,004 e 0,04, sem alocação por bloco. Puro: sem nenhum import de
  Android, testável com blocos sintéticos.
- **`flutter_app/lib/core/portao_voz.dart`** (novo): espelho Dart puro do
  `PortaoDeEnergia`, com a mesma regra, para o teste `tool/portao_voz_test.dart`.
- **`flutter_app/lib/core/grafias_ultron.dart`** (novo): `GrafiasUltron` com a
  lista única adaptada ao pt-BR (`ultron, ultrons, ultran, ultrin, altron,
  alltron, utron, ul tron, ultra on, ultraon, ultrão, outron, autron`),
  `normalizar` (sem acento, minúsculas, espaços colapsados), `grafiaDe` e
  `aceita`. Igualdade exata ou distância de edição ≤ 1 só em alvo com 5 letras
  ou mais. `Jarvis`, `ultravioleta`, `elétrico`/`elétrica` e `elétron` são
  rejeitados — inclusive no meio de uma frase. O `elétron` fica **fora** das
  aceitas, como o roteiro sugeria decidir com medição.
- **`flutter_app/lib/core/hotword_por_modo.dart`**: versões públicas
  `chaveHotword` e `distanciaAteUm` reutilizam as funções privadas do modo sem
  duplicar a regra (o contrato antigo de `_chaveHotword`/`_distanciaAteUm`
  continua igual).
- **`flutter_app/android/JarvisAsrLocal.kt`** (novo): usa o
  `OfflineRecognizer` do mesmo AAR sherpa-onnx 1.13.8, com modelo Whisper em
  `assets/asr/` (`whisper-encoder.onnx`, `whisper-decoder.onnx`, `tokens.txt`),
  `disponivel()`, `motivoIndisponivel()` e `transcrever(pcm, taxa)`. Nada sai
  do aparelho. Sem o modelo, `disponivel()` é falso e o serviço cai no KWS com
  aviso — o assistente nunca fica surdo. O download/hash/licença do modelo de
  ASR fica no bloco 2E (`tools/baixar_modelo_asr.py`), que ainda não existe.
- **`flutter_app/android/JarvisDetectorHibrido.kt`** (novo):
  - `object GrafiasUltron` espelha a lista e a regra do Dart.
  - `class JarvisDetectorHibrido(context, listener, locutor?)` implementa o
    motor de escuta: anel de pré-roll de **2 s**, portão de energia, captura
    até **1,2 s de silêncio** (teto de 6 s), `JarvisAsrLocal.transcrever`,
    `GrafiasUltron.aceita(texto)` e, por fim, o locutor (2B/2C). Só então emite
    `onCandidato(texto, grafia)`. Mede `ultimaDecisaoMs` do portão abrir até a
    decisão. Também tem reciclagem por vida máxima (10 min) e por leitura.
  - Define a interface interna `MotorDeEscuta` usada pelo serviço para tratar
    KWS e híbrido do mesmo jeito.
- **`flutter_app/android/KwsForegroundService.kt`**:
  - Chave `flutter.jarvis.escuta.hibrida` (`jarvis.escuta.hibrida` no Flutter),
    **padrão `desligado`**. Valores válidos: `desligado`, `ultron`, `sempre`.
  - `usaEscutaHibrida`: `ultron` só vale quando o modo em vigor é o ULTRON;
    `sempre` vale nos dois modos; `desligado` não muda nada em relação ao 2A.
  - Com o híbrido pedido, o serviço **não cria o `JarvisKwsEngine`** (não arma
    o `KeywordSpotter`): arma o `JarvisDetectorHibrido`. O caminho é decidido
    antes da criação do KWS.
  - Sem modelo de ASR ou com falha do híbrido: grava aviso em `avisoHibrido`,
    marca `hibridoEmFalha`, religa no KWS com aviso na notificação e na tela —
    nunca fica surdo. `ACTION_REINICIAR` limpa a marca de falha.
  - A notificação diz o caminho ativo (“Escuta híbrida do ULTRON ativa (portão
    + ASR local)” ou “Ouvindo palavra de ativação localmente”).
  - O candidato segue o mesmo fluxo de confirmação, locutor (2B), identificação
    entre pessoas (2C) e acordar do KWS, sem enviar áudio à rede.
  - `statusMap()` ganhou `hibrida`, `hibridaCaminho`, `hibridaCandidato`,
    `hibridaDecisaoMs` e `hibridaAviso`.
- **`flutter_app/lib/services/escuta_hibrida_service.dart`** (novo):
  `EscutaHibridaService` com a chave `jarvis.escuta.hibrida`, valores
  `desligado`/`ultron`/`sempre`, padrão `desligado`, `ativaPara`, `caminhoPara`,
  `descricao`, `custoBateria` e `avisoTeste`. Fora dos prefixos de backup.
- **`flutter_app/lib/services/kws_bridge.dart`**: `KwsStatus` ganhou os campos
  do 2D com padrões seguros para mapas antigos.
- **`flutter_app/lib/services/kws_settings_page.dart`**: cartão
  `EscutaHibridaCard` com escolha dos três modos, explicação do custo de
  bateria, caminho armado, último candidato, tempo de decisão, aviso de queda
  para o KWS e nota de que o teste de 20 s usa o caminho escolhido. Ao trocar a
  escolha, grava a preferência e chama `controller.aplicarHotword()` para o
  detector reler e rearmar.
- **`flutter_app/tool/prepare_android_kws.py`**: copia também
  `JarvisPortaoVoz.kt`, `JarvisAsrLocal.kt` e `JarvisDetectorHibrido.kt`.

## Testes

- **`flutter_app/tool/grafias_ultron_test.dart`** (novo): lista completa,
  acentos, maiúsculas, pontuação, espaços, tolerância de edição (troca, falta e
  sobra de 1 letra; 2 letras erradas não casam), rejeição de `Jarvis`, `Javis`,
  `ultravioleta`, `elétrico`/`elétrica`, `elétron` e de frases com esses
  termos, texto vazio e conversa comum. 66 verificações.
- **`flutter_app/tool/portao_voz_test.dart`** (novo): blocos sintéticos de
  silêncio, fala e silêncio; abertura, fechamento, contagem de 1,2 s de
  silêncio, histerese, piso de ruído que aprende com ambiente barulhento e
  respeita o teto, reiniciar, bloco vazio, taxa inválida e silêncio digital.
  27 verificações.
- Ambos entraram em `tests/test_dart_core.py`.
- **`tests/test_fase_2.py`**: seção 2D confere arquivos/regras, ordem
  `GrafiasUltron.aceita` → locutor → `onCandidato`, `PortaoDeEnergia` puro,
  chave e padrão desligado, híbrido só no modo escolhido, ausência de rede nos
  arquivos novos, queda para o KWS com aviso, campos de status, cartão e
  ausência de backup da escolha.

## O que foi verificado

- `python3 tests/test_fase_2.py` passou (2A + 2B + 2C + 2D + 2F).
- `tool/grafias_ultron_test.dart` e `tool/portao_voz_test.dart` passaram com
  Dart 3.14.5 temporário (`dart --packages=/tmp/dartpkg/package_config.json`).
- Contratos Python existentes (`test_pessoas_privacidade`, `test_kws_android`,
  `test_fases_0_1`, `test_hotword_portugues`, etc.) rodados após a mudança.
- O patch aplica limpo sobre 3.7.0 + Fases 0/1 + Fase 2 (2A/2F) + 2B + 2C.

## O que NÃO foi verificado (honesto)

- Sem Flutter/Android SDK: compilação Kotlin/Java (inclui a API do
  `OfflineRecognizer` e o novo `MotorDeEscuta`), `flutter analyze`, `flutter
  test` (inclui o cartão novo da tela de ativação) e build do APK não rodaram.
- O critério de aceite de aparelho — “Ultron”, “Utron” e “Altron” acordando em
  ≥ 80% das tentativas em 3 vozes com o híbrido ligado, “Jarvis” não acordando,
  consumo de bateria/CPU medido e tempo de decisão p95 ≤ 1,5 s — **não foi
  medido**: depende de aparelho e do modelo de ASR do bloco 2E.
- Sem o modelo de ASR em `assets/asr/`, o caminho híbrido não tem o que
  transcrever: hoje ele fica indisponível e cai no KWS com aviso. O bloco 2E
  precisa instalar o modelo (`tools/baixar_modelo_asr.py`), conferir SHA-256 e
  registrar a licença; só então a medição do critério de aceite pode ser feita.
- A lista de grafias inclui `ultrons`, `ultran`, `ultrin`, `alltron`,
  `ultrão`, `outron` e `autron` como decisão de projeto; quais delas ajudam de
  fato em voz brasileira só a medição em aparelho mostra.

# Fase 2 — bloco 2E: transcrição explícita na nuvem (Groq)

Data: 2026-12-23
Versão: 3.7.1 (307100) — a versão não subiu neste bloco.

## 1. O que foi feito

A opção `nuvem` do motor de transcrição deixou de ser um beco sem saída:
agora existe um caminho explícito até a Groq (`whisper-large-v3`, com
`whisper-large-v3-turbo` apenas como repetição de HTTP 400). O caminho só
funciona com o **aviso de envio do áudio aceito** e com a **chave da Groq
configurada** em Provedores de IA. Qualquer falha volta como erro explícito,
sem cair para o Android offline nem para o modelo local.

- `lib/core/nuvem_escuta.dart` (puro): endpoint, modelos, idioma `pt`, dica
  curta, cabeçalho WAV de PCM 16 bits mono, leitura de `{"text": ...}`, regra
  `motivoParaEnviar(avisoAceito, chaveGroq)` e mensagens por status HTTP.
  Todas as falhas dizem "Nada foi enviado a outro motor".
- `lib/services/transcricao_nuvem_service.dart`: lê a chave `jarvis.ai.groq`
  do mesmo cofre do app (`SecretStore`), confere o aceite em
  `jarvis.escuta.nuvem.aceita`, monta o multipart `audio.wav` e chama
  `https://api.groq.com/openai/v1/audio/transcriptions`. Erros de 401/403, 413,
  429, 5xx, tempo, rede e resposta sem texto têm mensagem própria. HTTP 429
  não é repetido; HTTP 400 tenta o modelo turbo uma vez.
- `lib/services/ponte_ia_fundo.dart`: novo método `transcreverNuvem` no canal
  `com.jarvis.nova/fundo_ia`. O PCM capturado no Android chega ao Flutter, que
  guarda a chave; o Kotlin não conhece URL, chave nem HTTP.
- `lib/services/escuta_config_service.dart`: `motivoIndisponivel` agora mostra
  "aviso de envio do áudio à nuvem não aceito" ou "chave da Groq não
  configurada" quando faltam o aceite ou a chave; `chaveGroqConfigurada()`
  consulta o cofre sem expor o segredo.
- `lib/services/kws_settings_page.dart` (`EscutaMotorCard`): caixa
  `motor-escuta-nuvem-aceite` para aceitar/retirar o aviso e linha
  `motor-escuta-nuvem-chave` com o estado da chave. Escolher `nuvem` sem aceite
  ou sem chave não grava nada e explica o motivo. Retirar o aceite não troca o
  motor sozinho; a nuvem fica bloqueada até o aceite voltar.
- `android/JarvisAsrNuvem.kt` (novo): lê o aceite em
  `flutter.jarvis.escuta.nuvem.aceita`, converte o PCM em bytes little-endian e
  chama `JarvisPonteIa.transcreverNuvem`, com prazo de 60 s. Erro explícito,
  sem fallback.
- `android/JarvisPonteIa.kt`: `transcreverNuvem` sobe o motor sem tela quando o
  app está fechado e invoca `transcreverNuvem` no Flutter, como já faz com
  `responderPergunta`.
- `android/JarvisEscutaFundo.kt`: `local` e `nuvem` usam a mesma captura PCM
  (portão de energia, pré-roll de 2 s, corte em 1,2 s de silêncio); `nuvem`
  entrega o trecho ao `JarvisAsrNuvem` e devolve erro explícito se falhar.
- `android/KwsForegroundService.kt`: `nuvemAceita`, `nuvemDisponivel` e
  `nuvemMotivo` substituem o antigo motivo fixo de "sem caminho".
- `android/MainActivity.kt`: o ramo `MOTOR_NUVEM` confere o aceite antes de
  ouvir, usa a captura do `JarvisEscutaFundo` e informa o motor
  `Nuvem (Groq Whisper)` no resultado. `statusMap()` publica
  `nuvemDisponivel`/`nuvemMotivo` reais.
- `tool/prepare_android_kws.py`: copia `JarvisAsrNuvem.kt`.

## 2. O que foi verificado

- `python3 tests/test_fase_2.py` passou, com a seção 2E atualizada para o
  caminho da nuvem (aceite, chave, WAV, erros sem fallback, ponte Flutter e
  ausência de rede/chave no Kotlin).
- `tool/nuvem_escuta_test.dart` passou no Dart puro (endpoint, regra de
  aviso/chave, cabeçalho WAV, leitura da resposta, erros HTTP).
- `tool/motor_escuta_test.dart` passou sem alteração de comportamento.
- Contratos Python vizinhos rodados: `test_fundo_motor.py`,
  `test_fundo_flutter.py`, `test_microfone_confiavel_flutter.py`,
  `test_microfone_fundo_flutter.py`, `test_sensibilidade_ativacao_flutter.py`,
  `test_palco_especialidades.py` e `test_dart_core.py` (na parte estática).
- `dart analyze` nos arquivos Dart puros novos (sem Flutter).

## 3. Não verificado

- Compilação Kotlin/Java, `flutter analyze`, `flutter test` e build do APK:
  não há Flutter/Android SDK neste ambiente.
- Chamada real à Groq: não há chave nem rede para a API neste ambiente. Não
  foram medidos cota, latência, precisão em pt-BR nem comportamento de 400/429
  com a API de verdade.
- Captura pelo microfone, ponte com o app fechado e o motor sem tela em um
  aparelho real.
- Retomada do fluxo após retirar o aceite com motor `nuvem` já gravado: o
  contrato garante o bloqueio explícito, mas o aparelho não foi testado.

# Fase 2 — blocos 2A e 2F (escuta): boosting, pré-roll, reciclagem e métricas

Data: 2026-12-23. Versão mantida: **3.7.1** / versionCode **307100** (a subida
para 3.8.0 fica para o fechamento da fase, conforme o roteiro).

## 3. O que foi feito

### 2A — KWS mais forte

- **Boosting por modo**: `JarvisKwsEngine.pontuacaoComExtra(sensibilidade, extra)`
  soma o extra à pontuação base (`pontuacaoPalavra`) com teto 2,5.
  `limiarPara` e `pontuacaoPalavra` **não** mudaram (contrato da Fase 1).
  `KwsForegroundService.BOOSTING_EXTRA_ULTRON = 0.4f` e
  `pontuacaoDoModo(context)` dão ULTRON +0,4 (ex.: 75% → 65% → base 1,8 → 2,2).
  O Dart espelha: `AtivacaoSensibilidade.boostingExtraUltron = 0.4`,
  `pontuacaoMaxima = 2.5` e `pontuacaoDoModo(persona, valor)`.
- **Pré-roll de 400 ms**: anel estático de `PREROLL_BLOCOS = 4` blocos de
  100 ms (`PREROLL_MS = 400`, 6400 amostras), preenchido no laço de leitura e
  reenviado ao `OnlineStream` no início de cada captura (`enviarPreRoll`), para
  a primeira sílaba não se perder.
- **Reciclagem preventiva**: `VIDA_MAX_MS = 10 * 60_000L` e
  `MAX_FALHAS_RECICLAGEM = 5` (falhas seguidas de leitura/decodificação). O
  laço chama `listener.onRecycle(motivo)`; o serviço reinicia o motor via
  `reciclarMotor` sem contar como falha, incrementa `reciclagens`, grava
  `ultimaReciclagem` e reagenda via `handler.postDelayed` a cada 10 min.
  **Nunca** recicla com `comandoAtivo || comandoEmAndamento` (reagenda em 2 s,
  ou 15 s no vigia). Disparo aceito zera `falhasMotor`.
- **Diagnóstico**: `statusMap()` expõe `pontuacao`, `reciclagens`,
  `ultimaReciclagem` e `vidaDoMotorMs`; `KwsStatus` lê os campos com padrões
  seguros para mapas antigos; a tela de ativação mostra pontuação e reciclagens.

### 2F — Métricas e diagnóstico de escuta

- **`lib/core/medicao_escuta.dart`** (Dart puro): `AmostraDaEscuta`,
  `ResumoDaEscuta` e `MedicaoDaEscuta` com contagem por persona/motor/resultado,
  p50/p95 até a transcrição (posto mais próximo, só transcrições concluídas),
  taxa de recusa do locutor, reciclagens do KWS, enganos marcados, janela de
  7 dias, teto de 500 amostras e saneamento de JSON. Só números e horários:
  **nenhum áudio ou texto falado** entra no mapa gravado.
- **`lib/services/medicao_escuta_store.dart`**: chave `jarvis.escuta.medicao`,
  `carregar`, `salvar`, `registrar`, `marcarUltimoComoEngano`, `limpar`;
  registro corrompido é descartado.
- **`KwsController`**: cronometra wake → transcrição/erro e grava a amostra com
  persona, motor `androidOffline`, sensibilidade, limiar, pontuação e
  reciclagens vigentes. O texto falado não é gravado.
- **`DiagnosticoEscutaCard`** na tela de ativação: números, botão "Marcar último
  disparo como engano", "Limpar" e aviso de que não guarda áudio/texto falado.

## 4. Evidência (neste ambiente, sem SDK Flutter/Android)

- `python3 tests/test_fase_2.py` (novo contrato 2A + 2F): verde.
- `python3 tests/test_fases_0_1.py`, `tests/test_sensibilidade_ativacao_flutter.py`,
  `tests/test_bloco_156.py`, `tests/test_bloco_161.py`,
  `tests/test_dart_core.py` (avisa ausência do Dart) e demais contratos Python
  executados no `test:all`: ver saída da checagem.
- Testes Dart puros novos/estendidos: `tool/ativacao_sensibilidade_test.dart`
  (boosting do ULTRON) e `tool/medicao_escuta_test.dart` (p50/p95, janela,
  teto, locutor, engano, JSON), listados em `tests/test_dart_core.py`.
- Testes Flutter novos/estendidos: `test/diagnostico_escuta_card_test.dart`,
  `test/kws_bridge_test.dart` e `test/kws_controller_test.dart`.

## 5. Não verificado

- **Compilação** Java/Kotlin e APK: sem Android SDK/Flutter neste ambiente.
- **Dart/Flutter tests**: sem SDK; os testes puros e de widget foram escritos,
  mas não rodaram aqui.
- **Aparelho físico**: reciclagem a cada 10 min sem surdez (> 2 s), primeira
  sílaba após rearme, boosting do ULTRON em voz real, p50/p95 reais e o teste
  de 20 s ficam pendentes de medição em aparelho (critérios finais da Fase 2).
- O modelo KWS continua em inglês; 2B/2C/2D/2E não foram implementados nesta
  entrega.

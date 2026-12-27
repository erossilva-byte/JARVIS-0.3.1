# Estudo completo: J.A.R.V.I.S. Nova × 10 repositórios de referência

Data: 26/12/2026 · Base analisada: `erossilva-byte/JARVIS-0.3.1` (J.A.R.V.I.S. Nova 4.2.0, clone raso local) · Repositórios de referência: clones rasos (`git clone --depth 1`) baixados nesta análise.

Método: leitura de README, inventário de arquivos, leitura direta dos códigos-chave (voz, segurança, memória, agentes, Android) e comparação com o código do Nova. Nenhum projeto de terceiros foi executado e nenhum código foi copiado. A análise é estática.

---

## 1. Raio-X do J.A.R.V.I.S. Nova (4.2.0)

O Nova é um produto maior do que os repositórios de referência em escopo. Números do clone:

| Camada | Tamanho | Observação |
|---|---:|---|
| Núcleo web (JS na raiz) | 33.376 linhas em 85 arquivos | app.js sozinho tem ~750 KB; `index.html` carrega 54 scripts |
| App Flutter (Dart) | 91.845 linhas | `flutter_app/lib`: 154 serviços, 105 testes de ferramenta + 141 testes de widget |
| Android Flutter (Kotlin) | 17.076 linhas em 35 arquivos | `flutter_app/android/*.kt` |
| Android legado (Java) | 8.187 linhas em 24 arquivos | `Jarvis*.java` + plugins Capacitor |
| Testes | 254 arquivos em `tests/` | JS/Python; `npm run test:all` |

Arquitetura: **dois aplicativos paralelos** compartilhando a mesma marca e o mesmo catálogo:
1. App legado web/Capacitor: núcleo JS (raiz) + plugins Java (`JarvisService.java`, `JarvisKwsEngine.java`, `JarvisVozPlugin.java`, etc.).
2. App Flutter/Dart (`flutter_app/`): reimplementação com `core/` (regras puras), `services/` (telas e stores) e Kotlin nativo (`Jarvis*.kt`).

O `VERSAO.json` diz "4.2.0: todos os 26 módulos do catálogo estão prontos". Documentos como `MATRIZ-CAPACIDADES-FLUTTER.md` (de 1.48) e `INVENTARIO-FUNCIONAL-1.46.md` estão defasados em relação ao tamanho atual do Flutter.

### 1.1 O que o Nova já cobre bem (e que os outros repetem)
- **Biometria de voz local** (JS e Dart): `voz_motor.js`, `voz_motor.dart`, `identidade.js`, `cadastro_voz.dart` — múltiplos perfis e múltiplas vozes por perfil (trabalho recente), `ambiguos`, diagnóstico de cadastro, passthrough de clipes curtos (<0,8 s), limiar configurável, consentimento, só vetores persistidos.
- **Captura de fala evoluída**: `escuta.js` (pré-roll 600 ms, piso adaptativo, fim por silêncio), `escuta_voz.js` (VAD, barge-in, filtro de eco em texto), modos de voz (`modoValido`), variantes de ativação em `hermes.js`.
- **KWS + hotword pt-BR**: `JarvisKwsEngine.java` (sherpa-onnx, modelo inglês), `hotword_portugues.dart` com 15 frases e aliases.
- **Segurança de base**: `sistema.js` tem `detectarInjecao` e `sanitizarNaoConfiavel` (linha 446–462); `app.js` linha 4302 bloqueia ações em turno com conteúdo externo (anti prompt injection); cofre de chaves, PIN, biometria, NFC, modo visita (duress), `seguranca.js`, `bloqueio.js`, `privacidade.js`.
- **Memória e agentes**: `memoria.js` (cofre estilo Obsidian), `aprendizado.js`, `agentes.js`, `core.js`, `plano.js`, `hermes.js`, `habilidades.dart` ligado às Skills SAF no Flutter, RAG (`rag_vetorial_test.dart`).
- **Casa, PC e mídia**: MQTT/Home Assistant, ESP32, Electron desktop (`platforms/desktop/main.js`), CADeSIMU/elétrica (diferencial único), pareamento QR, comando remoto.
- **Voz neural e externa no Flutter**: `voz_jarvis.dart`, `voz_neural_service.dart`, `voz_externa_service.dart`, `timbre_voz.dart`, `gerenciador_voz_neural.dart`.

### 1.2 Correções de fatos em análises anteriores do próprio repositório
- `ANALISE-REPERTORIOS.md` afirma que o cadastro de voz Flutter é "baseado em texto". **Não é mais verdade**: o commit `e2f1e5d` ("Implementa cadastro de voz biométrico real no Flutter") e o commit `3bca0d4` mudaram isso; `cadastro_voz.dart` tem vetores, múltiplas vozes e diagnóstico.
- `ANALISE-REPERTORIOS.md` trata OpenJarvis e OpenUltron como "mesma base, fork/renome". **Parcialmente**: OpenUltron tem créditos ao OpenJarvis (Stanford) no README e compartilha grande parte do código Python/Rust/frontend, mas adiciona Android (Tauri/Kotlin), Pilot, `voice_id.py` e `android/`. São projetos distintos que evoluem separado.
- `MATRIZ-CAPACIDADES-FLUTTER.md` (placar "1 implementado, 14 não migrados") reflete a versão 1.48. Hoje o Flutter tem 154 serviços. A matriz precisa ser refeita, não usada como estado atual.

---

## 2. Os 10 repositórios, um a um

> Legenda de utilidade: **★★★** muito alto, **★★** médio, **★** baixo/ideia pontual.

### 2.1 OpenUltron — `codeWithNitish01/OpenUltron` ★★★ (destaque maior)
Apache-2.0 · 167 MB · Python + Rust + TypeScript + Kotlin/Tauri (Android) · 1.526 `.py`.
Assistente PC (Windows) + Android; fork/derivado do OpenJarvis com creditação. O README promete: voz livre, Pilot (cursor/toque), QR + Tailscale para parear PC↔celular, câmera com tradução, rotinas, Keystore, OmniRoute.

Código-chave lido:
- **`src/ultron/voice_id.py` (172 linhas)** — biometria por rede neural real:
  - modelo **WeSpeaker ResNet34 (VoxCeleb)** em ONNX (`voxceleb_resnet34_LM.onnx`), `onnxruntime`;
  - `fbank` log-mel em NumPy; `embed(audio)` → embedding; `enroll(clips)` grava a média N clipes (`~/.openjarvis/voiceid/owner.npy`); `score` = cosseno; `THRESHOLD` configurável (padrão 0,3);
  - `ensure_model()` confere **SHA-256 fixo** do modelo em cache e rebaixa se não bater;
  - `MIN_SECONDS = 0.8`: clipe mais curto **não é julgado e passa** ("yes", "stop");
  - `is_owner()`: `except Exception` retorna `True` — **fail-open** ("a broken model must never make Ultron deaf").
- **`src/ultron/speech/voice_io.py`** — `record_until_silence(... silence_seconds=1.5, startup_silence_seconds, max_seconds)`: grava até silêncio, desiste depois do timeout de início, guarda WAV em memória.
- **`src/ultron/speech/`** — TTS intercambiável: `tts.py`, `kokoro_tts.py`, `openai_tts.py`, `elevenlabs_tts.py`, `cartesia_tts.py` + `_tts_discovery.py`.
- **Android `VoiceRules.kt` (33 linhas + teste)** — escolhe a voz masculina/feminina pelo nome do motor TTS do aparelho (`-x-end`, `-x-ena`, `SMTm`, `SMTf`), mesma região primeiro, offline antes de online, maior qualidade. Simples e testável.
- **`PilotRules.kt` (221 linhas)** — regras do Pilot no Android: interpreta só `open/click/type/press/scroll/swipe/wait/done` em linhas; `unproved()` **confere no texto da tela se o resultado que o modelo anunciou (ex.: "= 1.234") realmente aparece**, para não aceitar conta inventada; `typable`/`secretField`/`redact` impedem digitar em campo de senha.
- **`Lessons.kt` (125 linhas)** — aprende por aplicativo os caminhos de toque que funcionaram (`LessonStore`, `lessons.json` em `noBackupFilesDir`) e ignora ações que tocam em segredo.
- **`android/.../PilotService.kt`, `PilotPlugin.kt`, `VoicePlugin.kt`, `VoiceRules.kt`** — serviço de automação de tela e plugin de voz Android.

O que o Nova pode aproveitar:
1. **Modelo neural de locutor (ONNX) como motor alternativo** ao vetor manual do `VozMotor` (que é acústico/prosódico artesanal). O Nova já embarca ONNX (sherpa KWS), então a infraestrutura existe.
2. **CRC/SHA-256 de modelos baixados** — o Nova baixa sherpa por `baixar_sherpa.py`/`preparar_kws.py`; verificar checksum no download.
3. **Regra de "resultado provado"** para automação (`unproved`) — hoje o Nova confia no recibo do executor; para ações de UI (acessibilidade) vale conferir o estado observado.
4. **Lições por app** (`Lessons.kt`) — reaproveitar caminhos de UI que já funcionaram, sem guardar campos secretos.
5. **Escolha de voz por sexo/nome e qualidade** — `VoiceRules.kt` complementa o `timbre_voz.dart` do Nova.
6. **Pareamento por QR + Tailscale** — o Nova tem QR ("pareamento por QR") mas não tem transporte remoto tipo Tailscale; o PC do Nova é Electron na LAN.
7. **Fail-open declarado** — o Nova devolve "inconclusivo"; é uma decisão de segurança melhor, mas precisa ser explícita e testada para comandos críticos (ex.: confirmação de identidade em ação de risco).

### 2.2 OpenJarvis — `open-jarvis/OpenJarvis` ★★★ (destaque maior)
Apache-2.0 · 145 MB · Python 1.452 arquivos + Rust (137 `.rs`) + frontend React/TS · Stanford ("Personal AI, On Personal Devices", paper arXiv 2605.17172).
Oito agentes embutidos em três modos: `morning_digest` (agendado, briefing com TTS), `deep_research` (multi-hop com citações), `monitor_operative` (contínuo com compressão e retenção), `orchestrator`, `native_react` (ReAct), `operative` (autônomo persistente), `native_openhands` (CodeAct), `simple`. Skills no padrão **agentskills.io** (importa do Hermes Agent e OpenClaw), `jarvis optimize skills --policy dspy`, benchmark de skills, avaliação com métricas de energia/FLOPs/latência/custo.

Pacote de segurança (`src/openjarvis/security/`) — o mais completo entre os 10:
- `injection_scanner.py` (196 linhas) — padrões de prompt injection, `InjectionScanResult`, `scan()`.
- `guardrails.py` (330 linhas) — `GuardrailsEngine` decora o motor de inferência: escaneia, redige e bloqueia antes/depois do LLM (`SecurityBlockError`).
- `capabilities.py` (370 linhas) — RBAC de ferramentas: `Capability`, `CapabilityGrant`, `AgentPolicy`, `CapabilityPolicy.check(agent_id, capability, resource)` com glob e carga de arquivo de política.
- `rate_limiter.py` (118 linhas) — token bucket por agente/ferramenta.
- `ssrf.py` (209 linhas) — bloqueia IPs privados, metadados de nuvem, IPv4 mascarado em IPv6.
- `taint.py` (143 linhas) — rastreamento de fluxo de informação (`TaintLabel`, `check_taint`, `declassify`).
- `audit.py`, `boundary.py`, `credential_stripper.py`, `data_boundary_audit.py`, `file_policy.py`, `severity_policy.py`, `signing.py`, `subprocess_sandbox.py`.

Agentes e memória:
- `agents/loop_guard.py` (251 linhas) — **guarda de laço degenerado**: `check_call(tool, args)` detecta chamada repetida/ping-pong, `compress_context(messages)` comprime histórico antes de estourar o contexto, `check_response`, reset.
- `memory/service.py` (367 linhas) + `memory/extractor.py` (155 linhas) — **extração assíncrona de fatos duráveis** da conversa por LLM, fila em segundo plano, limpeza dos fatos; `store.py` separado.
- `speech/faster_whisper.py` (218 linhas) — STT local CTranslate2; `speech/tts.py` + provedores; `speech/voice_io.py` (150 linhas).
- `tools/` (~40): `approval_store.py`, `ssrf`-protegido `http_request.py`, `browser_axtree.py`, `code_interpreter_docker.py`, `shell_exec.py`, `knowledge_search.py` (RAG), `mcp_adapter.py`, `audio_tool.py`, `user_profile_manage.py`, `proactive_tools.py`, etc.
- `agents/hybrid/` — agentes híbridos com registro TOML (`conductor`, `advisors`, `minions`, `archon`), preços (`_prices.py`), retry OpenAI (`_openai_retry.py`).
- `a2a/` — protocolo agente-a-agente (cliente/servidor/ferramenta); canais WhatsApp/Telegram; scheduler; traces; sandbox; daemon; CLI; `sdk.py`.

O que o Nova pode aproveitar (maior valor de toda a lista):
1. **Pacote de segurança de ferramentas** — hoje o Nova tem `detectarInjecao` em `sistema.js` e bloqueio de ação em turno externo (`app.js:4302`), mas não tem: verificação SSRF antes de buscar URL, limite de taxa por ferramenta, política de capacidades por agente, guarda de laço. São módulos puros, fáceis de portar como ideias e testar.
2. **`loop_guard` + compressão de contexto** — o `plano.js` controla etapas, mas um modelo pode repetir a mesma ferramenta; detecção de repetição/ping-pong e compressão são ganho direto de custo e confiabilidade.
3. **Extração assíncrona de fatos para a memória** — o Nova tem `memoria.js`/aprendizado explícito; falta o gatilho automático (com revisão e consentimento, já que o Nova é mais rígido em privacidade).
4. **Formato de skills `agentskills.io`** — o Nova tem `habilidades.dart` (Skills SAF em Markdown); padronizar o frontmatter e permitir catálogo remoto com revisão aproxima do ecossistema.
5. **Avaliação/benchmark** — `npm run test:all` testa contrato; falta medir qualidade (taxa de acerto de comando, latência de primeira palavra, consumo). OpenJarvis trata custo/energia como métrica de primeira classe.
6. **SSRF** — o Nova tem casa inteligente HTTP e navegação/URL; bloquear `127.0.0.1`, `169.254.169.254`, rede privada e IPv6 mascarado em URLs vindas do modelo.

### 2.3 adewaskar/jarvis ★★
MIT · 6,7 MB · TypeScript/React/Three.js · assistente de navegador com "cérebro" Claude Code headless e MCP.
- **`src/lib/voice.ts`** — um único reconhecedor nunca é derrubado; **4 modos explícitos**: `wake`, `command`, `guard`, `deaf`; `WAKE` com variantes fonéticas ("Jarvis", "Travis", "Jervis", "Jarvys", "Java's"); `WAKE_DEBOUNCE = 1500`; `isEcho(heard, spoken)` filtra o eco em texto; `holdFor`/`CONTINUES` fazem junção de fala entre pausas; `OVERRIDE`/`STOP`.
- **`src/lib/clap.ts`** — acordar com palma: exige silêncio antes, subida quase instantânea e queda rápida, para não confundir com porta ou tosse.
- **`src/lib/hands.ts`** — controle por gestos de mão com MediaPipe (pinça com dois limiares e confirmação de 70 ms, hold de gesto 200 ms, histerese, suavização One Euro `oneEuro.ts`).
- **`src/lib/capabilities.ts`** — sondagem de capacidades do navegador antes de prometer funções; `src/ui/sanitise.ts`; MCP servers do usuário; HUD Three.js/GLSL.

O Nova já tem modos de voz, variantes de ativação e eco em texto (Fases B/C). **Ideias ainda ausentes**: acordar por palma (`clap`), gestos de mão por câmera (o Flutter tem gestos de sensor, não de mão), junção de fala entre pausas (`CONTINUES`/`holdFor`) e "sondar capacidades antes de prometer" na UI.

### 2.4 microsoft/JARVIS (HuggingGPT) ★
MIT · 101 MB (inclui imagens/dados) · Python · pesquisa, parado desde 2025.
- `hugginggpt/server/awesome_chat.py` (1.100+ linhas): pipeline explícito **`parse_task` → `choose_model` → `run_task` → `response_results`**; `fix_dep`/`unfold` resolvem dependências entre tarefas (grafo); `resource_has_dep`; `collect_result`; `model_inference` (HuggingFace ou local).
- Também traz `easytool` e `taskbench` (benchmark de agentes com conjuntos de tarefas).

Lição: o Nova planeja (`plano.js`, `agentes.js`), mas o encadeamento por **dependência de resultado** (tarefa B usa a saída de A) e a escolha de modelo/ferramenta por descrição são referências boas para o planejador. `TaskBench` inspira um banco de tarefas de avaliação.

### 2.5 jgm-source/jarvis-opensource ★★ (licença restrita)
Fork em português do MARK LV (FatihMakes), Gemini Live API. O `LICENSE` traz o texto de crédito do autor original e o README diz **CC BY-NC 4.0** (uso não comercial) — serve de referência de comportamento, não de código.
- **`core/confirm.py`** — "confirmação que o modelo não pode forjar": hoje um parâmetro `confirmed=yes` é escrito pelo próprio modelo; aqui um token é emitido pela **interface** e só o botão do usuário resolve a chamada pendente (timeout de 90 s). Só para ações irreversíveis.
- **`core/undo.py`** — pilha única de desfazer para ações reversíveis ("diga desfazer"), em vez de perguntar antes de tudo.
- **`core/echo.py`** (288 linhas) — trata a **cauda de eco** logo depois da fala (o áudio ainda está saindo do alto-falante) sem mutar quem responde na hora.
- **`core/wake_word.py`** — openwakeword ONNX local ("Hey Jarvis"), injeção de fila não bloqueante, inferência em thread separada, download do modelo sob demanda.
- **`core/groq_stt.py`** — STT Whisper na Groq (grátis até cota) para texto em português; corta a fala localmente (~0,7 s de silêncio) e manda só texto ao modelo.
- `core/stt.py` (Whisper/Vosk offline), `core/viseme.py` (lip-sync), `core/usage.py`, `core/plugin_loader.py`, `core/agenda_sync.py`, plugins `bom_dia.py`, `brain_economy.py` (LLM alternativo + Edge TTS/Fish Audio), `cakto_sales.py`.

Alto valor para o Nova: **token de confirmação emitido pela UI** (verificar se o `confirmacao.dart`/Hermes permite o modelo "auto-confirmar"); **pilha de desfazer**; **cuda de eco** mais precisa; **Whisper na nuvem como STT alternativo** (o Nova depende do SpeechRecognizer do aparelho, que varia por fabricante); **openwakeword ONNX para pt-BR** como opção ao sherpa.

### 2.6 sukeesh/Jarvis ★
MIT · 4,1 MB · Python CLI · 292 `.py` (legado, mas organizado).
- **`jarviscli/plugin.py`** — registro declarativo por decorator `@plugin("nome")`, com classe gerada, `_require`, `_complete`, `_alias`, backend; `PluginManager.py`; `create_plugin.py` de scaffold; teste `test_create_plugin.py`.
- `plugins/music_recognition.py` (com teste) e `mood_music.py`; mais dezenas de plugins de sistema, clima, previsão, e-mail.

Lição: registro de plugins trivial com **requisitos declarados + autocomplete + aliases + scaffold + teste por plugin**. O Nova tem catálogo `ACOES` em `app.js` (53 ações) e `habilidades.dart`; separar em módulos de plugin com contrato e teste é dívida técnica a planejar (o `app.js` de 750 KB é o maior risco de manutenção do projeto).

### 2.7 AnaaySampat/jarvis ★★★ (melhor referência Android depois do próprio Nova)
MIT · 42 MB · Kotlin nativo + plugin Tauri/Rust + cérebro TypeScript + `contracts/` (devices-v1, pc-tools-v1, ecosystem-v1).
README: gestos de mão (preview), PC Windows por QR/Tailscale/Wake-on-LAN, controle de TV por voz e visão, memória e rotinas sincronizadas entre celular e PC, digest noturno de memória, rotinas por chegada em casa (Wi-Fi, sem permissão de localização), lembretes condicionais ("quando chegar em casa…", "quando a mãe mandar mensagem…"), "Check my setup" com botão de correção por problema, temas customizáveis.
- **`WakeWordService.kt`** — foreground service com `foregroundServiceType="microphone"`, `FOREGROUND_SERVICE_MICROPHONE`, notificação persistente, contador monotônico de detecções, reciclagem da engine a cada 8 min.
- **`WakePreRoll.kt`** — anel de pré-roll + captura que termina por pausa (1 s), teto 10 s, piso pelo 30º percentil dos 4 s anteriores, confirmação por runs de fala.
- **`AutonomySupervisorService.kt`**, `AutonomyTaskStore.kt`, `AutonomyBootReceiver.kt`, `AutonomyRecoveryWorker.kt`, `OperatorCore.kt`, `OperatorTrace.kt` — supervisor de tarefas autônomas com checkpoints em banco, pausa/retomada e recusa de repetir ação incerta após morte do processo.
- **`JarvisAccessibilityService.kt` + `NativeOperator.kt`** — árvore de acessibilidade (clicar por texto, digitar, rolar, esperar pacote/texto, voltar).
- `WakeOnLan.kt`, `JarvisNotificationListener.kt`, `NotificationButtons.kt`, `WakeSensitivity.kt` (+ testes unitários/instrumentados).

O Nova já tem KWS, watchdog, boot receiver, acessibilidade e notificações; **faltam**: supervisor de tarefas com checkpoint nativo, reciclagem programada da engine KWS, rotinas por Wi-Fi/chegada e lembretes condicionais (os números no Nova indicam rotinas, mas não gatilho por chegada), "Check my setup" com correção guiada, gestos de mão, controle de TV, sincronização PC↔celular de memória/rotinas.

### 2.8 Aryan-0001/Jarvis-AI ★
MIT · 42 MB · Flutter (`jarvis.dart`, 1.603 linhas) + Windows Python + Visão.
- `JarvisAppFlutter/jarvis.dart`: `speech_to_text` + `flutter_tts`, wake word simples, loop de conversa, busca de clima; **`final String apiKey = "get your api";`** (linha 253) — sem chave embutida no estado atual; README avisa manutenção.
- `JarvisWindows/Jarvis.py`; `jarvis-vision`.

Pouco aproveitável: serve como aviso do que não fazer (arquivo único gigante, acoplamento direto a provedor) — exatamente o oposto da direção do Nova (`core/` puro testável no Flutter).

### 2.9 VarsshanCoder/JARVIS-OS ★★
Apache-2.0 · 4,2 MB · Kotlin multimódulo (`android/core/background`, `core/speech`, `core/ui`) + backend Python/FastAPI + CrewAI/Qdrant.
- **`McpRouter.kt`, `McpTool.kt`, `McpToolResult.kt`** — contrato de ferramenta com resultado estruturado e erro (estilo MCP).
- **`JarvisAccessibilityService.kt`** — executor `CLICK_TEXT`, `TYPE_TEXT`, `SCROLL`, `WAIT_PACKAGE`, `WAIT_TEXT`, `PRESS_BACK`, `PRESS_HOME`, `CAPTURE_TREE`.
- **`GlobalAssistantStateMachine.kt` + `MicrophoneStateMachine.kt` + `MicrophoneStateMachineTest.kt`** — máquinas de estado do assistente e do microfone com testes.
- `WakeWordForegroundService.kt`, `AudioRecordWakeWordDetector.kt`, `BootReceiver.kt`, `BatteryOptimizationHelper.kt`, `AssistantOverlayService.kt` (janela sobre outros apps), `RuleEngine.kt` + `ContextRepository`/`*ContextManager` (dispositivo, localização, movimento), `JarvisWebSocketClient.kt`, overlay Compose.
- Backend: JWT/bcrypt (`core/security.py`), `qdrant_memory.py`, `agents.py` (CrewAI), `llm.py`, `tools.py`, router WebSocket.

O Nova tem `estado_microfone.js` e `estado_voz.dart`; o que falta é o **contrato estruturado de ferramenta com `ok`/erro** (o Nova tem recibo em `agentes.js`, verificar tipo), o **overlay flutuante** sobre outros apps e a máquina de estado do microfone **ligada** ao fluxo (hoje o módulo JS está órfão, ver seção 4).

### 2.10 OpenJarvis duplicado
O item 2 e o item 4 da sua lista são o mesmo repositório `open-jarvis/OpenJarvis`. Analisado uma vez.

---

## 3. Matriz consolidada de capacidades

| Capacidade | Melhor referência | Situação no JARVIS Nova | Lacuna / ação |
|---|---|---|---|
| Biometria de voz | OpenUltron `voice_id.py` (WeSpeaker ONNX) | **Boa**: vetor local próprio, múltiplos perfis/vozes (4.2.0), passthrough <0,8 s | Avaliar motor neural ONNX opcional; medir FAR/FRR com gravações reais |
| Wake word | adewaskar (variantes), jgm (openwakeword), AnaaySampat (FGS) | **Parcial**: variantes pt-BR, KWS sherpa com modelo inglês | openwakeword ONNX; reciclagem da engine; teste de 8 h em segundo plano |
| Modos de voz / eco / barge-in | adewaskar + jgm `echo.py` | **Bom**: modos, eco em texto, barge-in | Cauda de eco mais precisa; junção de fala entre pausas |
| Acordar por palma | adewaskar `clap.ts` | **Ausente** (busca por "clap"/"palma" = 0 arquivos) | Ideia de baixo custo |
| Gestos de mão | adewaskar (MediaPipe), AnaaySampat | **Ausente** (só gestos de sensor: flip-to-shush) | Avaliar MediaPipe on-device com opt-in |
| Confirmação infalsificável | jgm `confirm.py` | **A verificar**: `confirmacao.dart`, Hermes validam antes do executor, mas o modelo pode repetir a chamada? | Token emitido pela UI, só para ações irreversíveis |
| Desfazer | jgm `undo.py` | **Não encontrado** equivalente por voz | Pilha de desfazer para ações reversíveis |
| Segurança de ferramentas | OpenJarvis `security/*` | **Parcial**: detecção de injeção + bloqueio de turno externo; falta SSRF, rate limit, RBAC, guarda de laço | Portar ideias como módulos puros JS/Dart com testes |
| Memória | OpenJarvis `memory/*` | **Boa**: cofre, RAG vetorial, aprendizado; digest? | Extração assíncrona de fatos com revisão; digest noturno |
| Skills | OpenJarvis (agentskills.io), sukeesh (plugins) | **Parcial**: habilidades SAF em Markdown no Flutter | Frontmatter padrão, catálogo remoto com revisão, scaffold/teste |
| Planejamento | microsoft `awesome_chat` | **Bom**: `plano.js`, `agentes.js`, Hermes | Encadeamento por dependência de saída; banco de tarefas de avaliação |
| Automação de UI | OpenUltron Pilot + Lessons, AnaaySampat, Varsshan | **Parcial**: acessibilidade Android no Flutter; `pilot.js` existe mas isolado | "Resultado provado", lições por app, bloqueio de apps de banco/senhas, overlay com STOP |
| Rotinas e gatilhos | AnaaySampat | **Parcial**: `rotinas_store/service` | Gatilho por Wi-Fi/chegada, lembretes condicionais, digest noturno |
| PC ↔ celular | OpenUltron (QR+Tailscale), AnaaySampat (WOL/TV) | **Parcial**: pareamento QR, comando remoto, Electron | Transporte remoto, sync de memória/rotinas, WOL, TV |
| Provedores e chaves | jgm (escada com cooldown), OpenUltron (OmniRoute) | **Bom**: vários provedores, fallback, cofre | Ligar `rodizio_chaves.js` ao fluxo real; métricas de latência |
| Benchmark/avaliação | OpenJarvis, microsoft TaskBench | **Fraco**: só testes de contrato/unitários | Banco de comandos reais, latência de 1ª palavra, taxa de acerto |
| Privacidade/segurança local | jgm (token UI), OpenJarvis (taint/audit) | **Boa base**: cofre, duress, LGPD, só vetores | Auditoria de logs de ferramentas; teste de injeção ponta a ponta |

---

## 4. Correções necessárias (evidências)

1. **Módulos órfãos da "Fase D" — existem, têm teste, não aparecem no app.**
   `python3` cruzando `index.html` com os `.js` da raiz mostra que **`estado_microfone.js`, `rodizio_chaves.js`, `comandos_compostos.js`, `reconhecimento_musica.js` e `pilot.js`** não têm `<script>` no `index.html` e não são citados em `app.js` (contagem 0). `atualizacao_pc.js` é usado pelo desktop (`platforms/desktop/main.js`). Ou seja: cinco módulos prometidos no plano de voz estão fora do produto. Ação: integrar (começando por `rodizio_chaves` nos provedores e `comandos_compostos` no Hermes) ou remover do discurso do changelog até estar ligado.
2. **Suíte de testes vermelha por contratos antigos.** `python3 tests/test_acessibilidade.py` falha com "versão não atualizada para 1.81.0"; `test_bloco_112.py` acusa `pubspec` 1.89.2; `test_bloco_135.py` "pubspec não está em 3.1.0+301000". Esses testes comparam strings de versão históricas com o app 4.2.0 (preexistentes, não causados por este trabalho). Enquanto ficarem vermelhos, `npm run test:all` não serve de barreira. Ação: transformar em verificação de "versão atual > versão do bloco" ou marcá-los como histórico.
3. **Dois apps (legado web/Capacitor e Flutter) em paralelo.** O mesmo recurso aparece duas vezes com estados diferentes (ex.: KWS/serviço em `JarvisService.java` e em `flutter_app/android/JarvisEscutaFundo.kt`; voz em JS e em Dart). Sem um dono único, correções como a biometria 4.2.0 chegam a um lado e não ao outro. Ação: declarar o Flutter como app principal e o legado como congelado, ou manter paridade por lista de verificação.
4. **Documentos de análise defasados dentro do repositório.** `ANALISE-REPERTORIOS.md` ainda descreve o cadastro Flutter como baseado em texto e chama OpenUltron/OpenJarvis de "mesma base"; `MATRIZ-CAPACIDADES-FLUTTER.md` é de 1.48. Ação: corrigir ou apontar para este estudo.
5. **Verificação limitada a testes sintéticos.** Não há teste em aparelho físico no repositório (o próprio `COMPARATIVO-ULTRON.md` admite). VAD, KWS, acessibilidade e notificações só podem ser declarados "existe no código com teste", não "funciona no aparelho".

---

## 5. Prioridades recomendadas (o que juntar, em ordem)

**Curto prazo — alto valor, baixo risco**
1. Ligar os módulos órfãos: `rodizio_chaves.js` nos provedores (cooldown em 401/429), `comandos_compostos.js` no Hermes antes da execução, `estado_microfone.js` como estado real do mic no app; incluir no `index.html`.
2. Corrigir os testes de contrato de versão para a suíte voltar a verde.
3. Verificar/endurecer a confirmação de ações irreversíveis com o modelo de token do `core/confirm.py` (token emitido pela UI, curto prazo de validade).
4. Confrontar o download de modelos (sherpa/KWS) com SHA-256, como `ensure_model()` do OpenUltron.
5. Atualizar `ANALISE-REPERTORIOS.md` e `MATRIZ-CAPACIDADES-FLUTTER.md`.

**Médio prazo — paridade com os melhores**
6. Segurança de ferramentas no estilo OpenJarvis: módulo puro `seguranca_ferramentas` com verificação de URL (SSRF), limite de taxa e guarda de laço/repetição, chamado pelo Hermes; testes Node.
7. Automação de UI confiável: "resultado provado" (conferir texto/estado na tela antes de dizer "feito"), bloqueio de apps de pagamento/senha, lições por app (OpenUltron `Lessons.kt`), overlay com botão STOP (Varsshan/AnaaySampat).
8. Rotinas e lembretes por evento (chegou em casa, mensagem de alguém, tópico mencionado) e digest noturno de memória (AnaaySampat).
9. STT alternativo por Whisper/Groq e openwakeword ONNX pt-BR (jgm) — opções explícitas, com o texto saindo do aparelho declarado na tela.
10. Pilha de desfazer por voz para ações reversíveis (jgm).

**Longo prazo — diferencial e pesquisa**
11. Motor neural de locutor ONNX (WeSpeaker) como alternativa ao vetor acústico atual, com fallback para o motor local.
12. Avaliação de qualidade: banco de comandos reais e métricas de acerto, latência de 1ª palavra e consumo (OpenJarvis/TaskBench).
13. Catálogo de skills no padrão agentskills.io com instalação revisada.
14. PC ↔ celular: transporte remoto (Tailscale-like), sync de memória/rotinas e Wake-on-LAN.
15. Encadeamento de plano por dependência de resultados (HuggingGPT).

**Licenças**: OpenUltron e OpenJarvis são Apache-2.0 (ideias e reimplementação com aviso de licença); adewaskar, sukeesh, AnaaySampat e Aryan são MIT; `jarvis-opensource` é não comercial (ler apenas); microsoft/JARVIS é MIT. O caminho seguro é reimplementar as ideias no código próprio, como o repositório já faz, sem copiar blocos.

---

## 6. Como este estudo foi verificado e o que ficou de fora
- Clones rasos dos 10 repositórios (o item 4 é duplicado do item 2) e leitura direta dos arquivos citados; contagem de linhas e listas de arquivos geradas por comando.
- No Nova: conferência de `index.html` × scripts da raiz, `git status`/`git log`, leitura dos documentos internos e execução de três testes de contrato que falham.
- **Não verificado**: execução de qualquer app (sem Dart/Flutter neste ambiente, sem aparelho Android, sem PC Windows); análise dinâmica dos repositórios de referência; testes de voz, KWS, acessibilidade e UI.

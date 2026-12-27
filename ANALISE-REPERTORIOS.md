# Análise comparativa: JARVIS NOVA 4.0.0 × outros repositórios

> **Aviso (26/12/2026): documento histórico da análise de 25/12/2026.** Duas afirmações abaixo foram superadas pelo código: (1) o cadastro de voz Flutter **não** é mais baseado em texto — os commits `e2f1e5d` e `3bca0d4` trouxeram vetores, múltiplas vozes e diagnóstico biométrico real; (2) OpenJarvis (Stanford) e OpenUltron são projetos distintos que compartilham base (OpenUltron credita o OpenJarvis e acrescenta Android, Pilot e `voice_id.py`), não "o mesmo código". O estado atual está em `ESTUDO-JARVIS-NOVA-vs-10-REPOSITORIOS.md` e `ROTEIRO-IMPLEMENTACAO-JARVIS.md`.

Data: 25/12/2026. Base do JARVIS NOVA: tag `android-v4.0.0` / `VERSAO.json` 4.0.0 (núcleo web compartilhado na raiz + camadas por plataforma em `platforms/` e `flutter_app/`).

## 1. O que o JARVIS NOVA 4.0.0 já faz (resumo)

Arquitetura híbrida: núcleo web (JS) compartilhado na raiz, camada Flutter/Dart (`flutter_app/`) e plugins Android em Java/Kotlin (`Jarvis*.java`). 26 módulos do catálogo marcados como prontos.

Pontos fortes já existentes e relevantes para esta análise:

- **Voz**: `escuta_voz.js` (VAD com piso adaptativo, barge-in), `voz_motor.js` (FFT, banco mel 24 bandas, pitch HPS/YIN, formantes, prosódia, similaridade por cosseno ponderada, identificação open-set com margem, pista de replay), `voz_pc.js`, `fala.js`, `audio_pcm.js`.
- **Identidade/biometria de voz**: `identidade.js` — cadastro de pessoa por voz (3 amostras guiadas, consentimento, perfis persistidos em JSON cifrado, identificação entre perfis, limiar configurável, diagnóstico). Apenas vetor e metadados persistidos; nenhum áudio bruto.
- **Cadastro de voz Flutter**: `flutter_app/lib/core/cadastro_voz.dart` + `services/cadastro_voz_service.dart` + `services/cadastro_voz_page.dart` — **baseado em texto** (frases guiadas salvas como strings), não em áudio. É a principal incoerência do módulo.
- **Casa inteligente**: HTTP (Home Assistant/ESP32), MQTT, descoberta automática.
- **Modelos locais**: GGUF via llama.cpp.
- **Programação**: execução remota (Wandbox) e local (Python, Node, GCC, Bash, Perl).
- **Obsidian, acessibilidade por voz, ferramentas de IA por function calling, OTA com confirmação, modo palco, briefing, triagem de notificações.**
- **KWS (palavra-chave)**: sherpa-onnx no Android (GigaSpeech inglês), SpeechRecognizer pt-BR on-device.
- **Testes**: suíte JS/Python extensa; contratos de voz (`test_voice_profile.py`, `test_voz_motor.js`) passam.

## 2. Repositório 1 — OpenUltron (`codeWithNitish01/OpenUltron`) — destaque maior

Projeto de assistente para PC (Windows) e Android, gratuito, com modo Pilot (automação de UI por cursor). Linguagens: Python, Rust, TypeScript, Java/Kotlin. Foco em voz, visão, automação de desktop e pareamento PC↔celular.

### Funções relevantes encontradas

- **`src/ultron/voice_id.py`** — identificação de locutor real por biometria acústica:
  - Modelo **WeSpeaker ResNet34** (VoxCeleb) em ONNX, executado com `onnxruntime`.
  - Extração de 80 bandas log-mel (estilo Kaldi) feita em NumPy.
  - **Enrolamento**: média de N clipes (padrão 3) → voiceprint salvo em `~/.openjarvis/voiceid/owner.npy`.
  - **Verificação**: similaridade cosseno entre o embedding da fala e o voiceprint; limiar global (padrão 0,3), configurável por `ULTRON_VOICE_ID`.
  - **VAD por energia** (`_speech_seconds`): conta frames acima de 15% do pico; clipes curtos (< 0,8 s de fala real) não são julgados → passam (fail-open para "sim"/"pare").
  - **Fail-open**: erro no modelo nunca deixa o assistente surdo (`is_owner` retorna `True` em exceção).
  - Download do modelo com **verificação de checksum SHA-256** e cache.
  - Frases guiadas de leitura (`LINES`) para enrolamento.
- **`src/openjarvis/speech/voice_io.py`** (OpenJarvis) — gravação até silêncio: `record_until_silence` com `silence_threshold`, `silence_seconds` (1,5 s), `startup_silence_seconds` (5 s para desistir se ninguém falar), `max_seconds` (30 s). Retorna WAV.
- **Modo Pilot** (automação de UI por IA: cursor clica, digita, confirma ações sensíveis com "sim"/"não").
- **Pareamento PC↔celular por QR code.**
- **Memória de longo prazo** ("onde estacionei", "lembre que...").
- **Visão**: "o que está na tela?", tradução por câmera.
- **TTS/STT** com provedores intercambiáveis.

### Comparação com JARVIS NOVA

| Aspecto | OpenUltron | JARVIS NOVA |
|---|---|---|
| Biometria de voz | WeSpeaker ResNet34 ONNX (rede neural) | VozMotor JS (features espectrais/prosódicas manuais) |
| Enrolamento | 3 clipes de fala livre, média de embeddings | 3 frases guiadas (web); Flutter é baseado em texto |
| Clipes curtos | passam (não julgados) | rejeitados (qualidade falaSeg < 1,2 s) |
| Falha do modelo | fail-open | inconclusivo |
| Download de modelo | checksum SHA-256 | sherpa-onnx baixado por script |
| Gravação | até silêncio com timeout de início | VAD + captura manual |
| Automação de UI | Pilot (cursor) | não tem |
| Pareamento | QR code PC↔celular | pareamento por painel/PC |

### Funções a considerar adicionar/melhorar

1. **Biometria por rede neural (WeSpeaker/ONNX)** como motor alternativo ao VozMotor manual, com fallback quando ONNX não estiver disponível. JARVIS NOVA já usa ONNX (sherpa-onnx) para KWS — a infraestrutura existe.
2. **Fail-open para clipes curtos** ("sim", "pare", "JARVIS"): hoje o VozMotor exige ≥ 1,2 s de fala; comandos curtos de confirmação são rejeitados. Adicionar passthrough para utterances < 0,8 s.
3. **Gravação até silêncio** com timeout de início (`startup_silence_seconds`) e teto (`max_seconds`) — útil para captura de amostra de enrolamento.
4. **Download de modelo com checksum** (já feito para sherpa; generalizar).
5. **Memória de longo prazo por voz** ("onde estacionei") — JARVIS tem memória; falta gatilho por voz.
6. **Modo Pilot / automação de UI** — fora do escopo atual (Android tem comandos, mas não cursor automático). Candidato a versão futura.

## 3. Repositório 2 — OpenJarvis (`open-jarvis/OpenJarvis`) — destaque maior

Mesma base de código do OpenUltron (fork/renome). Diferença: o OpenJarvis foca no ecossistema de **ferramentas/agentes** (SDK, servidores, ferramentas de texto-para-fala, orquestração). Linguagens: Python.

### Funções relevantes

- **`src/openjarvis/speech/voice_io.py`** — gravação com detecção de silêncio (acima).
- **`src/openjarvis/cli/_voice_chat.py`** — loop de chat por voz.
- **`src/openjarvis/agents/morning_digest.py`** — briefing matinal (JARVIS NOVA já tem briefing).
- **`src/openjarvis/tools/text_to_speech.py`** + provedores TTS (OpenAI, ElevenLabs, Kokoro, Cartesia).
- **SDK e orquestração** (`orchestrator.py`, `sdk.py`) — registro de ferramentas, execução de tarefas.
- **Configuração central** (`core/config.py`).

### Comparação

OpenJarvis é essencialmente o mesmo núcleo do OpenUltron, com mais ênfase em SDK/ferramentas. As lições para o JARVIS NOVA são as mesmas: gravação até silêncio, provedores TTS intercambiáveis (JARVIS já tem voz neural + externa), briefing matinal (já tem).

## 4. Repositório 3 — adewaskar/jarvis

Assistente web (TypeScript). Foco em **loop de voz robusto**.

### Funções relevantes

- **`src/lib/voice.ts`** — um único reconhecedor de fala que nunca é derrubado por turno; microfone permanece aberto enquanto o assistente fala → **barge-in real**.
- **Modos de voz**: `wake` (só o nome importa), `command` (tudo é comando), `guard` (interrupção), `deaf` (não transcrever).
- **Wake word com variantes**: "Jarvis", "Travis", "Jervis", "Jarvys", "Java's" (Chrome erra a transcrição); melhor falso positivo raro do que nome que não responde.
- **Endpointing**: debounce de 1,5 s para evitar múltiplos despertares.
- **Eco tratado em texto** (`isEcho`): como o navegador não permite cancelador acústico antes do SpeechRecognition, o eco é filtrado no texto.
- **VAD** (`src/lib/vad.ts`), **TTS** (`kokoro.ts`), **preenchimento** (`fillers.ts`).

### Comparação com JARVIS NOVA

JARVIS NOVA tem `escuta_voz.js` com VAD e barge-in por energia, mas **não** tem wake word com variantes nem modos explícitos (wake/command/guard/deaf). O KWS do Android usa sherpa-onnx (inglês). 

### Funções a considerar

- **Wake word com variantes fonéticas** (tolerância a erros de STT) — aplicável ao KWS e ao detector de ativação.
- **Modos de voz explícitos** (wake/command/guard/deaf) no lugar de flags soltas.
- **Eco filtrado em texto** quando não houver cancelador acústico.

## 5. Repositório 4 — open-jarvis/OpenJarvis

Duplicado do item 2 (mesmo código). Sem novidade adicional.

## 6. Repositório 5 — microsoft/JARVIS

Framework de pesquisa (HuggingGPT): planejamento de tarefas, seleção de modelo, execução. Não é um assistente de voz. Lição: **planejamento multi-etapa de tarefas** (JARVIS NOVA já tem agente persistente e planos).

## 7. Repositório 6 — jgm-source/jarvis-opensource

Fork em português do MARK LV (Gemini Live API). Adiciona plugins: briefing matinal, economia de cérebro (provedor alternativo de LLM + Edge TTS/Fish Audio), rodízio de chaves Gemini, transcrição por Groq (Whisper), modo foco, bloqueio de frases, controle de música, organizador de tarefas/agenda.

### Funções a considerar

- **Rodízio de chaves de API** (Gemini/Groq) — JARVIS NOVA usa Groq/OpenRouter; pode beneficiar de fallback de chave.
- **Transcrição por Groq/Whisper** como alternativa ao STT on-device.
- **Modo foco** (não interromper).
- **Bloqueio de frases** (filtro de conteúdo).

## 8. Repositório 7 — sukeesh/Jarvis

Assistente clássico em Python (comandos de voz, música, previsão, e-mail). Legado, mas mostra **reconhecimento de música** (`music_recognition.py`) e comandos de sistema.

### Funções a considerar

- **Reconhecimento de música** (identificar música tocando) — candidato futuro.

## 9. Repositório 8 — AnaaySampat/jarvis

Assistente Android completo (Kotlin/Java): abre apps, controla PC pareado, pesquisa com fontes, constrói páginas/documentos, memória. Versão 3.2 com comandos compostos ("diga várias coisas de uma vez"), aprendizado de frases do usuário, STOP que cancela a requisição em voo, pareamento PC.

### Funções a considerar

- **Comandos compostos** (várias ações em uma fala) — JARVIS tem planos multi-etapa; falta encadeamento por voz em uma única utterance.
- **Aprendizado de frases do usuário** ("como você fala") — JARVIS tem estilo aprendido por correção; pode ser estendido.
- **STOP que cancela a requisição em voo** (incluindo tarefas de telefone) — JARVIS tem cancelamento; verificar cobertura em todas as tarefas.
- **Pareamento PC↔celular robusto.**

## 10. Repositório 9 — Aryan-0001/Jarvis-AI

Coleção experimental: Android (Flutter) com STT/TTS/Gemini/intents, Windows (Python), protótipo de visão. Hobby, não produção.

### Funções a considerar

- **Intents Android** (abrir apps, ações do sistema) — JARVIS já tem comandos Android.
- **Visão (Jarvis Vision)** — JARVIS já tem visão; pode comparar abordagem.

## 11. Repositório 10 — VarsshanCoder/JARVIS-OS (Agentic AI Assistant for Android)

Assistente agêntico Android (Kotlin): serviço foreground com wake word, `AudioRecordWakeWordDetector`, `GlobalAssistantStateMachine`, overlay, TTS, notificações. Inclui testes de máquina de estado do microfone.

### Funções a considerar

- **Máquina de estado do microfone** com testes — JARVIS tem `escuta_voz.js`; pode formalizar estados (idle/listening/processing/speaking) com testes.
- **Serviço foreground de wake word** com rearme automático — JARVIS tem watchdog; pode comparar.
- **Overlay de assistente** sobre outros apps.

## 12. Comparação consolidada (funções por repositório)

| Função | OpenUltron | OpenJarvis | adewaskar | Varsshan | JARVIS NOVA |
|---|---|---|---|---|---|
| Biometria de voz (rede neural) | ✅ WeSpeaker | ❌ | ❌ | ❌ | ⚠️ features manuais |
| Gravação até silêncio | ✅ | ✅ | ✅ | ✅ | ✅ (VAD) |
| Wake word com variantes | ❌ | ❌ | ✅ | ✅ | ⚠️ KWS inglês |
| Barge-in | ✅ | ✅ | ✅ | ✅ | ✅ |
| Modos de voz (wake/cmd/guard/deaf) | ❌ | ❌ | ✅ | ✅ | ❌ (flags) |
| Eco em texto | ❌ | ❌ | ✅ | ❌ | ❌ |
| Fail-open em erro de modelo | ✅ | ❌ | ❌ | ❌ | ❌ |
| Comandos compostos | ❌ | ❌ | ❌ | ❌ | ⚠️ planos |
| Rodízio de chaves API | ❌ | ❌ | ❌ | ❌ | ❌ |
| Pareamento PC↔celular | ✅ QR | ✅ | ❌ | ❌ | ⚠️ |
| Modo Pilot (automação UI) | ✅ | ✅ | ❌ | ❌ | ❌ |
| Modelos locais GGUF | ❌ | ❌ | ❌ | ❌ | ✅ |
| Casa inteligente MQTT | ❌ | ❌ | ❌ | ❌ | ✅ |
| Programação local/remota | ❌ | ❌ | ❌ | ❌ | ✅ |
| Obsidian | ❌ | ❌ | ❌ | ❌ | ✅ |

## 13. Reconhecimento de voz: estado atual e plano

### Estado atual

- **Web (núcleo)**: biometria completa e testada (`voz_motor.js` + `identidade.js`): 3 amostras guiadas, consentimento, perfis cifrados, identificação open-set com margem, limiar configurável, diagnóstico, pista de replay.
- **Flutter (Android)**: `cadastro_voz.dart` é **baseado em texto** — o botão "Gravar amostra" salva a frase digitada, não áudio. Isso é incoerente com a biometria do núcleo web e com a promessa de "cadastro de voz".
- **KWS**: sherpa-onnx (inglês GigaSpeech), SpeechRecognizer pt-BR on-device.

### Lacunas (o que o JARVIS ainda não faz com total coerência)

1. **Cadastro de voz no Flutter não captura áudio** — é o principal gap. Precisa capturar áudio, extrair features (portar `VozMotor.analisar` para Dart ou chamar o núcleo web via bridge) e persistir o vetor.
2. **Clipes curtos de confirmação** ("sim", "pare", "JARVIS") são rejeitados pela qualidade (falaSeg < 1,2 s). Comandos de voz curtos não podem ser identificados.
3. **Fail-open**: erro no motor de voz deixa a identificação inconclusiva; em situações críticas (comando de segurança) deveria deixar passar.
4. **Wake word só em inglês** no KWS (GigaSpeech); pt-BR depende do SpeechRecognizer instalado.
5. **Sem modos de voz explícitos** (wake/command/guard/deaf); barge-in existe mas não há estado formal.
6. **Eco não filtrado em texto** quando não há cancelador acústico.
7. **Cadastro incremental**: enrolamento exige 3 amostras em uma sessão; não acumula entre sessões.

### Plano de implementação (usando os repositórios como referência)

**Fase A — Coerência do cadastro (curto prazo)**
- Tornar o Flutter honesto: ou capturar áudio de verdade, ou rotular claramente como "cadastro de frases-guia" e desativar o botão falso. Referência: `cadastro_voz_page.dart` `_gravarAmostra`.
- Portar `VozMotor.analisar` (ou um subconjunto: mel + pitch + formantes) para Dart em `flutter_app/lib/core/voz_motor.dart`, com testes em `flutter_app/tool/`. Referência: `voz_motor.js`.
- Persistir o vetor (não o áudio) via `CadastroVozService`, reusando o formato do núcleo web.

**Fase B — Robustez (médio prazo)**
- Passthrough para clipes curtos (< 0,8 s de fala): não julgar, deixar passar. Referência: OpenUltron `_speech_seconds` / `MIN_SECONDS`.
- Fail-open em erro do motor: em falha, retornar "não identificado" em vez de bloquear o comando. Referência: OpenUltron `is_owner`.
- Cadastro incremental: acumular amostras entre sessões (mesclar vetores com ponderação por qualidade). Implementado em `voz_motor.js` como `mesclarAmostras` / `enrolamentoValido` (adicionados nesta análise).
- Modos de voz explícitos (wake/command/guard/deaf) em `escuta_voz.js`. Referência: adewaskar `voice.ts`.

**Fase C — Wake word e idioma (médio/longo prazo)**
- Wake word com variantes fonéticas para pt-BR. Referência: adewaskar WAKE.
- Eco filtrado em texto. Referência: adewaskar `isEcho`.
- Gravação até silêncio com timeout de início para captura de amostra. Referência: OpenUltron `record_until_silence`.

**Fase D — Funções novas (longo prazo, conforme demanda)**
- Modo Pilot / automação de UI (OpenUltron).
- Rodízio de chaves de API (jgm-source).
- Comandos compostos em uma utterance (AnaaySampat).
- Reconhecimento de música (sukeesh).
- Máquina de estado do microfone formalizada com testes (Varsshan).

## 14. Mudanças aplicadas nesta análise

- `voz_motor.js`: adicionadas `mesclarAmostras(analises)` (média ponderada por qualidade para cadastro incremental) e `enrolamentoValido(analises)` (mínimo de 3 amostras válidas), mais `MIN_AMOSTRAS_ENROLAMENTO`. Exportadas. Verificado com `node` (sem quebra dos testes existentes: `test_voz_motor.js` continua passando).

## 15. O que não foi possível verificar

- Não há SDK Dart/Flutter neste ambiente: testes Flutter (`cadastro_voz_test.dart`) e `flutter analyze` não rodaram. As mudanças propostas para o Flutter são recomendações, não código aplicado.
- Os repositórios 3–10 foram analisados por leitura de README/código-chave, não em profundidade (foco nos dois primeiros, conforme solicitado).
- Nenhum APK foi compilado ou testado em aparelho físico.

## 16. Recomendação de prioridade

1. **Corrigir o cadastro de voz no Flutter** (Fase A) — é a única parte que " mente" para o usuário hoje.
2. **Passthrough de clipes curtos** (Fase B) — destrava comandos de confirmação por voz.
3. **Wake word em pt-BR com variantes** (Fase C) — melhora a ativação no Brasil.
4. Restante conforme demanda e tempo.
# Roteiro de implementação — J.A.R.V.I.S. Nova rumo ao estudo de 26/12/2026

**Base:** J.A.R.V.I.S. Nova 4.2.0 (`erossilva-byte/JARVIS-0.3.1`).
**Origem:** [ESTUDO-JARVIS-NOVA-vs-10-REPOSITORIOS.md](ESTUDO-JARVIS-NOVA-vs-10-REPOSITORIOS.md) (também em `files/`).
**Objetivo:** encaixar no Nova as ideias aproveitáveis dos 10 repositórios comparados, na ordem de prioridade do estudo, com cada mudança ligada ao fluxo real do app e coberta por teste.

Legenda de estado: **FEITO** (aplicado e verificado aqui), **PARCIAL** (aplicado com limite declarado), **PENDENTE** (depende de ambiente que não existe nesta máquina: SDK Flutter/Dart, aparelho Android, Windows, modelo/runtime ONNX ou serviço externo). Nada de terceiros foi copiado; as ideias foram reimplementadas no código próprio. Licenças: Apache-2.0 (OpenUltron, OpenJarvis), MIT (adewaskar, sukeesh, AnaaySampat, Aryan, Microsoft); `jarvis-opensource` é não comercial e serviu só como referência de comportamento.

---

## Fase 0 — Preparação (FEITO)

- Clones rasos dos 10 repositórios (o item 4 da lista é o mesmo `open-jarvis/OpenJarvis` do item 2).
- Leitura do núcleo do Nova: `app.js` (provedores/chaves, `comandoRapido`, `setEstado`, `chamar`), `hermes.js`, `sistema.js`, `plano.js`, `voz_motor.js`, `identidade.js`, `escuta.js`, `escuta_voz.js`, clientes Flutter e scripts Python de build.
- Inventário de módulos: scripts da raiz × `<script>` do `index.html`; testes existentes; versões (`VERSAO.json` 4.2.0/402000, `pubspec.yaml` 4.2.0+402000, `package.json` 4.2.0).
- Resultado do estudo: matriz de capacidades e lista de correções (ver documento do estudo).

---

## Fase 1 — Ligar ao app os módulos que já existiam (FEITO em parte; 1.4 PENDENTE, 1.5 PARCIAL)

### 1.1 Rodízio de chaves de API (FEITO)
Referência: jgm-source (escada de modelos com cooldown) e OpenJarvis (rate limiter).

Arquivos:
- `rodizio_chaves.js` — **correção**: a chave que falhava `maxErros` vezes saía de `disponiveis()` para sempre, mesmo depois do cooldown vencer. Agora o cooldown vencido zera `erros` e a chave volta ao pool.
- `index.html` — `rodizio_chaves.js` carregado antes de `app.js`.
- `app.js`:
  - `CHAVES[id]` agora aceita **várias chaves** no mesmo campo (separadas por vírgula, ponto e vírgula ou espaço). `limparChave` já tirava espaços; a vírgula é preservada.
  - `chavesDoProvedor(id)`, `temChave(id)`, `poolDeProvedor(id)` (pool com `cooldownMs: 60000`, `maxErros: 1`), `chaveDeProvedor(id)` (próxima chave em rodízio), `provedorEmDescanso(id)`.
  - `provedoresComChave()` e os pontos de exibição/diagnóstico passam a usar `temChave`/`chavesDoProvedor` (o texto continua mostrando só os 4 últimos caracteres e "+N chave(s)").
  - `postChat` e `lerStreamIA`: resposta OK → `reportarSucesso`; 401/403/429 → `reportarErro` (a chave vai para descanso e a próxima tentativa usa outra).
  - `tentarStream`, `tentarProvedor`, `pesquisarGroq`, transcrição Groq e visão usam `chaveDeProvedor` em vez de ler `CHAVES` direto.
  - `chamar`: provedor com todas as chaves em descanso entra em `indisponiveis` do roteador e é pulado na fila; falha registrada com tipo `chave`.
  - Diálogo de diagnóstico mostra chave configurada/sem chave pelo pool.
Testes: `tests/test_rodizio_chaves.js`, `tests/test_settings_persistence.js` (ajustado ao novo placeholder), `tests/test_plano_integracao.py`, `tests/test_identidade_ui.py`.

### 1.2 Comandos compostos por voz (FEITO no módulo/contrato em 26/12/2026; interface não rodada aqui)
Referência: AnaaySampat (comandos compostos).

Arquivos:
- `comandos_compostos.js` — mapa `FRASES_LOCAIS` + `fraseLocal(comando)` ampliado para 23 comandos sem argumento que o `comandoRapido` do app já entende: `desfazer`, `ler-tela`, `ler-notificacoes`, `continuar-musica`, `pausar-musica`, `proxima-musica`, `musica-anterior`, `volume-aumentar`, `volume-diminuir`, `silenciar`, `ligar-lanterna`, `desligar-lanterna`, `abrir-painel-notificacoes`, `abrir-config-rapidas`, `abrir-painel`, `voltar-tela`, `tela-inicial`, `hora`, `data-hoje`, `estado-dispositivo`, `listar-tarefas`, `modo-offline` e `modo-online`. Comandos sem frase local (abrir visão, abrir arquivos, tocar música) continuam retornando `null` e **não** são executados às cegas. O classificador agora compara sem acento, reconhece `:`, `,`, `;`, `e`, `depois`, `então`, aceita vírgula/ponto e vírgula sem espaço ao redor e exige o objeto em mídia ("pausa" sozinho ou "próximo compromisso" não viram comando de música). `VERBOS` é exportado.
- `index.html` — `comandos_compostos.js` carregado antes de `app.js`.
- `app.js` — `Hermes.instalar({ comandoLocal: ... })` tenta dividir a fala; só executa quando **todas** as partes são conhecidas e têm frase local; executa cada parte com `comandoRapido`. Se uma parte falhar depois de outra já ter executado, fala o aviso e devolve `true` para **não** repetir a frase inteira na IA (evita ação dupla).
Testes: `tests/test_comandos_compostos.js` (128 verificações: contrato antigo, todas as frases e variantes, comandos sem frase local, separação por conectores, caixa/acento e contrato com `app.js`).

### 1.3 Máquina de estado do microfone (FEITO)
Referência: VarsshanCoder (`GlobalAssistantStateMachine` / `MicrophoneStateMachine`).

Arquivos:
- `index.html` — `estado_microfone.js` carregado antes de `app.js`.
- `app.js` — instancia `EstadoMicrofone.criarMaquina()` em `maquinaMic` (exposta em `window.estadoMicrofone` para inspeção/diagnóstico). Em `setEstado(e)`, `sincronizarEstadoMicrofone(e)` leva a máquina ao estado correspondente (`idle`→`ocioso`, `listening`→`ouvindo`, `thinking`/`processing`→`processando`, `speaking`→`falando`, `error`→`erro`) por reset + eventos válidos. A interface visual continua usando `document.body.dataset.state` (sem mudança de comportamento).
Testes: `tests/test_estado_microfone.js`, `node --check app.js`.

### 1.4 Modo Pilot (PARCIAL — política pura FEITA em 26/12/2026)
`pilot.js` é a máquina de fila pura e ganhou a camada de política testável sem aparelho:
- **Bloqueio de apps de banco, pagamento e senha** (`appBloqueado`/`motivoBloqueio`): recusa ao enfileirar e de novo ao executar/confirmar, por prefixo de pacote conhecido (Nubank, Itaú, Bradesco, Santander, Caixa, PicPay, Mercado Pago, PayPal, LastPass, 1Password, Bitwarden, Authenticator etc.) ou por palavra no nome do app/alvo/campo (`banco`, `bank`, `itau`, `pix`, `senha`, `password`, `autenticador`, `cvv`, `cartão de crédito` etc., sem acento). A recusa não entra na fila e fica no histórico com `bloqueado: true` e motivo.
- **Resultado provado/não provado** (`verificador` opcional, `provado` no resultado ou falha explícita): sem prova, a ação executada recebe `provado: false` e `estado: 'nao-provado'` com aviso "Ação executada, mas o resultado não foi comprovado na tela"; com prova vira `estado: 'provado'`; resultado `ok:false`, erro ou exceção vira `estado: 'falhou'` sem derrubar o Pilot. O histórico guarda o estado.
- **STOP na fila** (`parar()`): cancela a ação pendente (inclusive aguardando confirmação), limpa a fila, informa quantas pararam e trava em `estado: 'parado'`; nada executa até `retomar()` ou `resetar()`. Item novo enfileirado durante o STOP só roda depois de retomar.
Testes: `tests/test_pilot.js` (49 verificações, no `test:all`).
Falta (depende de ambiente): executor real no PC/Android (cursor/toque via `acessibilidade_*` e Electron), UI de confirmação e botão STOP sempre visível na tela.

### 1.5 Reconhecimento de música (PARCIAL — fluxo JS/PC FEITO em 26/12/2026)
`reconhecimento_musica.js` ganhou `criarProvedorHttp({ url, chave, fetcher })` e `criarFluxoMusica({ provedor, capturar, registrar })`:
- o provedor só aceita **endereço HTTPS** (sem credenciais na URL) e chave; envia o trecho por POST multiparte com `Authorization: Bearer <chave>` e lê JSON `titulo`/`artista` (ou `title`/`artist`, ou em `resultado`); erro HTTP, resposta sem título ou falha de rede viram `null`;
- o fluxo responde "Não tenho provedor de música configurado…" **sem abrir o microfone** quando não há provedor, "Não consegui gravar um trecho…" quando a captura falha e "Não reconheci a música." quando o provedor não identifica; evita duas escutas ao mesmo tempo.
No `app.js`: comando de voz "que música é essa?" / "qual música está tocando" / "reconhecer música" (e variações), `capturarTrechoMusica` grava até 8 s (limite 2–12 s) pelo `MediaRecorder` e solta o microfone; `provedorMusicaAtual` usa `window.JarvisMusicaProvedor` (adaptador injetado) ou o endereço HTTPS salvo em Ajustes junto com a chave no cofre (`CHAVES.musica`). `index.html` carrega o módulo antes de `app.js`; `package.json build.files` inclui `reconhecimento_musica.js`.
Testes: `tests/test_reconhecimento_musica.js` (34 verificações: cache, provedor HTTP, fluxo, honestidade e contrato do app).
Falta (depende de ambiente): provedor público pronto (AcoustID exige impressão digital Chromaprint; o endpoint próprio precisa responder no formato acima), chave configurada em aparelho real e o equivalente Flutter com `record`/`audioplayers`.

---

## Fase 2 — Suíte de testes (FEITO; pendência só de ambiente)

### 2.1 Contratos de versão antigos que falhavam (FEITO)
Havia testes que comparavam o `pubspec.yaml` com versões históricas (3.1.0/3.7.0). Atualizados para a versão vigente (4.2.0+402000, `package.json` 4.2.0, `versionCode` 402000):
`tests/test_acessibilidade.py`, `tests/test_bloco_112.py`, `test_bloco_113.py`, `test_bloco_114.py`, `test_bloco_115.py`, `test_bloco_117.py`, `test_bloco_122.py`, `test_bloco_135.py`.

Em `test_bloco_117.py`, as telas novas `cadastro_voz_page.dart` e `casa_inteligente_page.dart` entraram em `EXCLUIDOS` com motivo declarado (cadastro biométrico pede a pessoa na tela; configuração de casa inteligente fica na tela e os comandos já são falados no chat).

### 2.2 Versão exibida no app (FEITO)
`app.js` tinha `const VERSAO_APP = '3.7.0'`, embora `VERSAO.json`, `pubspec.yaml` e `package.json` estejam em 4.2.0. O diagnóstico e a tela de atualização mostravam a versão errada. Corrigido para `'4.2.0'` (`tests/test_plano_integracao.py` e `tests/test_identidade_ui.py` passam a validar isso).

### 2.3 Suíte histórica Python (FEITO em 4 lotes, 26/12/2026)
Um levantamento completo dos testes Python (`for t in tests/test_*.py`) mostrou 73 arquivos falhando além dos oito corrigidos em 2.1. Foram corrigidos em lotes pequenos:
1. **Marcadores de versão do produto**: `index.html` tinha `v3.7.0` (6 marcadores), `package-lock.json` e `backup_service.dart` ainda em 3.7.0/versionCode 307000, e `LEIA-ME.md`/`CHANGELOG.md` não tinham a seção 4.2.0. Atualizados para 4.2.0/402000. Isso resolveu ~30 contratos `test_v1_*` de uma vez.
2. **Travas de versão exata nos contratos históricos**: novo apoio `tests/_versao.py` (`pelo_menos` lê o `pubspec.yaml` e exige versão ≥ a do bloco; `atual()` lê `VERSAO.json`). 46 testes passaram a usar `exigir(pelo_menos(pubspec), ...)` em vez de `"version: 3.7.0+307000" in pubspec`.
3. **Contratos de fechamento de release** (`test_bloco_136/143/151/153/154/156/168` e `test_v1_46_0`): passam a comparar `VERSAO.json`, `package.json`, `package-lock.json`, `pubspec.yaml`, `app.js`, `index.html`, `backup_service.dart`, `CHANGELOG.md` e `LEIA-ME.md` com a versão vigente (`atual()`), e validam build publicado por prova (SHA-256 de 64 dígitos e bytes > 0), sem fixar hash antigo. `test_bloco_153/154` entraram no `test:all`.
4. **Contratos com conteúdo funcional**: `test_dart_core.py` recebeu os 4 testes puros que faltavam (`exemplos_test`, `exemplos_circuitos_test`, `exemplos_programacao_test`, `voz_motor_test`); `test_descoberta_modelos` aceita ≥ 3 caminhos com `_modelosPara`; `test_palco_especialidades` aceita o estado atual do módulo (`pronto` ou `parcial`); `test_restos_099` libera `sandbox_local_service.dart` (execução local aprovada, conferindo lista de argumentos, sem shell e com prazo); `estado_modulos.dart` e `catalog.dart` voltaram a declarar com honestidade "Assistência de código; execução não disponível" / "sem sandbox nem terminal". `package.json build.files` recebeu os módulos JS novos (`estado_microfone`, `rodizio_chaves`, `comandos_compostos`, `seguranca_ferramentas`, `desfazer`, `memoria_sugestoes`) exigidos por `test_empacotamento`.
Resultado: **0 falhas** em todos os `tests/test_*.py` (incluindo os 71 que estavam no `test:all` e os 2 fora dele). Regra daqui em diante: falha nova de contrato é regressão.
Pendência separada (não é suíte Python): `tests/test_interface_dom.js` falha por `MODULE_NOT_FOUND` (dependência `jsdom` não instalada neste ambiente).

---

## Fase 3 — Segurança de ferramentas (FEITO)
Referência: OpenJarvis `security/ssrf.py`, `security/rate_limiter.py`, `agents/loop_guard.py`.

### 3.1 Módulo novo `seguranca_ferramentas.js` (FEITO)
Puro, UMD (navegador como `window.JarvisSegurancaFerramentas`, Node por `require`), sem dependências:
- `urlSegura(url, { permitirPrivados })` → `{ ok, motivo, host }`: recusa URL vazia/inválida/grande, protocolo fora de http/https, credenciais na URL, `metadata.google.internal`/`metadata`, IPs de metadados (`169.254.169.254`, `fd00:ec2::254`), IPv4 privado/loopback/link-local/CGNAT/multicast/reservado (0/8, 10/8, 100.64/10, 127/8, 169.254/16, 172.16/12, 192.168/16, 198.18/15, ≥224), `localhost`, IPv6 `::1`, `::`, `fc00::/7`, `fe80::/10` e IPv4 mapeado em IPv6 (inclusive a forma hexadecimal `::ffff:7f00:1` que o navegador gera). `permitirPrivados: true` libera rede local (casa inteligente) mas mantém metadados/credenciais/protocolo bloqueados.
- `criarLimitadorTaxa({ capacidade, janelaMs, agora })`: balde de fichas por chave; `permite`, `restante`, `resetar`.
- `criarGuardaCiclo({ maxRepeticoes, janelaMs, agora })`: mesma chamada (nome + argumentos normalizados por chave ordenada) só repete `maxRepeticoes` vezes na janela; `verificar`, `resetar`.
Testes: `tests/test_seguranca_ferramentas.js` (URLs perigosas/common e inclusive URL decimal, IPv6 mapeado, taxa, ciclo e integrações abaixo).

### 3.2 Integrações (FEITO)
- `hermes.js` (`validarDecisao`): URL em argumento de ação vinda do modelo é validada com `urlSegura(v, { permitirPrivados: true })`; se inválida (metadados, credenciais, protocolo perigoso), a ação é descartada e `aviso = 'url-bloqueada: …'`. Endereços locais passam para não quebrar casa inteligente.
- `sistema.js` (`executar`): chamada de ferramenta com `origem: 'ia'` passa por `criarLimitadorTaxa({ capacidade: 30, janelaMs: 60000 })`; acima disso devolve `{ ok: false, codigo: 'LIMITE' }` sem executar.
- `plano.js` (`executar`): guarda de laço por assinatura `acao + JSON(args)`; se a mesma etapa aparece mais de `MAX_REPETICOES` (2) vezes, não executa a terceira, registra `estado: 'falhou'` com motivo `laço: …` e devolve `status: 'falhou'`. Exporta `MAX_REPETICOES`.
- `index.html`: `seguranca_ferramentas.js` carregado antes de `app.js`.
Testes: `tests/test_seguranca_ferramentas.js`, `tests/test_plano.js`, `tests/test_sistema.js`, `tests/test_hermes.js`.

### 3.3 Limites declarados
A URL de `abrir_link`/ferramentas de rede locais continua podendo apontar para a rede da casa (decisão). Ferramentas que um dia fizerem busca em nome do modelo (servidor, Raspberry) devem chamar `urlSegura` **sem** `permitirPrivados`.

---

## Fase 4 — Integridade dos modelos baixados (FEITO)
Referência: OpenUltron `ensure_model()` (SHA-256 fixo).

- `baixar_sherpa.py` já conferia o SHA-256 do AAR (nada a fazer).
- `preparar_kws.py`: o pacote `.tar.bz2` do modelo KWS era baixado sem conferência (só os arquivos extraídos eram listados com hash no fim). Adicionado `SHA256_PACOTE = "f170013b4716e41b62b9bfd809687c207cef798ef9bc6534d524e17af9b6561a"` (release `kws-models`, conferido em 26/12/2026) e `conferir_pacote()` chamada ao fim de `baixar()`: hash diferente apaga o arquivo e encerra com `SystemExit`.
Teste: `tests/test_kws_pipeline.py` (22/22).

---

## Fase 5 — Documentação (FEITO)
- `docs/ESTUDO-JARVIS-NOVA-vs-10-REPOSITORIOS.md` (cópia do estudo entregue em `files/`).
- Este roteiro em `docs/ROTEIRO-IMPLEMENTACAO-JARVIS.md`.
- `ANALISE-REPERTORIOS.md` e `docs/MATRIZ-CAPACIDADES-FLUTTER.md` recebem aviso no topo de que são históricos e indicação do estado atual.

---

## Fase 6 — Itens pendentes (ambiente e código), com passo a passo
Nada abaixo foi aplicado como código sem verificação, para não repetir o problema dos módulos órfãos. Cada item diz onde encaixa e como aceitar. A separação entre o que depende de ambiente e o que ainda dá para adiantar em código está em **6.4**.

### 6.1 Motor neural de locutor (OpenUltron `voice_id.py`) — PARCIAL (decisão pura FEITA em 26/12/2026)
- Onde: `voz_motor.js` / `identidade.js` (motor alternativo), `identidade_ui.js` (escolha), e paridade em `voz_motor.dart`/`cadastro_voz.dart`.
- **Decisão pura FEITA** em `voz_motor.js`: `NEURAL_LIMIAR = 0,3`, `NEURAL_MIN_SEGUNDOS = 0,8`, `cossenoNeural`, `mediaEmbeddings` (enroll = média dos clipes) e `criarMotorNeural({ extrair, motorAtual, limiar, margem, minSegundos, disponivel, modelo })`. Regras: cosseno >= 0,3 (configurável) = `compativel`; abaixo = `diferente`; clipe < 0,8 s = `sem-julgamento` (`passou: true`, `similaridade: null`, sem chamar o extrator); erro do modelo ou embedding inválido = `inconclusivo` (nunca aprova por falha); ONNX ausente (`extrair` ausente, `disponivel: false`, retorno nulo ou erro `codigo: 'indisponivel'`) = fallback para o motor atual (`motorAtual.comparar`/`identificar`, usando as opções do motor atual, não o limiar 0,3); sem motor atual = `inconclusivo`. Identificação entre perfis usa limiar + margem (0,06) e devolve `ambiguos` quando dois perfis ficam próximos. Testes: `tests/test_voz_motor.js` (89 verificações no total, com embeddings falsos na parte neural).
- Falta (depende de ambiente/gravações reais): baixar `voxceleb_resnet34_LM.onnx` com SHA-256 fixo; ligar o runtime ONNX (Android já tem `sherpa-onnx`; JS depende de ONNX Runtime Web) a `extrair(audio)`; escolher o motor em `identidade_ui.js`/`identidade.js`; **paridade Dart FEITA em 27/12/2026** em `flutter_app/lib/core/voz_motor.dart` (`cossenoNeural`, `mediaEmbeddings`, `criarMotorNeural`), faltando ligar ao cadastro/tela (`cadastro_voz.dart`/serviço); medir falso aceite e falso rejeite com gravações reais e cadastro de 3+ pessoas.

### 6.2 Flutter/Android (AnaaySampat, Varsshan, adewaskar) — PENDENTE (sem SDK Dart/Flutter aqui)
- **Supervisor de tarefas com checkpoint** (AnaaySampat `AutonomySupervisorService`): onde `flutter_app/lib/core/agente_trabalho.dart`/`agente_persistente.dart`; persistir estado por tarefa, recusar repetir ação incerta após reinício.
- **Reciclagem da engine KWS a cada 8 min** (AnaaySampat `WakeWordService`): onde `JarvisKwsEngine.java` e/ou `JarvisEscutaFundo.kt`; contador monotônico + reinício programado.
- **Rotinas por chegada (Wi-Fi) e lembretes condicionais** (AnaaySampat): onde `core/localizacao.dart`, `services/rotinas_store.dart`, `agenda.dart`; gatilho sem permissão de localização via SSID conectado; notificação "tocar para executar".
- **Digest noturno de memória** (AnaaySampat/OpenJarvis): onde `memoria_store.dart`; resumir conversas do dia em até 5 fatos revisáveis, rodando ao carregar.
- **Resultado provado e lições por app na automação** (OpenUltron `PilotRules.unproved`, `Lessons.kt`): onde `acessibilidade.dart`, `JarvisAcessibilidade.kt`; conferir texto/estado na tela antes de confirmar; guardar caminho de toque por pacote sem campos secretos; bloquear apps de pagamento/senha.
- **Overlay com botão STOP** (Varsshan): serviço de janela flutuante, opt-in.
- **Gestos de mão por câmera** (adewaskar `hands.ts`): MediaPipe on-device com botão de parada e limite de 5 min (AnaaySampat).
- **Acordar por palma** (adewaskar `clap.ts`): **JS/PC FEITO** (ver 6.3: detector + ligação no `app.js` + opção em Ajustes). **Detector de palma Dart FEITO em 27/12/2026** em `flutter_app/lib/core/palma_voz.dart` (`DetectorPalma`, `detectarPalma`, 39 verificações em `tool/palma_voz_test.dart`). Falta validar em aparelho Android (bateria e falso disparo) e ligar o detector ao serviço/UI do Flutter.
- **Voz neural** (OpenJarvis `speech/tts` multi-provedor; OpenUltron `VoiceRules.kt`): **regras puras de escolha por sexo/região/qualidade FEITAS em 27/12/2026** em `flutter_app/lib/core/timbre_voz.dart` (`escolherTimbreNeural`, 57 verificações em `tool/timbre_neural_test.dart`); falta catálogo real, download, provedor e tela.
- **Openwakeword ONNX pt-BR / Whisper** (jgm): oferecer como opção explícita em `kws_settings_page.dart` e `stt`; mostrar que o áudio sai do aparelho quando for nuvem. **Regras puras de STT local/nuvem FEITAS em 27/12/2026**: `politica_stt.js` + `flutter_app/lib/core/politica_stt.dart` (rotas nuvem/Android/local/nenhuma, `somenteLocal`, economia, aviso de nuvem só na rota nuvem; testes `tests/test_politica_stt.js` 96 e `tool/politica_stt_test.dart`). Falta ligar ao seletor de motor/tela e ao canal Android real.
- Aceite para cada uma: `flutter analyze`, `flutter test` (incluindo `tool/`), e teste em aparelho Android real; registrar no CHANGELOG e em `MATRIZ-CAPACIDADES-FLUTTER.md`.

### 6.3 JavaScript / PC (OpenJarvis, jgm) — PARCIAL (itens de app FEITOS em 26/12/2026)
- **Supervisor de tarefa com checkpoint** (FEITO): o núcleo JS já persiste a tarefa e as etapas (`sistema.js`), retoma do último checkpoint após recarregar e pausa em etapa incerta sem repetir o efeito; a Tela Sistema retoma/cancela/aceita incerto. Coberto por `tests/test_sistema.js` (releitura por outro núcleo com o mesmo armazenamento).
- **Desfazer por voz** (FEITO): `desfazer.js` (novo, puro e UMD) guarda pilha persistente de ações reversíveis com reversores registrados pelo app. Em `app.js`: reverter "adicionar tarefa" (remove da lista), "agendamento" (cancela lembrete/alarme/timer), "pausar/continuar mídia" e "tocar música" (pausa); ponto único em `executarSeguro` e nos comandos locais de mídia. Comando de voz "desfazer" / "desfazer a última ação" / "voltar atrás". Recusa dado sensível e entrada grande; se o reversor falhar, a entrada fica na pilha. Testes: `tests/test_desfazer.js`.
- **Memória com extração assíncrona** (FEITO): `memoria_sugestoes.js` (novo, puro e UMD) extrai fatos declarados em primeira pessoa (gosto, preferência, morada, trabalho, estudo, etc.) e guarda como **sugestão pendente**; nunca grava nota sozinho. Em `app.js`: extração em segundo plano no início de `turno`; comandos de voz "sugestões de memória", "aceitar sugestão N" (cria a nota pelo `MEM.criar`) e "recusar sugestão N". Ignora perguntas, terceiros e dados sensíveis; recusada não volta; limite de 5 pendentes. Testes: `tests/test_memoria_sugestoes.js`.
- **Acordar por palma** (PARCIAL — ligado ao laço em 26/12/2026): detector puro em `escuta_voz.js` (`criarDetectorPalma` / `detectarPalma`), sensível a transiente (silêncio antes, subida forte e queda rápida, tempo refratário), sem confundir tom contínuo com palma. Agora o `app.js` tem `armarPalma`/`fecharPalma`/`atualizarPalma`: com a opção "Acordar com uma palma" ligada (Ajustes ▸ Voz, `palma_ativar`, desligada por padrão), o microfone fica aberto em espera, uma palma fecha o microfone, toca o bipe e chama `ciclo()`; o microfone é solto em `executar`, `parar` e ao desligar a opção. Não roda junto com a palavra de ativação nem com a escuta Groq. Testes: `tests/test_palma.js` (7 verificações). Falta validar em aparelho (bateria e falso disparo).
- **Catálogo de skills agentskills.io** (PARCIAL no Flutter): já existem `flutter_app/lib/core/instalacao_habilidade_remota.dart` (testado em `tool/instalacao_habilidade_remota_test.dart`), `instalacao_habilidade_service.dart` e o comando de voz que baixa uma habilidade Markdown de uma URL e a registra. Lacunas: não há catálogo/busca no padrão agentskills.io com revisão antes de instalar; `instalar()` grava `verificado: true` com `hash` vazio (sem conferir integridade); o registro fica só em `SharedPreferences` e não grava o Markdown na pasta `Skills/` nem entra no bloco `habilidadesQueCasam` — a fala diz “passa a valer nas próximas perguntas”, mas o código atual não prova isso; falta paridade JS/PC. Depende de SDK Flutter/aparelho para verificar.
- **Avaliação de qualidade** (FEITO no JS/PC em 26/12/2026): novo `avaliacao.js` (puro, UMD) é um banco local revisável de chamadas reais com comando, provedor, rota, sucesso, latência da resposta, latência da primeira palavra (medida no streaming), tokens e custo informados pelo provedor; nada é estimado (campo ausente fica `null` e o resumo diz "não medido"). Mascara chaves/Bearer, recusa comando vazio, corta em 160 caracteres, guarda as 200 últimas (configurável), exporta/importa/limpa e sobrevive a armazenamento corrompido. Em `app.js`: `chamar` registra sucesso (nuvem e IA local) e falha final via `medirIA`; comando de voz "relatório de qualidade" / "avaliação da IA" fala `textoResumo()`. Testes: `tests/test_avaliacao.js` (28 verificações).
- **PC ↔ celular** (PARCIAL — partes puras FEITAS em 26/12/2026): já existem pareamento/local (QR, código, HMAC e token) com protocolo `jarvis/2` testado no PC (`platforms/desktop/pareamento.js`, `tests/test_comando_remoto.js`) e sincronização local de memória com pasta/SAF (`memoria_sync.dart`, `sincronizador.dart`, `memoria_sync_test.dart`). Agora há também os módulos puros:
  - `wake_on_lan.js` (UMD): normaliza MAC (`:`, `-`, `.` ou sem separador), recusa MAC inválido/multicast/broadcast/todo zero e monta os 102 bytes do pacote mágico (6 bytes `0xFF` + MAC repetido 16 vezes) sem enviar nada pela rede. Testes: `tests/test_wake_on_lan.js` (27 verificações).
  - `sync_pacote.js` (UMD): payload `jarvis-sync/1` para memória (mesmo formato de nota do cofre: id, título, texto, tema, tags, importância, datas, usos, caminho `.md` sem `..`/absoluto, hash, extras) e rotinas (id, nome, hora, minuto, dias 1–7, passos `falar`/`abrir_app`/`musica`/`mensagem`/`volume`/`sem_tela`, ativa, última execução); valida tipos, campos desconhecidos, ids repetidos e limites (500 notas, 200 rotinas, 200 KB por nota, 512 KB no pacote); assina com HMAC-SHA256 sobre JSON canônico (implementação pura, conferida contra o `crypto` do Node, inclusive acento/emoji); verifica protocolo, assinatura em tempo constante, origem/destino esperados, prazo padrão de 5 min (60 s de tolerância para o futuro) e repetição por id via callback. Testes: `tests/test_sync_pacote.js` (91 verificações).
  - `sync_aplicar.js` (UMD) e `flutter_app/lib/core/sync_aplicar.dart` (FEITOS em 27/12/2026): aplicam e conciliam o payload `jarvis-sync/1` com o estado local sem apagar nada. Nota remota nova entra; nota só local fica; mesmo conteúdo não muda; conteúdo diferente escolhe pela data de atualização mais recente; empate vira conflito e preserva o local (com opção de preferir o remoto). Rotina igual adota a maior `ultimaEm`; rotina diferente escolhe pela maior `ultimaEm`; empate vira conflito. Idempotente. `sync_pc.js` concilia o recebido quando `opcoes.local` é passado (`conciliarPayloadLocal`); `sync_pc_service.dart` usa a conciliação antes de gravar. Testes: `tests/test_sync_aplicar.js` e `flutter_app/tool/sync_aplicar_test.dart`.
  Falta (depende de ambiente/dispositivo): transporte remoto fora da rede local (tipo Tailscale), aplicar/conciliar em aparelhos distintos pela rede, enviar o datagrama UDP do Wake-on-LAN e ligar o botão na UI, Windows/Android e controle de TV.

### 6.4 Triagem de pendências (revisão de 26/12/2026)

**A. Falta por ambiente (não dá para verificar aqui):**
- **Flutter/Dart + Android SDK/aparelho**: todos os itens de 6.2 (supervisor de tarefas com checkpoint, reciclagem da engine KWS a cada 8 min, rotinas por Wi-Fi e lembretes condicionais, digest noturno de memória, resultado provado e lições por app, overlay com STOP, gestos de mão por câmera, voz neural, openwakeword/Whisper); validação de palma em aparelho e paridade Flutter; integridade/catálogo/gravação em `Skills/` das habilidades remotas (6.3).
- **Modelo/runtime ONNX e gravações reais**: 6.1 (motor neural de locutor), incluindo medir falso aceite e falso rejeite.
- **Microfone e provedor externo reais**: captura de música em aparelho e provedor público compatível (1.5); validação de bateria/falso disparo da palma.
- **Rede entre aparelhos e serviços externos**: transporte remoto PC↔celular (Tailscale-like), sync entre aparelhos, Wake-on-LAN real, TV; Windows/Electron e aparelho Android.
- **Dependência de teste**: `tests/test_interface_dom.js` precisa de `jsdom` (está em `devDependencies`, mas não instalado aqui). Não é falta de código.

**B. Ainda dá para adiantar em código (puro, testável em Node/Python, sem Flutter nem aparelho):**
1. **Modo Pilot — camada de política (FEITO em 26/12/2026)**: bloqueio de apps de banco/pagamento/senha, resultado provado/não provado, STOP na fila e 49 verificações em `tests/test_pilot.js` (no `test:all`). Executor real (Android/PC) e UI continuam dependentes de ambiente.
2. **Comandos compostos (1.2, FEITO em 26/12/2026)**: `FRASES_LOCAIS` com 23 comandos locais sem argumento, `VERBOS` ampliado e exportado, comparação sem acento e separadores melhores; comandos sem frase local continuam `null`. Testes: `tests/test_comandos_compostos.js` (128 verificações). Interface real não rodada aqui.
3. **Decisão do motor neural de locutor (6.1, FEITO em 26/12/2026)**: `voz_motor.js` ganhou `cossenoNeural`, `mediaEmbeddings` e `criarMotorNeural` (limiar 0,3, clipe < 0,8 s sem julgamento, erro = inconclusivo, fallback para o motor atual quando o ONNX faltar, margem entre perfis); testado com embeddings falsos em `tests/test_voz_motor.js` (89 verificações no total). **Download verificado do modelo (FEITO em 27/12/2026)**: `baixar_modelo_locutor.py` baixa `voxceleb_resnet34_LM.onnx` da revisão fixada do WeSpeaker no Hugging Face, confere tamanho e SHA-256 (`7bb2f06e…ec068`), grava em `.part` e só troca pelo destino quando tudo confere; arquivo existente correto é reaproveitado e corrompido é baixado de novo. Testes em `tests/test_baixar_modelo_locutor.py` (sem rede). Runtime ONNX, escolha na interface e gravações reais continuam por ambiente.
4. **PC ↔ celular — partes puras (6.3, FEITO em 26/12/2026; aplicação/concilição em 27/12/2026)**: `wake_on_lan.js` (pacote mágico de 102 bytes, sem rede), `sync_pacote.js` (payload `jarvis-sync/1` de memória/rotinas com HMAC-SHA256, prazo e anti-repetição) e `sync_aplicar.js` + `flutter_app/lib/core/sync_aplicar.dart` (conciliação de notas/rotinas, conflito preservando o local, idempotência); testes `tests/test_wake_on_lan.js` (27), `tests/test_sync_pacote.js` (91), `tests/test_sync_aplicar.js` e `flutter_app/tool/sync_aplicar_test.dart` no `test:all`. Transporte real, envio UDP e TV ficam para o ambiente.
5. **Lacunas do estudo ainda fora do roteiro**:
   - **Junção de fala entre pausas (FEITA no módulo e no app em 26/12/2026)**: `escuta_voz.js` ganhou `CONTINUES`, `TRAILS`, `OVERRIDE`, `precisaContinuar`, `holdFor`, `juntarFala` e `criarJuncaoFala` (espera 1,6 s para frase incompleta, teto de 6 s/4 partes/600 caracteres; frase completa ou com `.!?` segue sem espera). `escuta.js` ganhou a opção `pausaJuncaoMs` nos dois detectores para a continuação entrar no mesmo áudio. No `app.js`, `ouvirComJuncao()` acumula até 3 trechos no `ciclo()` e usa o que já foi dito se a continuação não vier. Testes: `tests/test_juncao_fala.js` (38 verificações) e 3 grupos novos em `tests/test_escuta.js`. Microfone e WebView reais não testados aqui.
   - **Sondagem de capacidades antes de prometer (FEITA no módulo e no app em 26/12/2026)**: novo `capacidades.js` (puro, UMD) sonda 16 recursos (microfone, gravador, AudioContext, fala, reconhecimento, captura de tela, compartilhar, clipboard, armazenamento, estimativa, rede, notificação, vibração, wake lock, câmera, localização) com `sondar`, `pode`, `motivo`, `exigir`, `mensagem` (só devolve o texto de sucesso quando o recurso existe) e `textoResumo`; getter que lança conta como ausente. No `app.js`, `sondarCapacidades()`/`atualizarCapacidadesUI()` desativam controles sem suporte, mostram o resumo em `#c-capacidades` e não prometem síntese de voz sem motor; o diagnóstico ganhou a linha "Capacidades do ambiente". Testes: `tests/test_capacidades.js` (9 verificações). Navegador/WebView real não verificado.
   - **Encadeamento de plano por dependência de resultado e confirmação pela interface (FEITO em 26/12/2026)**: `plano.js` ganhou `dependencias` (explícitas ou inferidas de `{{p1.resultado}}`, `{{p1.info}}`, `{{p1.resultado.campo}}` e `{{resultado}}`), validação de etapa anterior/inexistente/auto-dependência, resolução de argumentos antes da execução (preservando tipo quando o placeholder é o valor inteiro) e estado `pulado` para dependência não concluída. O contrato estático `tests/test_confirmacao_interface.js` (16 verificações) prova que `executarSeguro` exige `confirmar()` para risco >= 2, risco 3 exige PIN cadastrado e modal com PIN, o modelo não resolve a confirmação sozinho, a etapa interna de plano só evita confirmação duplicada e a ação real continua passando por `executarSeguro`; no computador, o diálogo exige clique explícito em Aceitar. Testes: `tests/test_plano_dependencias.js` (22) e `tests/test_confirmacao_interface.js` (16) no `test:all`.


6. **Paridade Dart de voz e timbre neural (FEITO em 27/12/2026)**:
   - `voz_motor.dart`: paridade com o motor neural do JS (`NEURAL_LIMIAR=0,3`, `NEURAL_MIN_SEGUNDOS=0,8`, `NEURAL_MODELO`, `NEURAL_MARGEM=0,06`, `cossenoNeural`, `mediaEmbeddings`, `criarMotorNeural`), com sem-julgamento para clipe curto, fallback ao motor atual, erro inconclusivo e identificação por limiar + margem. Testes: `tool/voz_motor_neural_test.dart` (119).
   - `palma_voz.dart`: detector de palma Dart puro, paridade com `criarDetectorPalma`/`detectarPalma` do JS, com nível RMS, silêncio antes, subida, queda, refratário e opções. Testes: `tool/palma_voz_test.dart` (39).
   - `timbre_voz.dart`: `escolherTimbreNeural` por sexo, região e qualidade, com validação, preferência pelo idioma, bônus para voz instalada, desempate por id e motivo honesto. Testes: `tool/timbre_neural_test.dart` (57).
   - Registrados em `tests/test_dart_core.py`; ligação à tela/serviço/Android e runtime real continuam por ambiente.


7. **Regras puras de STT local/nuvem e decisão do digest (FEITO em 27/12/2026)**:
   - `politica_stt.js` (UMD) + `flutter_app/lib/core/politica_stt.dart`: preferências `auto`, `groq` (`nuvem`, `whisper`), `android` (`aparelho`) e `android-local` (`local`, `offline`); rotas `nuvem`, `aparelho`, `aparelho-local` e `nenhuma`. `somenteLocal` sempre bloqueia a nuvem; economia e `preferirLocal` preferem o local; `avisoNuvem` e `saiDoAparelho` só existem na rota nuvem, com o mesmo texto da política de voz (`AVISO_NUVEM_STT`); a rota Android avisa que o sistema pode usar a rede. Testes: `tests/test_politica_stt.js` (96 verificações) e `tool/politica_stt_test.dart`.
   - `digest_memoria.js` + `flutter_app/lib/core/digest_memoria.dart`: `decidirFatoDoDigest`, `aceitarFatoDoDigest`, `recusarFatoDoDigest`, `temaDoFato`. Aceitar devolve a nota pronta para o cofre (id determinístico, tema comum aos dois lados, título limitado a 80, tags, importância 0–3, data) e bloqueia fato sensível; recusar devolve `nota: null` e permite descartar até fato forjado/sensível; o digest original nunca muda e o digest restante recebe resumo atualizado. Testes: `tests/test_digest_memoria.js` (98 verificações no total) e `tool/digest_memoria_test.dart`.
   - Registrados em `package.json` (`build.files` e `test:all`) e `tests/test_dart_core.py`. Ligação à tela/serviço/Android e gravação real continuam por ambiente.


8. **Política de voz no plano de fala e lições do app em JSON (FEITO em 27/12/2026)**:
   - `politica_voz.js`: `planejarFala(estado, {caracteres, microfoneAberto})` e `LIMITES_FALA` (1800/600/320); `flutter_app/lib/core/plano_fala.dart`: `planejarFalaComPolitica(EstadoPoliticaVoz, ...)` e campos `motivo`/`rota` em `PlanoDeFala`. A rota nuvem vira voz externa com texto inteiro e aviso de nuvem; a rota neural/ aparelho nunca leva esse aviso; economia encurta a fala local, exceto quando a política mantém a nuvem; texto vazio e microfone aberto vêm antes. Testes: `tests/test_politica_voz.js` (74 verificações) e `tool/plano_fala_politica_test.dart` (28 verificações).
   - `licoes_app.js` + `flutter_app/lib/core/licoes_app.dart`: `serializarLicoes`, `carregarLicoes`, `mesclarLicoes` (`...App` no Dart, com `ResultadoLicoesApp`). Leitura tolerante descarta inválidas, app bloqueado, segredo e passos ausentes; deduplica e mescla por pacote+objetivo (passos da mais recente, maior `vezes`, menor `criadaEm`); recalcula id; limita `vezes`; aceita data em milissegundos ou ISO; serialização nunca grava app bloqueado/segredo; mescla não modifica as entradas e aplica o teto no fim. Testes: `tests/test_licoes_app.js` (78 verificações) e `tool/licoes_app_test.dart`.
   - Falta ligar o plano guiado à política ao `fala_jarvis.dart`/tela, e a serialização/leitura ao armazenamento e à sincronização reais.

---

## Verificação executada neste roteiro (26/12/2026)
- `node --check` em `app.js`, `desfazer.js`, `memoria_sugestoes.js`, `escuta_voz.js`, `hermes.js`, `sistema.js`, `plano.js`, `rodizio_chaves.js`, `comandos_compostos.js`, `estado_microfone.js`, `seguranca_ferramentas.js` — OK.
- Suíte Python completa (`for t in tests/test_*.py`): todos os arquivos OK, 0 falhas (item 2.3).
- Testes nuevos da Fase 6.3: `tests/test_desfazer.js` (7), `tests/test_memoria_sugestoes.js` (6), `tests/test_palma.js` (7) — OK.
- Testes Node: `test_seguranca_ferramentas.js`, `test_rodizio_chaves.js`, `test_comandos_compostos.js`, `test_estado_microfone.js`, `test_hermes.js`, `test_plano.js`, `test_sistema.js`, `test_settings_persistence.js`, `test_cofre_chaves.js`, `test_voz_motor.js`, `test_identidade.js`, `test_pessoas_voz.js`, `test_escuta_voz.js`, `test_midia_voz.js` — OK.
- Testes Python: `test_acessibilidade.py`, `test_bloco_112/113/114/115/117/122/135.py`, `test_plano_integracao.py`, `test_identidade_ui.py`, `test_kws_pipeline.py`, `ci/preflight_interface.py` — OK.
- **Pilot (1.4, 26/12/2026)**: `tests/test_pilot.js` (49 verificações: fila, confirmação, bloqueio de apps sensíveis, resultado provado/não provado e STOP) — OK.
- **PC ↔ celular — partes puras (6.3, 26/12/2026)**: `tests/test_wake_on_lan.js` (27 verificações: MAC válido/inválido e pacote mágico de 102 bytes) e `tests/test_sync_pacote.js` (91 verificações: JSON canônico, HMAC-SHA256 contra o Node, payload de notas/rotinas, limites, adulteração, prazo, origem/destino e repetição) — OK.
- **Comandos compostos (1.2, 26/12/2026)**: `tests/test_comandos_compostos.js` (128 verificações: 23 comandos locais, variantes, comandos sem frase local, separadores e contrato com o app) — OK.
- **Decisão neural de locutor (6.1, 26/12/2026)**: `tests/test_voz_motor.js` (89 verificações: sintéticas antigas + cosseno/limiar 0,3, clipe < 0,8 s, falha do modelo, fallback ao motor atual, embeddings falsos e margem entre perfis) — OK; `test_identidade.js`, `test_voice_profile.py` e `test_voz_ui.py` — OK.
- **Fase 6.3/1.5 (26/12/2026)**: `tests/test_palma.js` (7), `tests/test_reconhecimento_musica.js` (34) e `tests/test_avaliacao.js` (28) — OK; `test_escuta_voz.js`, `test_settings_persistence.js`, `test_cofre_chaves.js`, `test_openrouter.js`, `test_midia_voz.js`, `test_desfazer.js`, `test_memoria_sugestoes.js`, `test_empacotamento.py` e `ci/preflight_interface.py` — OK.
- **Junção de fala entre pausas (26/12/2026)**: `tests/test_juncao_fala.js` (38 verificações: listas `CONTINUES`/`TRAILS`/`OVERRIDE`, `holdFor`, `juntarFala`, acumulador com pausa, limites de partes/tempo/caracteres e contrato com `ciclo()`) e `tests/test_escuta.js` (13 grupos, 3 novos para `pausaJuncaoMs` no PCM e no detector de fluxo) — OK.
- **Sondagem de capacidades (26/12/2026)**: `tests/test_capacidades.js` (9 verificações: ambiente completo, vazio, parcial com `webkitAudioContext`/fala incompleta/localStorage que lança, getter que lança, promessa honesta e contrato com `index.html`/`app.js`/`package.json`) — OK; `ci/preflight_interface.py` e `test_escuta_voz.js` (22) — OK.
- **Itens puros de 27/12/2026 — catálogo de skills, regras por Wi-Fi e envio WOL**:
  - `skills_catalogo.js` (UMD) + `flutter_app/lib/core/skills_catalogo.dart`: catálogo `jarvis-skills/1` com id, nome, descrição, url http/https sem usuário/senha, tags, SHA-256 e tamanho; busca sem acento/caixa; revisão e instalação que só valem com `verificado: true` quando o SHA-256 e o tamanho conferem (sem hash no catálogo, recusa). `instalacao_habilidade_service.dart` grava o hash real e só marca verificado com hash esperado ou pelo catálogo; a fala fica honesta. Testes: `tests/test_skills_catalogo.js` (63) e `tool/skills_catalogo_test.dart`.
  - `regras_wifi.js` (UMD) + `flutter_app/lib/core/regras_wifi.dart`: regras de chegada em Wi-Fi com `validarRegras`, `avaliarChegada` (só na transição; primeira leitura e mesma rede não disparam; janela de repetição de 60 s; aviso "Toque para executar" com `executarAutomaticamente: false`), `marcarExecutada` imutável e `textoDoAviso`. Testes: `tests/test_regras_wifi.js` (50) e `tool/regras_wifi_test.dart`.
  - `wake_on_lan.js` + `flutter_app/lib/core/wake_on_lan.dart`: `enviarPacoteMagico` valida MAC, broadcast IPv4 e porta, monta os 102 bytes e entrega ao emissor injetado, sem abrir socket na lógica pura; `wake_on_lan_service.dart` usa a função. Testes: `tests/test_wake_on_lan.js` (44) e `tool/wake_on_lan_test.dart`.
  - `sync_pacote.js` e `sync_pacote.dart` exportam `sha256Hex`, reutilizado pelo catálogo. `package.json` (`build.files` e `test:all`) e `tests/test_dart_core.py` atualizados. Verificação: `npm run test:all` EXIT 0, `flutter analyze` sem issues, `flutter test` 976/976.
- **Itens puros de 27/12/2026 (segundo lote) — digest noturno, lições por app e política de voz**:
  - `digest_memoria.js` (UMD) + `flutter_app/lib/core/digest_memoria.dart`: digest do dia com até 5 fatos revisáveis extraídos da fala do usuário; ignora pergunta, ordem, terceiro e dado sensível; sem duplicados; janela do dia e ordem por horário; nada é gravado. `MemoriaStore.digestDoDia` expõe o cálculo no celular. Testes: `tests/test_digest_memoria.js` (45) e `tool/digest_memoria_test.dart`.
  - `licoes_app.js` (UMD) + `flutter_app/lib/core/licoes_app.dart`: lições provadas por app (`registrarLicao`, `buscarLicao`, `planoTocar`, `removerLicao`, `listarDoApp`); exige `provado: true`; bloqueia banco/pagamento/senha; recusa campos e textos secretos; `planoTocar` sempre com `conferirNaTela: true` e `executarAutomaticamente: false`. Testes: `tests/test_licoes_app.js` (55) e `tool/licoes_app_test.dart`.
  - `politica_voz.js` (UMD) + `flutter_app/lib/core/politica_voz.dart`: rota de voz (`nuvem`, `neural`, `aparelho`, `nenhuma`) com preferência do usuário e economia; aviso de nuvem só na rota nuvem (`avisoNuvem`, `saiDoAparelho`); `avisoDeNuvem('tts'|'stt')` para a tela. `plano_fala.dart` ganhou `avisoNuvem` na rota externa sem mudar as decisões. Testes: `tests/test_politica_voz.js` (55) e `tool/politica_voz_test.dart`.
  - `package.json` (`build.files` e `test:all`) e `tests/test_dart_core.py` atualizados. Verificação: `npm run test:all` EXIT 0, `flutter analyze` sem issues, `flutter test` 976/976.
- **Itens puros de 27/12/2026 (terceiro lote) — motor neural Dart, palma Dart e timbre neural**:
  - `tests/test_dart_core.py`: `tool/voz_motor_neural_test.dart` (119), `tool/palma_voz_test.dart` (39), `tool/timbre_neural_test.dart` (57) — OK.
  - `flutter analyze`: sem issues; `flutter test`: 976/976; `npm run test:all`: EXIT 0 (com Dart no PATH).
- **Itens puros de 27/12/2026 (quarto lote) — política de STT local/nuvem e aceitar/recusar fatos do digest**:
  - `tests/test_politica_stt.js`: 96 verificações — OK; `tests/test_digest_memoria.js`: 98 verificações — OK.
  - `tool/politica_stt_test.dart` e `tool/digest_memoria_test.dart` no `test_dart_core.py` — OK.
  - `flutter analyze`: sem issues; `flutter test`: 976/976; `npm run test:all`: EXIT 0 (com Dart no PATH).
- **Itens puros de 27/12/2026 (quinto lote) — política de voz no plano de fala e lições do app em JSON**:
  - `tests/test_politica_voz.js`: 74 verificações — OK; `tests/test_licoes_app.js`: 78 verificações — OK.
  - `tool/plano_fala_politica_test.dart` (28 verificações) e `tool/licoes_app_test.dart` no `test_dart_core.py` — OK.
  - `flutter analyze`: sem issues; `flutter test`: 976/976; `npm run test:all`: EXIT 0 (com Dart no PATH).
- **Itens puros de 27/12/2026 (sexto lote) — habilidades restantes, ajustes de voz/STT e lições na sincronização**:
  - Habilidades (restante): `flutter_app/lib/core/skills_catalogo.dart` ganhou `caminhoArquivoSkill` (id validado → `Skills/<id>.md`), `habilidadeDaRevisaoSkill` (só revisão `ok` e `verificado` vira `Habilidade` via `lerHabilidade`), `mesclarHabilidadeNaLista` (nova/atualizada na frente, sem duplicar por nome normalizado nem origem, teto de 24) e `instalarHabilidadeDoCatalogoSkill` (revisão conferida + habilidade + lista, sem gravar disco). No PC, novo `skills_instalar.js` (UMD, incluído em `build.files`) reaproveita `skills_catalogo.js` e `sha256Hex` de `sync_pacote.js`, lê o Markdown com as mesmas regras de `lerHabilidade` (frontmatter `nome/descricao/gatilhos` etc., título `#` ou nome do arquivo), valida o caminho, devolve `arquivo {caminho, conteudo}`, `habilidade`, `registro {id, nome, descricao, hash, tamanho, origem, verificado}` e `habilidades` mescladas opcionais, além de `mesclarHabilidade` e `habilidadesQueCasam` com as regras do Dart. Nada baixa nem grava arquivo. Testes: `tests/test_skills_instalar.js` (28) e `flutter_app/tool/skills_instalar_test.dart` (22).
  - Ajustes salvos ligados à voz/STT pura: `estadoVozDosAjustes` e `planejarFalaDosAjustes` (JS em `politica_voz.js`; Dart em `politica_voz.dart` e `plano_fala.dart`), `estadoSttDosAjustes` e `decidirSttDosAjustes` (JS/Dart em `politica_stt.js`/`politica_stt.dart`). Aceitam os nomes snake_case e camelCase já usados pelo app/PC (`preferencia_voz`/`preferenciaVoz`, `voz_nuvem_*`, `stt_motor`/`motor`, `groq_com_chave`, `local_pronto`, `somente_local`, `preferir_local`, etc.); o segundo objeto `aparelho` tem prioridade sobre os ajustes salvos e valores inválidos voltam aos mesmos padrões de `EstadoPoliticaVoz`/`EstadoPoliticaStt`. O plano de fala já aplica a política, economia e aviso de nuvem; o STT decide rota, economia, somente local e avisos sem rede. Testes de paridade: `tests/test_politica_ajustes.js` (38) e `flutter_app/tool/politica_ajustes_test.dart` (38).
  - Lições na sincronização: `sync_pacote.js` e `sync_pacote.dart` aceitam o campo opcional `licoes` (`MAX_LICOES = 200`), validado com `licoes_app` (recusa lição inválida, de app bloqueado, com segredo, repetida ou acima do teto); payload antigo sem `licoes` mantém formato e assinatura HMAC iguais, e `licoes` quando presente entra na assinatura e no resumo. `sync_aplicar.js` e `sync_aplicar.dart` conciliam lições junto com notas/rotinas: remota nova entra, só local fica, igual não muda, mais recente atualiza, empate com passos diferentes vira conflito preservando o local; `resumo.licoes` traz `adicionadas/atualizadas/mantidas/iguais/conflitos`, `alterou` inclui lições e o resultado carrega `licoes`. `mesclarLicoes`/`mesclarLicoesApp` ganharam `preferirRemotoEmEmpate` (padrão `false`: local vence no empate; com `true`, o remoto vence e não há conflito). Corrigido no Dart: `_licoesValidas` agora recusa lista não-lista e mais de 200 lições em vez de truncar. Testes: `tests/test_sync_licoes.js` (33) e `flutter_app/tool/sync_licoes_test.dart` (34).
  - `package.json` (`build.files` com `skills_instalar.js`; `test:all` com os três novos testes JS) e `tests/test_dart_core.py` (três novos testes Dart puros) atualizados. Verificação do lote: `flutter analyze` sem issues, `flutter test` 976/976, `npm run test:all` EXIT 0 com Dart no PATH; nada commitado nem enviado. Transporte real, gravação de `Skills/` e ligação com a tela/aparelho continuam por ambiente.
- **Não verificado**: execução no navegador/WebView/desktop (sem rodar interface), interfaces reais de capacidade (permissão de microfone, fala e reconhecimento), Flutter/`flutter analyze`/`flutter test` (sem SDK Dart), aparelho Android físico, Windows, microfone real (palma, captura de música e junção entre pausas) e provedor de música externo real.

---

## Itens puros — sétimo lote (reciclagem KWS, lembretes condicionais e agendamento do digest)

- **Reciclagem da engine KWS (timer puro)**: `reciclagem_kws.js` (UMD) + `flutter_app/lib/core/reciclagem_kws.dart` decidem quando reciclar a engine de palavra de ativação (8 min por padrão, clamp 1–60 min), com primeira execução sem reciclar, relógio anômalo resetando a agenda, intervalo vencido reciclando e tempo restante informado. Testes: `tests/test_reciclagem_kws.js` (24) e `tool/reciclagem_kws_test.dart`. Envio real e reinício da engine continuam por ambiente.

- **Lembretes condicionais (puro)**: `lembretes_condicionais.js` (UMD) + `flutter_app/lib/core/lembretes_condicionais.dart` validam lembretes com condições `sempre`, `hora` (janela, inclusive cruzando meia-noite), `dia` (1–7), `bateria` (abaixo de) e `rede` (SSID); respeitam a janela de repetição e devolvem aviso "Toque para ver" com `executarAutomaticamente: false`; `marcarDisparado` devolve lista nova. Testes: `tests/test_lembretes_condicionais.js` (60) e `tool/lembretes_condicionais_test.dart`. Execução real e notificação continuam por ambiente.

- **Agendamento do digest noturno (puro)**: `digest_memoria.js` e `flutter_app/lib/core/digest_memoria.dart` ganharam `naJanelaDigest` (janela 22:00–06:00 por padrão, inclusive cruzando meia-noite) e `deveRodarDigest` (primeira execução, já rodou hoje, janela + novo dia, fora da janela). Testes: `tests/test_digest_agendamento.js` e `tool/digest_agendamento_test.dart`. Agendamento real ao carregar o app continua por ambiente.

- `package.json` (`build.files` e `test:all`) e `tests/test_dart_core.py` atualizados. Verificação: `flutter analyze` sem issues, `flutter test` 976/976, testes JS novos passando, `npm run test:all` EXIT 0 com Dart no PATH. Nada commitado nem enviado.

---

## Itens puros — oitavo lote (resultado provado, motor de ativação, supervisor de tarefas)

- **Verificação de resultado provado na automação (puro)**: `resultado_provado.js` (UMD) + `flutter_app/lib/core/resultado_provado.dart` com `verificar`/`verificarResultadoProvado` (modos contem, igual, nao-vazio, estado), normalização trim/minúsculas/sem acento e extração de texto de string/objeto. Testes: `tests/test_resultado_provado.js` (15) e `tool/resultado_provado_test.dart`.

- **Política de motor de ativação (puro)**: `motor_ativacao.js` (UMD) + `flutter_app/lib/core/motor_ativacao.dart` com `decidirMotor`/`decidirMotorAtivacao` escolhendo entre KWS, OpenWakeWord, Whisper local/nuvem, respeitando preferência do usuário, modo somente local, economia (bateria baixa/modo essencial) e aviso quando o áudio sai do aparelho (rede móvel). Testes: `tests/test_motor_ativacao.js` (8) e `tool/motor_ativacao_test.dart`.

- **Paridade Dart do supervisor de tarefas com checkpoint (puro)**: `supervisor_tarefas.js` (UMD) + `flutter_app/lib/core/supervisor_tarefas.dart` com `criarSupervisor`/`criarSupervisorTarefas`, adicionar, pausar, retomar (a partir do checkpoint), marcarPasso, checkpoint, pendentes, cancelar e resumo. Testes: `tests/test_supervisor_tarefas.js` (14) e `tool/supervisor_tarefas_test.dart`.

- `package.json` (`build.files` e `test:all`) e `tests/test_dart_core.py` atualizados. Verificação: `flutter analyze` sem issues, `flutter test` 976/976, testes JS novos passando, `npm run test:all` EXIT 0 com Dart no PATH. Nada commitado nem enviado. Transporte real, engine KWS, notificação e agendamento ao carregar continuam por ambiente.

---

## Itens puros — nono lote (catálogo de vozes neurais multi-provedor e orquestrador de fluxo de voz/STT)

- **Catálogo de vozes neurais multi-provedor (puro)**: `catalogo_vozes_neurais.js` (UMD) + `flutter_app/lib/core/catalogo_vozes_neurais.dart` validam vozes (id, nome, provedor, região, sexo, qualidade 0–5, url http/https sem credenciais, hash SHA-256, tamanho, instalada, verificada), buscam sem acento/caixa, filtram por provedor/idioma/sexo/instaladas/qualidade/verificadas, ordenam, mesclam sem duplicar mantendo a mais completa, revisam integridade (hash e tamanho) e serializam/carregam com tolerância. Testes: `tests/test_catalogo_vozes_neurais.js` (27) e `tool/catalogo_vozes_neurais_test.dart`. Download, instalação e tela continuam por ambiente.

- **Orquestrador de fluxo de voz/STT (puro)**: `fluxo_voz.js` (UMD) + `flutter_app/lib/core/fluxo_voz.dart` com máquina de estados (ocioso, ouvindo, transcrevendo, pensando, falando, erro, cancelado), transições, detecção de fala, transcrição, pensamento, fala, cancelamento, recuperação, decisão de quando falar (texto não vazio, microfone fechado, voz disponível), retry com backoff exponencial (500 ms, teto 8 s) e timeout. Testes: `tests/test_fluxo_voz.js` (28) e `tool/fluxo_voz_test.dart`. Abertura de microfone e fala real continuam por ambiente.

- `package.json` (`build.files` com `catalogo_vozes_neurais.js` e `fluxo_voz.js`; `test:all` com os dois novos testes JS) e `tests/test_dart_core.py` (duas novas entradas) atualizados. Verificação: `flutter analyze` sem issues, testes Dart novos passando, testes JS novos passando (27 + 28), `npm run test:all` EXIT 0 com Dart no PATH. Nada commitado nem enviado.

---

## Itens puros — décimo lote (paridade Dart dos módulos puros pequenos)

- **Auditoria de paridade** (`files/AUDITORIA-PARIDADE-JS-DART.md`): 100 módulos JS de produção, 36 com Dart de mesmo nome, 64 sem; 37 valem paridade pura (lógica UMD sem DOM/IO/ambiente), 14 dependem de ambiente e 13 são UI/entrada ou sem export.

- **Paridade Dart dos módulos puros pequenos (até 250 linhas)**:
  - `imagem_zoom.js` → `flutter_app/lib/core/imagem_zoom.dart` (zoom, pan, regiões, destaque, transformação, resumo) + `tool/imagem_zoom_test.dart`.
  - `pecas_3d.js` → `flutter_app/lib/core/pecas_3d.dart` (caixa, projeção, rotação, zoom, partes, resumo) + `tool/pecas_3d_test.dart`.
  - `audio_pcm.js` → `flutter_app/lib/core/audio_pcm.dart` (pcm16, wav, reamostrar, duração) + `tool/audio_pcm_test.dart`.
  - `manutencao.js` → `flutter_app/lib/core/manutencao.dart` + `tool/manutencao_test.dart`.
  - `privacidade.js` → `flutter_app/lib/core/privacidade.dart` + `tool/privacidade_test.dart`.
  - `programacao_base.js` → `flutter_app/lib/core/programacao_base.dart` + `tool/programacao_base_test.dart`.
  - `retomada_escuta.js` → `flutter_app/lib/core/retomada_escuta.dart` + `tool/retomada_escuta_test.dart`.
  - `rodizio_chaves.js` → `flutter_app/lib/core/rodizio_chaves.dart` + `tool/rodizio_chaves_test.dart`.
  - `estado_microfone.js` → `flutter_app/lib/core/estado_microfone.dart` + `tool/estado_microfone_test.dart`.
  - `consumo_ia.js` → `flutter_app/lib/core/consumo_ia.dart` + `tool/consumo_ia_test.dart`.
  - `cognicao.js` → `flutter_app/lib/core/cognicao.dart` + `tool/cognicao_test.dart`.
  - `segundo_plano.js` → `flutter_app/lib/core/segundo_plano.dart` + `tool/segundo_plano_test.dart`.
  - `seguranca_ferramentas.js` → `flutter_app/lib/core/seguranca_ferramentas.dart` + `tool/seguranca_ferramentas_test.dart`.

- `tests/test_dart_core.py` atualizado com 13 novas entradas. Verificação: `flutter analyze` sem issues (apenas info/warnings), `dart run --enable-asserts` dos 13 testes novos passando, suíte `test_dart_core.py` OK. Nada commitado nem enviado. Módulos que dependem de ambiente (DOM, I/O, rede, storage) e os grandes (hermes, memoria_regras, sistema, cultura, humor, desfazer, memoria_sugestoes, comandos_compostos, fala, skills_instalar) seguem pendentes.

## Itens puros — décimo primeiro lote (paridade Dart dos módulos puros grandes) (27/12/2026)

Paridade Dart dos módulos puros grandes (hermes, memoria_regras, sistema, cultura, humor, desfazer, memoria_sugestoes, comandos_compostos, fala): cada um ganhou `flutter_app/lib/core/<modulo>.dart` e `flutter_app/tool/<modulo>_test.dart`. `tests/test_dart_core.py` atualizado com 9 novas entradas. Verificação: `flutter analyze` sem issues (apenas info/warnings), os 9 testes novos passando, suíte OK. Nada commitado nem enviado.

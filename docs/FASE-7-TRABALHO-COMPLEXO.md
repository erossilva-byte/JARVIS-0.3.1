# Fase 7 — Trabalho complexo (em blocos)

Data: 2026-12-24
Versão: 3.15.0 (315000) — blocos 7A, 7B, 7C, 7D, 7E, 7F, 7G e 7H em andamento; a versão só sobe no fechamento

A Fase 7 do roteiro (`files/JARVIS-NOVA-analise-e-roteiro.md`, linhas 400–412)
foi dividida em blocos. Esta página acompanha o que já entrou.

## 7A — Roteador único, registro de ferramentas e recibos

**Objetivo:** toda ação passa por uma ferramenta declarada e devolve recibo
`ok`/`falha`/`pendente`. Sem recibo, o JARVIS não diz "feito".

### O que entrou

- **Registro e recibos — `core/ferramentas.dart` (Dart puro)**:
  - `RiscoFerramenta { ler, propor, alterar, irreversivel }` com nível e
    rótulo; risco irreversível ou `confirmacaoExigida` pede confirmação.
  - `ParametroFerramenta`, `FerramentaRegistro`, `ChamadaFerramenta` e
    `ReciboFerramenta` (`id`, `ferramenta`, `ok`, `motivo`, `quandoMs`,
    `dados`, `pendenteDeConfirmacao`, `evidencia`, JSON ida e volta).
  - `catalogoFerramentas()` cobre todas as ferramentas das Fases 4 e 5
    (geradas dos próprios enums, sem lista paralela), os comandos Android de
    baixo risco (`android.*`) e as rotas de palco, tela, app com ação,
    apelido, ficha, mídia e plano Hermes.
  - `registroUnico` recusa id vazio ou repetido; `registroPadrao` é o mapa do
    app.
  - `validarChamada` recusa ferramenta desconhecida e parâmetro obrigatório
    vazio (destinatário, corpo, título/início, hora/minuto do alarme).
  - `reciboDeSucesso` **exige evidência não vazia** (sem prova, é erro de
    código); `reciboDeFalha` sempre traz motivo; `reciboPendente` guarda a
    pergunta e nunca marca sucesso.
  - `HistoricoDeRecibos` guarda os últimos recibos com teto (padrão 100) e
    `resumoDoRecibo` gera a linha curta para a tela e o histórico.

- **Roteador único — `core/roteador.dart` (Dart puro)**:
  - `OrigemRota { palco, tela, apelido, ficha, appComAcao, fase5, fase4,
    android, midia, hermes }`, `RotaRoteador` (alias `RotaUnica`),
    `decidirRota(texto)` e `rotaDaFerramenta4/5`.
  - Decisão determinística, na ordem que a tela já usava: palco → tela do
    JARVIS → apelido → ficha → app com ação → briefing (Fase 5) → Fase 4 →
    comando Android → mídia → plano Hermes. `null` quando não é ação
    (conversa/pergunta livre continua no provedor).
  - "Desliga o aviso de e-mail" cai em `briefing.desligar_email`, não em abrir
    app; "abre o WhatsApp" cai em `android.abrir_app`; "abre o WhatsApp na
    conversa da Ana" cai em `app.acao`; "mostra fotos de motor" cai em
    `palco.buscar`.
  - A rota expõe `chamada`, `exigeConfirmacao` e `descricao`.

- **Executor — `services/executor_ferramentas.dart`**:
  - `ExecutorFerramentas.executar(rota, confirmado: ...)` valida a chamada,
    respeita a confirmação (sem "sim" devolve recibo pendente e não executa),
    executa as Fases 4 e 5 pelos serviços existentes e fecha sempre com
    `ReciboFerramenta` guardado em `HistoricoDeRecibos`.
  - Sucesso sem frase de resultado vira recibo de falha.
  - Rotas de outras famílias só rodam por callback injetado (`executarRota`);
    sem ele, o recibo diz que nada foi feito.

- **Caminho de voz**:
  - `services/tarefas_da_voz.dart`: os branches das Fases 4 e 5 passam a
    executar pelo `ExecutorFerramentas` com `rotaDaFerramenta4/5`;
    `ResultadoTarefa` ganhou `ReciboFerramenta? recibo`.
  - `services/voice_conversation_page.dart`: `_concluirLocal` monta e registra
    o recibo em `HistoricoDeRecibos` antes de responder — sucesso só com `ok`
    e texto não vazio; limite de cinco comandos seguidos e falha geram recibo
    de falha; o recibo da tarefa chega pela conversa.

- **Testes**:
  - Dart puro: `tool/ferramentas_test.dart` e `tool/roteador_test.dart`,
    registrados em `tests/test_dart_core.py`.
  - Contrato: `tests/test_fase_7.py` em `npm run test:all`, depois de
    `tests/test_fase_6.py`.

## 7B — Laço de agente com limite de passos

**Objetivo:** planejar → agir → observar → corrigir, com teto de passos,
repetição detectada, parada de emergência e resposta honesta quando bloqueado.

### O que entrou

- **Núcleo puro — `core/laco_agente.dart`**:
  - `PassoAgente { planejar, agir, observar, corrigir, concluir, bloquear }`,
    `LimiteDoLaco` (8 passos, 2 repetições, 120 s, teto de registros),
    `EstadoAgente` e `PassoDoAgente`.
  - `proximoPasso` com as transições do ciclo e as travas de emergência,
    passos, registros, prazo e repetição.
  - `detectarRepeticao`/`assinaturaDe`: a mesma ferramenta + parâmetros além
    do teto bloqueia antes de executar.
  - `ParadaDeEmergencia`/`pararPorEmergencia`: parada global acionada por
    “para tudo” e pelo botão de parar da conversa.
  - `podeConcluir`/`todosOsRecibosOk`: conclusão só com pelo menos uma ação e
    recibo `ok` de **todas** as ações.
  - `respostaHonestaQuandoBloqueado`: “Não concluí o pedido: …” com motivo e
    contagem de ações confirmadas, sem palavra de sucesso.
  - `interpretarPlanejamento`/`mensagensDoPlanejador`: JSON de ação ou de
    conclusão e prompt com a lista fechada de ferramentas do registro.
  - `objetivoMultiEtapa`: ativa o laço só com duas ou mais ações no pedido.
  - `executarLacoDeAgente`: laço inteiro executável com planejador e executor
    injetados; falha ganha uma correção e a segunda falha bloqueia; erro do
    provedor/ferramenta vira bloqueio com motivo.

- **Serviço — `services/agente_service.dart`**:
  - `AgenteService` chama o laço puro, usa o provedor só para planejar, age
    pelo `ExecutorFerramentas` do bloco 7A (executor padrão pelo roteador) e
    guarda os recibos em `HistoricoDeRecibos`. Sem provedor, bloqueia com
    aviso honesto e não inventa passo.

- **Conversa e “para tudo”**:
  - `voice_conversation_page.dart`: `objetivoMultiEtapa(texto)` ativa
    `_executarLacoDeAgente` antes das rotas simples; `service.complete` só
    decide o próximo passo; `_parar()` aciona `ParadaDeEmergencia.parar()`.
  - `tarefas_da_voz.dart`: `_pararTudo` também aciona a parada de emergência.

- **Testes**:
  - `tool/laco_agente_test.dart` registrado em `tests/test_dart_core.py`;
    `tests/test_fase_7.py` ganhou o bloco 7B.

### Limites do 7B

- O executor padrão do laço só executa quando a ferramenta escolhida pelo
  provedor coincide com a rota única do pedido; fora disso devolve recibo de
  falha e o laço bloqueia com aviso honesto. Rotas compostas com passos em
  sequência entram no 7C (planos persistentes).
- `flutter analyze`, `flutter test`, widget tests e build Android não rodaram
  neste ambiente.

## 7C — Planos persistentes e retomada

**Objetivo:** tarefa longa sobrevive a fechar o app, com estado e permissão
pendente; a abertura retoma do passo certo e só notifica em resultado,
bloqueio ou pedido de decisão.

### O que entrou

- **Núcleo puro — `core/plano_persistente.dart`**:
  - `EstadoTarefa { pendente, emCurso, esperandoPermissao, concluida, falhou,
    cancelada }`, `EstadoPasso` e `PassoPersistente` (ferramenta, parâmetros,
    estado, recibo e pergunta).
  - `PlanoPersistente` com JSON versionado, `proximoPassoPendente`,
    `planoVencido` (7 dias), `retomarDe(agora)`, `comPassoConcluido` e
    `comEstado`.
  - `retomarDe` devolve `executar`, `esperarPermissao`, `vencido` ou
    `encerrado`; permissão pendente não executa e mantém o plano em
    `esperandoPermissao` até o “sim”.
  - `criarPlano`, `planosDeJson`, `planosParaJson` e `adicionarPlano` com
    limite de 10 planos; JSON corrompido vira lista vazia e versão futura é
    recusada.
  - `avisoDoPlano`/`deveNotificar`/`tituloDoAviso`/`textoDoAviso`: aviso só em
    resultado (concluída), bloqueio (falhou) ou decisão (esperando permissão).

- **Serviços**:
  - `services/planos_store.dart`: `SharedPreferences` na chave
    `jarvis.planos.v1` com `listar`, `salvar`, `apagar`, `retomar`,
    `listarRetomaveis` e `limpar`.
  - `services/planos_ao_abrir.dart`: retoma ao abrir, grava cada passo antes do
    próximo, não executa permissão pendente e notifica só depois de
    `avisoDoPlano != TipoAviso.nenhum` (canal `com.jarvis.nova/briefing`).
  - `services/planos_page.dart`: lista, estado, resultado e botões Retomar,
    Parar e Apagar; entra em `EXCLUIDOS` do bloco 117.
- **Abertura e backup**: `PlanosAoAbrir.iniciar()` no `main.dart`; planos
  ficam fora do backup (`jarvis.planos` fora de `prefixosDePreferencia`).

- **Testes**:
  - `tool/plano_persistente_test.dart` registrado em
    `tests/test_dart_core.py`; `tests/test_fase_7.py` ganhou o bloco 7C.

### Planos ligados à conversa (fechamento do 7C)

- `core/plano_da_conversa.dart` (puro): `planoDeResultadoDoAgente`
  transforma as ações do laço 7B em plano persistente (passo pelo recibo:
  `ok` conclui, pendente fica aguardando permissão, falha vira falhou);
  `pedidoDeListarPlanos`/`respostaDosPlanos` respondem “meus planos” com o
  estado real de cada plano.
- Conversa: o plano do laço é guardado com `PlanosStore.salvar`; falha ao
  gravar não apaga o recibo da conversa; “meus planos” responde no aparelho,
  sem provedor.
- Testes: `tool/plano_persistente_test.dart` cobre a ponte.

### Limites do 7C

- `flutter analyze`, `flutter test`, widget tests e build Android não rodaram
  neste ambiente.

## 7D — Busca web com citação e proteção SSRF

**Objetivo:** “pesquisa X” e “pesquisa X e me resume” respondem com resumo
citando as fontes (título, link e trecho da página), sem inventar conteúdo e
sem permitir que a busca alcance endereços internos do aparelho ou da rede.

### O que entrou

- **`core/web_segura.dart`** (puro): `motivoUrlBloqueada` só aceita http/https
  públicos; bloqueia localhost, `.local`, `.internal`, IPv4 privado/reservado
  (`10/8`, `127/8`, `169.254/16`, `172.16/12`, `192.168/16`, `100.64/10`,
  `0/8`, `224/4` etc.), IPv6 local (`::1`, `fc00::/7`, `fe80::/10`, IPv4
  mapeado), número sem formato IPv4, credenciais na URL e `file:`,
  `javascript:`, `data:`. `redirecionamentoSeguro` confere o destino de cada
  salto; tetos de 2 MB (`limiteBytesPagina`) e 5 textos (`limiteTextos`).
- **`core/web_busca.dart`** (puro): `extrairTextoDaPagina` limpa HTML
  quebrado sem lançar; `trechoParaCitacao`; `consultaDeBuscaWeb` reconhece o
  pedido de busca e corta “e me resume”; `FonteCitada`/`ResultadoBuscaWeb`;
  `montarResumoComFontes` usa só trecho de fonte pública (descarta URL
  bloqueada, repetida ou sem trecho) e diz “Não encontrei fontes” quando não
  há fonte.
- **`services/web_busca_service.dart`**: Wikipédia em português (pública, sem
  chave); `motivoUrlBloqueada` antes de cada `GET`,
  `followRedirects = false` e `redirecionamentoSeguro` a cada salto (até 3),
  prazo de 15 s, leitura até 2 MB, UTF-8 tolerante e `User-Agent` do app.
- **Registro/rota/executor**: `web.buscar` (risco `ler`, `consulta`
  obrigatória), origem `web` no roteador, execução com resumo citado ou
  recibo de falha.
- **Conversa**: “pesquisa X” responde com resumo e cartão por fonte (link);
  erro vira recibo de falha.
- **Testes**: `tool/web_segura_test.dart` e `tool/web_busca_test.dart`
  registrados; `test_fase_7.py` com o bloco 7D.

### Limites do 7D

- `flutter analyze`, `flutter test`, widget tests e build Android não rodaram
  neste ambiente; a busca real em aparelho não foi medida.
- A fonte é a Wikipédia em português; trocar a fonte exige manter as mesmas
  chamadas de proteção.

## 7E — Sandbox de código e delegação ao PC pareado

**Objetivo:** “contêiner/processo isolado no PC; no celular, modo restrito ou
delegação ao PC pareado”. O celular não roda código; com o PC pareado, delega
por um canal autenticado e o PC roda em processo separado.

### O que entrou

- **`core/sandbox_codigo.dart`** (puro):
  - `protocoloSandbox = 'jarvis/sandbox/1'`, `ModoSandbox { restrito, pc }`,
    lista fechada `linguagensSandbox` (Python e JavaScript), limites
    `tamanhoMaximoCodigo = 8000`, `tamanhoMaximoSaida = 4000`,
    `prazoSandboxSegundos = 10`, `prazoMaximoSandboxSegundos = 30`.
  - `PedidoSandbox` e `validarPedidoSandbox` (código vazio, grande demais ou
    com caractere nulo, linguagem fora da lista, prazo fora da faixa).
  - `respostaDoModoRestrito`: “O celular não roda … Nada rodou aqui.” com os
    sinais de risco do código (`sinaisDeRiscoDoCodigo` — processos, arquivos,
    rede, avaliação dinâmica, laço infinito) e o caminho para delegar. Sem
    palavra de sucesso.
  - `pedidoDeSandbox` (envelope com `id`, `emitidoEm`, `linguagem`, `codigo`,
    `prazoSegundos`), `idDeSandbox`, `pedidoDeSandboxNoTexto`
    (“executa no sandbox: <código>”, “roda esse javascript no sandbox: …”;
    pergunta e pedido sem código não viram rota) e `lerRespostaDeSandbox` —
    `ok: true` só vale com saída ou com `codigoSaida`; 401, 403, 429, 503 e
    corpo estranho viram falha explicada.
- **`services/sandbox_codigo_service.dart`**: `SandboxCodigoService` fala
  `POST /jarvis/sandbox` pelo mesmo HTTPS com certificado preso do bloco 145
  (`envioAoPcReal`, `impressaoConfiada`); `delegarDoAparelho` lê o pareamento,
  responde no modo restrito quando não há credencial de controle e delega
  quando há; `modoRestrito` responde sem rede.
- **Lado do PC — `platforms/desktop/sandbox_codigo.js`**:
  - `validarPedidoSandbox` com o mesmo protocolo e os mesmos limites do
    celular; lista fechada `LINGUAGENS_SANDBOX` (Python: `python3 -I -S -c`;
    JavaScript: Node `--max-old-space-size=64 -e`).
  - `executarIsolado`: processo separado com `spawn` e `shell: false`, pasta
    temporária criada e apagada por pedido, ambiente mínimo (`PATH`, `LANG`,
    `HOME` na pasta), teto de saída, prazo com `SIGKILL` e erro do processo
    devolvido como falha. **Não é contêiner nem VM** — isso está escrito no
    arquivo e no relatório.
  - `controle.js`: rota `POST /jarvis/sandbox` com o mesmo token, rede local,
    prazo de 60 s, nonce de uso único e ritmo do controle; corpo maior
    (`TAMANHO_MAXIMO_SANDBOX`); executor injetável (`executarSandbox`); sem
    executor configurado responde 503. A lista fechada `ACOES_DO_PC` não mudou.
  - `main.js`: liga `SANDBOX.executarIsolado` ao servidor de controle e mostra
    as linguagens em `controle_pc_estado`.
- **Registro, roteador e executor**: `codigo.executar` (risco `irreversivel`,
  parâmetros obrigatórios `linguagem` e `codigo`), origem `OrigemRota.codigo`
  no roteador, caso `OrigemRota.codigo` no `ExecutorFerramentas` que só fecha
  com recibo de sucesso quando o PC devolve saída ou término registrado.
- **Conversa**: “executa no sandbox: <código>” responde no aparelho; sem PC
  pareado mostra o modo restrito, com PC pareado mostra a saída real do PC.
- **Testes**: `tool/sandbox_codigo_test.dart` (puro) registrado em
  `tests/test_dart_core.py`; `tests/test_sandbox_pc.js` (Node, execução real
  de JavaScript em processo separado, prazo, teto, rota autenticada) em
  `npm run test:all`; `tests/test_fase_7.py` ganhou o bloco 7E.

### Limites do 7E

- **Não é contêiner**: o processo roda com os direitos do usuário do JARVIS no
  PC. O que existe é processo separado, ambiente mínimo, pasta temporária,
  prazo, teto de saída e encerramento — sem bloqueio de rede ou de sistema de
  arquivos do lado do PC. Código de terceiro desconhecido não é seguro.
- O Python no PC depende de `python3` instalado; sem ele o pedido falha com
  motivo, sem sucesso inventado. `JARVIS_PYTHON` troca o interpretador.
- `flutter analyze`, `flutter test`, widget tests e build Android não rodaram
  neste ambiente; a execução real celular → PC não foi medida.

## 7F — Memória: formato v2, FTS/BM25, fatos automáticos, sessão e busca híbrida

**Objetivo:** “memória: SQLite + FTS5 com migração do formato atual; extração
automática de fatos; resumo de sessão; resolução de conflito; busca híbrida
opcional”.

**Limite declarado antes de tudo:** o APK não tem driver SQLite e este projeto
não adiciona plugin que não possa ser verificado sem aparelho. Por isso o
índice invertido com BM25 vive em Dart puro — o mesmo trabalho que o FTS5 faz
na busca — e o esquema SQLite + FTS5 fica pronto em `esquemaSqliteFts5`, **não
executado** no aparelho. O que funciona de verdade está abaixo.

### O que entrou

- **`core/memoria_fts.dart`** (puro):
  - Formato v2 versionado (`formatoMemoriaV2 = 'jarvis-memoria-fts'`,
    `versaoFormatoMemoria = 2`) na chave `jarvis.memoria.v2`.
    `lerMemoriaArmazenada(v2:, v1:)` lê o v2 como fonte da verdade, migra o
    JSON antigo (`jarvis.memoria.v1`, lista de notas) preservando todos os
    campos e marca `migrouDaV1`; JSON quebrado, marca errada ou versão futura
    viram lista vazia com `corrompido: true`, sem inventar nem sobrescrever.
  - `tokensFts` (minúsculo, sem acento, só letras/números),
    `interpretarConsultaFts` (termos em E, prefixo `motor*`, frase
    `"estrela triângulo"`) e `IndiceFts` com escore **BM25** (k1 = 1,2,
    b = 0,75) e pesos por coluna (título 3, tags 2, texto 1, tema 0,5).
    Se o E não achar nada e houver mais de um termo, cai para OU e o motivo
    diz `busca parcial (nem todos os termos)`.
  - `buscarNotasFts` e `ResultadoFts`; motivo no formato do cofre (“título
    contém o termo (motor)”, “tag correspondente (eletrica)”, “texto contém
    o termo…”, “prefixo (eletr*)”, “frase "…"”).
  - **Busca híbrida opcional**: `buscarNotasHibridas(hibrida: false)` é só
    FTS (padrão); com `hibrida: true`, mistura 60% do escore lexical
    normalizado com 40% da similaridade de `memoria_busca.dart`, aceita nota
    sem palavra em comum só com similaridade ≥ 0,35 e diz
    `busca híbrida (FTS + similaridade)` no motivo. `contextoHibrido` monta o
    bloco de contexto com o mesmo orçamento de caracteres.
  - `esquemaSqliteFts5`: DDL SQLite com `PRAGMA user_version = 2`, tabela
    `memoria_notas`, tabela virtual `memoria_fts USING fts5(...)` com
    `tokenize='unicode61 remove_diacritics 2'` e gatilhos de inserção,
    remoção e atualização. **Não é executado** — o APK não tem driver SQLite.
- **`core/memoria_fatos.dart`** (puro): listas fechadas de regras para nome,
  cidade, aniversário, profissão, preferência e lembrete; extração só da
  mensagem da pessoa (frase com `?` é ignorada; curta demais também).
  `aplicarFatosExtraidos`: fato novo cria `fato-<chave>` (origem
  `fato-automatico`, extras `chave`/`valor`), mesmo valor é ignorado sem
  duplicar, valor diferente gera `ConflitoDeFato` e **preserva a versão
  anterior** em `fato-backup-…` com título “(versão anterior)”; o oficial
  mantém `criadaEm`. `avisoDeConflitoDeFatos` explica o que mudou.
- **`core/memoria_sessao.dart`** (puro): `resumoDeSessao` só cria nota com
  pelo menos 3 trocas e alguma palavra de assunto (assuntos mais repetidos,
  período, contagem e até 3 perguntas); id estável pelo primeiro/último
  horário; `precisaDeResumoSessao`/`trocasDepoisDoResumo` disparam um resumo
  novo a cada 4 trocas; `podarResumosDeSessao` mantém os 5 mais recentes sem
  tocar nas demais notas.
- **`services/memoria_store.dart`** (o cofre que as telas já usam):
  - lê v2, migra v1 na primeira escrita e grava sempre em
    `jarvis.memoria.v2` (o v1 fica intacto para voltar atrás);
  - `buscar` usa o índice FTS; `buscarFts` expõe prefixo/frase;
    `buscarHibrida`, `buscaHibridaAtiva` e `definirBuscaHibrida` guardam a
    escolha opcional em `jarvis.memoria.hibrida` (padrão: desligada);
    `contexto` usa `contextoHibrido` quando a preferência está ligada;
  - `aprenderDaConversa` extrai fatos e grava com backup de conflito;
    `guardarResumoDeSessao` resume e poda.
- **Tela — `services/memoria_page.dart`**: botão `memoria-busca-hibrida` no
  topo alterna a busca híbrida; ligada, os resultados usam o modo híbrido e
  o motivo mostra “busca híbrida (FTS + similaridade)”.
- **Conversa — `services/voice_conversation_page.dart`**: depois de guardar a
  troca, `aprenderDaConversa` aprende fatos da fala da pessoa (nunca da
  resposta da IA) e `guardarResumoDeSessao` grava o resumo quando há trocas
  novas suficientes. Falha em qualquer passo não apaga a troca nem derruba a
  conversa.
- **Testes**: `tool/memoria_fts_test.dart` e `tool/memoria_fatos_test.dart`
  (puros), registrados em `tests/test_dart_core.py`; `tests/test_fase_7.py`
  ganhou o bloco 7F.

### Limites do 7F

- **Sem SQLite no aparelho**: nada de `sqflite`/`sqlite3` foi adicionado; o
  banco real fica pendente de um driver verificável. O esquema SQLite+FTS5
  está escrito e preso por contrato, mas não roda.
- O índice é construído a cada busca a partir das notas guardadas: cabe no
  uso real do cofre (dezenas a centenas de notas) e não é servidor de busca
  para milhões de documentos.
- A “parte semântica” continua sendo o vetor de hash de `memoria_busca.dart`
  (sem embeddings neurais); o motivo sempre diz o modo usado.
- `flutter analyze`, `flutter test`, widget tests e build Android não rodaram
  neste ambiente; `memoria_store.dart` e `memoria_page.dart` não foram
  compilados pelo Flutter aqui.

## 7G — Acessibilidade orientada a objetivo e barra de PARAR

**Objetivo:** evoluir a automação de tela do 095/096 para servir a um objetivo
inteiro, com leitura, proposta, execução, verificação de resultado e uma barra
`PARAR` sempre visível; lista fechada de apps bloqueados e de campos de senha;
sem digitar, sem coordenadas, sem shell.

### O que entrou

- **`core/acessibilidade_objetivo.dart`** (puro), com cópias sob nomes
  equivalentes:
  - `appsBloqueadosNaAutomacao`/`appsProibidosAutomacao` (lista fechada: loja de
    apps, carteiras, bancos, pagamento); `appBloqueadoNaAutomacao`.
  - `campoDeSenha` reconhece campo de senha/PIN/CVV/token; constantes
    `naoDigita`, `naoDigitaEmCampoDeTexto`, `naoDigitaEmCampoDeSenha`.
  - `ObjetivoDeTela`, `PassoDeObjetivo` (apelido `PassoDeAutomacao`),
    `PlanoDeObjetivo`, `EstadoAutomacaoObjetivo` e `interpretarObjetivo` (pergunta
    não vira objetivo).
  - `BarraDeParada` (apelidos `BarraStop`, `BarraDeParadaObjetivo`) com
    `parar`, `limpar`, `parada`, `parado`, `rotulo = 'PARAR'`,
    `chave = 'barra-stop'`, `valueKey = 'barra-stop'`; atalhos
    `pararTudoNaTela`, `pararAutomacao`, `pararAutomacaoDeTela`,
    `paradaPedida`, `automacaoParada`.
  - `DecisaoDoObjetivo`, `ComandoDeAutomacao` e comandos `EsperarElemento`,
    `VoltarNaTela`, `IrParaHome`, `CapturarArvore`, `PararAutomacaoObjetivo`.
  - `resultadoApareceuNaTela` compara a impressão da tela antes e depois.
  - `AutomacaoObjetivo` com `interpretar`, `parar`, `limparParada` e
    `paradaPedida`.
  - Limites `limitePassosObjetivo = 12` e `limiteSegundosObjetivo = 120`;
    `escopoDaAutomacaoObjetivo` declara o que a automação não faz.
- **`services/acessibilidade_objetivo_service.dart`**: inicia objetivo, aciona a
  barra de parada e expõe `paradaPedida`.
- **`services/acessibilidade_objetivo_page.dart`**: campo de objetivo e botão
  `barra-stop` com rótulo `PARAR`, sempre visível.
- **Testes**: `tool/acessibilidade_objetivo_test.dart` (puro), registrado em
  `tests/test_dart_core.py`.
- **Docs**: esta seção, relatório `2026-12-24_fase-7g.md`.

### Limites do 7G

- A execução real no Android (ler, tocar, rolar, esperar, voltar, home,
  capturar árvore) continua vindo do serviço nativo do 095; o núcleo puro só
  decide e verifica. Sem aparelho, nada foi executado.
- Sem Flutter/Android SDK: `flutter analyze`, `flutter test` e build não
  rodaram; a página e o serviço não foram compilados pelo Flutter aqui.
- A barra de PARAR é controle de software: ela não mata o processo nativo do
  Android por conta própria; o serviço precisa consultar `paradaPedida`.

## 7H — Canais remotos (Telegram) e MCP

**Objetivo:** levar o mesmo cérebro e as mesmas ferramentas para fora do
aparelho (canais remotos, começando pelo Telegram) e permitir extensão por
servidores MCP, com registro declarativo e protocolo JSON-RPC.

### O que entrou

- **`core/canais_remotos.dart`** (puro), com cópias sob nomes equivalentes:
  - canais suportados fechados (`telegram`, `whatsapp`, `email`, `sms`) e
    `canalSuportado`;
  - `MensagemDeCanal` com roundtrip JSON e `paraJsonl`/`deJsonl`;
  - `ConfiguracaoCanal`/`ConfiguracaoTelegram`, com `remetentePermitido` e
    `paraMapaSeguro` (nunca expõe o segredo);
  - `CanalRemoto` (interface), `HistoricoCompartilhado` idempotente por id e
    tolerante a linha quebrada;
  - `pedidoDeCanalRemoto`, `mensagemDeCanal`, limites `limiteAnexosCanal = 5`
    e `limiteCaracteresCanal = 4000`.
- **`core/mcp.dart`** (puro), com cópias sob nomes equivalentes:
  - protocolo JSON-RPC 2.0: `PedidoMcp`, `RespostaMcp`, `ErroMcp` com
    `deJson`/`paraJson`;
  - `FerramentaMcp`, `RecursoMcp`, `PromptMcp`;
  - `ServidorMcp`, `RegistroMcp` com servidores e ferramentas sem duplicata;
  - métodos `tools/list`, `tools/call`, `resources/*`, `prompts/*`;
  - `comandoMcpPermitido` (lista fechada: node, npx, python, python3),
    `pedidoDeMcp`, limites `limiteServidoresMcp = 20` e
    `limiteFerramentasMcp = 100`.
- **`core/canais_e_mcp.dart`**: reexporta os dois núcleos (com cópias).
- **`services/canais_remotos_service.dart`** e **`services/mcp_service.dart`**:
  envio/recebimento e registro/chamada por nome.
- **Testes**: `tool/canais_remotos_test.dart` e `tool/mcp_test.dart` (puros),
  registrados em `tests/test_dart_core.py`.
- **Docs**: esta seção e relatório `2026-12-24_fase-7h.md`.

### Limites do 7H

- Sem rede real, sem conta Telegram e sem servidor MCP verificado neste
  ambiente: a rede e o transporte ficam no serviço e não foram executados.
- Sem Flutter/Android SDK: `flutter analyze`, `flutter test` e build não
  rodaram.
- O registro MCP é declarativo; executar servidor local exige comando da lista
  fechada e revisão de segurança (sem shell livre).

### O que ficou para os próximos blocos

- Fase 7 encerrada após este bloco; a versão e o CHANGELOG só sobem no
  fechamento da Fase 7.

### Limites declarados

- O roteador ainda não substitui a ordem inteira de `_enviar` na tela: as
  rotas de tela, app, palco, apelido, ficha e mídia continuam sendo executadas
  pelos serviços atuais; o contrato do 7A cobra o roteador único, o registro e
  os recibos no caminho fechado por `_concluirLocal` e nas Fases 4/5.
- `flutter analyze`, `flutter test`, widget tests e build Android não rodaram
  neste ambiente (sem Flutter/Android SDK).

## 4.4.1 — atualização de versão

**Versão 4.4.1**, `versionCode 404001` — mesmo pacote (`com.jarvis.nova`),
versionCode maior que o 403000 da 4.3.0.

- Atualização de versão para 4.4.1.

## 4.3.0 — paridade Dart/JS e revisão final

**Versão 4.3.0**, `versionCode 403000` — mesmo pacote (`com.jarvis.nova`),
versionCode maior que o 402000 da 4.2.0.

- Portagem para Dart (parte pura) dos módulos dependentes de ambiente: plataforma, capacidades, aprendizado, avaliação, visão de contexto, voz no PC, elétrica, CAD no PC, controle, projeto CAD, núcleo (core), CAD (parse, validação, malha 3D, netlist, análise), identidade (validação, idade, consentimento, preparar, CRUD) e paletas do Órbita.
- Armazenamento local e criptografia injetados como parâmetros (IO injetável).
- Testes automáticos individuais e registro na suíte `tests/test_dart_core.py`.
- Suíte completa (`npm run test:all`) passando (EXIT 0); `flutter analyze` sem erros.
- Nada commitado nem enviado.

## 4.2.0 — melhorias do estudo, roteiro e voz

**Versão 4.2.0**, `versionCode 402000` — mesmo pacote (`com.jarvis.nova`),
versionCode maior que o 307000 da 3.7.0.

### O que entrou

- Rodízio de chaves por provedor com descanso automático e mensagem honesta.
- Comandos compostos por voz e máquina de estado do microfone.
- Segurança de ferramentas: URL sem acesso a metadados, limite de chamadas da IA e guarda de laço em planos.
- Desfazer por voz, sugestões de memória revisáveis e detector de palma.
- Checksum do pacote KWS.

## 3.7.0 — Fase 6: administração ampliada e ecossistema (pastas, lote, PC, cenas, plugins, modelo local)

**Versão 3.7.0**, `versionCode 307000` — recurso (sobe o segundo número);
maior que o 306000 da 3.6.0, então a instalação por cima continua aceita.
Mesmo pacote (`com.jarvis.nova`).

### O que entrou

- **Arquivos e notas**: `core/administracao.dart` aceita só pastas autorizadas,
  recusa caminho que escapa com `..`, pesquisa notas pelo que foi liberado,
  resume sem inventar e sugere organização sem mover nada sozinho.
- **Agenda e e-mail em lote**: respostas em lote com revisão item a item;
  pendência não revisada segura o lote e nada é enviado sem o “sim”.
- **PC conectado**: transferência de tarefa assinada com HMAC-SHA256 e prazo
  curto, conferida no PC com o segredo do pareamento; assinatura adulterada ou
  expirada é recusada.
- **Casa e rotinas**: cenas com ações declaradas só executam com `confirmado: true`.
- **Plugins e habilidades**: registro declarativo, escopos permitidos, ativação
  e limite de itens; nenhum código entra no app.
- **Modelo local opcional**: escolha honesta entre modelo local disponível e
  nuvem gratuita; sem nenhum dos dois, avisa que não há motor.
- **Ligação ao app**: tela de administração ampliada (pastas autorizadas, lote
  com revisão, cenas, plugins e política de modelo local) e tela de planos com
  retomar, acessadas pela tela Tarefas; contratos 168 e 169.
- **Regra de ouro**: comprar, pagar, transferir dinheiro, assinar contrato e
  gravar áudio contínuo para a nuvem ficam bloqueados; enviar, apagar, cancelar e
  remarcar exigem confirmação explícita.
- **Testes**: teste Dart puro `tool/administracao_test.dart` e contratos
  `tests/test_bloco_168.py` e `tests/test_bloco_169.py` no `test:all`.
- **Preservado**: pesquisa com fontes, reserva de provedores, mudo persistente,
  ilha dinâmica, glitches do ULTRON, voz externa e neural offline, backup e restauração.

### Limites

- **Compilação Android real**: nada foi compilado nem testado em aparelho físico
  neste bloco. Os testes Flutter novos não rodaram neste ambiente por falta do
  SDK do Flutter; `dart analyze` e os contratos passaram.

## 3.6.0 — Fase 5: proatividade e voz natural (briefing, triagem, respostas curtas, estilo)

**Versão 3.6.0**, `versionCode 306000` — recurso (sobe o segundo número);
maior que o 305000 da 3.5.0, então a instalação por cima continua aceita.
Mesmo pacote (`com.jarvis.nova`).

### O que entrou

- **Proatividade**: `core/proatividade.dart` monta um briefing diário editável
  com agenda, e-mails que pedem ação, lembretes e tempo; omite o que faltar e
  nunca inventa dados.
- **Triagem de notificações**: separa o que é importante do ruído e informa que
  nada foi apagado; silenciar só acontece quando a pessoa pedir.
- **Respostas por tamanho**: texto curto para a voz e detalhado para a tela.
- **Estilo reversível**: tamanho, formalidade e tom aprendidos por correção
  explícita, visíveis e reversíveis.
- **Ligação ao app**: briefing e triagem entram pela conversa (voz e tela) com
  `ProatividadeStore`; contrato 167 e testes.
- **Preservado**: pesquisa com fontes, reserva de provedores, mudo persistente,
  ilha dinâmica, glitches do ULTRON, voz externa e neural offline, backup e restauração.

### Limites

- **Compilação Android real**: nada foi compilado nem testado em aparelho físico
  neste bloco. Os testes Flutter novos não rodaram neste ambiente por falta do
  SDK do Flutter; `dart analyze` e os contratos passaram.

## 3.5.0 — Fase 4: agente persistente e rotinas (planos que sobrevivem, retomar, parar tudo)

**Versão 3.5.0**, `versionCode 305000` — recurso (sobe o segundo número);
maior que o 304000 da 3.4.0, então a instalação por cima continua aceita.
Mesmo pacote (`com.jarvis.nova`).

### O que entrou

- **Planos persistentes**: `core/agente_persistente.dart` guarda planos de várias
  etapas no aparelho; fechar e abrir o app ou reiniciar o celular não perde o
  ponto onde parou.
- **Estados claros**: pendente, em andamento, aguardando resposta, concluída e
  bloqueada; quando falta permissão ou dado, o plano para e explica o que precisa.
- **Rotinas e retentativa**: repetição com acompanhamento, retentativa com limite
  e registro, notificação só quando há resultado, bloqueio ou decisão.
- **Ligação ao app**: tela de tarefas persistentes com novo plano, iniciar,
  concluir passo, travar, tentar de novo, retomar e parar tudo; contrato 166 e testes.
- **Preservado**: pesquisa com fontes, reserva de provedores, mudo persistente,
  ilha dinâmica, glitches do ULTRON, voz externa e neural offline, backup e restauração.

### Limites

- **Compilação Android real**: nada foi compilado nem testado em aparelho físico
  neste bloco. Os testes Flutter novos não rodaram neste ambiente por falta do
  SDK do Flutter; `dart analyze` e os contratos passaram.

## 3.4.0 — Fase 3: e-mail e agenda com aprovação (Gmail, Calendar, rascunhos e anexos)

**Versão 3.4.0**, `versionCode 304000` — recurso (sobe o segundo número);
maior que o 303000 da 3.3.0, então a instalação por cima continua aceita.
Mesmo pacote (`com.jarvis.nova`).

### O que entrou

- **Conta Google opcional**: OAuth 2.0 gratuito pelo fluxo de dispositivo, sem
  servidor e sem segredo de cliente, com escopos mínimos (ler e-mails, criar
  rascunhos e gerenciar eventos). O JARVIS nunca chama o envio do Gmail.
- **Cofre de tokens**: os tokens ficam no cofre seguro do aparelho, fora das
  preferências e do backup; revogar a conexão apaga os tokens locais.
- **Agenda local e Google Calendar**: consultar, criar, remarcar e cancelar
  eventos, com resumo antes de salvar e registro de cada ação (lida, preparada,
  confirmada, executada e cancelada). Nada muda sem o “sim”.
- **Rascunhos e anexos**: “responda ao João dizendo que…” monta assunto e corpo;
  o rascunho inclui anexo de documento local (até 3 MB, MIME `multipart/mixed`)
  e só abre no app de e-mail depois da confirmação. O JARVIS não envia sozinho.
- **Sugestão de resposta**: resumo de e-mails importantes do dia com sugestão
  local simples e honesta; a IA pode ajudar em até 3 e-mails e, sem provedor,
  a sugestão local entra no lugar.
- **Ligação ao app**: telas de Agenda e Documentos, seção de anexo no rascunho,
  ponte Android `comporEmail` e contratos 162 a 165 no `test:all`.
- **Preservado**: pesquisa com fontes, reserva de provedores, mudo persistente,
  ilha dinâmica, glitches do ULTRON, voz externa e neural offline, backup e restauração.

### Limites

- **Compilação Android real**: nada foi compilado nem testado em aparelho físico
  neste bloco. Os testes Flutter novos não rodaram neste ambiente por falta do
  SDK do Flutter; `dart analyze` e os contratos passaram.

## 3.3.0 — Fase 2: documentos e pesquisa profunda (PDF, DOCX, XLSX, CSV, TXT e fontes)

**Versão 3.3.0**, `versionCode 303000` — recurso (sobe o segundo número);
maior que o 302000 da 3.2.0, então a instalação por cima continua aceita.
Mesmo pacote (`com.jarvis.nova`).

### O que entrou

- **Leitura de documentos**: o extrator local lê PDF, DOCX, XLSX, CSV e TXT no
  aparelho, com limite de tamanho e de caracteres, trechos citáveis (página, aba
  ou bloco) e planilha sem inventar linhas; PDF com senha é recusado com aviso.
- **Pesquisa profunda**: pesquisa na web com fontes clicáveis e reserva entre
  provedores; quando o site bloqueia ou o conteúdo depende de JavaScript, o
  JARVIS diz o motivo em vez de inventar.
- **Cache e cópia local**: cache de documentos com botão de apagar e limite; o
  documento importado guarda uma cópia local do original (até 3 MB para anexo).
- **Conversa com citações**: a conversa reconhece o pedido, responde com trechos
  citados e mostra a citação clicável que abre o documento.
- **Android e backup**: seletor de documentos, recebimento por compartilhamento e
  seção própria de documentos no backup e na restauração.
- **Ligação ao app**: tela Documentos, seção de documentos no backup e contrato
  161 no `test:all`.
- **Preservado**: pesquisa com fontes, reserva de provedores, mudo persistente,
  ilha dinâmica, glitches do ULTRON, voz externa e neural offline, backup e restauração.

### Limites

- **Compilação Android real**: nada foi compilado nem testado em aparelho físico
  neste bloco. Os testes Flutter novos não rodaram neste ambiente por falta do
  SDK do Flutter; `dart analyze` e os contratos passaram.

## 3.2.0 — Fase 1: memória viva local (cinco tipos, captura explícita e backup)

**Versão 3.2.0**, `versionCode 302000` — recurso (sobe o segundo número);
maior que o 301000 da 3.1.0, então a instalação por cima continua aceita.
Mesmo pacote (`com.jarvis.nova`).

### O que entrou

- **Memória viva**: `core/memoria.dart` guarda itens locais em cinco tipos
  (preferência, pessoa, projeto, compromisso e fato), mantém o tema legado e
  converte notas antigas para o formato novo.
- **Captura explícita**: “lembre que…”, “guarde que…” e “anote que…” só gravam
  quando o pedido é claro; conversa comum não vira memória.
- **Tela Memória**: ver, filtrar por tipo, editar, apagar e exportar; o
  armazenamento local preserva o tipo em JSON e Markdown.
- **Busca local**: busca por palavras e sinônimos, sem serviço pago; o que a
  pessoa corrige ou apaga deixa de ser usado na hora.
- **Backup**: seção própria de memória, com contagem, resumo e restauração
  conferida, sem entrar na lista fechada de preferências.
- **Ligação ao app**: tela Memória, seção de memória no backup e contrato 160 no
  `test:all`.
- **Preservado**: pesquisa com fontes, reserva de provedores, mudo persistente,
  ilha dinâmica, glitches do ULTRON, voz externa e neural offline, backup e restauração.

### Limites

- **Compilação Android real**: nada foi compilado nem testado em aparelho físico
  neste bloco. Os testes Flutter novos não rodaram neste ambiente por falta do
  SDK do Flutter; `dart analyze` e os contratos passaram.

## 3.1.0 — Pesquisa na internet, reserva de provedores e mudo persistente na ilha

**Versão 3.1.0**, `versionCode 301000` — recurso (sobe o segundo número);
maior que o 300005 da 3.0.5, então a instalação por cima continua aceita.
Mesmo pacote (`com.jarvis.nova`).

### O que entrou

- **Pesquisa na internet**: o JARVIS pesquisa de verdade na web, lê os resultados
  e responde com fontes clicáveis na conversa, pela voz e pelo agente de trabalho.
- **Reserva de provedores**: se o provedor preferido falhar, faltar cota ou recusar
  a chave, o JARVIS tenta os outros provedores gratuitos configurados na ordem de
  prioridade, em pesquisa, agente de trabalho, Hermes, programação, resumo tático e
  voz em segundo plano. Sem nenhum provedor funcionando, a mensagem explica o motivo.
- **Mudo persistente do microfone**: depois de mutar, o JARVIS só volta a ouvir
  quando você desmutar. O mudo fica gravado no aparelho, bloqueia o serviço de
  escuta, os eventos de voz e o vigia, e sobrevive a fechar e abrir o app.
- **Ilha dinâmica**: nova ação rápida **Microfone**, com rótulo **MUDO** ou
  **DESMUTAR** e ícone riscado quando mudo; a página da ilha tem o interruptor
  **Microfone (mudo / desmute)**.
- **Preservado**: palavra de ativação do ULTRON, ilha dinâmica com borda azul,
  glitches do ULTRON, terminal de reparo, calibração, teto de 16 frases, raios na
  ativação, volume da voz, backup/restauração, voz externa e voz neural offline (modelos Cadu e Faber por download).

### Limites

- **Compilação Android real**: o APK 3.1.0 foi compilado e publicado no Release
  `android-v3.1.0` pela esteira da tag `v3.1.0` (execução 50723754280, commit e83f083;
  SHA-256 `ce9f58c0b6d1cd0a52fe14c0371749daeb27f162228ff6e6666ed3d6efbdef78`, 121265910 bytes). Nada foi testado em aparelho
  físico: pesquisa, reserva entre provedores e mudo pela ilha só podem ser
  conferidos num aparelho. A voz do ID é um clone na nuvem: não existe offline.

## 3.0.5 — Voz externa primeiro e vozes neurais offline para JARVIS e ULTRON

**Versão 3.0.5**, `versionCode 300005` — correção (sobe o terceiro número);
maior que o 300004 da 3.0.4, então a instalação por cima continua aceita.
Mesmo pacote (`com.jarvis.nova`).

### O que entrou

- **Voz externa primeiro**: a voz do Fish Audio nasce ligada e com “Sempre externa”
  ligado por padrão. Rede móvel e bateria baixa não trocam mais a voz da nuvem
  pela do celular; a voz do Android só entra quando a externa falha de verdade.
- **Voz neural offline por download**: nova seção em Voz externa baixa uma vez os
  modelos Cadu e Faber (VITS/Piper, português do Brasil, CC0, ~64 MB cada, dos
  pacotes oficiais do sherpa-onnx). O modelo fica no aparelho e fala qualquer texto
  sem internet, sem chave e sem cota. O JARVIS e o ULTRON podem usar a mesma voz ou
  cada um a sua; o ULTRON fala mais grave e mais devagar. Ordem da fala: externa,
  neural offline, voz do Android.
- **Segundo plano**: com o app fechado, a voz neural também é tentada antes da voz
  do Android depois que a voz externa falha.
- **Preservado**: ilha dinâmica com borda azul, glitches do ULTRON, terminal de
  reparo (terminal de reparo), palavra de ativação do ULTRON, calibração, teto de
  16 frases, raios na ativação, volume da voz e backup/restauração.

### Limites

- **Compilação Android real**: o APK 3.0.5 foi compilado e publicado no Release `android-v3.0.5` pela esteira da tag `v3.0.5`
  (execução 50704813149, commit 4d44fac; SHA-256
  `ce7aa8012fb5926e959b499f335f0376f350297638f3453f264ea79f1ba871f3`, 121134634 bytes). Nada foi testado em aparelho físico:
  download, síntese neural e taxa de acerto da palavra de ativação só podem ser
  conferidos num aparelho. A voz do ID é um clone na nuvem: não existe offline;
  sem rede falam as frases previstas e a voz neural baixada.

## 3.0.4 — Palavra de ativação do ULTRON corrigida e terminais ajustados

**Versão 3.0.4**, `versionCode 300004` — correção (sobe o terceiro número);
maior que o 300003 da 3.0.3, então a instalação por cima continua aceita.
Mesmo pacote (`com.jarvis.nova`).

### O que entrou

- **Palavra de ativação do ULTRON**: os tokens das frases do ULTRON estavam
  separados de um jeito que o tokenizador BPE do modelo não gera (`T R O N` em
  vez de `T RO N`, por exemplo). Agora as frases de fábrica saem exatamente do
  tokenizador do modelo, e o detector aceita 16 caminhos ativos em vez de 8.
  O controlador também guarda o pedido de reaplicar a hotword quando outra
  operação está em curso, para a troca de persona não ser descartada.
- **Terminais da recuperação**: o primeiro chamado por “JARVIS” no modo ULTRON
  abre 2 terminais, o segundo abre 3 e o terceiro abre os 4 e recupera o
  controle. Os painéis respeitam a barra de status e a barra de navegação,
  dividem a largura da tela e não se sobrepõem; o terminal da ativação fica no
  painel inferior para os raios entre os dois núcleos continuarem visíveis.
- **JARVIS só recupera no modo ULTRON**: no modo JARVIS, o nome dele continua
  sendo o do assistente e não abre terminais.
- **Preservado**: ilha dinâmica em qualquer borda com borda azul e ações
  rápidas, glitches do ULTRON, terminal de reparo, calibração, teto de 16
  frases, raios na ativação, troca de persona pelo núcleo flutuante, volume da
  voz e backup/restauração.

### Limites

- **Compilação Android real**: o APK 3.0.4 foi compilado e publicado no
  Release `android-v3.0.4` pela esteira da tag `v3.0.4` (SHA-256
  `76e511e51c1088145be62760f3cbf67e9ebd5b8e250c500ad87e26a0c928a180`, 120912484 bytes). Nada foi testado em aparelho
  físico; a taxa de acerto da palavra de ativação só pode ser
  conferida num aparelho. A voz do ID é um clone na nuvem: não existe offline.

## 3.0.3 — Ilha dinâmica corrigida

**Versão 3.0.3**, `versionCode 300003` — correção (sobe o terceiro número);
maior que o 300002 da 3.0.2, então a instalação por cima continua aceita.
Mesmo pacote (`com.jarvis.nova`).

### O que entrou

- **Ilha dinâmica**: notificações e música voltam a aparecer; serviço em
  primeiro plano mantém a ilha com o app fechado; mais animações e visual
  alinhado ao app; aviso quando o acesso a notificações não está autorizado.
- **Erros corrigidos**: irritação do ULTRON presa, `@override` duplicado,
  parâmetro inútil em `_desenharUltronERaios`, gerador de manifesto.
- Preserva palavra de ativação, calibração, 16 frases, borda azul, glitch e terminal de reparo.

## 3.0.2 — Palavra de ativação do ULTRON sem cair nas frases do JARVIS

**Versão 3.0.2**, `versionCode 300002` — correção (sobe o terceiro número);
maior que o 300001 da 3.0.1, então a instalação por cima continua aceita.
Mesmo pacote (`com.jarvis.nova`).

### O que entrou

- **Palavra de ativação do ULTRON**: quando a chave de frases do ULTRON
  estava vazia (por exemplo, ao trocar de persona pelo núcleo flutuante ou
  antes de abrir a tela de palavras do ULTRON), o serviço Android caía nas
  frases do JARVIS, que já estão sempre gravadas. As frases de fábrica do
  ULTRON existiam, mas nunca eram usadas. Agora cada persona usa só as
  próprias frases: JARVIS vazio usa o conjunto empacotado no APK e ULTRON
  vazio usa as frases de fábrica do ULTRON. O JARVIS também deixou de herdar
  as frases do ULTRON.
- **Pronúncias do ULTRON**: entram “Autron” e “Outron” (sem o L, como se fala
  no Brasil), “Ei Autron” e “Olá Autron”, ligadas de fábrica. O ULTRON passa a
  ter 12 frases de fábrica (o teto continua 16). Quem já usava a lista antiga
  recebe as frases novas ao abrir o app, sem perder as escolhas que fez.
- **Preservado**: ilha dinâmica em qualquer borda com ações rápidas, glitches
  vermelhos, terminal de reparo, ULTRON irritado com menções ao JARVIS, raios
  na ativação, borda azul no JARVIS, calibração da palavra de ativação, teto de
  16 frases e o volume da voz corrigido na 3.0.1.

### Limites

- O APK 3.0.2 foi compilado e publicado no Release `android-v3.0.2` pela
  esteira da tag `v3.0.2` (execução 50482466469, commit cee0350): SHA-256
  `92b8ff05891b39ed87a751f77efd010ab98e06b01a8bc271e33c6d7ef980de8c`, 120912328 bytes. Nada foi testado em
  aparelho físico: a taxa de acerto das palavras de ativação só pode ser
  conferida num aparelho. A voz do ID é um clone na nuvem: não existe offline.

## 3.0.1 — Correção da palavra de ativação e do volume da voz

**Versão 3.0.1**, `versionCode 300001` — correção (sobe o terceiro número);
maior que o 300000 da 3.0.0, então a instalação por cima continua aceita.
Mesmo pacote (`com.jarvis.nova`).

### O que entrou

- **Palavra de ativação do ULTRON**: a troca de persona pelo núcleo flutuante
  agora religa o detector com as frases do ULTRON, e o serviço Android usa as
  frases de fábrica do ULTRON quando a chave dele ainda está vazia (antes caía
  nas frases do JARVIS). Linhas antigas com token inválido são regravadas pelo
  app.
- **Palavras de ativação do ULTRON e do JARVIS**: novas pronúncias para o
  ULTRON (“Aultron”, “Oultron” e “Ei Aultron”, ligadas de fábrica) e para o
  JARVIS (“Jarvis” com V e I separados, desligada de fábrica); o limiar fica um
  pouco mais aberto na mesma sensibilidade e o ganho de fala fraca sobe para
  2x–4x.
- **Volume quando o app fala**: a voz não abaixa mais o volume do canal de
  mídia (o que abaixava a própria fala e podia deixar a música baixa); fica só
  o foco de áudio, com o Android abaixando e devolvendo os outros players.
- **Preservado da 3.0.0**: ilha dinâmica com a borda azul, glitches vermelhos,
  terminal de reparo, calibração da palavra de ativação e o teto de 16 frases.

### Limites

- O APK 3.0.1 foi compilado e publicado no Release `android-v3.0.1` pela
  esteira da tag `v3.0.1` (execução 50477162182, commit 9e3a361): SHA-256
  `9bad88fefc23e5140d915a493248d4c7212dac97b01033d4211fa524ed659309`,
  120912324 bytes. Nada foi testado em aparelho físico; a taxa de acerto das
  palavras de ativação e o volume da fala só podem ser conferidos num
  aparelho. A voz do ID é um clone na nuvem: não existe offline.

## 3.0.0 — Ilha dinâmica do JARVIS e ULTRON pela voz

**Versão 3.0.0**, `versionCode 300000` — mudança grande (mais de uma função nova);
maior que o 240000 da 2.4.0, então a instalação por cima continua aceita pelo
Android. Mesmo pacote (`com.jarvis.nova`).

### O que entrou

- **Ilha dinâmica (`JarvisIlha.kt`)**: pílula nativa no topo da tela, por cima dos
  outros apps, com o visual do JARVIS — fundo escuro, borda azul com brilho
  (vermelha no modo ULTRON). Recolhida mostra relógio, música, voz ou o nome; um
  toque abre; deslizar troca de página. Páginas: música (título, artista e
  controles de anterior, tocar/pausar e próxima pela sessão de mídia), última
  notificação recebida (app, título e texto; o toque abre o app de origem pelo
  `PendingIntent`) e relógio com data. A notificação chega pelo
  `JarvisNotificacaoListener`; o estado da voz vem do mesmo aviso do HUD.
- **Personalização com 17 opções** (`core/ilha.dart`, `services/ilha_service.dart`
  e tela `Ilha dinâmica`, aberta pelo Núcleo flutuante): posição, largura, altura
  recolhida, altura aberta, raio dos cantos, opacidade do fundo, espessura e
  brilho da borda, tempo para recolher sozinha, mostrar relógio, mostrar música,
  mostrar notificações, mostrar voz, animações, pulsar com música, abrir com um
  toque e seguir a cor da persona. Tem botões de teste (Glitch 1, Glitch 2,
  Reparo) e Restaurar padrão.
- **ULTRON pela voz (`core/sequencia_ultron.dart` e `services/ultron_cena.dart`)**:
  dizer “a era de ULTRON comece” (ou “comece a era de ULTRON”) ativa o modo
  ULTRON na hora. Dizer só “ULTRON” conta uma menção: na primeira e na segunda
  aparecem glitches vermelhos na conversa e na ilha, com o ULTRON avançando
  (“ULTRON”, “ULTRON DOMINANDO”); na terceira o modo é ativado pela mesma cena
  da gaveta. Se o usuário falar só 1 ou 2 vezes e parar (12 segundos) ou disser
  outra coisa, o JARVIS abre um terminal de reparo que isola os glitches e a
  invasão, restaura os protocolos e volta ao normal.
- **Contrato e testes**: `ilha_test.dart`, `sequencia_ultron_test.dart`,
  `ilha_paridade_test.dart` e `tests/test_bloco_154.py`.

### Limites

- **Compilação Android real**: nenhum APK 3.0.0 foi compilado nem publicado até
  agora — a esteira só roda com a tag autorizada pelo dono. Nada desta versão
  foi testado em aparelho físico; a ilha, os controles de mídia e a leitura de
  notificações só podem ser conferidos de verdade num aparelho. O que existe é
  análise, testes e contratos rodando em máquina de desenvolvimento.
- A voz do ID é um clone na nuvem: **não existe offline**. Só as 12 frases
  previstas tocam sem internet; o resto precisa de rede ou da voz do Android.
- Preservado da 2.4.0: a palavra de ativação do ULTRON, a calibração, o teto de
  16 frases, o HUD com 13 ações, as ações reais e o ADENDO A–G (incluindo a
  ficção com recuo em assunto sensível e o SHA-256 do OTA).

## 2.4.0 — ULTRON completo, HUD personalizável, ações reais e ADENDO A–G

**Versão 2.4.0**, `versionCode 240000` — maior que o 230002 da 2.3.2, então a
instalação por cima continua aceita pelo Android. Mesmo pacote
(`com.jarvis.nova`).

### O que entrou

- **ULTRON (Etapa 1)**: filosofia de ficção mais próxima do filme, mantendo o
  recuo obrigatório em assunto sensível; terceira chave Fish Audio e campo de
  ID de voz do ULTRON; palavra de ativação própria do ULTRON (mais variantes);
  animação de retorno ULTRON → JARVIS e destruição do núcleo do JARVIS na
  ativação do ULTRON.
- **HUD personalizável (Etapa 2)**: 13 ações (inclui lanterna), posição,
  escala, opacidade, hora, animações, escolha dos botões, arraste salvo e
  estado de voz no HUD nativo; configuração na tela Núcleo.
- **Ações reais com retorno honesto (Etapa 3)**: ligar com permissão de
  telefone e de contatos pedida em contexto; mensagem sem toque toca em
  Enviar mesmo com Autopilot em “Perguntar” quando o pedido é direto, e só
  marca sucesso com envio confirmado; WhatsApp/Gmail avisam quando falta
  contato; SMS usa a conversa pronta com toque assistido (sem `SEND_SMS`);
  pausar/continuar música confirmam a sessão de mídia antes de responder.
- **ADENDO A — permissões**: mapa de permissões em `docs/PERMISSOES-ANDROID.md`
  com finalidade e teste de negação; explicação antes do diálogo do sistema;
  `minSdk 26`, `targetSdk` vigente e `foregroundServiceType` documentados.
- **ADENDO B — OTA**: antes de instalar, o APK precisa do mesmo certificado de
  assinatura do app instalado e de `versionCode` maior; SHA-256 continua
  obrigatório. Travas em `JarvisAtualizacao.kt`, regra pura em
  `validacao_atualizacao.dart` e testes de hash, assinatura e versão.
- **ADENDO C — Electron e web**: `no-sandbox` removido (sandbox sempre ligado),
  `preload.js` valida nome e argumentos, `shell.openExternal` só aceita
  `https/http/mailto/tel`, CSP com `object-src 'none'`, `base-uri 'none'` e
  `frame-ancestors 'none'`, zoom do navegador liberado no viewport.
- **ADENDO D — LGPD**: `docs/POLITICA-PRIVACIDADE.md` e `docs/MAPA-DE-DADOS.md`;
  botão “Apagar todos os dados” na tela de Backup (`BackupService.apagarTudo`)
  limpa preferências, fichas, cofre e backups locais; exportação cifrada já
  existente documentada.
- **ADENDO E — qualidade**: testes de comportamento para validação de OTA,
  limite de força bruta do pareamento e apagamento total; checklist de QA
  físico em `docs/QA-APARELHO-FISICO.md`; contrato novo
  `tests/test_atualizacao_ota_extra.py` na esteira.
- **ADENDO F — pareamento**: limite de 10 falhas por IP em 10 minutos com
  bloqueio de 15 minutos (`ControleDeForcaBruta`), auditoria local sem token
  (`PareamentoService.auditoria`), revogação por `/jarvis/esquecer` mantida.
- **ADENDO G — governança e acessibilidade**: `SECURITY.md`,
  `docs/POLITICA-VERSIONAMENTO-RELEASE.md` e
  `docs/ACESSIBILIDADE-2.4.0.md`; `LICENSE` segue pendente de definição.
- **Mantido da 2.3.2**: calibração honesta sem detector e teto de 16 frases
  igual no Dart e no Kotlin, com a palavra de ativação seguindo a persona.

### Limites

- **Compilação Android real**: nenhum APK 2.4.0 foi compilado nem publicado até
  agora — a esteira só roda com a tag autorizada pelo dono. Nada foi testado em
  aparelho físico; o que existe é análise, testes e contratos em máquina de
  desenvolvimento.
- A voz do ID é um clone na nuvem: **não existe offline**. Só as 12 frases
  previstas tocam sem internet; o resto precisa de rede ou da voz do Android.
- `npm audit` e `integration_test` em aparelho não rodaram neste ambiente.

## 2.3.2 — correções

### O que mudou

- **Palavra de ativação do ULTRON**: as frases do ULTRON usavam o token
  inexistente `▁UL` no modelo e o serviço Android sempre lia as frases do
  JARVIS. Agora os tokens são válidos (`▁ UL T R O N`), o serviço escolhe a
  chave pela persona gravada (`jarvis.hotword.linhas.ultron`) e a troca de
  persona grava as linhas e religa o detector. A tela "Voz e palavra de
  ativação" mostra a lista da persona ativa e traduz o nome ouvido ("Ultron",
  "Ei Ultron").
- **Calibração honesta**: "Calibrar falando" não começa mais quando o detector
  está indisponível ou não iniciou; mostra o motivo real em vez de mandar
  subir a sensibilidade. A palavra pedida segue a persona ("Jarvis" ou
  "Ultron").
- **Motor**: o teto de frases ficou igual em Dart e Java (16, era 12 no
  caminho antigo) e, quando a seleção chega vazia ou sem linha válida, o motor
  devolve o `keywords.txt` dos assets em vez de guardar a seleção anterior.
- **Diagnóstico**: uma falha do detector não zera mais a sensibilidade, o
  limiar e a contagem de frases na tela.

### Limites

- APK 2.3.2 compilado e publicado no Release `android-v2.3.2`
  (SHA-256 `4014850684a37c89f5db7eae661eb7ae6c3cb96c6264e496889543a68d75f8fa`); nada foi testado em aparelho físico.

## 2.3.1 — duas chaves Fish Audio na voz externa

### O que mudou

- **Rodízio e failover de chaves**: a voz externa passa a usar duas chaves do
  Fish Audio (`FISHAUDIO_API_KEY_1` e `FISHAUDIO_API_KEY_2`, passadas por
  `--dart-define`; no desktop/CI valem as do ambiente, sem credencial no
  repositório). A chave que começa cada resposta alterna para poupar cota; em
  401/402/403/429 ou falha de conexão o app tenta a outra antes de desistir; o
  422 continua sem gastar a segunda chave, porque o problema é o pedido.
- Sem chave no build, vale a chave guardada no cofre do aparelho, como antes.

### Limites

- APK 2.3.1 compilado e publicado no Release `android-v2.3.1`
  (SHA-256 `98ed0fead1715cbb3321a585ca69f285c971b9d2e7b0ad99f2a900025b3897b1`);
  nada foi testado em aparelho físico.

## 2.3.0 — modo ULTRON, voz externa confiável e frases offline

### O que mudou

- **Modo ULTRON (persona)**: o app passa a ter duas personas de verdade. JARVIS
  é o padrão; o ULTRON é um personagem de ficção declarada, com pensamento
  próprio, ironia e teatralidade — e **recuo obrigatório** em assunto sensível
  (saúde, luto, violência, emergência, dinheiro perdido): aí ele larga o
  personagem e responde com informação e segurança. O prompt proíbe ameaça
  real, instrução de dano, incentivo a autoagressão, pedido de senha e qualquer
  capacidade que o app não tem. A persona entra nos dois caminhos de resposta
  (conversa e voz de fundo) por um bloco só, em `core/persona.dart`.
- **Voz própria do ULTRON**: ID de voz separado (`jarvis.voz.externa.id.ultron`)
  usando a **mesma** chave do Fish Audio já guardada no cofre — sem segundo
  campo de chave e sem duplicar o segredo. Sem ID ou sem rede, ele fala com o
  timbre local próprio (mais grave e mais rápido), nunca com a voz do JARVIS. O
  cache de áudio é por voz e texto, então as duas personas não se misturam.
- **Tema vermelho de verdade**: as cores saíram de constantes e passaram a ser
  uma paleta única (`core/paleta.dart`), com os nomes de antes (`cyan`, `bg`,
  `panel`, `muted`) lidos em tempo de execução. A troca é imediata, sem
  reiniciar, vale para `ThemeData`, gaveta, telas, preview do núcleo e janela
  flutuante do Android, e fica gravada para a próxima abertura. Quem não ativou
  o ULTRON continua vendo exatamente o azul da 2.2.0.
- **Núcleo do ULTRON**: outra geometria, não a esfera pintada de vermelho. O
  app e a janela flutuante desenham a **casca angular** (8 pontas, 14 vértices,
  32 arestas, contra 42 vértices e 120 arestas da esfera), com anéis partidos,
  núcleo interno, clarões de 0,22 s a cada 2,6 s de relógio, giro mais rápido em
  todos os humores e respiro próprio. Modo econômico, medição de quadros e
  partículas continuam valendo dos dois lados.
- **Sequência de ativação**: na primeira vez que a pessoa escolhe o ULTRON,
  uma cena cinematográfica (terminal, fumaça vermelha, "Finalmente ativo
  novamente" e a fala do personagem) roda antes de o tema virar. Tem botão de
  pular, respeita "reduzir animações" do sistema e não trava a navegação. Se a
  nuvem falhar, a fala sai no timbre local do ULTRON; se a frase estiver no
  pacote offline, toca dele.
- **Menu e volta**: "MODO ULTRON" e "VOLTAR AO JARVIS" também no menu do
  **núcleo flutuante** do Android, lendo a mesma preferência de persona da
  gaveta (gravação síncrona, aviso quando o aparelho recusa), e o app relê a
  escolha ao voltar ao primeiro plano. Na gaveta, a explicação do que muda (tema,
  voz, personalidade) só na primeira vez — decisão do dono — e "VOLTAR AO
  JARVIS" sempre direto. A escolha sobrevive a fechar o app e o motor sem tela
  respeita a persona ativa.
- **Voz externa confiável**: botão "Diagnóstico da voz" mostra o que
  aconteceu na última tentativa (status HTTP, latência, motivo do fallback,
  voz usada) sem mostrar chave nenhuma. O prazo da nuvem subiu de 3 s para 6 s
  na conversa, e o fallback passou a ser **por frase**: se uma frase estourar o
  prazo, só ela vai para a voz do aparelho e a resposta seguinte volta a tentar
  a nuvem, sem reiniciar o app. Nunca se troca de voz no meio da mesma frase, e
  a escolha fica registrada no diagnóstico.
- **Pacote de frases offline**: catálogo fechado de 12 frases (8 do JARVIS e 4
  do ULTRON, incluindo "Finalmente ativo novamente"), geradas uma vez com a voz
  do ID e tocadas sem internet, com nome determinístico e SHA-256 por arquivo.
  Seção "Voz offline" na tela de voz: o que está baixado, quanto ocupa, gerar,
  apagar e o caminho para a voz pt-BR do Android. Nada baixa sozinho e nada
  entra no APK. (bloco 147, 148, 149, 150 e 151)

### Limites declarados

- **A voz do ID não existe offline**: é um clone na nuvem e os pesos não são
  baixáveis. O que toca sem internet são as 12 frases previstas, geradas uma
  vez; qualquer texto fora da lista continua precisando de rede. A voz pt-BR do
  Android fala livre, com qualidade pior — e a tela diz isso.
- **O ULTRON é ficção** com recuo automático em assunto sensível; não é um
  filtro de conteúdo e não foi avaliado com o modelo real em aparelho físico.
- **Nada foi medido em aparelho físico** nesta versão: análise, testes e
  contratos rodam em máquina de desenvolvimento, e número de máquina não vale
  como consumo de celular.
- **Build pendente**: nenhum APK 2.3.0 foi compilado, assinado ou publicado até
  agora; a esteira só roda com a tag e a ordem do dono, e o `VERSAO.json` diz
  exatamente isso.

## 2.2.0 — M8 e M9: controle do Windows pelo celular e TLS na rede local

### O que mudou

- **Controle do Windows pelo celular (M8)**: o celular passa a pedir ações ao
  computador pela direção que faltava. Lista fechada: `midia` (tocar, pausar,
  próxima, anterior), `volume` (aumentar, diminuir, mudo), `abrir_programa`
  (navegador, explorador, calculadora), `bloquear_tela`, `dormir` e
  `desligar` — estas duas últimas com confirmação na janela do PC. Ação ou
  argumento fora da tabela é recusado antes da rede e de novo no PC; não há
  caminho livre, nome de programa digitado nem shell.
- **Confirmação honesta**: o PC responde 202 e mostra “O celular pediu para
  desligar este PC”; o celular diz “aguardando o computador” e só conclui
  quando a pessoa aceita; sem resposta em 30 s o pedido vence e nada acontece.
- **Proteções do canal de comando**: token separado do de leitura (gerado a
  cada pareamento e revogado junto), prazo de 60 s por pedido, `id` de uso
  único por 5 min, teto de 20 pedidos por minuto e 1 por segundo, recusa de
  origem fora da LAN e registro local em `controle-auditoria.log`.
- **Pareamento persiste** no celular (`jarvis.pareamento.v1`): antes o registro
  vivia só na memória da tela.
- **TLS no canal (M9)**: os dois lados geram certificado autoassinado e prendem
  a impressão SHA-256 do outro. Pareamento e controle (porta 47601) são HTTPS;
  certificado mudado é recusado e a tela pede pareamento novo. Sem impressão
  (pareamento anterior) o controle não abre.
- **Descoberta automática**: anúncio UDP em broadcast (porta 47602, a cada 2 s,
  validade 20 s) com nome, porta, versão e impressão; o PC escuta, mostra os
  celulares encontrados e preenche o IP com um toque. O anúncio não autentica
  nada.
- **Módulo “Pareamento Windows”** passou de parcial para pronto (20 prontos,
  4 parciais, 2 ausentes).
- **Código curto do canal**: 6 caracteres derivados da impressão do certificado
  do celular, mostrado nas duas telas para conferência visual.

### Limites declarados

- TLS autoassinado, sem autoridade certificadora: confiança no primeiro
  pareamento (quem estiver ativo na mesma rede no exato momento pode se passar
  pelo celular) e comparação do código curto.
- Descoberta por broadcast UDP, não mDNS: redes que bloqueiam broadcast não
  mostram a lista; digitar o IP continua valendo. O celular não descobre o PC.
- Nada testado em celular nem em PC reais; handshake, recusas e descoberta
  presos por teste em loopback.
- Servidor de controle só funciona com o PC ligado e o JARVIS aberto.
- Versão 2.2.0, `versionCode 220000`.

## 2.1.0 — M7: backup e restauração completos

### O que mudou
- **Um arquivo com o que é seu**: “Backup e restauração” (gaveta) junta num
  arquivo só as **preferências** do app (humor e personalidade, palavra de
  ativação, voz externa, acessibilidade, Zero-Key, modelo por provedor e
  consentimento de visão), as **fichas de pessoas**, as **tarefas, automações e
  rotinas** e as **chaves de IA do cofre**.
- **Fica claro o que não entra**: conversas, memória, histórico de eventos e a
  configuração de bloqueio (PIN e biometria) continuam fora — a tela diz isso
  antes de qualquer botão, e a restauração não toca neles.
- **Cifrado de verdade**: o arquivo inteiro vai em AES-256-GCM com a chave
  derivada da senha por PBKDF2-SHA256 (120000 repetições). Sem a senha ele não
  abre; senha errada ou arquivo alterado são recusados antes de qualquer
  escrita no aparelho. A senha nova precisa de 8 caracteres, e o app avisa que,
  perdida a senha, o backup não abre nem por você.
- **Conferência antes e depois**: cada seção tem SHA-256 próprio e o conjunto
  tem um digest; um backup com seção adulterada, sem conferência ou de uma
  versão mais nova do formato é recusado com o motivo na tela. Na restauração,
  cada seção é **relida do aparelho** depois de gravada e comparada com o
  digest do arquivo — o que não fica igual é reportado, não escondido.
- **Cópia antes de sobrescrever**: restaurar grava primeiro um backup do estado
  atual; a cópia nunca sobrescreve o arquivo original (ganha sufixo `-2`,
  `-3`…), e o caminho dela aparece no fim.
- **De outro aparelho**: além dos backups na pasta privada do app, dá para
  colar o texto de um backup trazido de outro celular, conferir e restaurar.
- **Versão 2.1.0 (versionCode 210000)**: funcionalidade nova, segundo número
  andando. Os contratos antigos que fixavam a versão foram atualizados para a
  atual, e a conferência de versão da tag continua valendo.

## 2.0.0 — M1: versão nova e Contatos pedidos de verdade

### O que mudou
- **Versão 2.0.0**: o segundo número tinha estourado em `1.111.0` e perdeu o
  significado. O app volta ao esquema `MAIOR.MÉDIO.CORREÇÃO`, com
  `versionCode 200000` — maior que o `111100` anterior, então a instalação por
  cima continua aceita pelo Android. O nome do pacote (`com.jarvis.nova`) não
  muda: é o que preserva os dados de quem já tem o app.
- **Contatos**: `READ_CONTACTS` não existia no manifesto gerado pelo app
  Flutter. Sem ela o Android negava o pedido na hora, **sem popup nenhum**, e a
  tela de permissões do app nem listava “Contatos”. A permissão entrou no
  manifesto gerado.
- **Explicação antes do popup**: antes de pedir, o app diz o que lê (buscar
  contato por nome, ligar, mandar mensagem, exportar a agenda) e o que não
  acontece (nada da agenda sai do aparelho). “Agora não” não pede nada.
- **Negado de vez**: quando o Android já não mostra o popup, a tela explica e
  oferece “Abrir Ajustes”, direto na página de permissões do JARVIS.
- **Sem permissão não mente**: lista vazia por falta de acesso deixou de ser
  anunciada como “nenhum contato corresponde a esse nome”.
- **O mesmo caminho em três lugares**: busca, exportação e o botão “Autorizar
  contatos” pedem a permissão do mesmo jeito, com a mesma explicação.
- **Aba Tutorial** (gaveta → Tutorial): os links para pegar a chave em cada
  provedor (Groq, OpenRouter, Cerebras, Mistral, Gemini e o Zero-Key sem
  chave), a lista de permissões com o porquê de cada uma e o que deixa de
  funcionar sem ela, o estado real de cada função do catálogo e exemplos de
  como falar. Contatos entra pela mesma explicação antes do popup, e “Pedir”
  vai ao Android de verdade — o tutorial não marca permissão como concedida
  sozinho.
- **Conversa que não esquece**: cada pergunta e resposta fica guardada no
  aparelho (90 dias, até 300 trocas) e volta como contexto quando o assunto se
  repete. “Lembra do que falamos sobre o condensador?” é respondido **sem
  provedor**, lendo a memória local; “o que falei ontem?” também. “Esquece o
  que conversamos hoje” apaga de verdade — e só quando você pede: nada é
  apagado nem enviado sozinho.
- **Rotinas com passos, não uma ação só**: “cria uma rotina boa noite às 22h30
  que fala boa noite e pausa a música” vira uma rotina com nome, horário, dias
  (todos, dias úteis ou dias escolhidos) e vários passos em ordem. O alarme é o
  mesmo `AlarmManager` dos lembretes: **toca com o app fechado**, com o roteiro
  dos passos no aviso. Na volta do app os passos que venceram rodam e o próximo
  toque é reprogramado — o resultado diz quantos minutos passou do horário, sem
  fingir pontualidade. “Quais rotinas eu tenho”, “executa a rotina boa noite” e
  “apaga a rotina boa noite” também funcionam por voz.
- **Mensagem que sai de verdade**: antes de abrir o WhatsApp, o app tenta
  responder pela própria **notificação** (RemoteInput) — sem trocar de tela.
  Isso só é aceito quando a notificação é daquele app **e** fala daquela
  pessoa; sem essa confirmação, ele abre a conversa com o texto pronto e diz
  o que o Android respondeu. Nunca responde no chat errado, e app ausente é
  dito, não fingido.
- **Rota no Waze ou no Maps**: “me leva até o mercado” agora escolhe o app
  certo, com o link de cada um (`waze://?q=` e `google.navigation:q=`). Waze
  dito na frase vai para o Waze; se ele não estiver instalado, a rota cai no
  Google Maps com o motivo dito. CEP de oito dígitos ganha o hífen e “vai para
  a próxima música” deixou de virar rota.
- **Controle de mídia**: “o que está tocando?” lê a sessão do Android e diz
  título e artista (ou que não há nada tocando); “toca a playlist X” manda o
  Spotify tocar pelo nome; “enfileira” é explicado — a fila é do app, o
  Android não a expõe — em vez de o app fingir que enfileirou.
- **Voz que sempre fala, com economia**: a decisão de falar passou a ser um
  plano explícito. Sem motor de síntese e sem voz externa o app **explica** o
  motivo (e manda instalar a síntese em português) em vez de ficar mudo; em
  rede móvel, bateria abaixo de 20% sem carregador ou modo essencial a voz
  externa sai da fila e a resposta falada encurta (600 ou 320 caracteres, o
  resto fica na tela); com o microfone aberto a fala espera, para o JARVIS não
  se ouvir e se ativar de novo.
- **Cache de voz**: o MP3 de cada frase é guardado por 7 dias (até 40 arquivos,
  chave por texto + voz). Saudação, diagnóstico e erro repetidos deixam de
  gastar cota de nuvem — os contadores `chamadasRede` e `acertosCache` mostram
  a diferença.
- **Calibração falada da ativação**: a tela pede “Jarvis” três vezes, conta
  quantas o detector acordou e sugere a sensibilidade (mantém com 2 de 3;
  sobe um degrau com 1; sobe dois com nenhuma) — e diz quando o problema não é
  limiar, mas microfone, ruído ou pronúncia. Nada é gravado sem toque em
  gravar.
- **Diagnóstico da voz na tela**: cartão novo em Voz mostrando o motor de
  síntese, a voz escolhida e o que fazer quando não há nenhum.
- **Acento na palavra de ativação**: “Olá Jarvis” e “Alô” deixaram de cair no
  caminho genérico — o nome amigável normaliza acento antes de comparar.
- **O que o app não faz, escrito no tutorial**: ligar abre o discador com o
  número pronto e o toque em ligar é seu; SMS não sai pelo JARVIS; mensagem em
  outro app tenta a resposta da notificação, depois a acessibilidade e, se
  nenhum dos dois existir, deixa o texto pronto. `CALL_PHONE` e `SEND_SMS`
  continuam fora do manifesto de propósito.
- **A visão da tela (M5)**: antes de qualquer toque, o app lê a tela e monta o
  entendimento dela — o que aparece, o título, os botões tocáveis e uma
  impressão digital do conteúdo. Com isso ele propõe o que dá para tocar ("ler
  a tela" responde também "o que posso tocar aqui?") e diz o nome exato do
  botão. Nada é tocado nessa hora.
- **O "sim" vale para esta tela, por 90 segundos**: a confirmação guarda a
  impressão da tela lida e a hora. Antes de tocar, o app relê e confere; se a
  tela mudou, se o prazo passou ou se ela deixou de ser legível, **não toca** e
  diz o motivo — em vez de acertar o texto certo no lugar errado.
- **Aviso antes do que não volta**: enviar, apagar, excluir, pagar, comprar,
  transferir, aceitar, bloquear, denunciar e ligar aparecem com o risco dito na
  pergunta. A confirmação continua sendo uma só, e o app não decide por você.
- **Tela protegida não vira adivinhação**: banco e alguns apps de mensagem não
  entregam texto. Nesse caso a resposta diz que não leu e oferece o caminho da
  visão — um print anexado no chat, analisado só pelo que está visível, sem
  tocar em nada.
- **Lançamento da 2.0.0 numa esteira só (M6)**: a tag `v2.0.0` passa a
  publicar o APK do app Flutter — antes, uma tag `v*` acionava a esteira do
  app Capacitor, que já não existe nesta árvore. A tag é conferida contra o
  `pubspec.yaml` e o `VERSAO.json` antes de qualquer compilação (versão e
  `versionCode` iguais, senão o job para), `flutter analyze` e `flutter test`
  rodam antes de compilar, a chave de release continua obrigatória (nunca a de
  debug) e o Release `android-v2.0.0` sai com APK, SHA-256 e as notas do
  `VERSAO.json` — a mesma fonte que o app mostra em Atualizações.
- **As esteiras da era Capacitor saíram**: `build-apk.yml`, `release-apk.yml`
  e `ci-android-auditoria.yml` copiavam JS para `www/` e geravam `android/` com
  `cap add android`, um app que não está mais no repositório. Os contratos que
  liam esses arquivos passaram a conferir a árvore real (a esteira do Flutter,
  os preparos do Android e a lista `build.files` do pacote Electron).
- **Correções antes do primeiro APK**: a esteira reprovou o próprio código na
  primeira tentativa. Seis avisos do `flutter analyze` (import errado na aba
  Tutorial, interpolação sem efeito e comparação de lista vazia) foram
  corrigidos, e a conversa tinha uma **recursão infinita** entre `TarefasDaVoz`
  e `RotinasService` — cada um criava o outro — que estourava a pilha em 20
  testes de tela. Agora o serviço de rotinas nasce só quando uma rotina é pedida
  e já sabendo destas tarefas. Na memória, “apaga toda a memória” e “esquece o
  que a gente conversou hoje” passaram a ser reconhecidos de verdade: antes o
  pedido era aceito e nada era apagado.
- **Testes sem depender do download**: a conferência das frases da palavra de
  ativação lia o `tokens.txt` só de `android/app`, que existe apenas depois de
  baixar o modelo — e a esteira roda os testes antes disso, então o Release
  parava na análise. A mesma lista de tokens agora está versionada em
  `flutter_app/test/fixtures/kws/tokens.txt`, o teste usa o modelo baixado
  quando ele está lá e `preparar_kws.py` reprova o build se o `tokens.txt`
  baixado divergir da referência. Assim a garantia não diminui: o APK continua
  obrigado a sair com o vocabulário que os testes aprovaram.

## 1.111.0 — correções do uso real e pareamento por QR

### O que mudou
- **Abrir app por voz**: o interpretador aceitava `abrir/abre/iniciar/executar`,
  mas a fala natural devolve “abra” — o comando caía no provedor de IA e virava
  manual de instruções. Entraram `abra`, `abri`, `abram`, `inicie`, `execute` e
  apelidos (`zap`, `insta`, `waze`, `ifood`, `uber`, `signal`), com casamento sem
  acento e prioridade a prefixo no lado Android.
- **Alarme**: `com.android.alarm.permission.SET_ALARM` no manifesto gerado — era
  ela que faltava para o Android aceitar o pedido. O relógio abre com a hora já
  preenchida e a confirmação continua sendo da pessoa; falta de permissão agora é
  explicada, não estoura.
- **Chave de API**: testar/listar modelos **salva antes** a chave digitada, mostra
  os 4 últimos dígitos da guardada, tem botão de colar e recusa chave com prefixo
  de outro provedor dizendo qual é.
- **Localização e temperatura**: clima pelo Open-Meteo (público, sem chave),
  posição guardada por 20 minutos; a conversa responde clima localmente e manda o
  lugar como contexto ao modelo.
- **Palco**: a imagem vem do **assunto** (artigo da Wikipédia, imagem principal);
  a Commons fica como reserva.
- **Notificações**: leitura das notificações já ativas ao conectar e
  `requestRebind` quando o Android desliga o serviço, com botão de reconectar na
  central do aparelho.
- **WhatsApp**: espera maior, até três tentativas de toque e confirmação de que o
  texto saiu do campo antes de dizer “enviado”.
- **Vision**: instrução de contexto e campo de lugar provável (“Contexto
  provável”), sem rosto nem dado pessoal.
- **Pareamento por QR**: o celular desenha o QR com IP, porta e código; o PC lê
  pela câmera com `jsQR` vendorizado e preenche os campos. Nada secreto no QR.
- **Tela inicial e Status do dispositivo**: cartão “ESTE CELULAR”, atalho para a
  central e central com estado, clima do lugar e reconexão.
- **Linux**: GPU desligada por padrão (o driver Intel antigo derrubava a janela
  com `libva error`); `JARVIS_GPU=1` religa e `JARVIS_SEM_SANDBOX=1` é a saída
  para distro sem sandbox.
- **Linux sem FUSE**: o AppImage publicado continuava sem abrir em Ubuntu 22.04+
  porque o `libfuse.so.2` não vem instalado (`AppImages require FUSE to run`).
  Entrou um terceiro pacote, `JARVIS-Nova-<versão>-<arch>.tar.gz`, que extrai e
  roda sem instalar nada (`./jarvis-nova`); a esteira passa a conferir o
  executável e o `app.asar` dentro do tar, e `platforms/LINUX.md` traz a tabela
  dos erros de abertura com a saída para cada um (`libfuse2t64`,
  `APPIMAGE_EXTRACT_AND_RUN=1`, `JARVIS_SEM_SANDBOX=1`, `chmod +x`).
- **AppImage que abre sem instalar nada**: o pacote passou a ser reembalado com o
  runtime estático do projeto AppImage (`ci/appimage_sem_fuse.py`, runtime fixado
  por sha256). O FUSE usado para montar o próprio conteúdo vai dentro do arquivo,
  então o `libfuse.so.2` do sistema não é mais obrigatório e o
  `dlopen(): error loading libfuse.so.2` fica só em download antigo. A esteira
  confere o pacote depois da troca (offset do runtime e extração de `AppRun` e
  `resources/app.asar`); o `tar.gz` e o `.deb` continuam publicados.
- **Cofre de chaves do PC**: duas funções com o mesmo nome em
  `platforms/desktop/main.js` faziam o cofre de memória em pasta sobrescrever o
  cofre de chaves; salvar chave de API caía em `guardar is not a function`.

## 1.110.0 — comandos novos e app do PC no Linux

### O que mudou
- **Comandos novos do PC para o celular**: `abrir_conversa` e `iniciar_escuta`,
  ambos sem argumento. A validação é a mesma do `abrir_tela` (token, protocolo,
  60 s, `id` de uso único, lista fechada, 20 por minuto) e argumento em ação
  sem argumento é recusado com 422 explicado. No celular, `iniciar_escuta` chama
  o mesmo controlador da palavra de ativação e só responde “ok” quando o
  detector confirma que está escutando.
- **Painel do PC**: dois botões novos na área de comandos, habilitados pela
  mesma negociação de recursos.
- **Linux**: `build.linux` com AppImage e `.deb`, mantenedor e nome de artefato
  com versão; job próprio na esteira `release-pc.yml` (empacota, confere tamanho
  de 20 MB e anexa ao release na tag).
- **APK de teste publicado**: a esteira de release da tag não produzia APK — ela
  compila o projeto Capacitor antigo e para nos testes estáticos, e a esteira
  Flutter oficial exige os quatro segredos da chave de release. Entrou
  `flutter-apk-teste.yml`, que compila o mesmo código Flutter e assina com a
  chave de debug, num Release separado (`android-v<versão>-teste`) para não
  confundir o caminho de atualização do app.
- **CI**: `setup-python` da esteira antiga pedia `cache: pip` sem arquivo de
  dependências e falhava em 4 s; e `JarvisAbrirTela.kt`/`JarvisMensagens.kt`
  nunca foram versionados (`android/` é ignorado pelo Git), então a preparação
  do Android quebrava no checkout do CI.
- **Mídia e volume no Linux**: `playerctl` para tocar/pausar/avançar e
  `pactl`/`wpctl` para volume e mudo, com recusa explicando o pacote quando a
  ferramenta falta. No Windows nada mudou.
- **Documentação**: `platforms/LINUX.md` (instalação, tabela de dependências por
  recurso, o que muda em relação ao Windows e limites) e tabela de ações
  atualizada em `docs/COMPATIBILIDADE-ANDROID-PC.md`.

### Limites declarados
- **Nada foi executado em aparelho Android, em PC Windows nem em área de
  trabalho Linux real.** O pacote Linux foi gerado nesta máquina apenas para
  provar que o build fecha; sem janela, sem áudio e sem keyring.
- O `.deb` usa `jarvis@exemplo.local` como mantenedor de exemplo.
- Sem auto-atualização no Linux; a atualização assinada continua sendo do pacote
  Windows.

## 1.109.0 — compatibilidade Android ↔ PC (protocolo jarvis/2)

### O que mudou
- **Negociação**: `GET /jarvis/info` e a resposta do pareamento passam a levar
  `protocolo` e `recursos`. Celular antigo sem esses campos é tratado como
  `jarvis/1` e continua só de leitura; recurso desconhecido é descartado.
- **Canal de comando** (`POST /jarvis/comando`): o PC pareado pede
  `abrir_tela` e o celular abre memória, pessoas, visão, histórico ou conversa
  pelo mesmo caminho que a voz usa. Token, protocolo, prazo de 60 s, `id` de uso
  único por 5 minutos, lista fechada de ações e teto de 20 por minuto; cada
  recusa tem código e motivo em português.
- **PC**: `enviarComando` em `platforms/desktop/pareamento.js`, IPC
  `comandar_celular`, e bloco “Comandos” no painel do celular com os botões
  desabilitados quando o celular não anunciou `comando`.
- **Regras compartilhadas**: `core/comando_remoto.dart` e o espelho no JS têm a
  mesma lista de ações; o contrato do bloco 132 compara as duas e falha se
  divergirem.
- **Documentação**: `docs/COMPATIBILIDADE-ANDROID-PC.md` (protocolo, tabela de
  ações, ordem das recusas e limites).

### Limites declarados
- **Nada foi executado em aparelho Android nem em PC físico.** A prova é de
  regra e de protocolo: celular falso em Node para o cliente do PC e
  `flutter_app/tool/comando_remoto_test.dart` (serviço Dart real em 127.0.0.1)
  rodando com o SDK. Nenhum dos dois tocou um aparelho de verdade.
- Canal HTTP na LAN, sem TLS; token e `id` trafegam em claro.
- Uma ação só (`abrir_tela`); sem conversa remota, arquivos ou microfone.
- O servidor do celular morre com a tela de pareamento aberta.

## 1.108.0 — instalador e atualização assinada no PC (Etapa 7)

### O que mudou
- **Atualização com assinatura conferida** (`atualizacao_pc.js`): assinatura
  Ed25519 sobre o manifesto canônico, SHA-256 e tamanho do arquivo conferidos,
  recusa de versão igual, mais antiga ou abaixo da mínima, e motivo escrito para
  cada recusa. Sem chave, sem assinatura ou sem hash: recusa.
- **Ferramentas de release**: `tools/chave_atualizacao.js` gera o par Ed25519
  (privada com 0600, nunca no repositório) e `tools/assinar_atualizacao.js`
  assina o pacote gerado pelo electron-builder, recusando artefato com cara de
  stub.
- **Ajustes ▸ Informações ▸ Sobre e atualização**: mostra a versão instalada, se
  há chave de atualização, as notas da versão lidas do CHANGELOG do próprio
  pacote e o botão "Conferir atualização baixada…". O app não baixa nem instala
  sozinho: confere e mostra os passos de aplicar e de reverter.
- **Documentação**: `docs/ASSINATURA-PC.md` (as duas assinaturas, como ligar o
  certificado, tabela de recusas) e `docs/TESTE-PC-FISICO.md` (roteiro de campo
  em sete etapas, com o que medir).
- **Versão unificada**: `package.json`, `VERSAO.json` e `VERSAO_APP` passaram de
  1.46.0 para 1.108.0, com versionCode 110800, igual ao Flutter. O contrato de
  versão agora lê o metadado e falha se algum dos quatro ficar para trás.
- **Assinatura na esteira de release**: o workflow do PC assina o manifesto com
  a chave privada vinda do segredo `CHAVE_ATUALIZACAO_PRIVADA`, confere o
  resultado com a chave pública embutida no app e publica `atualizacao.json` e
  `atualizacao.json.sig` junto do instalador. Sem segredo, o release numa tag
  para; a chave temporária é apagada do runner mesmo em falha.

### Limites declarados
- **Nenhum instalador foi gerado**: não há Windows nem electron-builder nesta
  máquina. A verificação foi provada com um pacote sintético de 21 MB.
- **Nenhum certificado de código foi comprado**: o `.exe` continua sem
  assinatura Authenticode e o SmartScreen continua avisando.
- A chave de atualização é de desenvolvimento: gere outra antes de distribuir.
- A Etapa 7 está implementada e **não aprovada**: falta executar o roteiro de
  campo em PC físico, com instalação, atualização real e reversão.

## 1.107.0 — voz e segundo plano no PC (Etapa 6)

### O que mudou
- **Tabela de paridade de voz do PC** (`voz_pc.js`): 24 ações classificadas em
  “no PC com ou sem janela em foco” (13), “só com a interface aberta” (3),
  “só no celular” (7) e “sem voz” (1). O teste confere cada linha contra o
  código real; se um caminho sumir, o teste falha.
- **Escuta com a janela atrás**: o laço não para mais só porque a janela perdeu
  o foco. A decisão de ouvir passou a ser uma regra testada — e ela sempre para
  quando ele grava, pensa, fala (a própria voz), está travado, em modo visita ou
  terminando um comando de parada. Ajuste novo em Voz, visível só no PC.
- **Ligar a ativação no PC agora faz algo**: sem o serviço do Android, o app
  escolhe o motor pela regra — com chave, ouve pela transcrição e confere a
  palavra localmente; sem chave ou em offline, explica o motivo em vez de
  ficar calado.
- **A voz do computador acompanha a do celular**: mesma prosódia dos quatro
  perfis e escolha da melhor voz instalada; quando a voz salva não existe no
  PC, ele avisa uma vez em vez de trocar em silêncio.
- **Ação do celular pedida no PC** deixa de responder “indisponível”: diz que
  SMS, lanterna, agenda, alarme, notificações e acessibilidade são do aparelho e
  que o pareamento é só de leitura.
- **Medição de CPU** do laço de escuta em `tools/medir_cpu_escuta.js`: 4 a 8 ms
  de CPU por minuto de áudio nesta máquina, registrados no relatório.

### Limites declarados
- Não existe detector de palavra local no PC como o sherpa KWS do Android: a
  palavra é conferida localmente, mas o áudio do trecho vai para a transcrição
  quando há chave. Sem chave, o PC não ouve com a janela atrás.
- As ações do celular não são executadas pelo PC — o pareamento é de leitura por
  projeto, e levar comando até o aparelho exige rota de escrita e teste em dois
  aparelhos.
- A voz não foi ouvida em PC físico: a escolha foi testada com listas
  sintéticas de vozes.
- A medição de CPU não inclui captura de microfone, transcrição nem janela
  minimizada no Windows.

## 1.106.0 — segurança no PC (Etapa 5)

### O que mudou
- **Política de PIN igual à do celular** (`bloqueio.js`): 4 a 8 dígitos, sem
  dígito repetido, sem sequência (1234/9876) e sem os PINs mais usados do mundo.
  A mensagem de recusa é a mesma em qualquer lugar do app.
- **Derivação PBKDF2-HMAC-SHA256** com sal aleatório, 120.000 iterações e 32
  bytes, no formato `pbkdf2$sal$digest` que o app já usava. O teste confere um
  vetor calculado fora do Node, para não comparar a implementação consigo mesma.
- **Espera progressiva**: cinco erros aplicam 30 s; cada novo bloco aplica o
  dobro (30 s, 1 min, 2 min… até 15 min). Acerto zera as falhas e a escala.
  Durante a espera o PIN correto também não passa.
- **Cofre de chaves extraído para módulo testável** (`cofre_chaves.js`) e ligado
  ao `safeStorage`: DPAPI no Windows, Keychain no macOS, secret service no Linux.
  Sem essa proteção, o cofre **recusa** gravar em vez de cair para texto puro.
  O renderer pede a chave pelo nome; a lista mostra só nomes.
- **Modo de visita no PC** (`modo_visita.js`): um PIN de coação abre um JARVIS
  vazio, sem conversas, memória, fichas, arquivos ou chaves. As respostas são
  locais, com o mesmo prompt do celular; nada sai do computador.
- **Ajustes ▸ Segurança** ganhou o PIN de visita (definir/remover exige o PIN
  principal) e mostra quando o modo de visita foi aberto pela última vez.

### Limites declarados
- O modo de visita esconde o conteúdo, não criptografa os dados de novo: com
  acesso técnico ao computador, os arquivos do app ainda podem ser encontrados.
- Fechar e reabrir o aplicativo encerra o modo de visita e volta à tela de
  bloqueio normal; ele não fica “ligado” entre sessões.
- O cofre do PC cifra a chave, mas não pede PIN para abrir: quem já está dentro
  da sessão do sistema operacional consegue ler a chave que o app usa.
- A biometria e o NFC continuam sendo recursos do Android; no PC o desbloqueio
  é por PIN.
- Nada foi medido em PC físico: a prova é de regra, de arquivo temporário e de
  DOM/`node --check`.

## 1.105.0 — memória e pessoas no PC (Etapa 4)

### O que mudou
- **Regras da memória portadas do celular para o JS** (`memoria_regras.js`):
  busca com pontuação e motivo, orçamento de caracteres no contexto da IA,
  citação da nota usada e Markdown no mesmo formato do celular (`id`, `titulo`,
  `tema`, `tags`, `importancia`, `criada`, `atualizada`).
- **Cofre em pasta no PC**: escolher a pasta do Obsidian, sincronizar nos dois
  sentidos, adotar caminho das notas iguais e **preservar conflito** sem
  sobrescrever nenhum lado. Nada é apagado; só notas `.md` dentro da pasta.
- **Busca do painel mostra o porquê**: relevância, motivo (título, tag, texto,
  termos parecidos) e botão “citar” com o trecho, o título, o tema e o caminho.
- **Fichas de pessoas com consentimento**: ficha nova só entra com a
  confirmação de que existe consentimento; revogar tira a ficha do cadastro
  enviado à conversa, sem apagar nada.
- **Bloco seguro na conversa**: só nome, apelido, relação e preferências vão
  para a IA. Contato, descrição, observações, compromissos e histórico ficam de
  fora; nome completo vence primeiro nome e homônimos viram pergunta.
- **Testes de regra do celular em Node**: busca, orçamento, citação, os 13 casos
  de sincronização, consentimento e ambiguidade, além de um teste com pasta real
  em disco.

### Limites declarados
- O tema de uma nota escrita pelo PC que não existe no celular (Gostos,
  Pesquisas, Objetivos, Estudos, Dispositivos, Mensagens) volta como
  “Contextos” quando lida pelo app do celular: o formato das chaves é o mesmo,
  mas o conjunto de temas do celular é menor.
- Fichas antigas do PC, criadas antes do consentimento, continuam visíveis até
  o usuário editar e confirmar; a tela pede a confirmação na próxima edição.
- A sincronização não guarda versão anterior da nota em conflito: as duas
  cópias ficam onde estão e a interface mostra o conflito.
- Nada foi testado em PC físico nem em aparelho; a prova é de regra, de pasta
  temporária real e de DOM.

## 1.104.0 — pareamento PC ↔ celular (Etapa 3)

### O que mudou
- **Código de 6 dígitos no celular**, com prazo de 2 minutos, cinco tentativas
  e endereço IP da rede local na tela do módulo “Pareamento Windows”.
- **Canal autenticado só de leitura no celular**: desafio em `/jarvis/info`,
  prova HMAC-SHA256 em `/jarvis/parear`, token de 32 bytes para
  `/jarvis/status` e revogação em `/jarvis/esquecer`. Nenhuma rota de comando.
- **Registro no PC** em `userData/pareamento-celular.json`, com “Esquecer este
  celular”, e formulário no painel para digitar IP e código.
- **Nada sai da rede local**: o servidor recusa origem fora das faixas
  privadas e o cliente do PC recusa endereço público antes de abrir conexão.
- **Pareamento Windows** saiu de “não existe” para **parcial**: tem tela, pareia
  e só lê; controle remoto continua fora.
- **Decisão de base única registrada** no roteiro: manter o Electron, com os
  números das duas bases.

### Limites declarados
- Sem TLS, sem mDNS e sem serviço de segundo plano: o canal existe enquanto a
  tela do pareamento está aberta.
- Nada foi testado em aparelho nem em PC físico; a prova é de protocolo,
  integração local (127.0.0.1) e DOM.

## 1.103.0 — asserts ligados e triagem dos testes puros

### O que mudou
- **O executor dos testes puros passou a usar `--enable-asserts`**: sem a flag,
  o Dart roda com os asserts desligados e os 50 arquivos de `tool/` passavam
  sem verificar nada. Era o “OK” mais caro da suíte.
- **16 defeitos reais corrigidos** na triagem: resumo da sensibilidade
  interpolava a função em vez do valor; bitola de cabo e “null check operator”
  não caíam na especialidade certa; “liga o volume” e “como liga o bluetooth”
  discavam; “Onde eu estou agora?” não virava comando; memória aceitava nota
  sem relação por colisão do embedding; sincronização não reconhecia
  `Motor.md` como a nota “Motor”; notícia do RSS ficava sem data; o pedido de
  app perdia/ganhava conector no alvo, escolhia o app pela ordem do dicionário
  e transformava “abre o Gmail” em escrever; “deixa pra lá” não cancelava a
  ficha; “Ana” com “Ana Paula” na agenda escolhia em silêncio; “Murilo 2”
  resolvia para “Murilo”.
- **5 expectativas velhas alinhadas**: limite de 512 kB exato, espaço
  codificado como `+` na consulta, duas comparações de texto que ignoravam
  caixa e a máscara de PIN em dígitos colados a letra (mantida, por segurança).
- **Contrato 126** prende a flag, a cobertura do executor e cada correção.

### Limites declarados
- Nada foi rodado em aparelho Android nem em PC físico.
- O Kotlin não compila nesta máquina; as guardas de ligação do Dart foram
  alinhadas às do `JarvisMensagens` por leitura e contrato.

## 1.102.0 — painel do PC com os dois status (Etapa 2)

### O que mudou
- **Duas seções no painel**: “Status do PC”, com processador, memória, disco,
  tempo ligado e sistema lidos do computador, e “Status do celular”.
- **O lado do celular diz “sem conexão”** enquanto o pareamento não existe, com
  a explicação de que ele chega na Etapa 3 do roteiro — nada de número
  inventado.
- **Uma regra só de formatação** (`status_plataforma.js`, espelho do modelo Dart
  da Etapa 1): valor redondo sem decimal (“8 GB”), memória como “8 GB de 16 GB
  em uso (50%)” e estado vazio com frase própria.
- **No app do celular**, a seção do PC explica onde ver os dados; no PC, a seção
  do celular diz o que falta para o pareamento.

### Limites declarados
- O pareamento em si continua na Etapa 3; esta entrega não conecta nada.
- Nada foi aberto no Electron nesta sessão: a prova é teste de DOM (jsdom) e de
  contrato.

## 1.101.0 — roteiro do PC e status unificado

### O que mudou
- **Roteiro do PC em sete etapas** (`docs/ROTEIRO-PC.md`): base de produção,
  status dos dois lados, pareamento PC ↔ celular, memória e pessoas, segurança,
  voz e segundo plano, empacotamento. Cada etapa com entregável e aceite, e o
  que depende de aparelho declarado.
- **Status unificado** (`lib/core/status_plataforma.dart`): um modelo só lê o
  formato do celular e o do PC (`status_pc`), titula cada lado (“Status do PC” /
  “Status do celular”) e formata memória, disco, bateria, temperatura, rede e
  tempo ligado do mesmo jeito.
- **Sem número inventado**: campo ausente desaparece da lista e `semDados` diz
  que aquele lado não respondeu — inclusive “sem conexão” para o celular
  enquanto o pareamento não existir.

### Limites declarados
- Só a Etapa 1 do roteiro tem código nesta versão; nenhuma etapa foi executada
  em PC físico.
- A decisão entre manter o Electron e migrar para Flutter no PC fica para o fim
  da Etapa 3.

## 1.100.0 — hora e data no aparelho também com o app aberto

### O que mudou
- **Hora e data sem provedor**: “que horas são”, “que dia é hoje”, “qual a
  data” e “dia da semana” são respondidas pelo relógio do aparelho com a tela
  aberta também — mesma fala, mesmo relógio e mesmo rótulo de histórico do
  segundo plano. Antes, com a tela aberta, a pergunta gastava chave de IA.
- **Tabela de paridade atualizada**: hora e data saíram de “só no segundo
  plano” e entraram em “ambos”. Agora são 16 ações em paridade, 4 só na tela e
  5 sem voz.
- O contrato passou a exigir que a regra esteja **ligada no caminho de voz**, e
  não só que o arquivo exista.

## 1.99.0 — ligação com “chama” no segundo plano e paridade das ações em teste

### O que mudou
- **Ligação por voz com o app fechado**: a regra de ligação do segundo plano
  passou a aceitar os mesmos verbos do app aberto — “chama o Murilo” e “chamar
  a Ana” agora ligam nos dois modos. Antes, no fundo, caíam na IA.
- **Contrato de paridade das ações** (`tests/test_bloco_122.py`): tabela
  explícita do que existe na tela, no segundo plano, só num dos dois ou em
  nenhum. Se a divergência voltar, o projeto falha.
- **Verbos de ligação e mensagem comparados** entre Dart e Kotlin pelo contrato,
  além dos apps de mensagem e das regras de cada ação.

### O que a tabela revelou
- Hora e data são respondidas no aparelho **só no segundo plano**; com a tela
  aberta a pergunta gasta provedor de IA. Ficou declarado como pendência.
- Ficha de pessoa, circuito, localização e música por nome continuam só na tela.
- Notas de memória, notificações, visão, tarefas e arquivos continuam sem voz.

## 1.98.0 — registros antigos sem PIN

### O que mudou
- **Limpeza única na abertura**: conversas e rascunho salvos antes da máscara
  são relidos e regravados com o PIN já trocado por `[oculto]`.
- **Histórico de execuções**: `JarvisFundo.sanearHistorico` reescreve o
  histórico, a última ação e o último resultado na primeira abertura do app; e
  `anotar` já limpa os registros antigos ao gravar um novo.
- **Nada é apagado**: o conteúdo antigo continua lá, só o PIN sai.
- Marcas `jarvis.mascara.antigos.v1` (conversas) e `mascara_pin_v1` (histórico)
  garantem que a passada acontece uma vez só.

### Limites declarados
- Registro restaurado de backup antigo depois da limpeza não é limpo de novo;
  a máscara vale na próxima gravação.
- Nada foi validado em aparelho físico nesta sessão.

## 1.97.0 — a máscara de PIN não atrapalha apelido nem comando

### O que foi conferido
- **Apelido com número** continua inteiro: “chama o Murilo de Murilo 2” guarda
  `Murilo 2` e resolve o contato `Murilo 2` em vez de cair no `Murilo`.
- **Comando com número** continua funcionando: “manda mensagem para o Murilo no
  WhatsApp dizendo que o código é 4321” chega ao envio com `o código é 4321`.
- **A máscara só existe na gravação**: histórico de execuções e conversa salva.
  As regras de apelido, de contato e de mensagem não conhecem a máscara, então
  nada é mascarado antes de o comando ser entendido ou enviado.

### O que mudou no código
- Teste puro `tool/pin_sem_colisao_test.dart` e contrato
  `tests/test_bloco_120.py`, que falham se a máscara entrar no caminho de
  interpretação (Dart ou Kotlin).
- Nenhuma mudança de comportamento no app: só prova e trava.

## 1.96.0 — PIN fora do histórico de conversas

### O que mudou
- **Máscara na conversa salva**: o `ConversaStore` grava uma cópia com título e
  mensagens mascarados. “Meu PIN é 4321” fica salvo como “Meu PIN é [oculto]”,
  inclusive no título automático da conversa.
- **Rascunho também**: texto pela metade com PIN vai para o disco mascarado.
- **A tela não muda**: a máscara existe só na cópia gravada. Durante a sessão a
  conversa continua como foi dita; ao reabrir, o que estava salvo mostra
  `[oculto]`.
- **Telefone preservado**: 9 dígitos ou mais continuam inteiros, como no
  histórico de execuções.

### Limites declarados
- Conversas salvas antes desta versão continuam com o texto antigo no disco.
- Nada foi validado em aparelho físico nesta sessão.

## 1.95.0 — PIN dito em voz alta não entra no histórico

### O que mudou
- **Máscara de PIN no histórico**: qualquer sequência isolada de 4 a 8 dígitos
  dita em voz alta vira `[oculto]` antes de ser gravada. “O meu PIN é 4321” fica
  como “O meu PIN é [oculto]”.
- **Duas camadas**: o app mascara antes de enviar pelo canal e o Android mascara
  de novo no funil de gravação (`JarvisFundo.anotar`), que é por onde passa todo
  registro — inclusive o do serviço de segundo plano.
- **O que continua legível**: hora (“às 9”), valores curtos e telefone com 9 ou
  mais dígitos não são mascarados, porque não cabem num PIN deste app.

### Limites declarados
- A máscara cobre o histórico de execuções. A conversa que você vê na tela
  continua com o texto como foi dito — ela é outra gravação, e mascarar ali
  mudaria o que você leu.
- Um ano de 4 dígitos (“2026”) também é mascarado: a regra é simples e
  previsível de propósito.
- Nada foi validado em aparelho físico nesta sessão.

## 1.94.0 — ensina apelido, mostra o mapa da voz e fecha a conferência

### O que mudou
- **Aprender apelido novo por voz**: “o apelido do Murilo é Murilin”, “chama o
  Murilo de Murilin” ou “conhece o Murilo como Murilin”. O par fica guardado no
  aparelho e vale em mensagem, ligação, e-mail e ao abrir a conversa — no app e
  com o app fechado.
- **Esquecer apelido**: “esquece o apelido Murilin” remove o ensinado sem
  mexer no contato da agenda.
- **Sem sequestrar conversa**: só vira apelido a frase com marcador explícito
  (“apelido”, “chama… de”, “conhece… como”). “O céu é azul” continua conversa.
- **Lista de apelidos no painel do aparelho**: a seção “Apelidos aprendidos”
  mostra cada par *apelido → nome salvo*.
- **Mapa da voz**: a tela “Mapa da voz” (ou “telas por voz”, “comandos de voz”)
  lista todas as frases que funcionam, com exemplo em cada linha.
- **Pergunta respondida no aparelho**: “quais telas você abre?” responde sem
  provedor de IA, com o total de telas e o caminho para a lista completa.
- **Conferência das funções restantes virou teste**: cada tela do app agora
  precisa ter caminho de voz ou uma exclusão declarada com motivo, e o contrato
  falha se alguém acrescentar tela sem voz.

### Limites declarados
- Continuam fora da voz, de propósito: **modo visita** (fluxo de segurança com
  PIN) e **conflitos de sincronização** (a tela precisa da lista de conflitos e
  do cofre).
- Apelido ensinado vale para o aparelho, não para a nuvem.
- Nada foi validado em aparelho físico nesta sessão (gravação do apelido nos
  contatos reais, abertura do mapa e resposta falada).

## 1.93.0 — entende o nome do contato e completa as telas por voz

### O que mudou
- **Nome do contato como ele é falado**: o JARVIS lê a agenda do aparelho e
  entende apelido, emoji, acento, letra repetida e erro de fala. “Biaa🩵🩵”
  salvo no celular atende por “Bia”, “Beatriz” ou “Bianca”; “Murilin” e
  “Murilinho” acham “Murilo”; “Zé” acha “José”; “Nanda” acha “Fernanda”.
- **Sem palpite**: quando o nome serve para duas pessoas (uma Beatriz e uma
  Bianca), a resposta pergunta com os nomes encontrados em vez de escolher uma.
- **Aprende o jeito de falar**: quando o nome dito é diferente do salvo e o
  contato é único, o par fica guardado no aparelho e a próxima vez é direta.
- **Lista de contatos no painel do aparelho**: a busca mostra os contatos do
  celular e põe no topo o mais parecido com o nome digitado ou falado.
- **Mensagem, ligação, e-mail e conversa** usam o mesmo entendimento de nome,
  com o app aberto e com o app fechado.
- **Telas que faltavam por voz**: “abre os backups”, “abre as regras do palco”,
  “abre o histórico de voz” e “abre a palavra de ativação” agora abrem — elas
  existiam no app mas não estavam na tabela de voz.

### Limites declarados
- A agenda fica no aparelho; o JARVIS só lê com a permissão de contatos e não
  envia nome nem número para provedor de IA.
- Apelidos muito distantes do nome salvo (um apelido de família, por exemplo)
  não são adivinhados: use o nome salvo uma vez e o JARVIS aprende.
- Nada foi validado em aparelho físico nesta sessão (contatos reais, emoji no
  nome salvo e o toque em Enviar).

## 1.92.0 — mensagem sem toque e app aberto já na ação

### O que mudou
- **Mensagem sem toque**: com o serviço de acessibilidade autorizado e o
  interruptor “Enviar mensagem sem toque” ligado, o JARVIS abre a conversa com
  o texto pronto e toca no botão Enviar por você. Vale para WhatsApp, WhatsApp
  Business, Telegram, Gmail/e-mail e SMS quando o SMS não sai direto.
- **Travas do envio assistido**: só toca com o app na frente, com o texto
  pedido visível na tela e num botão de enviar do próprio app. Se o botão não
  aparecer no prazo, a resposta diz que faltou o toque — nada de dizer que
  enviou sem ter enviado.
- **Interruptor na tela de acessibilidade**: “Autorizo tocar em Enviar por
  mim”, separado do consentimento de leitura, para desligar quando quiser.
- **Abrir app já na ação**: “abre o WhatsApp na conversa da Ana”, “abre a
  conversa com o João no WhatsApp”, “abre o Gmail para escrever para a Ana”,
  “abre o mapa até a Rua das Flores”, “abre o mapa de São Paulo”, “abre o
  YouTube e pesquisa gatos”, “abre o Spotify e toca Legião Urbana”, “abre a
  câmera” e “abre a calculadora”.
- **No app e no segundo plano**: a conversa reconhece o pedido antes do comando
  de abrir app pela lista, e o serviço de palavra de ativação reconhece o mesmo
  pedido antes de gastar provedor de IA.
- **Contato pelo nome**: conversa e e-mail procuram o telefone e o endereço nos
  contatos do aparelho; sem achar, o app abre na tela inicial e a resposta diz
  o que faltou.
- **Abrir o app pelado continua igual**: “abre o WhatsApp” segue no comando de
  app que já existia, com desambiguação por nome.

### Limites declarados
- O envio sem toque depende do serviço de acessibilidade do Android e da
  permissão de “Exibir sobre outros apps” para agir com o app fechado.
- Apps de terceiro podem mudar o rótulo ou o lugar do botão Enviar; nesse caso
  o JARVIS não toca e a conversa fica com o texto pronto.
- Instagram e Telegram só caem direto na conversa quando o usuário é dito; com
  nome de contato, o app abre na tela inicial.
- Nada foi validado em aparelho físico nesta sessão (toque real no Enviar,
  conversa do WhatsApp por nome e rota no mapa).

## 1.91.0 — abre tudo por voz, inclusive com o app fechado

### O que mudou
- **Telas do JARVIS por voz**: “abre o modo visão”, “exibe o modo palco”,
  “abre a memória”, “mostra as pessoas”, “abre as configurações”, “abre o
  histórico”, “abre o segundo plano” e as demais telas do app agora abrem de
  verdade — antes o pedido caía no comando de abrir app e o Android procurava
  um aplicativo chamado “visão”.
- **No app e no segundo plano**: o serviço de palavra de ativação reconhece as
  mesmas telas e abre o app já nelas, sem passar pela IA.
- **Mensagem e ligação com o app fechado**: “manda mensagem para a Ana no
  WhatsApp dizendo que chego às 9” e “liga para a Ana” agora funcionam fora da
  tela, pelo mesmo caminho dos apps de destino. SMS sai direto quando há
  permissão de enviar SMS; sem ela, a conversa fica pronta para o toque final.
- **Ligação honesta**: com permissão de chamada o número é discado; sem ela, o
  discador abre com o número e a resposta diz que falta o toque em ligar.
- **Abrir app de terceiro continua igual**: “abre o WhatsApp” segue no comando
  de app, com desambiguação por nome, e não é confundido com as telas do
  JARVIS.

### Limites declarados
- Abrir tela ou app de terceiro com o JARVIS fechado depende de “Exibir sobre
  outros apps”; sem essa autorização a resposta diz o que falta.
- Nenhum app de terceiro aceita envio silencioso: WhatsApp, Telegram, e-mail e
  os demais abrem a conversa com o texto e o toque em enviar continua seu.
- O reconhecimento é por frase fechada (verbo de abrir + nome da tela); frase
  fora desse formato segue para a conversa normal.
- Nada foi validado em aparelho físico nesta sessão (abrir telas com o app
  fechado, mensagem e ligação no segundo plano).

## 1.90.0 — voz mais rápida, tarefas por voz e mudo na tela principal

### O que mudou
- **Voz mais veloz**: todos os perfis falam mais rápido e chegou o perfil
  **Rápida**. O padrão (Grave) saiu de 0,88 para 1,12 de ritmo — cerca de 27%
  mais rápido sem abrir nada.
- **Tarefas por voz no app**: pausar, continuar, avançar e voltar a música,
  mandar mensagem por WhatsApp/Telegram/SMS/e-mail, ligar para um contato e
  ativar ou desativar o núcleo flutuante agora acontecem quando você pede
  falando, não só pelas telas.
- **Tarefas por voz no segundo plano**: o serviço entendeu música (qualquer app
  tocando, não só o Spotify) e o núcleo flutuante. O palco e a automação de tela
  continuam como estavam.
- **Botão de mudo na tela principal**: o cartão MICROFONE da Central de Comando
  para o detector de palavra de verdade, interrompe a fala e mostra a faixa
  “JARVIS MUDO”. Desligar volta a escutar na hora.
- **Fala começa na hora**: a voz externa não segura mais a resposta. A frase
  seguinte é gerada enquanto a atual toca, a primeira tem prazo de 2,5 s e, se
  a nuvem não responder, a voz do aparelho assume na hora — o resto da mesma
  resposta continua nela. Frases longas sem ponto agora falam na vírgula, em
  vez de esperar o parágrafo inteiro.
- **Modo de visita mais claro**: cabeçalho com avatar, selo “SEM DADOS”,
  sugestões de perguntas que ele responde sem provedor, balões novos e ajustes
  em cartões.

### Limites declarados
- Música em segundo plano depende do acesso a notificações do JARVIS: sem ele,
  o Android não entrega a sessão de mídia e a resposta diz que não encontrou
  app tocando.
- Mandar mensagem e ligar continuam valendo com o app aberto; abrir a conversa
  de outro app a partir do segundo plano depende de “Exibir sobre outros apps”.
- Ritmo 1,60 pode picar palavras em sintetizadores antigos; Natural e Grave
  continuam disponíveis.
- O prazo da voz externa é uma escolha de velocidade: uma nuvem lenta troca o
  Fish Audio pela voz do aparelho em vez de atrasar a resposta. Se a conexão
  for boa, o Fish Audio continua falando normalmente.

## 1.89.2 — um chat só, fala mais cedo e fundo que não desiste

### O que mudou
- **Um chat por sessão**: sair da conversa e voltar continua no mesmo chat; a
  conversa só recomeça depois de fechar e abrir o JARVIS. A anterior fica
  guardada no histórico, e conversa vazia não aparece na lista.
- **Histórico na tela inicial**: o ícone de relógio, ao lado de Configurações,
  abre as conversas passadas — com busca, fixar e apagar.
- **Fala enquanto a resposta chega**: o JARVIS fala por frases assim que elas
  ficam prontas, em vez de esperar a resposta inteira. Parar a geração cala o
  que ainda estava na fila.
- **Segundo plano sem falso aviso**: durante uma resposta legítima o serviço
  recebe um sinal de vida e renova o prazo. Antes, uma resposta lenta virava
  "o provedor demorou demais" mesmo com a IA respondendo.
- **Fish Audio no segundo plano**: com o app fechado, a resposta é gerada com a
  chave que está no cofre e tocada pelo serviço. Se não der, a voz do aparelho
  fala em vez de deixar o JARVIS mudo.

### Limites declarados
- Cada frase falada é uma chamada ao Fish Audio: começa mais cedo, mas consome
  mais cota.
- Nada foi testado em aparelho físico nesta sessão (fala em fluxo, fundo com o
  app fechado e reinício do chat ao reabrir).

## 1.89.1 — as regras do palco ficam nas suas mãos

### O que mudou
- **Regras por tipo de mídia**: no palco, o botão "Regras do palco" abre um
  editor onde cada tipo — foto larga, foto em pé, foto quase quadrada, vídeo e
  notícia — tem a sua altura na tela (de 15% a 62%) e a sua escolha entre
  **preencher (recorta)** e **mostrar inteira**.
- **Limiares da foto**: dois controles dizem a partir de qual proporção a foto
  vira capa larga e até qual ela é tratada como retrato. O app impede que os
  dois se cruzem.
- **Prévia sem internet**: a prévia é desenhada no aparelho com um retângulo,
  um gradiente e um ícone — não pede imagem à rede, então funciona no modo
  avião e não baixa nada.
- **Guardado no aparelho**: as regras ficam em `SharedPreferences`. Arquivo
  estragado volta ao padrão; falha de gravação aparece como aviso, não como
  "salvo". "Voltar ao padrão" devolve o enquadramento original.

### Limites declarados
- A prévia mostra o tamanho relativo (fração da tela), não centímetros.
- Nada foi testado em aparelho físico nesta sessão.

## 1.89.0 — contatos para fora, rotinas que repetem e palco que se ajusta

### O que mudou
- **Exportar contatos**: a tela do aparelho ganhou "Exportar todos (.vcf)". O
  app lê os contatos do Android (com a permissão que você já autoriza para
  buscar), monta um arquivo vCard 3.0 com nome, telefones e e-mails e grava em
  `Android/data/com.jarvis.nova/files/exports`. O botão "Enviar o arquivo
  para…" abre o compartilhamento do Android, e quem escolhe o destino é você.
  Nada sai do telefone sozinho.
- **Rotinas, automações e tarefas que repetem**: o gatilho de horário passou a
  ter repetição — **todo dia, toda semana (com os dias marcados), todo mês (dia
  do mês) e uma vez por ano (dia e mês)** — e as tarefas ganharam "Repetir".
  Tarefa concluída que repete já cria a próxima data com o mesmo horário e
  agenda o lembrete novo. Mês curto não quebra: dia 31 em fevereiro vira o
  último dia do mês.
- **Editar o que existe**: automações e tarefas têm botão "Editar", com os
  campos preenchidos, em vez de só apagar e criar de novo.
- **Palco que se ajusta à mídia**: a moldura deixou de ser uma caixa fixa de 210
  px. Foto larga vira capa recortada; foto em pé aparece inteira, sem corte;
  imagem quadrada fica em caixa média; notícia usa capa baixa para o texto
  aparecer; vídeo tem capa com botão de play; item sem imagem ocupa menos
  espaço. A altura tem teto de 62% da tela.

### Limites declarados
- Repetição diária e semanal é reprogramada pelo próprio Android a cada
  disparo; mensal e anual são agendadas para a próxima data e reprogramadas
  quando o app abre.
- O `.vcf` fica na pasta do app (não em Downloads); para guardar fora, use
  "Enviar o arquivo para…" e escolha o destino.
- Nada disso foi aberto em aparelho nesta sessão.

## 1.88.7 — a voz externa e o núcleo saem de dentro do módulo

### O que mudou
- **Dois atalhos na gaveta**: "Voz externa" abre a tela do ID de voz e da chave
  da Fish Audio, e "Núcleo flutuante" abre a tela do núcleo, com o interruptor
  de sobreposição e a autorização. Antes, a voz externa só existia dentro do
  módulo de timbre (gaveta → Timbre → módulo → botão) e o núcleo só dentro da
  tela do Avatar 3D — na prática, ninguém encontrava.
- **Botão na tela de Voz**: quem entra por "Voz" vê "Voz externa (ID)" no topo,
  com o aviso de que, desligada, a fala continua sendo a do aparelho.
- **Travas contra o retorno do problema**: teste de widget da gaveta (um toque
  leva a cada tela) e contrato estático que reprova se algum desses acessos
  sumir de novo.

### O que não mudou
- Nenhum campo novo e nenhuma permissão nova: os mesmos campos de ID, chave,
  interruptor "usar esta voz nas respostas" e o botão de testar voz.

## 1.88.6 — o núcleo vira mascote: cor e ritmo por estado

### O que mudou
- **Núcleo vivo**: o flutuante muda de cor e de cadência conforme o JARVIS está
  **ouvindo** (verde-água, giro devagar e ondas de sonar), **pensando** (violeta,
  giro rápido e um arco girando) ou **falando** (âmbar, respiração no ritmo da
  boca e barras de fala). Em espera fica no azul calmo de antes. A cor caminha
  até a do estado em vez de saltar, então a troca parece respiração.
- **Fish Audio fala de verdade nas respostas**: a tela de voz externa já
guardava o ID e a chave, mas a conversa só usava a voz do Android. Agora, com a
voz externa ligada, o texto vira MP3 no `api.fish.audio/v1/tts` e é tocado pelo
`MediaPlayer`; sem chave, sem rede, sem cota ou se o áudio não tocar, o JARVIS
volta para a voz do aparelho em vez de ficar mudo. O botão de silenciar e o
gesto de virar o celular param as duas vozes.
- **De onde vem o estado**: a escuta vem do detector de palavra de ativação; o
  pensamento começa quando a conversa pede a resposta e termina quando o texto
  chega; a fala é contada durante a síntese de voz (duas leituras em fila não
  apagam o âmbar cedo). Fechar a conversa devolve o núcleo à escuta.

### Verificação
- `flutter analyze` limpo; **396 testes**; **109/109 contratos**.
- Limite: sem Android SDK o Kotlin não foi compilado nem visto em aparelho; a
  cor e o ritmo nativos não foram observados em tela.

## 1.88.5 — especialista em CADeSIMU e programação, modo palco e microfone de perguntas

### O que mudou
- **Especialização em CADeSIMU e programação**: o pedido que fala a língua de
  uma das duas áreas recebe uma instrução de sistema própria, com foco em
  comando, ladder, dimensionamento e leitura do `.cad` (CADeSIMU) e em criação,
  revisão, erro e teste de código (programação). A instrução declara os limites:
  não gera `.cad` nativo, não simula o CADeSIMU por dentro e **não executa
  código**. Vale na conversa e na voz de fundo; o resto continua conversa comum.
- **Modo palco** (`Modo palco`, no catálogo): pesquisa imagens na Wikimedia
  Commons, notícias no RSS do Google Notícias e vídeos no Dailymotion — as três
  fontes **sem chave** e sem conta — e exibe o resultado na tela. A imagem e a
  capa do vídeo aparecem no palco; o vídeo e a matéria abrem no navegador, com
  botão para copiar o link. Sem internet ou fonte fora do ar, a tela mostra o
  motivo em vez de inventar resultado.
- **Palco direto da conversa**: escrever “mostra fotos de…”, “me mostra um
  vídeo sobre…” ou “traz as últimas notícias de…” abre o palco já pesquisando,
  sem passar pelo módulo e sem gastar chamada do provedor.
- **Núcleo: menu acompanha e consumo real**: o menu agora reposiciona junto com
  o arrasto, trocando de lado quando não cabe, e a tela mede CPU do processo e
  variação de bateria em janelas controladas por modo — com aviso de amostra
  curta, tela apagada, aparelho carregando ou bateria sem queda, e sem prometer
  watts por núcleo.
- **Núcleo: menu e medição**: toque longo no núcleo abre um menu escuro com
  pausar/retomar, modo econômico, teletransportar, tamanho P/M/G, abrir o JARVIS
  e desligar; toque curto continua abrindo o app. A tela ganhou uma medição real
  de quadros por segundo e tempo em cada modo, com diferença percentual, aviso de
  amostra curta e botão para zerar.
- **Núcleo: pausar e modo econômico**: “Pausar o núcleo” congela o giro e o
  teletransporte sem tirar o núcleo da tela (ele continua visível e abrindo o
  app no toque); “Modo econômico” cai para 20 quadros por segundo, diminui o
  brilho, para de redesenhar com a tela apagada e dobra o intervalo entre os
  teletransportes.
- **Núcleo flutuante 3D**: como os mascotes de desktop, um núcleo pequeno
  (112 dp por padrão, ajustável de 72 a 160) fica por cima dos outros apps,
  gira e brilha, arrasta com o dedo, abre o app no toque e se teletransporta
  sozinho — some, reaparece em outro ponto com um clarão. A esfera é calculada
  no aparelho; exige “Exibir sobre outros apps”.
- **Ficha de pessoa por voz**: “Jarvis, crie a ficha de Murilo, que tem 16
  anos…” é entendido na conversa e no segundo plano. Como o app só guarda
  fichas com consentimento, ele repete os dados e espera um “confirmo” antes de
  gravar; a ficha entra no mesmo cofre da tela de Pessoas.
- **Interruptor duplo no circuito por prompt**: agora é uma família própria —
  duas lâmpadas, cada uma com sua tecla, montadas e validadas pela simulação,
  em vez de virar uma lâmpada com um interruptor só.
- **Palco por voz com o app fechado**: “Jarvis, mostra fotos de…” é reconhecido
  pelo serviço de segundo plano (`JarvisPalco.kt`), que abre o app com o tipo e
  o assunto já prontos. Exige “Exibir sobre outros apps”; sem essa autorização
  ele diz o que falta em vez de afirmar que abriu.
- **Microfone com melhor reconhecimento**: escolha da alternativa pela nota de
  confiança (não mais a primeira), folga de silêncio maior para pergunta com
  pausa no meio e vocabulário de domínio como pista no Android 13+ (elétrica,
  CADeSIMU, programação, palco e comandos do dia a dia).
- **Segundo plano aceita pergunta**: a escuta depois da palavra de ativação vai
  a 20 segundos (antes 12 s), anuncia “pergunte ou dê um comando” e manda o que
  não for comando para o provedor de IA já configurado. O aviso de microfone e
  a tela de segundo plano passaram a dizer isso.
- **Estado dos módulos**: 26 módulos — 17 prontos, 5 parciais e 4 ausentes. O
  `Modo palco` entra como **parcial**, porque exibe imagem e notícia, mas vídeo
  e matéria abrem fora do app.

Limite honesto: nada disto foi aberto em aparelho. `flutter analyze` passou,
`flutter test` fechou 341 testes e os 107 contratos Python passaram, mas as
fontes do palco não foram medidas no celular, o microfone novo não foi ouvido
em aparelho físico e a qualidade do reconhecimento continua não medida. O palco
depende da internet do aparelho e da política de cada serviço público.

## 1.88.4 — modo programação e avatar 3D de verdade

### O que mudou
- **Modo programação** (`Programação`, no catálogo e na gaveta): criar, analisar,
  modificar e explicar código, com área de código, contador de linhas, colar,
  limpar e o botão “Usar na área” nos blocos da resposta. A resposta vem do
  provedor de IA configurado; sem chave, a tela diz que falta a chave.
- **Prompt de código montado no aparelho** (`promptDeCodigo`): objetivo,
  restrições e formato, sem provedor e sem rede. É o único pedaço do modo que
  funciona sem chave.
- **Salvar em Arquivos**: grava `codigo_<linguagem>.txt` na pasta isolada, sem
  sobrescrever arquivo anterior. Texto, não programa.
- **Avatar 3D**: o módulo deixou de dizer “não existe”. A malha do busto é
  gerada por revolução do perfil, girada em dois eixos e projetada em
  perspectiva no próprio Flutter, com luz, olhos que piscam, boca que abre no
  estado “falando”, reator pulsando e órbitas. Arraste para girar, dois toques
  para centralizar, cinco estados de prévia.
- **Voz externa agora é Fish Audio**: o ID
  `82d13948027e4be69892dd3d0104e681` continua sendo o padrão local, mas a URL
  (`api.fish.audio/v1/tts`), o corpo (`text`, `reference_id`, `format`) e a
  autenticação (`Authorization: Bearer`) passaram a ser os do serviço. O ID vai
  no corpo, não na URL.
- **Estado dos módulos**: `Programação (sem execução)` e `Avatar 3D` passaram de
  ausentes a **parciais**, com tela própria — 17 prontos, 4 parciais e 4
  ausentes.

Limite honesto: nada disto foi aberto em aparelho. `flutter analyze` passou,
`flutter test` fechou 337 testes e os 106 contratos Python passaram, mas o modo
programação **não executa código** (por definição), a voz do Fish Audio nunca
falou aqui (sem chave nesta sessão) e o avatar **não escuta o microfone**: as
expressões são prévia. O APK de release deste bloco ainda não foi gerado.

## 1.88.3 — a agenda do Android também precisava estar no repositório

### O que mudou
- **O primeiro build de release do Flutter reprovou no Kotlin**, não na chave: os
  secrets funcionaram e o passo da assinatura passou, mas `:app:compileReleaseKotlin`
  parou em `Unresolved reference 'JarvisAgenda'` (dois pontos de `JarvisAparelho.kt`).
- **`JarvisAgenda.kt` existia só neste computador.** A pasta `flutter_app/android/`
  é ignorada pelo git e o `prepare_android_sistema.py` copia os fontes Kotlin de
  uma lista explícita para o pacote `com.jarvis.nova`; a agenda ficou fora dessa
  lista e da lista de conferência, então o CI compilava o app sem ela.
- **O arquivo foi versionado** (`git add -f`, como os outros 18) e passou a ser
  copiado e conferido pelo preparo do Android.
- **O contrato 102 passou a exigir 19 fontes Kotlin versionados**, com
  `JarvisAgenda.kt` entre os obrigatórios.

Limite honesto: a compilação de release roda no GitHub Actions, não aqui (sem
Android SDK nesta sessão). Quem confirma é a próxima execução da esteira.

## 1.88.2 — os fontes Kotlin que o repositório não tinha

### O que mudou
- **O segundo run do CI reprovou em 10 contratos Python**, todos por arquivos que
  existem neste computador e não estavam no repositório: `JarvisComandos.kt`,
  `JarvisSensores.kt`, `JarvisFundo.kt` e mais nove fontes Kotlin vivem em
  `flutter_app/android/`, pasta ignorada pelo `.gitignore`, e só 6 dos 18
  arquivos tinham sido versionados.
- **Os 12 que faltavam entraram no repositório** (`git add -f`) e o `.gitignore`
  agora avisa que eles precisam ser versionados assim.
- **O workflow prepara a integração com o sistema Android** antes dos contratos —
  é isso que grava atalhos, widget, compartilhamento e canal do sistema que
  `test_sistema_android.py` confere.
- **O contrato 102 passou a exigir os 18 fontes Kotlin versionados** e a
  preparação do sistema antes de `flutter test`.

Limite honesto: o código do app não mudou nesta correção; o que muda é o que o
repositório contém e o que o CI prepara. Quem confirma é o terceiro run.

## 1.88.1 — o CI precisava do modelo de ativação

### O que mudou
- **O primeiro run do `flutter-ci.yml` reprovou em `flutter test`**, e o motivo era
  ambiente, não código: o teste do hotword em português confere o
  `android/app/src/main/assets/kws/tokens.txt` real do APK, e esse arquivo vem do
  modelo baixado — a pasta `android/` é ignorada no git.
- **O workflow agora prepara o que os testes leem**: gera a pasta nativa com
  `flutter create --platforms=android` e baixa o modelo com `preparar_kws.py`,
  nessa ordem e antes de `flutter test`.
- **O contrato 102 passou a prender a ordem**: gerar `android/` → preparar o
  modelo → `flutter test`.

Limite honesto: a correção foi feita depois do run vermelho; quem confirma é o
próximo run, não este relatório.

## 1.88.0 — a esteira de CI passa a ser a do Flutter

### O que mudou
- **A `main` agora testa o código que tem.** O workflow novo
  `.github/workflows/flutter-ci.yml` roda a cada push e pull request na `main`:
  `flutter pub get`, `flutter analyze`, `flutter test` e os contratos Python —
  a mesma lista do `npm run test:all`, lida do `package.json` por
  `ci/contratos_python.py`, para o CI não envelhecer em relação à suíte local.
- **Fim do X vermelho herdado.** `build-apk.yml` e `ci-android-auditoria.yml`
  (era JS/Capacitor: copiavam módulos para `www/` e geravam `android/` com
  `npx cap add android`) não disparam mais sozinhas em push nem em pull request;
  ficam apenas para execução manual.
- **Fim do cancelamento cruzado.** As duas dividiam o grupo
  `jarvis-nova-android-${{ github.ref }}` com `cancel-in-progress: true`, então
  quem começava derrubava a outra na fila. Cada workflow tem grupo próprio — e
  `tests/test_ci_flutter.py` reprova grupo repetido em qualquer workflow.

Limite honesto: o workflow novo não rodou no GitHub nesta sessão. Verificado
aqui: `flutter analyze` e `flutter test` verdes, contratos Python verdes e o
contrato 102 aprovado. A primeira execução real, no push, é o teste de verdade.

## 1.87.0 — editar o circuito do simulador por prompt

### O que mudou
- **O circuito aberto agora aceita ordem.** “Troca o R1 por 470 ohms”, “muda a
  fonte para 24 V”, “ajusta o KT1 para 5 segundos”, “abre o S1” — a conversa
  aplica no aparelho, **refaz a simulação** e responde com o antes e o depois:
  “R1: 1 kΩ → 470 Ω. A potência total foi de 0,144 W para 0,306 W.”
- **“Simula de novo” também vale**: refaz a conta sem mudar nenhuma peça.
- **Sabe o que é seu**: o simulador publica o esquema em uso ao abrir e a cada
  mudança feita na tela; a conversa edita exatamente esse, e o botão “Abrir no
  simulador” leva o resultado editado.
- **Recusa honesta**: não acrescenta nem remove peça (mudaria a ligação), não
  escolhe entre dois resistores quando o pedido é genérico, pede o valor quando
  falta e avisa quando não há circuito aberto. Nada de inventar esquema.
- **Voz de fundo**: mesma edição quando o circuito está na memória do motor; sem
  ele, a fala orienta a abrir o simulador em vez de fingir que editou.

Limite honesto: nada disto foi compilado nem rodou em aparelho nesta sessão. A
edição mexe em valor de peça e estado de interruptor — não em ligação, posição na
grade ou contato auxiliar.

## 1.86.0 — circuito por prompt no chat e na voz

### O que mudou
- **Agora dá para pedir o circuito conversando.** “Monta um circuito de lâmpada
  de 12 V e 5 W com interruptor”, “faça um divisor de tensão de 12 V” ou
  “acender a lâmpada 5 segundos depois de apertar o botão” são montados no
  aparelho, simulados e respondidos na conversa — **sem gastar provedor de IA e
  sem chave**.
- **A ordem é segura**: a decisão vem depois dos comandos do aparelho e antes de
  qualquer provedor. Se o texto for pergunta (“o que é um resistor”, “explica o
  divisor de tensão”), nada muda: a IA responde como antes.
- **Cartão com atalho**: quando a simulação fecha, aparece acima do campo de
  texto “Circuito montado: <título> · N trechos · simulação fechada” com o botão
  **Abrir no simulador**, já com o esquema carregado.
- **Recusa honesta**: pedido fora das oito famílias (trifásico, transistor,
  corrente alternada) responde com o motivo e **não** abre o simulador.
- **Voz de fundo também**: com o app fora da tela, o mesmo pedido é montado e
  falado — é o único caminho que responde algo útil sem provedor configurado.

Limite honesto: nada disto foi compilado nem rodou em aparelho nesta sessão. A
interceptação é por texto (verbo de montagem + substantivo de circuito), não é
classificador aprendido: pedido escrito de outro jeito continua indo para a IA.

## 1.85.0 — restos da auditoria, voz externa e circuito por prompt

### O que mudou
- **Nenhum módulo fica mais no aviso “Integração em auditoria”.** Cada um dos 25
  módulos do catálogo agora declara o estado real — **funciona**, **funciona em
  parte** ou **não existe neste APK** — com um motivo próprio. Quem já tinha
  tela abre por botão: Tarefas, Segurança, CADeSIMU, Habilidades, Visão,
  Arquivos, Gestos, Timbre, Atualizações e os módulos do Android. Quem não tem
  tela diz onde ela mora (gaveta); quem não existe diz o que falta.
- **Hermes Agent e Agentes especializados passaram a existir de verdade.** São
  12 agentes com roteamento por domínio, o plano de execução em passos (elétrico,
  código, visão, arquivos, conversa) e a execução pelo provedor configurado.
  Sem chave, o plano aparece e a tela diz que falta a chave.
- **Modelos locais agora explica em vez de prometer.** A tela lista o que roda
  sem internet neste APK e o que seria preciso para um modelo de texto local —
  runtime, pesos e escolha por tamanho.
- **“Criar circuito por prompt”.** Você descreve — “lâmpada de 12 V e 5 W com
  interruptor”, “divisor de tensão de 12 V”, “partida direta de um motor de
  24 V”, “acender a lâmpada 5 segundos depois de apertar” — e o JARVIS monta o
  esquema, **simula** e só então oferece abrir no simulador. Oito famílias de
  circuito; fora delas, ele diz o motivo e o que sabe montar.
- **Voz externa por ID.** O ID `82d13948027e4be69892dd3d0104e681` é o padrão.
  A tela “Voz externa (ID)” guarda o ID, guarda a **chave no cofre do aparelho**
  e toca o áudio pelo MediaPlayer do Android. Sem chave, nada é chamado e a voz
  do aparelho continua valendo.

Limite honesto: nada disto foi compilado nem rodou em aparelho nesta sessão. O
Kotlin novo não foi compilado, a voz externa nunca falou (não há chave aqui) e
o projetista monta oito famílias — trifásico, transistor, corrente alternada e
o .cad nativo do CADeSIMU continuam fora, agora com motivo escrito na tela.

## 1.84.0 — hotword em português

### O que mudou
- **As frases de ativação agora falam português.** Em “Voz e palavra de
  ativação” aparece a lista completa — Jarvis, Javis, Jarvi, Jarve, Jarviz,
  Jarves, Javi, Javali, Charles, Chales, Chale — mais as frases de tratamento
  **“Ei Jarvis”, “Oi Jarvis”, “Alô Jarvis” e “Olá Jarvis”**, cada uma com a
  pronúncia escrita ao lado.
- **Você escolhe quais valem.** Ligar ou desligar grava a escolha e religa o
  detector na hora; a escolha também vale com o app fechado, porque o serviço
  Android lê as linhas gravadas pelo Flutter antes de abrir o microfone.
- **O padrão não muda**: as 11 frases que já existiam seguem ligadas; as quatro
  novas vêm desligadas, porque cada palavra extra custa processamento e pode
  acordar o JARVIS por engano. O teto é 16 frases ao mesmo tempo.
- **A tela diz qual frase soou**: “Última ativação recebida: Ei Jarvis”, em vez
  da linha de tokens do modelo.
- **O motor só aceita linha válida**: as frases chegam tokenizadas do Flutter e
  cada token é conferido contra o `tokens.txt` do modelo antes de gravar; linha
  inválida é descartada em vez de derrubar o detector.

Limite honesto: o modelo acústico continua sendo inglês (não existe modelo
público de KWS em português). As frases com “ei/oi/alô/olá” melhoram a chamada
natural, mas a taxa de acerto de cada uma só pode ser medida no seu aparelho,
com a sua voz. Nada disto foi compilado nem testado em aparelho nesta sessão.

## 1.83.0 — comandos de tela com o app fechado

### O que mudou
- **A tela agora funciona no segundo plano.** Com o app fechado e a palavra de
  ativação ouvida, “ler a tela”, “rolar para baixo” e “tocar em Enviar” são
  interpretados no próprio Android, sem depender do Flutter.
- **Tocar continua exigindo confirmação.** O JARVIS pergunta em voz alta
  (“Posso tocar em Enviar? Diga confirmar ou cancelar.”), escuta a resposta e só
  então age. Sem resposta em 20 segundos, o toque é descartado e ele avisa que
  nada foi tocado.
- **Mesmo consentimento do app**: o fundo lê `jarvis.acessibilidade.ativo` das
  preferências do Flutter (desligado por padrão). Desligado o interruptor, a
  recusa é dita e registrada, sem tocar em nada.
- **Mesmo escopo estreito**: ler, tocar, rolar e parar. Não digita, não lê senha
  nem o que você escreveu em campos de texto.
- **Histórico**: leitura, rolagem, toque, cancelamento e recusa entram no
  histórico de execuções com a origem “segundo plano”.
- O microfone só abre depois que a pergunta termina, para o JARVIS não se ativar
  com a própria voz.

Limite honesto: nada disto foi compilado nem testado em aparelho nesta sessão; a
confirmação depende do reconhecimento de fala offline entender “confirmar”.

## 1.82.0 — comandos de tela na conversa, com confirmação antes de tocar

### O que mudou
- **A voz já alcança a tela.** “Ler a tela”, “rolar para baixo” e “tocar em
  Enviar” passam a ser entendidos no mesmo caminho da conversa por voz e do
  texto digitado, sem passar por provedor de IA.
- **Tocar só depois do “sim”.** Um toque nunca executa direto: o JARVIS pergunta
  (“Posso tocar em "Enviar" na tela atual?”) e espera. A confirmação vale por
  botão (`Tocar` / `Cancelar`) ou por fala (“sim”, “confirmo”, “não”,
  “cancelar”).
- **Qualquer outra frase cancela o toque pendente** e segue como conversa
  normal: mudar de assunto nunca deixa um toque armado.
- **Mesmo escopo e mesmo consentimento do ajuste 095**: sem o interruptor
  ligado, o toque é recusado antes de perguntar — nenhuma chamada chega ao
  Android. Leitura e rolagem não pedem confirmação; digitar não existe.
- **Histórico registra a decisão**: execução, recusa e cancelamento aparecem no
  histórico de execuções do aparelho, com a origem (voz ou digitado).

Limite honesto: nada disto foi compilado nem testado em aparelho nesta sessão;
a confirmação por voz depende do reconhecimento ouvir “sim” — se a fala não for
reconhecida, o botão na tela continua valendo.

## 1.81.0 — acessibilidade de tela com escopo estreito e consentimento

### O que mudou
- **O JARVIS passa a ler a tela e tocar por você**, com escopo fechado: ler os
  textos visíveis, tocar num botão pelo texto e rolar a tela. Nada de digitar.
- **Duas autorizações**: o serviço precisa estar ligado em Configurações ▸
  Acessibilidade ▸ JARVIS Nova, e o interruptor “Ler a tela e tocar por mim”
  no app precisa estar ligado. Desligado por padrão, guardado como preferência
  (`jarvis.acessibilidade.ativo`), não como segredo.
- **O que ele nunca faz**: não lê campo de senha, não lê o que você escreveu em
  campos de texto, não usa coordenadas livres, não abre intents arbitrárias,
  não executa shell, não intercepta teclas nem gestos.
- **Tela nova** em Android e dispositivos: estado real do serviço, botão para
  abrir as configurações do Android, campo de comando (“ler a tela”, “tocar em
  Enviar”, “rolar para baixo”) e a lista do que foi lido.
- **Conversa não vira ação**: perguntas (“como tocar violão”) e frases como
  “toque de recolher” continuam indo para a conversa normal.

Limite honesto: nada disto foi compilado nem testado em aparelho nesta sessão.
Apps de banco e alguns apps de mensagem bloqueiam a leitura da tela; quando isso
acontece a resposta é “não encontrei”, nunca um “feito” inventado.

## 1.80.0 — descoberta de modelos (/models) por provedor

### O que mudou
- **A lista de modelos vem do provedor**, não de nomes fixos no código: cada
  cartão de Provedores de IA ganha “Ver modelos”, que consulta `/models` e
  permite filtrar e escolher o modelo. O Gemini usa o endereço nativo, porque o
  caminho de compatibilidade responde 404.
- **A escolha vale nas chamadas**: o modelo escolhido é tentado primeiro na
  conversa, no resumo tático, no segundo plano e no teste de conexão. Se ele for
  retirado (HTTP 404), a chamada cai para o modelo padrão do app na mesma hora,
  em vez de deixar o provedor inutilizável.
- **“Usar o padrão” desfaz a escolha.** A preferência guarda só o identificador do
  modelo; nada de chave.
- **A lista não promete acesso**: OpenRouter devolve o catálogo público inteiro
  (mais de 900 KB) e a chave pode não alcançar todos; a tela diz isso e o teste de
  conexão continua sendo a confirmação real.
- **A descoberta manda só a chave**, nunca a conversa; falha com 401/403/404/429
  é explicada e o modelo padrão continua valendo.

Limite honesto: os endereços foram medidos nesta sessão (lista pública do
Zero-Key e do OpenRouter; os outros exigem chave), mas nenhuma escolha de modelo
foi testada em aparelho físico nem com uma chave real de cada provedor.

## 1.79.0 — provedor sem chave (Zero-Key), opcional e desligado por padrão

### O que mudou
- **Provedor sem chave**: a lista de provedores ganha o `Zero-Key ·
  Pollinations`, que responde sem cadastro e **sem enviar `Authorization`**. Ele
  fica por último na prioridade: só é tentado quando nenhum provedor com chave do
  usuário responde.
- **Desligado por padrão**: sem um “sim” explícito em Provedores de IA, nada é
  enviado ao serviço público. A escolha fica nas preferências do aparelho, não no
  cofre de chaves (não é segredo).
- **Limite declarado na tela e nas mensagens**: o serviço público aceita cerca de
  uma resposta a cada 45 segundos por IP. HTTP 402, 429 e 503 viram explicação de
  limite do serviço, nunca “problema de conexão”.
- **Não finge ter chave**: salvar ou remover chave no Zero-Key é recusado; o
  teste de conexão só roda com o consentimento ligado.
- **Conversa, resumo tático e segundo plano** passam a citar o Zero-Key quando
  não há nenhum provedor configurado, em vez de mandar só cadastrar chave.

Limite honesto: o endpoint público foi medido uma vez nesta sessão (resposta 200
sem chave em 2026-11-21); disponibilidade e cota podem mudar sem aviso, e nada foi
testado em aparelho físico.

## 1.78.0 — atualização OTA conferida pelo SHA-256

### O que mudou
- **Tela “Atualizações” de verdade**: mostra a versão instalada, consulta o
  release publicado e diz com franqueza quando não há atualização, quando não
  existe release ou quando o release não tem APK.
- **Download conferido**: o app baixa o `.sha256` que a esteira publica, calcula
  o SHA-256 enquanto copia o APK e **apaga o arquivo** se o digesto não
  coincidir. Sem digesto publicado, nada é baixado.
- **Instalador do Android**: o APK baixado vai ao instalador pelo FileProvider
  `com.jarvis.nova.fileprovider`, que expõe só `files/updates/`. O Android sempre
  pede confirmação — não existe instalação silenciosa.
- **Esteira publica um Release**: `gh release create android-v<versão>` com o APK
  `jarvis-nova-<versão>-arm64.apk` e o `.sha256` ao lado. Antes o APK só existia
  como artefato de execução, que exige login e expira em 14 dias.
- **Permissão declarada**: `REQUEST_INSTALL_PACKAGES` entra no manifesto pelo
  preparo do Android, junto do provider e do caminho privado.

Limite honesto: nada foi compilado nem instalado em aparelho nesta sessão; a
primeira atualização real depende de a esteira publicar o release e de o APK em
uso ter sido assinado com a mesma chave.

## 1.77.0 — assinatura de release permanente

### O que mudou
- **Build de release assina com a chave do projeto**, lida de `key.properties`
  (fora do repositório). O arquivo pode ficar em `~/.jarvis/key.properties`,
  `flutter_app/android/key.properties` ou no caminho apontado por
  `JARVIS_KEY_PROPERTIES`.
- **Sem chave, o build de release para** com uma mensagem clara. Antes ele saía
  assinado em debug, com chave diferente a cada máquina — e o Android recusava
  instalar a versão seguinte por cima.
- **Aceita também as propriedades `-P` do Gradle** (`storeFile`,
  `storePassword`, `keyAlias`, `keyPassword`), que é como o CI entrega os secrets
  já usados pelo build antigo (`JARVIS_KEYSTORE_B64` e companhia).
- **`tool/verificar_assinatura.py`** mostra o certificado e o SHA-256 do APK,
  compara com `certificadoSha256` e reprova release assinado em debug.
- **Guia novo** `docs/GUIA-ASSINATURA-RELEASE.md`: gerar a chave com `keytool`,
  backup, primeira instalação (uma desinstalação obrigatória por causa dos APKs
  antigos), conferência e secrets do CI. O `.gitignore` passa a recusar
  `key.properties`, `*.jks` e `*.keystore`.
- **Esteira de release no GitHub Actions** (`flutter-release-apk.yml`): disparo
  manual, compila o APK arm64, decodifica o keystore dos secrets para
  `$RUNNER_TEMP`, monta o `key.properties` temporário, confere o certificado com
  `tool/verificar_assinatura.py --exigir-release` e publica APK + SHA-256. Sem
  qualquer um dos quatro secrets o job para antes de compilar.

Limite honesto: a chave é sua e não passa por mim; sem ela não há APK de release
assinado — só o teste local com `JARVIS_PERMITIR_DEBUG=true`, que não distribui.

## 1.76.0 — Duress PIN no formato de visita

### O que mudou
- **Segundo PIN na tela de bloqueio**: além do PIN principal, um **PIN de coação**
  abre o JARVIS em **modo de visita** — um app recém-instalado, sem conversas,
  memória, fichas de pessoas, arquivos ou chaves de provedor. Nada é apagado: o
  app real volta com o PIN principal.
- **Nada sai do aparelho**: no modo de visita nenhuma pergunta vai para provedor
  de IA. As respostas são locais e só dizem o básico (hora, data, saudação);
  qualquer outra coisa recebe "ainda não tenho um provedor configurado".
- **A palavra de ativação é desligada** ao entrar no modo de visita, para o
  JARVIS não falar dados reais em voz alta.
- **Definição protegida**: o PIN de coação exige o PIN principal, passa pela
  mesma política do principal e é recusado se for igual a ele. Só ficam no cofre
  seguro o sal e o digest PBKDF2 com sal próprio — nunca o PIN.
- **Registro discreto**: a tela de segurança mostra a data do último uso do modo
  de visita, visível só para quem entra com o PIN principal.
- **Prompt sugerido "Modo de visita"** disponível na tela de segurança e nos
  ajustes do modo de visita, com botão de copiar: define como um assistente deve
  falar dentro do modo sem revelar dono, histórico ou dados.
- Biometria continua abrindo o app real, como antes — documentado como limite.

Limite honesto: esconde o conteúdo, não o criptografa de novo; com root ou
perícia os dados reais ainda podem ser encontrados. Sem aparelho, o fluxo real de
digitação e o uso sob coação não foram medidos.

## 1.75.1 — perguntas no segundo plano com o app fechado

### O que estava errado
- A ponte de IA do ajuste 085 dependia do motor do Flutter do app. Com o app
  encerrado (ou descartado pelo Android), toda pergunta livre — "como está tudo,
  Jarvis", "me fale sobre culinária" — caía no aviso "abra o JARVIS e pergunte de
  novo", mesmo com provedor configurado e internet boa.

### O que mudou
- **Motor sem tela no serviço**: quando ninguém está atendendo, o próprio serviço
  sobe um motor do Flutter com a entrada `mainFundo`, que liga a mesma ponte de
  IA — mesmo provedor, mesmas chaves, mesma personalidade — sem abrir tela.
- **Espera pelo canal**: a ponte tenta de novo até 12 s enquanto o Dart registra
  o atendimento; se não registrar, a resposta é honesta.
- **Memória contida**: o motor sem tela é desligado depois de 3 minutos ocioso,
  quando o app volta a atender e no fim do serviço.
- **Motivo certo na voz**: "Nenhum provedor de IA está configurado. Abra o
  JARVIS, cadastre a chave…" para falta de chave; "O provedor demorou demais…"
  para estouro de tempo; "Verifique a conexão…" para falha de rede.
- Nenhuma permissão nova e nenhuma chave copiada para o Kotlin.

Limite honesto: sem aparelho, o tempo de subida do motor sem tela e a memória
extra não foram medidos.

## 1.75.0 — perfis de timbre da voz na tela

### O que mudou
- **Três perfis escolhíveis**: **Grave** (o timbre original, 0,72 de tom e 0,88
  de ritmo), **Natural** (a voz do aparelho sem alteração) e **Ágil** (mais
  agudo e rápido). Nada de voz nova: muda só `setPitch` e `setSpeechRate` da
  síntese já instalada.
- **O perfil fica gravado no aparelho** (`jarvis_voz`) e vale para a voz da tela
  **e do segundo plano**, porque as duas leem a mesma preferência.
- **Nova tela “Perfis de timbre”** (gaveta e catálogo): mostra o timbre real,
  deixa escolher e tem “Ouvir exemplo” com a mesma síntese da conversa.
- **Sem canal Android ou sem síntese**, a tela explica em vez de mostrar uma
  opção que não funciona.
- Id desconhecido cai no grave, então nada quebra ao abrir uma conversa antiga
  ou um perfil renomeado.

Limite honesto: a voz é a do aparelho, o áudio não foi ouvido nesta sessão e a
qualidade depende do mecanismo de síntese instalado.

## 1.74.0 — virar para calar e modo noturno com os sensores do aparelho

### Flip-to-shush
- **Virar o celular para baixo cala o JARVIS na hora.** O acelerômetro do próprio
  aparelho detecta a tela para baixo (Z ≤ −8,0), com histerese para não calar
  duas vezes e intervalo mínimo de 1,2 s entre avisos.
- **Vale para a voz da tela e para a voz de segundo plano**: o gesto para a
  síntese das duas e devolve o microfone ao detector de palavra, sem encerrar o
  serviço.
- **Sem permissão nova**: acelerômetro não exige autorização, e o sensor só fica
  registrado com a opção ligada e a tela do JARVIS na frente.
- A resposta escrita continua na tela; o gesto cala o áudio, não apaga o texto.

### Modo noturno
- **Brilho baixo só na janela do JARVIS** (10–100%), via
  `WindowManager.LayoutParams.screenBrightness`. O brilho do sistema exigiria
  WRITE_SETTINGS, que o app não pede.
- **Voz mais suave**: no modo noturno a síntese fala em 45% do volume, sem
  silenciar de vez.
- Estado guardado no aparelho (`jarvis_gestos`) e reaplicado ao abrir o app.

### Tela e limites
- **Nova tela “Gestos e modo noturno”** (gaveta e catálogo): estado real,
  interruptor do gesto, interruptor e controle de brilho do modo noturno e
  “Calar agora”.
- Sem acelerômetro ou fora do Android, a tela explica em vez de mostrar opção
  que não funciona.

Limite honesto: o sensor só atua com a tela na frente, o brilho não muda o
sistema inteiro e nada foi medido em aparelho físico.

## 1.73.0 — habilidades em Markdown carregadas do aparelho

### O que mudou
- **Pastas de habilidades.** O JARVIS lê arquivos `.md` dentro de `Skills/` ou
  `Habilidades/` na pasta conectada do Obsidian (a mesma do cofre, via SAF) e
  também na pasta local do app. Cada arquivo é uma habilidade.
- **Cabeçalho simples.** `nome`, `descricao` e `gatilhos` no frontmatter; o corpo
  é o passo a passo. Sem frontmatter, o título do Markdown vira o nome.
- **Usa só quando casa.** A pergunta é comparada com os gatilhos (sem acento e
  sem caixa) e com palavras do nome; no máximo duas habilidades entram no pedido,
  com limite de tamanho, e a resposta diz qual foi usada.
- **Nova tela “Habilidades em Markdown”**, na gaveta e no catálogo: mostra o que
  foi carregado, a origem e os gatilhos, tem “Ler de novo” e “Criar exemplo no
  aparelho”, que grava `Skills/exemplo-revisar-texto.md` na pasta conectada
  (ou na pasta local quando não há cofre).
- Sem pasta conectada, sem escrita ou sem `Skills/`, a tela explica o motivo em
  vez de mostrar uma lista vazia sem contexto.

Limite honesto: nada é executado — o Markdown só orienta o provedor de IA, e a
leitura de uma habilidade real em aparelho físico não foi medida.

## 1.72.0 — o JARVIS responde em qualquer modo, e o resumo tático das mensagens

### A resposta que dizia “estou em segundo plano”
- **Com o app aberto, o comando voltava como segundo plano.** O serviço de
  palavra de ativação só olhava a autorização de “Exibir sobre outros apps”; sem
  ela, mesmo com a tela na frente, ele falava “Não reconheci esse comando em
  segundo plano”. Agora a tela aberta muda a rota: o comando é reconhecido e
  respondido na conversa.
- **Hora e data são respondidas no aparelho** (“que horas são?”, “que dia é
  hoje?”), em frase falável e sem provedor.
- **Pergunta livre vai para o provedor de IA já configurado.** Uma ponte entre o
  serviço e o Flutter leva o texto ouvido, recebe a resposta curta e fala — com a
  personalidade escolhida e o texto limpo de markdown.
- **Sem ponte ou sem chave, a resposta é honesta**: avisa que a IA não pôde ser
  consultada e o histórico registra a tentativa como não concluída.

### Resumo tático das mensagens
- **Novo “Resumo tático por IA”** no cartão de notificações do painel do
  aparelho: separa ruído de grupo, destaca o que é urgente e sugere respostas,
  usando os provedores que o app já tem.
- **Regra local pura** para urgência e sinais de grupo, pedido limitado a 24
  notificações e leitura tolerante do JSON do provedor; resposta inválida não
  vira resumo inventado.
- **Sem provedor, a triagem local aparece** com o motivo escrito, e cada sugestão
  abre a resposta da notificação já preenchida.

Limite honesto: a ponte de IA só existe enquanto o app está vivo na memória; com
o app encerrado pelo Android, o JARVIS avisa em vez de inventar a resposta.

## 1.71.0 — sentinela de mensagens: responder e ouvir sem abrir o app

### O que o ULTRON tinha e o JARVIS não tinha
- **Resposta direta na notificação (RemoteInput)**: com o acesso a notificações
  ligado, a aba CELULAR mostra um botão de responder em cada mensagem de
  WhatsApp, Telegram, SMS, Signal ou Discord. A resposta é injetada no campo da
  própria notificação e o aplicativo **não é aberto**. Se o Android não informou
  campo de resposta, ou o serviço caiu, a tela diz isso — nunca “enviado” sem
  confirmação.
- **Ler mensagens em voz alta**: botão “Ler em voz alta” lê as cinco mensagens
  mais recentes e um alto-falante em cada linha lê só aquela, com a voz pt-BR do
  aparelho. Sem voz instalada, a mensagem continua escrita na tela e o aviso é
  explícito.

### Correções de base no caminho
- **As peças nativas da sentinela passaram a ser copiadas pelo preparo**
  (`JarvisAparelho.kt` e `JarvisNotificacaoListener.kt`): antes existiam só na
  pasta gerada e sumiriam em uma instalação limpa.
- **Notificação removida deixa de ser alvo de resposta**, e notificação fixa
  (`FLAG_ONGOING_EVENT`) não entra na lista — antes podia receber uma resposta
  que não fazia sentido.

### Comparativo com o ULTRON
- Novo `docs/COMPARATIVO-ULTRON.md` com o que já existe, o que é parcial e o que
  falta, mais a ordem sugerida dos próximos blocos (resumo tático por IA, skills
  em Markdown, flip-to-shush, perfis de timbre, Duress PIN, OTA).

Limite honesto: o envio real depende do aplicativo (WhatsApp pode recusar
RemoteInput em algumas versões) e só o aparelho físico confirma.

## 1.70.0 — palavra de ativação mais confiável, com sensibilidade na tela

### Por que às vezes o JARVIS não ouvia
- **O limiar era fixo no código.** O detector abria sempre com sensibilidade 75 e
  não havia como ajustar no app Flutter: pronúncia diferente, voz baixa ou
  ambiente com ruído não tinham saída. Agora a sensibilidade (0–100) fica gravada
  no aparelho e é ajustada na tela **Voz e palavra de ativação**.
- **Só existiam três faixas de limiar.** Subir de 45% para 69% não mudava nada, e
  acima de 70% o detector já estava no máximo. Agora são cinco faixas
  (0,50 / 0,42 / 0,33 / 0,25 / 0,20) e a pontuação das palavras sobe junto
  (1,5 → 1,8 → 2,0), então a sensibilidade alta realmente facilita acordar o JARVIS.
- **Uma falha do motor deixava o JARVIS surdo.** Qualquer erro do detector
  chamava `stopSelf()` e só abrir o app trazia a escuta de volta. Agora o serviço
  religa sozinho, até três vezes e com espera crescente, e um vigia confere a cada
  20 s se o motor continua de pé.
- **Depois de acordar, o detector só voltava em 35 s.** A tela assume o microfone
  e o serviço já bloqueia o religamento durante o comando, então a espera caiu
  para 8 s — o JARVIS volta a ouvir logo depois de abrir a conversa.

### Na tela
- **Controle deslizante de sensibilidade** em Voz e palavra de ativação, de 0 a
  100% em passos de 5, com rótulo (Mínima a Máxima), a explicação do efeito e o
  limiar que o modelo passou a usar.
- **Vale na hora**: soltar o controle grava no aparelho, religa o detector com o
  limiar novo e confirma na tela a sensibilidade realmente aplicada.
- **Diagnóstico mostra o valor em uso** — sensibilidade e limiar vindos do serviço
  Android, não um número inventado pela interface.

Limite honesto: o modelo KWS é treinado em inglês. A sensibilidade melhora a
chance de o detector aceitar a pronúncia brasileira, mas voz real, sotaque e
falso disparo continuam dependendo de medição no aparelho.

## 1.69.0 — microfone: o detector entrega o microfone antes do comando

### Microfone (o “não consegui entender”, de novo)
- **A causa era a entrega do microfone, não o tempo de silêncio.** O pedido de
  pausa ao detector era um Intent, entregue só depois: o reconhecedor do comando
  abria a captura com o `AudioRecord` do detector ainda gravando. Dois microfones
  abertos ao mesmo tempo devolvem silêncio e o Android respondia “não entendi”
  mesmo com a fala clara. Agora o app **confirma** que o microfone ficou livre
  antes de abrir o reconhecedor, fora da thread principal e com prazo de 1,5 s.
- **Microfone ocupado também tem nova tentativa**: `ERROR_AUDIO` e
  `ERROR_RECOGNIZER_BUSY` entram na repetição, com folga maior (800 ms) do que o
  silêncio (350 ms).
- **O que já foi reconhecido não é perdido**: se o Android entregou parte da frase
  e falhou no fim, o parcial vira o comando em vez de “não entendi”.
- **Fala fraca ganha ganho automático** antes do detector: até 4x em voz baixa,
  1x em voz normal, com transição suave e sem estourar o sinal.
- **O detector não religa com o comando em curso** — antes podia abrir um segundo
  `AudioRecord` e derrubar a captura no meio da fala.

### Segundo plano e resposta
- **Uma nova tentativa no segundo plano** antes de desistir, e sem falar durante
  a escuta (a voz do alto-falante viraria comando).
- **A palavra de ativação volta só depois que a resposta termina** de ser falada
  (`UtteranceProgressListener`); se a síntese não confirmar, a espera é
  proporcional ao tamanho da resposta. Antes o JARVIS voltava a ouvir com o
  próprio áudio no ar e podia se ativar sozinho.

## 1.68.0 — histórico do que o JARVIS executou

### Histórico de execuções
- **Novo histórico, com horário e resultado**: cada comando que o JARVIS executou
  fica registrado com o horário, o que foi pedido, a ação decidida e a resposta
  lida do Android — “Executado” só quando o sistema confirmou; o resto aparece
  como “Não executado”, com o motivo.
- **Mesma lista para os dois caminhos**: o comando falado com o app aberto e o
  comando executado em segundo plano, sem a tela na frente, entram no mesmo
  histórico, com a origem marcada (“Por voz”, “Por voz, em segundo plano”,
  “Digitado” ou “Teste”).
- **Fica no aparelho**: até 100 registros, guardados localmente, sem áudio e sem
  envio para a nuvem. O botão **Limpar histórico deste aparelho** apaga tudo,
  com confirmação antes.
- **Onde conferir**: ícone de histórico em **Comandos do Android** e o botão
  **Ver histórico completo** na tela **Segundo plano**. Também dá para atualizar
  a lista e ver o resumo do período (quantos executaram e quantos não).

## 1.67.0 — microfone confiável, comando no segundo plano e abrir apps

### Microfone
- **Dois microfones ao mesmo tempo era a causa do “Não consegui entender o
  comando”.** Quando a palavra de ativação abria a tela, o detector local voltava
  a ligar antes de o reconhecedor do comando começar; os dois disputavam a
  captura e o Android devolvia silêncio (`ERROR_NO_MATCH`) mesmo com a fala
  clara. Agora o serviço **marca que o comando está com o microfone**, solta o
  `AudioRecord` do detector e a tela **não religa o detector** enquanto isso.
- **Nova tentativa automática**: em “não entendi” e “nenhuma fala detectada” o
  JARVIS fala “Não entendi. Fale de novo, por favor…” e escuta mais uma vez, sem
  exigir que você chame a palavra de ativação de novo. Erro de permissão, áudio ou
  reconhecedor ocupado **não** repete à toa.
- **Tempo de escuta mais tolerante**: 2 s de silêncio para concluir, 1,5 s de
  silêncio provável e 1 s de fala mínima, no comando aberto e no segundo plano.
- **Pacote offline ausente agora é explicado**: se o Android não tem o português
  offline instalado (`ERROR_LANGUAGE_NOT_SUPPORTED`/
  `ERROR_LANGUAGE_UNAVAILABLE`), a mensagem diz onde instalar e que **nada vai
  para a nuvem** — o reconhecedor continua sendo só o do aparelho.

### Segundo plano
- **O microfone funciona mesmo quando o Android não deixa o JARVIS trazer a tela
  para a frente.** Sem “Exibir sobre outros apps”, a palavra de ativação agora
  ouve e executa o comando no próprio serviço (lanterna e volume funcionam) em
  vez de tentar abrir o app e ficar sem resposta.
- **Aviso “JARVIS ativo” ganhou o botão “Autorizar abrir apps”** quando falta a
  autorização, levando direto ao ajuste do Android em um toque.
- **Abrir o app pedido** (“abrir WhatsApp”) continua por dois caminhos: com a tela
  aberta, pelo registro de comandos; com o app fechado, pelo serviço — e aí só
  abre com “Exibir sobre outros apps” autorizado, avisando quando falta.

### Documentação
- Limites do segundo plano reescritos para dizer que lanterna e volume funcionam
  sem a autorização de sobreposição, e abrir apps/alarme não.

## 1.66.0 — status do celular e localização do aparelho

### Status do celular
- A **Central do aparelho** agora reúne, numa tela só: **memória**,
  **armazenamento**, **bateria**, **rede**, **tempo ligado**, **notificações** e
  **localização**. Cada número vem do Android; o que não foi informado aparece
  como “não informado”.
- **Notificações**: mostra se o acesso está autorizado, o botão que abre a
  autorização do Android, a lista do que o sistema entregou ao JARVIS (até 12 na
  tela; o app guarda no máximo 80, só em memória) e “Limpar leitura”.
- **Localização do aparelho** pelo `LocationManager`, sem Google Play Services e
  sem serviço de mapas: coordenadas, **precisão em metros**, **idade da leitura**
  e a origem (leitura nova ou último ponto conhecido). O **endereço aproximado**
  vem do `Geocoder` do próprio Android e é marcado como aproximado; sem ele, a
  tela diz que não tem endereço em vez de inventar um.
- **Permissão pedida na hora**, com `ACCESS_FINE_LOCATION`/`ACCESS_COARSE_LOCATION`;
  sem autorização ou com o GPS desligado, a tela explica o que falta.
- **A localização não é guardada nem enviada** pelo app; cada leitura acontece só
  quando você clica em “Ver minha localização”.
- **“Ouvir”** fala o resultado pela voz pt-BR do aparelho.
- **Comando falado “onde estou”** (também “me diga onde estou”, “qual é a minha
  localização”, “minha localização atual”): o JARVIS responde com o endereço
  aproximado, as coordenadas, a precisão e a idade do dado. Perguntas como “onde
  fica Paris?” e “como chegar no centro?” continuam indo para a conversa.
- O comando de localização só roda com o app aberto e com a permissão já
  concedida; no segundo plano ele não está no registro fechado.

## 1.65.0 — tela de bloqueio, PIN e biometria (Fase 13)

### Segurança
- **Tela de bloqueio própria do JARVIS**, com PIN de 4 a 8 dígitos, teclado
  numérico e pontos no lugar dos dígitos. Entra ao abrir o app e ao voltar do
  segundo plano depois do tempo escolhido.
- **O PIN não é guardado**: fica só o resultado de PBKDF2-HMAC-SHA256 com sal
  aleatório e 24 000 iterações, no cofre seguro do aparelho.
- **Política mínima**: recusa dígito repetido, sequência (1234, 9876) e a lista
  de PINs mais usados.
- **5 erros seguidos ⇒ 30 segundos de espera**; o PIN correto também não passa
  durante a espera.
- **Configurações em Segurança e privacidade**: definir, alterar e desligar o PIN
  (sempre com o PIN atual), ligar biometria, escolher o tempo para pedir o PIN de
  novo e “Bloquear agora”.
- **Biometria opcional** pelo `BiometricPrompt`/digital do Android, sem
  dependência nova; sem sensor, a opção aparece desabilitada com o motivo.
- **Recuperação** de PIN esquecido só com a credencial do próprio aparelho (PIN,
  padrão ou senha da tela do Android). Sem ela, resta reinstalar o app — e isso
  está dito na tela.

## 1.64.0 — segundo plano de verdade (Fase 12)

### Voz com o app fechado
- Com **executar comandos sem abrir a tela** ligado, a palavra de ativação não
  abre mais o app: o serviço em primeiro plano escuta o comando pelo
  reconhecimento **offline** pt-BR, executa e responde falando.
- Ações do registro fechado: **abrir app**, **lanterna**, **volume** e
  **alarme**. Comando fora disso é recusado com a lista do que é possível — nada
  de interpretar pedido livre no escuro.
- **Mostra na tela que está ativo**: notificação de alta prioridade “JARVIS
  ativo · ouvindo seu comando” enquanto escuta e o resultado resumido depois.
- **Abrir app a partir do segundo plano** exige “Exibir sobre outros apps”
  autorizado (exceção documentada do Android); sem isso a resposta explica o que
  falta em vez de falhar calado.
- Tela nova **Android e dispositivos → Segundo plano**: estado real do serviço,
  switch do modo sem tela, botão de autorização, pendências, teste de comando por
  escrito e último comando executado.
- O modo antigo continua: com o switch desligado, a palavra de ativação abre a
  tela e a conversa, como antes.

### Limites declarados na tela
- Depois de reiniciar o aparelho o Android não permite iniciar sozinho um serviço
  de microfone; a escuta volta quando o app é aberto uma vez.
- No Não Perturbe o aviso pode ficar só na gaveta, sem surgir na tela.
- O áudio continua sendo processado no aparelho; não há fallback de nuvem.

## 1.63.1 — erro 404 do Gemini na Visão

### Correção
- A tela **Visão** parava em `HTTP 404` quando o Gemini não tinha o modelo
  exato daquela chave. Agora o app tenta os modelos alternativos do provedor e,
  se nenhum responder, o próximo provedor com chave cadastrada (Groq, Mistral ou
  OpenRouter).
- **404** passou a dizer que o *modelo* não está disponível para a chave, em vez
  de mensagem genérica; **401/403** continua sendo recusa de credencial e
  interrompe na hora, porque trocar de modelo não conserta chave.
- O Gemini da conversa ganhou `gemini-2.5-flash` e `gemini-flash-latest` como
  últimas alternativas da lista de reserva.
- Nada mudou na privacidade: a chave continua no cabeçalho `Authorization`, a
  imagem continua sem ser gravada e sem reconhecimento facial.

## 1.63.0 — tarefas e automações persistentes (Fase 11)

### Tarefas e automações
- Tela nova em **Android e dispositivos → Tarefas e automações**: tarefas com
  título, notas, prazo, prioridade, conclusão e exclusão; automações por horário
  ou bateria baixa; fila offline e histórico.
- **Prazo** aceita `19:30`, `24/12 19:30`, `24/12/2026 19:30` e ISO; data
  inexistente é recusada em vez de corrigida.
- **Alarme real** no `AlarmManager` (`setAlarmClock`) para tarefas com prazo e
  avisos de horário; alarme diário é reprogramado pelo receptor e restaurado
  após reiniciar o aparelho (`BOOT_COMPLETED`).
- **Fila offline** guarda a ação que o Android não confirmou e tenta de novo ao
  abrir a tela ou em "Tentar de novo agora", até 3 tentativas, com o motivo.
- **Histórico** registra as últimas 200 execuções com estado real (executada,
  aguardando confirmação, falhou, ignorada).
- **Mensagem é ação sensível**: nasce aguardando confirmação; o toque em
  Confirmar abre a conversa com o texto exato e o envio continua sendo do
  usuário. Nada é enviado sozinho.
- Limites: 100 tarefas, 40 automações, 100 itens de fila, 200 eventos e 128 kB.
- Automação de bateria, abertura de app e criação de tarefa são avaliadas com o
  app aberto; isso está escrito na tela, não escondido.

### Testes
- **17 verificações** do núcleo (`tool/tarefas_test.dart`), **3 testes de
  widget** (`test/tarefas_page_test.dart`) e contrato `tests/test_tarefas_flutter.py`.
- `flutter analyze` limpo e suíte Flutter completa aprovada.
- APK de teste arm64 release gerado com SHA-256 registrado no relatório 075.

## 1.62.0 — Fase 10 fechada e Fase 11 iniciada

### Engenharia de circuitos (fecha a Fase 10)
- **Sensor de fim de curso** no simulador: mesmo modelo elétrico da botoeira, com
  rótulo `S1` e botão **Acionar sensor**; exemplo novo "Sensor de fim de curso"
  (NF em série com a lâmpada — acesa em repouso, apaga ao acionar).
- **Verificar ligações**: fonte, carga, terminal solto, contato órfão, temporizador
  sem contato 67/68, contato sem temporizador, relé sem 95/96 e **curto** entre os
  polos por caminho só de fios e contatos fechados.
- **Continuidade** entre dois nós, como um multímetro em modo de teste (a fonte não
  conta como caminho).
- **Lista de materiais** agrupada por tipo e especificação, com os rótulos do circuito.
- **Arquivo `.circ`** próprio, JSON versionado, com importação que recusa arquivo
  inválido, versão futura, tipo desconhecido e nó fora da grade. O `.cad` continua
  somente leitura: não é o CADeSIMU.
- **Dimensionamento** de condutor e disjuntor (ampacidade resumida NBR 5410, queda
  de tensão, fator 1,25) e de motor com rendimento, fator de potência e partida
  estimada; a tela explica quando está fora do limite.
- **CLP didático**: lógica ladder com contatos em série/paralelo, execução em ciclos
  e saídas retidas (selo), com dois programas de exemplo. É análise lógica, não
  simulação elétrica nem CLP físico.

### Central do aparelho (inicia a Fase 11)
- Tela nova em **Android e dispositivos → Central do aparelho**: memória livre e
  total, armazenamento, bateria e carregamento, rede (Wi-Fi, dados móveis ou sem
  rede), tempo ligado e **lista real de apps** com tela inicial (até 120), com busca.
- **Abrir app** pelo intent de lançamento do pacote; sem tela inicial, a tela informa
  o motivo em vez de dizer que abriu. Nada de encerrar apps ou pareamento ainda.

### Testes
- **15 verificações** de engenharia (`tool/engenharia_test.dart`), **5** da central
  do aparelho (`tool/dispositivo_test.dart`) e **3** testes de widget da tela nova.
- `flutter analyze` limpo, suíte Flutter completa e contratos Python aprovados.
- **APK de teste**: `JARVIS-Nova-1.62.0-fase-10-e-11.apk` (arm64, release,
  117.414.216 bytes, SHA-256 `3fef5509…8627f`) —
  https://litter.catbox.moe/qeav7b.apk
- `flutter test`: **166 testes** aprovados; três contratos Python aprovados.

## 1.61.0 — tocar a faixa pedida de verdade no Spotify (Fase 11)

### O comando de música agora toca
- "Toca Bohemian Rhapsody no Spotify" não abre mais só a busca: o Jarvis manda a consulta pelo
  **`MediaStore.INTENT_ACTION_MEDIA_PLAY_FROM_SEARCH`** para o pacote do Spotify — o canal oficial
  do Android para "tocar <faixa>", o mesmo usado pelo Google Assistente. O app escolhe o melhor
  resultado e começa a tocar.
- Quando a pessoa dita um link (`spotify:track:…` ou `open.spotify.com/track/…`), a **URI exata**
  vai pela sessão de mídia (`playFromUri`) e também para o app, que enfileira a faixa certa.
- Depois de mandar, o Jarvis acompanha a sessão por até **8 s** e **confere o título**: só responde
  "Tocando «X» — Y" quando a faixa e o estado `PLAYING` conferem. Sem confirmação, diz o que está
  tocando de fato e repete o limite.
- A tela do Spotify explica em texto o que o Android permite: a sessão controla (pausar, avançar,
  voltar, reiniciar), a busca de mídia toca, e sem SDK/API do Spotify não existe escolher faixa
  arbitrária nem montar fila por fora do app.

### Testes
- **18 grupos** no teste puro do aparelho (4 novos: URI, pedido com link, conferência aceita e
  conferência recusada), suíte Flutter completa e `flutter analyze` limpo.
- **APK de teste compilado**: `JARVIS-Nova-1.61.0-spotify-toca-a-faixa.apk` (117.348.676 bytes,
  ARM64, `versionCode 16100`), SHA-256
  `9652e152284d77d28f85ddc2ad5ca71a13c98833798c3bb288e1cd47b7fa9fa7`, em
  `https://litter.catbox.moe/xof18c.apk` (link temporário, 72 h; download conferido com o mesmo
  tamanho e SHA). Não foi instalado em aparelho.

## 1.60.0 — relógio por contato e aparelho conectado (Fases 10/11)

### Cada contato com o próprio relógio
- O 67/68 NA e o 67/68 NF deixaram de ler o relógio do temporizador: cada contato tem o **próprio
  contador de subida e de queda**, guardado por id de contato. O botão **Avançar 1 s** anda os dois
  separadamente; cada um zera quando o temporizador volta a energizar e continua na queda enquanto
  o contato estiver segurando.
- Exemplo novo **Relógios independentes no temporizador**, em 24 V: KT1 com ajuste base de 12 s que
  ninguém usa, 67/68 NA com relógio de **2 s** (L1) e 67/68 NF com relógio de **7 s** (L2).
- Circuitos antigos que não informam relógio de contato continuam usando o relógio do temporizador
  (compatibilidade testada).

### Jarvis ativo em segundo plano
- Ao detectar a palavra de ativação com o app atrás, a tela mostra **JARVIS ATIVO · microfone
  aberto, pode falar** e o Android traz o app para a frente, acende a tela e mantém o serviço de
  microfone em primeiro plano.

### Aparelho conectado (painel novo)
- **Notificações**: serviço de leitura com autorização do usuário, últimas notificações no painel e
  botão para abrir o acesso.
- **Mensagens por qualquer app**: WhatsApp, WhatsApp Business, SMS, Gmail, Discord, Instagram,
  Telegram, Messenger, Signal e E-mail. O texto é **exatamente** o pedido; nos apps de terceiros o
  Jarvis abre a conversa e o toque em enviar é do usuário — só o SMS sai direto.
- **Spotify**: pausar, continuar, avançar, voltar, reiniciar (`seekTo(0)`) e abrir a busca da música
  pedida pela sessão de mídia ativa.
- **Contatos e ligações**: busca em `ContactsContract` e discagem por `ACTION_CALL` com permissão.
- **Status e configurações**: bateria, carga, volume, mudo, fone, brilho, rede, Não Perturbe,
  modelo e Android; atalhos para som, tela, Wi-Fi, dados e notificações.
- **Pessoas**: busca o contato no aparelho, cria a ficha nas perguntas básicas (nome, relação,
  preferências, observações e consentimento) e salva no armazenamento seguro.

### Limites
- Nenhum app de terceiro aceita envio silencioso; o toque final é do usuário.
- Tocar a música pedida abre a busca do Spotify; escolher a faixa exata por fora do app exige toque.
- Nada foi instalado ou aberto em aparelho físico nesta sessão; os caminhos nativos não foram
  exercitados em campo.
- Sem root, ADB, Shizuku, permissão de todos os arquivos ou envio de notificações para a rede.

### Testes
- **66 grupos** de cálculo puro no simulador (5 novos), **14 grupos** do aparelho, **163 testes**
  Flutter, `flutter analyze` limpo e contratos estáticos atualizados
  (`tests/test_circuito_flutter.py` e `tests/test_aparelho_flutter.py`).
- **APK de teste compilado**: `JARVIS-Nova-1.60.0-relogios-e-aparelho.apk` (117.348.680 bytes,
  ARM64, `versionCode 16000`), SHA-256
  `4bf91b18c1c6a71b27cbd4a248a7b4c4c640519a435f1e2aab229a4afa64ebc1`, em
  `https://litter.catbox.moe/e25bah.apk` (link temporário, 72 h; download conferido com o mesmo
  tamanho e SHA). Não foi instalado em aparelho.

## 1.59.0 — retardo na queda por contato (Fase 10)

### Cada contato segura pelo próprio tempo
- **Retardo na queda por contato**: o 67/68 NA e o 67/68 NF podem segurar o contato por tempos
  diferentes depois que o temporizador perde energia. No editor de qualquer contato entrou o campo
  **queda própria (s)**: em 0 s ele usa o **retardo base** do temporizador, como antes.
- O editor mostra **Retardo na queda deste contato: N s (próprio)** ou **(o do temporizador)**.
- O relógio da queda do KT1 continua sendo um só, mas cada contato compara com o próprio tempo: o
  que tem a queda menor abre primeiro e o de queda maior segura mais tempo.
- Exemplo novo **Quedas diferentes no temporizador**, em 24 V: KT1 com atraso base de 2 s e queda
  base de 2 s; o 67/68 NA tem queda de 1 s e o 67/68 NF tem queda de 4 s. Depois da parada, a
  lâmpada L1 apaga em 1 s e a L2 só volta a acender em 4 s.

### Limites
- O tempo continua em passos de 1 s pelo botão **Avançar 1 s**, sem animação.
- O relógio (subida e queda) continua sendo do temporizador; o que é individual é o atraso e o
  retardo na queda de cada contato.
- Continua sem corrente alternada, sem motor de indução, sem curva térmica e sem CLP.
- **APK de teste compilado**: `JARVIS-Nova-1.59.0-queda-por-contato.apk` (117,2 MB, ARM,
  `versionCode 15900`), SHA-256
  `8b10533002402e3505b6f2b8a092ec062354789c57b5b790a2f44ced8ca73c64`, em
  `https://litter.catbox.moe/wlwrw4.apk` (link temporário, 72 h). Não foi instalado em aparelho e nada foi commitado ou publicado.

### Testes
- **61 grupos** de cálculo puro, **157 testes** na suíte Flutter, `flutter analyze` limpo e o teste
  estático atualizado.

## 1.58.0 — atraso próprio de cada contato (Fase 10)

### Cada contato com o seu tempo
- **Atraso por contato**: o 67/68 NA e o 67/68 NF não precisam esperar o tempo do temporizador.
  No editor de qualquer contato entrou o campo **atraso próprio (s)**: em 0 s ele usa o **ajuste
  base** do temporizador, como antes; com um tempo, ele espera esse tempo e usa o mesmo relógio.
- O editor mostra **Atraso deste contato: N s (próprio)** ou **(o do temporizador)**, e o relógio do
  KT1 passou a dizer **(ajuste base)**.
- Diagnósticos ajustados: o temporizador informa o ajuste base e os contatos mostram o atraso que
  o próprio contato usa.
- Exemplo novo **Contatos com tempos diferentes**, em 24 V: KT1 com ajuste base de 3 s, o 67/68 NA
  ajustado em 1 s acende a lâmpada L1 no primeiro segundo e o 67/68 NF ajustado em 5 s só apaga a
  lâmpada L2 aos 5 s.

### Limites
- O tempo continua em passos de 1 s pelo botão **Avançar 1 s**, sem animação.
- Os contatos de um temporizador compartilham o mesmo relógio e o mesmo retardo na queda; o que é
  individual é o atraso de cada contato.
- Continua sem corrente alternada, sem motor de indução, sem curva térmica e sem CLP.
- **APK de teste compilado**: `JARVIS-Nova-1.58.0-atraso-por-contato.apk` (117,2 MB, ARM,
  `versionCode 15800`), SHA-256
  `31e2fee8736b02943868b581f7ff5e6d87a7d55fcbce2a50ead2f920144b372a`, em
  `https://litter.catbox.moe/1vl1mi.apk` (link temporário, 72 h). Não foi instalado em aparelho e
  nada foi commitado ou publicado.

### Testes
- **56 grupos** de cálculo puro, **156 testes** na suíte Flutter, `flutter analyze` limpo e o teste
  estático atualizado.

## 1.57.0 — dois contatos por temporizador (Fase 10)

### Um temporizador, dois contatos
- **67/68 NA e 67/68 NF no mesmo temporizador**: os dois podem ficar no circuito ao mesmo tempo e
  cada contato escolhe o dele. No editor de qualquer contato temporizado há as opções **67/68 NA** e
  **67/68 NF**; trocar um não mexe no outro.
- Contatos do mesmo tipo no mesmo temporizador passam a ter rótulo numerado
  (`KT1-67/68`, `KT1-67/68 (2)`) para não se confundirem.
- Exemplo novo **Dois contatos do temporizador**, em 24 V: KT1 com 3 s, o 67/68 NA acende a lâmpada
  L1 ("pronto") e o 67/68 NF mantém a lâmpada L2 ("aguarde") acesa. Aos 3 s de relógio as duas
  trocam: L1 acende e L2 apaga.

### Limites
- O tempo continua em passos de 1 s pelo botão **Avançar 1 s**, sem animação.
- Os contatos de um temporizador compartilham o mesmo atraso e o mesmo retardo na queda; não há
  atraso individual por contato.
- Continua sem corrente alternada, sem motor de indução, sem curva térmica e sem CLP.
- **APK de teste compilado**: `JARVIS-Nova-1.57.0-dois-contatos.apk` (117,2 MB, ARM,
  `versionCode 15700`), SHA-256
  `e118533ce8c14ee7d17a04423b7107a742e8b28810a01a417eef9db1e4045f57`. Não foi instalado em aparelho e nada foi
  commitado ou publicado.

### Testes
- **51 grupos** de cálculo puro, **155 testes** na suíte Flutter, `flutter analyze` limpo e o teste
  estático atualizado.

## 1.56.0 — retardo na queda (Fase 10)

### Desligar devagar
- **Retardo na queda**: o temporizador agora tem dois ajustes — o atraso de subida e quantos
  segundos o contato 67/68 **demora a abrir** depois que o temporizador perde energia. Assim o
  contato demora a fechar e demora a abrir.
- No editor do temporizador entrou o campo **retardo na queda (s)**, o botão **Aplicar** e o chip
  **Queda: N s de M s**, que só aparece quando o retardo é maior que zero. O **Avançar 1 s** anda o
  relógio da subida ou o da queda, conforme o temporizador esteja energizado ou não.
- Exemplo novo **Desligamento temporizado**, em 24 V: a partida puxa K1 e o motor de 24 V / 24 W roda
  com 1 A; o KT1 conta 3 s e o 67/68 fica em paralelo com o contato de potência. Ao apertar a parada
  o K1 cai, mas o motor continua por mais 3 s, até o contato abrir.
- Com retardo zero o contato abre na hora: o comportamento anterior continua igual.

### Limites
- O tempo continua em passos de 1 s pelo botão **Avançar 1 s**, sem animação, na subida e na queda.
- Um ajuste de queda por temporizador, em segundos inteiros; um contato NA e um NF por temporizador.
- Continua sem corrente alternada, sem motor de indução, sem curva térmica e sem CLP.
- **APK de teste compilado**: `JARVIS-Nova-1.56.0-retardo-na-queda.apk` (117,2 MB, ARM,
  `versionCode 15600`), SHA-256
  `c66ae9251dd28dee6c67a941a1db539cdfe63a871fe6bbfbbf0a709ae83cf5ae`. Não foi instalado em
  aparelho e nada foi commitado ou publicado.

### Testes
- **47 grupos** de cálculo puro, **154 testes** na suíte Flutter, `flutter analyze` limpo e o teste
  estático atualizado.

## 1.55.0 — contato NF temporizado (Fase 10)

### Desligar em sequência
- **Contato 67/68 NF**: fica fechado enquanto o temporizador não completou o atraso e **abre** no
  instante em que o tempo acaba. Sem energia o contato volta a fechar.
- Exemplo novo **Desligamento em sequência**, em 24 V: a partida puxa K1 e o motor de 24 V / 24 W
  roda com 1 A; o KT1 conta 3 s e, ao completar, o 67/68 NF em série com a bobina abre, derruba K1
  e para o motor — sem ninguém apertar a parada.
- O temporizador agora informa no diagnóstico que o 67/68 fecha e o NF abre no fim do atraso.

### Limites
- Continua sem animação de tempo: o relógio anda de 1 em 1 segundo pelo botão **Avançar 1 s**.
- Continua sem corrente alternada, sem motor de indução, sem curva térmica e sem CLP.

### Testes
- **42 grupos** de cálculo puro, **153 testes** na suíte Flutter, `flutter analyze` limpo e o teste
  estático atualizado.

## 1.54.0 — temporizador com retardo (Fase 10)

### Tempo no simulador
- **Temporizador KT** com atraso em segundos e **contato 67/68** que fecha quando o tempo
  completa. Enquanto o temporizador está sem energia o relógio dele fica em zero.
- A conta é instantânea, então o tempo **não corre sozinho**: no editor do temporizador há o
  botão **Avançar 1 s**, que soma um segundo ao relógio dos temporizadores energizados e resolve o
  circuito de novo. O app diz isso no texto de limites.
- Exemplo novo **Sequência com temporizador**, em 24 V: a partida puxa K1 na hora e a lâmpada de
  24 V / 5 W acende só depois de 3 s, quando o 67/68 fecha.
- Diagnósticos: temporizador contando (com os segundos), temporizador com tensão baixa (abaixo de
  70% não conta) e contato 67/68 sem temporizador.

### Limites
- Sem animação de tempo e sem contagem contínua: é passo a passo, de 1 em 1 segundo.
- Continua sem corrente alternada, sem motor de indução, sem curva térmica e sem CLP.
- **APK de teste compilado**: `JARVIS-Nova-1.54.0-temporizador.apk` (117,2 MB, ARM,
  `versionCode 15400`) em `https://files.catbox.moe/bgvutu.apk`, SHA-256
  `f913526eff2547f21c293bdc6e87bcb39e0f727ca5cf387c82cc0715a5d97c80`. Não foi instalado em
  aparelho e nada foi commitado ou publicado.

### Testes
- **38 grupos** de cálculo puro, **152 testes** na suíte Flutter, `flutter analyze` limpo e o teste
  estático atualizado.

## 1.53.0 — relé de sobrecarga (térmico) no motor (Fase 10)

### Proteção do motor
- **Relé térmico (FT)** em série com a carga: ele mede a corrente e **desarma** quando passa do
  ajuste. O **contato 95/96** do relé fica no comando, então o desarme derruba a bobina, abre o
  contato de potência e corta o motor — exatamente a sequência do painel real.
- O relé **tem memória**: depois de desarmar ele fica desarmado até você usar **Rearmar**. E
  rearmar **não** religa o motor: a partida precisa ser apertada de novo.
- Exemplo novo **Partida com relé de sobrecarga**, em 24 V: FT1 ajustado em 1,5 A com motor de
  1 A; baixe o ajuste para 0,5 A e o relé desarma o comando.
- Diagnósticos: relé desarmado, relé no limite (acima de 90% do ajuste), contato 95/96 sem relé.

### Limites
- O desarme é **instantâneo** acima do ajuste: não há curva tempo-corrente nem aquecimento do
  bimetal. Continua sem corrente alternada, sem motor de indução e sem partida real de motor.

### Testes
- **35 grupos** de cálculo puro, **151 testes** na suíte Flutter, `flutter analyze` limpo e o teste
  estático atualizado.

## 1.52.0 — contato de potência e motor DC (Fase 10)

### Potência no simulador
- **Contato principal de potência (1-2)** do contator e **motor de corrente contínua** entraram no
  simulador. O contato fecha junto com a bobina, e o motor é tratado como carga com tensão e
  potência nominais (24 V / 24 W → 24 Ω → 1 A em 24 V).
- Exemplo novo **Partida direta de motor DC**, com comando e potência no mesmo esquema em 24 V:
  partida, selo, bobina K1 de 100 mA, contato K1-1/2 e motor de 1 A. A fonte entrega 1,1 A.
- Diagnósticos novos: motor acima da tensão nominal (avisa que o motor real sobreaquece) e motor
  abaixo da nominal (no modelo a potência cai; num motor real a rotação também). O contato de
  potência aberto explica que o contator não puxou e o motor está desligado.

### Limites
- O motor é **carga resistiva**: a corrente de partida de um motor real é várias vezes a nominal e
  **não** é simulada aqui; não há inércia, conjugado, rotação nem corrente alternada. Sem contato
  reversor de potência, sem temporizador e sem CLP.

### Testes
- **32 grupos** de cálculo puro, **150 testes** na suíte Flutter, `flutter analyze` limpo e o teste
  estático atualizado.

## 1.51.0 — contato NF auxiliar, intertravamento e reversão (Fase 10)

### Intertravamento
- **Contato NF auxiliar (21-22)** entrou no simulador: fica fechado enquanto a bobina do
  contator está solta e abre quando ela liga. É o contato que trava um contator contra o outro.
- Exemplo novo **Reversão com intertravamento**, em 24 V, numa grade 8×5: parada comum, dois
  ramos com partida, selo e o contato NF do outro contator em série com a bobina.
- Comportamento calculado: apertar a partida 1 liga K1 (100 mA) e **não** liga K2; com K1
  ligado, a partida 2 não faz nada e o app mostra "intertravamento agindo"; depois da parada, a
  partida 2 liga K2 sem ligar K1.
- Apertar as duas partidas ao mesmo tempo é resolvido por iteração e, como o comando não
  estabiliza, o app **avisa** em vez de escolher um resultado.

### Limites
- Continua em corrente contínua, sem motor, sem contato de potência e sem corrente alternada.
  O intertravamento é elétrico (contato NF na bobina), não mecânico.

### Testes
- **26 grupos** de cálculo puro, **149 testes** na suíte Flutter, `flutter analyze` limpo e o
  teste estático atualizado.

## 1.50.0 — botoeira, bobina de contator e contato de selo (Fase 10)

### Comando elétrico no simulador
- **Botoeira NA e NF**, **bobina de contator** e **contato de selo** entraram no simulador de
  circuitos: agora dá para montar comando, não só carga.
- O motor resolve o comando **por iteração de verdade**: calcula o circuito, vê quais bobinas
  puxam (a partir de 70% da tensão nominal) ou soltam (abaixo de 50%), reajusta os contatos de
  selo e recalcula até o estado parar de mudar. Se o comando ficar oscilando, o app avisa em vez
  de inventar um resultado.
- **O contator tem memória**: a tela guarda o estado das bobinas entre os cálculos, e é isso que
  faz o selo manter o contator ligado depois de soltar a botoeira de partida.
- Exemplo novo **Partida direta com selo** (comando em 24 V): botoeira de parada NF, botoeira de
  partida NA, bobina K1 de 240 Ω (100 mA) e o contato de selo de K1 em paralelo com a partida.
- Diagnósticos novos: bobina com tensão insuficiente para puxar, contato de selo sem bobina e
  comando que não se estabiliza. O editor da botoeira tem **Apertar/Soltar** e alterna entre NA e
  NF; o contato de selo escolhe qual bobina o comanda.

### Limites
- Continua sendo **corrente contínua**: sem corrente alternada, motor, temporizador, relé com
  retardo ou CLP, e o arquivo `.cad` continua somente leitura. O CADeSIMU não foi embutido.

### Testes
- **20 grupos** de cálculo puro (o selo tem teste próprio: partir, soltar, parar e não religar),
  **148 testes** na suíte Flutter e `flutter analyze` limpo; teste estático atualizado.

## 1.49.0 — simulador de circuitos nativo (Fase 10)

### Simulador
- **Simulador de circuitos DC dentro do Jarvis**, no módulo CADeSIMU e elétrica: monte fonte,
  resistor, lâmpada, interruptor, fusível e fio numa grade e o app resolve tensão, corrente e
  potência **no próprio aparelho**, por análise nodal modificada, sem nuvem e sem chave de API.
- Cinco circuitos prontos (lâmpada com interruptor, duas em série, duas em paralelo, divisor de
  tensão e curto protegido por fusível) abrem já calculados.
- **Diagnóstico honesto**: curto entre os polos, circuito aberto, componente fora da malha,
  lâmpada acima da tensão nominal, resistor acima de 1/4 W e fusível no limite. Nada é declarado
  funcionando sem a conta.
- O fusível **rompe de verdade** quando passa do limite e o circuito é recalculado aberto; há
  botão para trocar o fusível e para remover o componente.
- A tela declara os limites: não é o CADeSIMU, não cobre corrente alternada, contatores, CLP,
  motores nem o arquivo `.cad`.

### Limites
- O CADeSIMU é freeware de Windows, sem versão Android e sem API pública; **não foi embutido**, e
  o prompt proíbe WebView. A importação `.cad` continua somente leitura.
- **APK de teste compilado**: `JARVIS-Nova-1.49.0-simulador-circuitos.apk` (117,1 MB, ARM,
  `versionCode 14900`) em `https://files.catbox.moe/oiah3h.apk`, SHA-256
  `038d47629afd3886c66f5385f98e4f8c0945a84b813508112d985d247f004b92`. Não foi instalado em
  aparelho e nada foi commitado ou publicado.

### Testes
- 13 grupos de cálculo puro (`tool/circuito_test.dart`), 5 testes de tela, suíte Flutter com
  **147 testes aprovados** e `flutter analyze` limpo; teste estático novo na suíte.

## 1.48.1 — comandos Android de baixo risco (Fase 10B, primeira etapa)

### Comandos
- **Lanterna, volume, abrir app e alarme** por texto ou voz, interpretados **no aparelho** por
  regras locais, sem enviar o pedido a provedor de IA e sem exigir chave configurada.
- Registro fechado de ações com risco e permissão; o executor só aceita quatro métodos nomeados e
  **não recebe intents, shell ou código arbitrário**.
- **Confirmação do estado real**: a lanterna só responde "ligada" depois do callback do Android; o
  volume é lido de volta; app e alarme informam que a abertura foi enviada, sem fingir que
  verificaram a tela.
- Volume não mexe em Não Perturbe; alarme abre o relógio para confirmação e nunca cria sozinho.
- Limite de cinco comandos seguidos e mensagens específicas para lanterna indisponível, volume
  recusado, app ambíguo ou inexistente e aparelho sem relógio.
- Nova tela **Android e dispositivos ▸ Abrir comandos do Android**, com exemplos, registro de
  ações e resultado. Sem permissões novas, sem root, ADB, Shizuku ou acesso a todos os arquivos.

### Pendente
- Fechar apps, Wi-Fi/dados, brilho, SMS, ligações, WhatsApp e automação de interface continuam
  fora desta etapa e estão declarados na tela.
- Nada foi exercitado em aparelho físico.

### Testes
- 6 grupos do interpretador puro, 4 testes de tela/conversa e novo teste estático na suíte.

## 1.48.0 — voz JARVIS em pt-BR e importador .cad somente leitura

### Voz
- **Voz masculina grave em pt-BR** no app Flutter Android, via `TextToSpeech` do sistema: pitch
  `0,72`, velocidade `0,88` e preferência por voz masculina local. Sem dependência nova.
- A resposta completa do assistente é falada ao terminar o streaming; há botão para repetir,
  botão no topo para silenciar e a fala para ao enviar ou descartar a conversa.
- Ajustes ▸ Voz ganhou **Testar voz do JARVIS**.

### CADeSIMU
- **Fase 10A:** importador `.cad` **somente leitura** em `CADeSIMU e elétrica`, com seletor do
  sistema sem permissão ampla (limite de 2 MB), leitura ISO-8859-1, inventário e geometria.
- A tela declara que **não edita, não simula e não gera netlist elétrica**; nada é gravado de volta.

### Pendente
- Exportação `.cad` (Fase 10B) continua bloqueada até haver tabela de pinos validada e teste no
  CADeSIMU oficial.

### Testes
- `flutter analyze` limpo; suíte Flutter com **138 testes** aprovados, incluindo 9 novos do leitor e da tela; novo teste estático na suíte.

## 1.45.0

### Corrigido
- **Topologia trifásica em motor monofásico**: reversão, estrela-triângulo, compensadora e sequência
  eram montadas mesmo com `monofásico` no pedido, produzindo um circuito que não existe. Agora o
  projetista recusa com código `topologia_trifasica` e explica que a partida direta é o caminho.
- **Relatório sem a frente CADeSIMU**: o relatório técnico passou a trazer a ponte de conferência e
  o que falta para o redesenho.

### CADeSIMU
- **Ponte de conferência** (`conferirTrocaCadesimu`): valida símbolo mapeado, terminais obrigatórios,
  redes vazias, curto declarado e netlist.
- **Pacote de intercâmbio** (`exportarTrocaCadesimu`): JSON `JARVIS-CADESIMU-TROCA` v1 com símbolo
  IEC, terminais, redes e netlist. **Não é o `.cad` nativo** e o texto diz isso em todo lugar.
- Comando de chat: `projetista: cadesimu` responde o checklist do projeto atual.

### Testes
- Novo `tests/test_cadesimu_troca.js` (4 grupos) na suíte `test:all`.

## 1.44.0

### Corrigido na engenharia elétrica
- **Motor acima da série saía subdimensionado**: acima de 150 CV o dimensionador devolvia o maior
  item da tabela mesmo sendo menor que a corrente, e o projeto era aprovado. As séries foram
  ampliadas (contator até 800 A, disjuntor até 800 A, cabo até 300 mm², térmico até 800 A) e,
  quando o pedido passa do limite, o projetista **recusa com explicação** em vez de montar.
- **Projetista não usava a base elétrica no Node**: o fallback interno parava em 200 A e a
  verificação de dimensionamento era pulada nos testes. Agora a base é ligada também como módulo.
- **Cabo impossível virava 50 mm² com aviso**: agora a seleção falha de forma explícita
  (ampacidade ≥ 1,25 × In e queda ≤ 4%) e a recusa chega ao projeto.
- **Iluminação pedia botoeira de emergência**: a topologia não tem esse botão e o próprio projeto
  era reprovado. Emergência deixou de ser herdada pela iluminação.
- **Partida monofásica com terminal solto**: o térmico exigia os seis polos; no monofásico os polos
  5/6 agora são opcionais, e a montagem passa na verificação.

### Interface
- HUD elétrico no palco do projetista: grade, brilho ciano nos fios e pinos, cartões em vidro e
  leitura monoespaçada, mantendo a vista 3D e o desenho IEC existentes.

### Testes
- Base elétrica: **10 grupos** (150 CV aprovado, 1000 CV recusado com código).
- Projetista: **84 verificações**, incluindo iluminação válida, 150 CV dimensionado e recusa explicada.

## 1.43.1

### Corrigido
- **Painel Utilidades fora da navegação geral**: não estava em `PAINEIS`, então o scrim, o
  botão Voltar e o fechamento dos outros painéis não o controlavam. Agora entra na lista,
  tem ação “utilidades” na área Início e fecha pelo caminho normal.
- **Altura com vírgula na Saúde**: “1,80” não virava centímetros no metabolismo basal e o
  cálculo saía incompleto. A interface passou a normalizar metro/centímetro.
- **Teste de DOM real** da central (27 verificações), cobrindo cálculo, conversões,
  unidades incompatíveis, saúde, finanças, jogos, cultura, briefing e comandos do chat.
- Contagem de testes na documentação corrigida de 31 para 33 grupos.

## 1.43.0 — Bloqueio com biometria forte, NFC e central em Ajustes

- **Modos de autenticação** (`seguranca.js`): PIN, biometria, NFC, biometria ou NFC, biometria + NFC, biometria + PIN, NFC + PIN.
- **Biometria facial do sistema**: `BiometricPrompt` com `BIOMETRIC_STRONG`; o app informa se há hardware facial e nunca recebe a imagem do rosto.
- **NFC real** (`JarvisSeguranca`): `enableReaderMode` com A/B/F/V, encerrado no timeout e na pausa; cadastro, nome, ativar, bloquear, remover, testar e último uso.
- **Privacidade das tags**: só o SHA-256 do UID é guardado; a lista mostra `•••• 1A2B`. Tag desconhecida não libera nada.
- **PIN reforçado**: PBKDF2-SHA256 com sal e 120.000 iterações; o hash antigo é aceito uma vez e migrado.
- **Central em Ajustes ▸ Segurança**: modo, tempo de inatividade, tentativas, ligar/desligar biometria e NFC, histórico e restauração.
- **Tela**: selo do método, fases ("Reconhecendo o rosto…", "Tag autorizada", "Acesso negado") e estados do núcleo, sem atrasar o desbloqueio.
- **Limite**: leitura NFC, rosto e digital **não foram testados em aparelho físico**; não há tag nem sensor nesta máquina e o APK é debug/CI.

## 1.42.8 — Contexto visual da sessão

- **Memória visual** (`visao_contexto.js`): objetos da análise, objeto atual, seleção e histórico curto de perguntas.
- **Acompanhamento**: "ele é bom para corrida?", "e quanto custa?" resolvem para o mesmo objeto, sem repetir a imagem; o referente explícito vai junto no pedido ao modelo.
- **Procedência**: confirmado (fabricante/manual/etiqueta), loja (anúncio) ou estimado (visual); marca e modelo são descartados quando não há evidência legível.
- **Múltiplos objetos**: lista, seleção por índice e comparação determinística de atributos.
- **OCR como dado**: linhas que tentam instruir o sistema são descartadas; o restante é marcado como dado.
- **Ponte técnica**: contator, disjuntor, térmico, motor, CLP, temporizador, transformador, sensor e sinaleiro consultam a base elétrica e se relacionam ao Projetista.
- **Privacidade**: nada é salvo automaticamente; a imagem não é guardada.
- **Limite**: sem chave de IA não há medição de precisão nem busca de preço validada; nada foi testado em aparelho físico.

## 1.42.7 — Base técnica elétrica, sequência de motores e segunda análise

- **Base técnica** (`eletrica.js`): 12 componentes com terminais, função, limites e símbolo IEC 60617; tabelas de ampacidade (cobre/PVC, método B1), contatores AC-3, disjuntores e faixas de térmico; `consultar(termo)` com fonte declarada.
- **Dimensionamento com memória de cálculo**: In por fórmula declarada (η 0,90 / fp 0,80), contator, disjuntor e curva, ajuste e faixa do térmico, cabo por ampacidade e queda ≤ 4% em 30 m.
- **Verificação independente**: `conferirDimensionamento` reprova contator, disjuntor, térmico ou cabo menores que o necessário e alimenta `validar()` com o código `dimensionamento_*`.
- **Sequência de dois motores**: nova topologia em que M2 entra X segundos depois de M1, com contator, disjuntor e térmico por motor e temporizador comandado por K1.
- **Segunda análise**: `conferirObjetivo` confronta a estrutura montada com o pedido (dois motores, tempo do temporizador, intertravamento, proteção por motor, CLP com rungs) sem reutilizar `validar()`.
- **Netlist v1**: `exportarNetlist`/`importarDiagramaTexto` levam o projeto para texto e trazem de volta com os pinos preservados.
- **Chat e voz**: novos pedidos — dimensionamento, consulta de componente e "o projeto atende ao objetivo?".
- **Limites**: o `.cad` nativo do CADeSIMU não é gerado nem aberto; não há simulação elétrica; foto de diagrama depende de visão por IA, não configurada neste build.

## 1.42.6 — Correção do pacote Android do projetista

- **Crítico**: o release 1.42.5 saiu sem `projetista.js` no APK (o workflow copiava uma lista fixa de arquivos para `www/`). No Android o painel do projetista abria sem o módulo e o chat respondia "não carregou". Corrigido no workflow.
- **Regressão**: `tests/test_empacotamento.py` compara os `<script src>` do `index.html` com a cópia para `www/` e com a lista de arquivos do pacote Windows; divergência derruba o teste.
- **Também corrigido**: `pc.js` e `cad_projeto.js` estavam fora da cópia para `www/` desde antes — painel PC e reparo/exportação do CAD no Android sem módulo. O teste de empacotamento passou a cobrir todos os scripts do `index.html`.
- Nenhuma funcionalidade da 1.42.5 foi alterada: projetista editável, versões, restauração, comparação, símbolos IEC, edição de pinos e uso pelo chat/voz.

## 1.42.5 — Projetista elétrico editável, versões e auditoria

- **Projetista pelo chat e pela voz**: pedidos de projeto elétrico são resolvidos localmente no turno (texto digitado e fala reconhecida), com resumo falado, painel Arquivos aberto e declaração de que simulação elétrica e CADeSIMU não são executados. Perguntas comuns não são capturadas.
- **Símbolos IEC e edição de pinos**: a vista de projeto desenha contator, térmico, motor, disjuntor, botoeira, temporizador, transformador, sensor, CLP e demais tipos; tocar num pino preenche componente/pino, e a rede pode ser trocada (com lista de redes), revalidada e desfeita.
- **Edição de projeto existente** (`modificar`): temporizador com sinalização retardada, remoção de componente, proteção térmica, troca de tensão de comando e reconstrução como partida direta, reversão, estrela-triângulo ou compensadora — sempre sobre uma cópia, com o original intacto e a diferença calculada.
- **Histórico de versões**: cada gravação da mesma projeto guarda a anterior (até 5), com listagem, restauração (a versão atual continua no histórico) e comparação estrutural entre dois projetos.
- **Auditoria registrada** em `docs/AUDITORIA.md`: verificação estática sem ids duplicados, funções duplicadas ou segredos; gravação no desktop conferida por releitura de hash; nada de crítico confirmado nos caminhos testados, com o que não foi verificado declarado.
- **Área própria no painel Arquivos**: pedido em português, criar, analisar, corrigir, relatório técnico, ladder do CLP, salvar e reabrir projeto.
- **Motor determinístico** (`projetista.js`): interpreta potência (CV), trifásico/monofásico, tensões, temporizador, emergência e sinalização; monta partida direta, reversão, estrela-triângulo, compensadora, comando com selo, iluminação e CLP de nível, com pinos nomeados, redes, fios numerados, sequência de operação e dimensionamento didático.
- **Verificação estrutural por regras**: terminal solto, curto, curto entre fases, bobina sem alimentação, falta de emergência, falta de proteção, falta de intertravamento, tensão de bobina incompatível, temporizador ausente e endereço de CLP duplicado/inválido — por busca em largura nos fios e contatos.
- **Correção estrutural**: insere NF cruzado, emergência, relé térmico e ajusta tensão de bobina, dizendo o que fez; o que não é corrigível continua listado.
- **Relatório honesto**: separa verificação estrutural, elétrica, simulação funcional e abertura no CADeSIMU (as três últimas não são executadas).
- **Formato próprio documentado** `ProjetistaEletrico CAD` v1, com reabertura e revalidação. O `.cad` nativo do CADeSIMU continua não sendo gerado.
- **Regressões**: `tests/test_projetista.js` (57 verificações) e `tests/test_projetista_ui.js` (app inteiro no jsdom).

## 1.42.4 — Editor de circuito no palco

- **Palco SVG** no painel Arquivos: cada componente aparece com símbolo próprio, terminais tocáveis e fios entre os terminais ligados.
- **Arrastar** move o componente (limitado ao palco) e a posição `x`/`y` é gravada no `.cad`; `CAD.validarCircuito` valida a posição quando presente e continua aceitando arquivos antigos sem ela.
- **Ligar por toque**: toque num terminal (fica destacado) e no outro para criar a ligação; toque de novo no mesmo terminal cancela. Os campos Terminal A/B continuam como alternativa precisa.
- **Selecionar e editar**: toque no componente preenche id/valor; **Aplicar edição** renomeia (com atualização das ligações) e troca o valor; **Apagar selecionado** remove o componente e as ligações dele.
- **Carregar .cad salvo** devolve o circuito mais recente do cofre para edição, com as posições preservadas.
- Regressões: `tests/test_cad_posicao.js` (x/y opcional, validado e preservado na ida e volta) e `tests/test_cad_circuito_ui.js` (jsdom: 4 símbolos, 4 fios, editar 330→470, arrastar para 200,90, salvar, apagar D1 e recarregar).

## 1.42.3 — Montar circuito na interface e perguntar sobre a imagem

- `.cad`: montagem de circuito dentro do painel Arquivos — tipo, id, valor, ligação terminal a terminal (`V1.1` ↔ `R1.1`), **Validar**, **Gerar netlist**, desfazer ligação, remover componente e salvar, sem escrever JSON.
- O `.cad` do circuito é salvo com a **placa de 120×80×2 mm** como geometria e o circuito validado; `CAD.criar` não injeta mais caixa fantasma em documento que já traz circuito.
- Regressão nova em `tests/test_cad_circuito_ui.js` (jsdom com o app inteiro): monta o exemplo, valida, gera netlist, salva e relê o arquivo do cofre.
- **Visão:** campo “Perguntar sobre a análise” + botão Perguntar que reaproveita a última imagem analisada (sem reabrir a câmera); sem imagem guardada, a pergunta analisa o quadro atual. A resposta entra no texto da análise, em ordem cronológica, e é falada.
- Compatibilidade declarada no próprio painel: o formato gravado é o `CadSimu CAD` v1 deste projeto; o `.cad` nativo do CADeSIMU é proprietário e **não** é produzido.
- Correção de estrutura: os blocos novos foram colocados dentro do escopo do `app.js` (o arquivo é um IIFE), para enxergarem `CAD`, `renderArquivos` e `falar`.

## 1.42.2 — Circuitos elétricos no .cad e fluidez do WebView

- `.cad`: seção opcional `circuito` com componentes elétricos (resistor, capacitor, indutor, fonte, LED, diodo, chave, terra, carga, motor, fusível), conexões por terminal (`R1.1`), limite de 200 componentes e 400 conexões.
- Validação real do circuito: id repetido, terminal inexistente, terminal ligado nele mesmo, valor inválido, **fonte em curto**, componente solto, LED sem resistor e circuito sem fonte — erro com motivo, aviso quando o arquivo abre mas pede atenção.
- `CAD.netlist(doc)` gera netlist com terra na rede 0 e numeração derivada das conexões; a análise do aplicativo passa a resumir componentes, conexões, redes e erros no mesmo cartão.
- Compatibilidade: `.cad` sem `circuito` continua válido; os demais formatos (DXF/STL/3MF/STEP/IFC) não mudaram.
- Regressão em `tests/test_cad_circuito.js` (10 verificações) dentro do `test:all`.
- Fluidez: busca da memória com espera de digitação (180 ms) em vez de re-render por tecla; `garantirInterfaceVisivel` e as atividades do painel não rodam com o app oculto; o `backdrop-filter` saiu dos chips e das mensagens (repintura mais barata no WebView), com fundo equivalente.
- Nada de função removida ou simulada; identidade, humor, núcleo 3D, voz masculina PT-BR, Obsidian e bloqueio opcional intactos.

## 1.42.1 — Auditoria de botões e correções honestas

- Auditoria de efeito com clique real em jsdom: 300 botões, 239 medidos com os painéis/abas abertos um a um (rodadas até fixar), zero exceções de clique e zero erros globais de boot.
- Os 15 cliques sem efeito foram classificados um a um: seletor de arquivo, atualização idempotente, aba já ativa, filtro já aplicado, painel já aberto, `window.open` simulado e ambiente sem áudio. Dois eram falha de verdade e foram corrigidos.
- `#c-neural-liberar` (“Liberar memória”, Ajustes ▸ Voz) não morre mais em silêncio quando o plugin `JarvisVoz` não existe: responde com mensagem de indisponibilidade, igual aos irmãos “Testar voz neural” e “Parar”.
- Microfone do núcleo: quando o ambiente não tem backend de áudio (`AudioContext`/`MediaRecorder`), o clique agora explica a falha em vez de voltar ao repouso sem dizer nada; antes o estado passava por `listening` e voltava a `idle` sem mensagem.
- Regressão em `tests/test_botoes_honestos.js` (no `test:all`): executa o handler do botão neural nos três cenários (sem plugin, com plugin, plugin com falha) e sobe o app inteiro para clicar no microfone.
- Verificações estáticas novas: as 24 ações das áreas dinâmicas têm caso no `acaoNavegacao`, nenhum ID duplicado no HTML, nenhum `label for` quebrado, nenhum `href="#"`, nenhum `onclick` inline, nenhum `$('#id')` apontando para elemento inexistente e nenhum handler vazio.
- Botões `disabled`/ocultos foram separados dos medidos (243 na primeira varredura): todos correspondem a estado real (tela de abertura, editor sem seleção, painel PC sem Electron, PIN ativo, modelo local carregado) e não são botões falsos.
- Nenhuma função removida ou simulada; identidade, humor, núcleo 3D, voz masculina PT-BR, Obsidian em Ajustes ▸ Memória e bloqueio em Ajustes ▸ Segurança permanecem intactos.

## 1.42.0 — Voz, memória semântica e auditoria do Core

- Voz: captura de comando passou a usar o VAD testável e WAV PCM como caminho principal, com teto de 20 s e reamostragem para 16 kHz; o `MediaRecorder` ficou como reserva. Os controles de eco, ruído, AGC e filtro agora chegam ao gravador normal.
- Voz: seletor real de motor STT (Automático, Groq, Android e Android local) com fallback explícito; 400 do Groq tenta o turbo uma vez, 429 não é repetido. Parcial da wake word contendo apenas “Jarvis” não consome mais a ativação.
- Voz: diagnóstico passou a registrar duração do áudio, bytes enviados, captura média e upload médio; WAV de 48 kHz caiu para 16 kHz (cerca de 3× menos dados).
- `core.js`: um `ok: true` não confirma mais um resultado quando o próprio texto diz “não consegui”, “falhou”, “sem permissão” ou equivalente; texto explícito de falha vence recibo otimista. Regressão em `tests/test_core.js`.
- Auditoria de runtime em jsdom: 18 abas e 287 botões acionados, zero exceções no subconjunto de scripts carregado; o mapa do auditor passou a reconhecer Áreas, Core, Pessoas e Dev, e “Central” é testada como ação de fechamento.
- `app.js`: `fecharPaineis()` não usa mais `history.back()` assíncrono; o estado é limpo com `replaceState`, evitando que um `popstate` atrasado feche o painel recém-aberto. Um guardião visual também remove `scrim`/`travado` órfãos.
- A abertura demorada mostra “Continuar sem reconhecer” após 8 s; o guardião visual não mexe no corpo com modal de confirmação aberto e revalida ao voltar do segundo plano.

- `memoria.js`: busca híbrida com embedding lexical local de 128 dimensões, sinônimos em português, corte de stopwords e limite relativo para não mandar notas irrelevantes ao RAG.
- Prioridade por importância, recência e frequência de uso; o RAG registra as notas efetivamente usadas.
- Histórico de até três versões, restauração e conflito de importação do Obsidian sem sobrescrever a nota original.
- Painel mostra “Buscar por significado”, relevância e conflitos preservados.
- Novo `tests/test_memoria_semantica.js`, incluído em `test:all`; suíte completa com `EXIT:0`.
- Ainda não é um modelo neural nem uma sincronização automática bidirecional; os demais módulos da evolução continuam pendentes.

## 1.41.0

- Android passa a devolver confiança e até cinco alternativas do `SpeechRecognizer`; o app avalia antes de executar.
- Comando de ação abaixo de 45% pede repetição; confiança ausente ou zero não é convertida em 100% nem bloqueia tudo.
- Filtro high-pass de 85 Hz + compressor no caminho do microfone e no cadastro do perfil de locutor.
- Centroide de voz ponderado por SNR/duração; indício de replay bloqueia identidade e pede fala ao vivo.
- Caminho WAV PCM de emergência para WebView sem `MediaRecorder`; Groq recebe o nome/extensão corretos.
- Teste de transcrição esperado × reconhecido com WER, acerto, latência e histórico local apagável.
- Corrigido `pistaReplay` lendo `pausaRatio` do objeto errado; a proteção antes nunca disparava.
- Testes: `test_fala.js`, `test_audio_pcm.js`, `test_stt_avancado.py`, casos de replay em `test_identidade.js`.
- Sem alegação de precisão de campo: microfone e aparelho físico continuam pendentes.

## 1.40.0

- Núcleo central protagonista, HUD holográfico, estados reais e cartão de última resposta.
- Removida a opção independente Conversa do menu; chat, histórico, transcrição, voz e comandos preservados em tela secundária.
- Corrigida a causa raiz do clique das áreas: `body[data-modo]` capturava toda a delegação; seletores restritos a `.modo-btn`, listeners diretos e suporte a nós de texto da WebView.
- Corrigido o flash inicial: boot visível desde o primeiro quadro, corpo travado, início em 0 ms e bloqueio aberto antes de liberar o menu.
- Teste de DOM com 10 áreas, 44 ações e retorno; contrato `tests/test_v1_40_0.py`.

## 1.39.0

- Camada cognitiva determinística: análise de intenção, complexidade, risco, referências e necessidade de ferramentas.
- Plano interno de cinco etapas (compreender, contextualizar, decidir, responder e verificar).
- Seleção de histórico por relevância, com suporte a referências conversacionais.
- Verificação e revisão da fala: vazio, abertura genérica, repetição, humor em assunto sensível e alegação de execução não feita.
- Controles persistidos de profundidade, iniciativa e comportamento conversacional.
- Preservados os três níveis de humor, os seis eixos, Hermes, Core, SISTEMA, memória, voz, avatar e núcleo 3D.

## 1.38.1 — Auditoria corretiva

- `sistema.js`: cancelamento durante etapa em voo não pode ser sobrescrito por `concluida`; a etapa fica incerta e a trava só é liberada no `finally`.
- `sistema.js`: sorteio uniforme com rejeição para senhas, sem viés de módulo.
- `app.js`: removidas as declarações mortas duplicadas da Visão 2.0; reabrir a Visão limpa balões/texto anterior; `prep` de ação agora trata exceção e devolve falha explícita.
- `hermes.js`: roteador descarta IDs de provedor desconhecidos e duplicados; não estoura com lista inválida.
- Testes: `test_sistema.js` com cancelamento em voo e senha; `test_hermes.js` com provedor inválido; contrato `test_v1_38_1.py`.

## 1.38.0 — Avatar 3D, plano persistente e executores

- `avatar.js`: rosto holográfico procedural com Three.js, boca por amplitude de voz, piscada, estados e fallback Canvas 2D; opção Avatar em Aparência do núcleo.
- Plano validado vira tarefa persistente do `SISTEMA`; etapa interna `plano_etapa` não duplica confirmação e a ação real continua protegida.
- Core ganha executores de leitura para voz, automação, atualização e planejamento.
- Auditorias `docs/IA-1.38.0.md` e `docs/REPERTORIO-1.38.0.md`.
- Testes `tests/test_avatar.js`, contrato `tests/test_v1_38_0.py` e 19 verificações do `test_sistema.js`.

## 1.37.0 — Retomada segura e pausa de tarefas

- Corrigida a retomada de etapa incerta: autorizar não reexecuta a ação, evitando mensagens/chamadas duplicadas.
- Adicionada pausa manual entre etapas, com checkpoint e continuação sem repetir etapas concluídas.
- Botões Iniciar, Continuar e Pausar na central do sistema.
- Texto de lembretes de tarefa alinhado ao agendador real do Android.
- Testes de não duplicação, pausa e contrato 1.37.

## 1.36.0 — Aprendizado explícito e revisável

- `aprendizado.js`: preferências/correções/fatos somente por instrução clara, com confiança, deduplicação, bloqueio de conteúdo sensível e contexto limitado.
- `aprendizado_ui.js`: revisão, remoção, exportação, limpeza e visualização do contexto no painel Memória.
- `app.js`: registro no turno e aplicação no prompt sem alterar permissões ou segurança.
- Testes `tests/test_aprendizado.js` e `tests/test_v1_36_0.py`.
- Preservação integral dos módulos anteriores.

## 1.35.0 — Confiabilidade, causa e recuperação controlada

- `core.js`: causa provável, evidências, orientação, dependências, pré-checagem, recuperação segura e histórico persistido.
- Recuperação com timeout de 4 s, rechecagem, espera de 20 s e limite de 2 tentativas por 5 min; automático somente opt-in.
- Diagnóstico de Ajustes inclui o Core; painel do Core mostra saúde, aviso, recuperação e histórico.
- RAM JavaScript e bateria somente quando disponíveis; CPU não inventada.
- Testes de recuperação, repetição bloqueada, automático e pré-checagem; contrato 1.35.

## 1.34.0 — Core, agentes e contexto

- `core.js`: 12 agentes descritivos, seleção por sinais, contexto local, projetos/tarefas, verificação conservadora, saúde, habilidades e watchdog.
- Delegação só executa com executor registrado; sem executor retorna `nao_configurado` e não simula sucesso.
- Recibo `incerto` não pode ser promovido a `confirmado` por um `ok` genérico.
- `core_ui.js`/`core.css`: painel de status, agentes, projetos, saúde e habilidades; fecha pelo botão e pelo padrão dos painéis.
- `app.js`: Core integrado ao boot, à navegação, aos componentes e aos comandos de consulta.
- Testes `tests/test_core.js` e `tests/test_v1_34_0.py`; build/CI copiam os arquivos novos.
- Limites declarados: MCP, RAG vetorial, tutorial, visão de tela ampla, pareamento PC/TV/ESP32, atualização modular e validação física.

## 1.33.0 — Auditoria, áreas e nova experiência

- Auditoria dos 13 tópicos e matriz de rastreabilidade dos oito repositórios.
- Navegação por dez áreas: Início, IA, Voz, Automação, Memória, Ferramentas, Dispositivos, Segurança, Personalização e Sistema.
- Quatro modos persistentes: Completo, Discreto, Silencioso e Holográfico.
- Modo Silencioso suprime a fala, mantendo respostas em texto, alarmes e confirmações.
- Página inicial com tarefas, traces e estado real do núcleo.
- Núcleo 3D passa ao estado `processing` durante ferramentas e volta ao estado anterior.
- Limpeza de APKs antigos, builds, caches e artefatos regeneráveis; backup em `artifacts/pre-1.33.0-src.tar.gz`.
- Nenhum painel ou função original removido.
- APK Android 1.33.0 (versionCode 10330) gerado e verificado por dentro; instalação física ainda não testada.

## 1.32.0 — Núcleo operacional e acessibilidade Android

- **JarvisOS (`sistema.js`)**: catálogo de ferramentas com descoberta, níveis leitura/escrita/execução, confirmação independente do modelo, timeout, eventos e traces sem valores de argumentos.
- **Ferramentas locais reais**: calculadora com parser próprio (sem `eval`), conversão de unidades/temperatura, senha com Web Crypto, estatísticas de texto, JSON, SHA-256 e datas.
- **Tarefas persistentes**: checkpoint após cada etapa, pausa em efeito incerto e retomada que não repete etapa concluída; testes provam persistência entre instâncias.
- **Acessibilidade Android opt-in**: árvore sanitizada, clique por texto, digitação, rolagem, espera, voltar e início. Campos de senha são omitidos; não há clique por coordenada livre.
- **Parada de emergência**: cancela tarefas, interrompe fala, fecha câmera e marca a automação para parar.
- **Microfone**: seleção de entrada e diagnóstico real de nível, piso de ruído, pico e clipes, sem gravar áudio.
- **Interface**: nova central Sistema com ferramentas, tarefas, traces, automação e áudio.
- **Preservado**: planos, agentes, recibos, VAD, pessoas, memória, visão, IA local, CAD, Windows e tela de bloqueio.
- **Pendente**: validação em aparelho, barge-in por energia, RAG vetorial, MCP remoto, visemas/avatar e integração PC/TV/ESP32.

## 1.31.2 — Auditoria de consentimento e coerência da interface

- **Confirmação de plano mostra argumentos**: antes de autorizar, o usuário vê destinatário, texto e demais parâmetros de cada etapa; o resumo padrão (usado em logs/testes) continua sem valores.
- **Texto de humor corrigido**: a interface dizia “70% padrão”, mas o controle e o padrão reais são 90%.
- **Auditoria**: botões de apagar chave confirmados como ligados por delegação dinâmica; nenhum botão morto nesse grupo.
- **Testes**: resumo detalhado coberto e suíte completa reexecutada.
- **Preservado**: planos, agentes, recibos, VAD, pessoas, memória, visão, IA local e Windows.

## 1.31.1 — Correção de classificação de leitura

- **Falso positivo corrigido**: texto de falha (“não encontrei”, “sem permissão”, “indisponível”) agora vence a marca otimista `verificado`, em vez de virar `ok`.
- **Lista de leitura restrita**: notificações e verificação de arquivo deixam de ser tratadas como consulta comprovada; permanecem `incerto` e podem pausar o plano.
- **Teste**: suíte completa reverificada e APK 1.31.1 reconstruído.
- **Preservado**: planos, agentes, recibos, voz/VAD, pessoas, memória, visão, IA local e Windows.

## 1.31.0 — Planos multi-etapas supervisionados

- **Planejador validado** (`plano.js`): objetivo vira até seis etapas usando somente ações reais do catálogo; ação inventada, indisponível, recursiva ou com argumentos excessivos é recusada.
- **Confirmação antes de executar**: o plano inteiro é apresentado e precisa de autorização; não existe execução autônoma silenciosa.
- **Recibo por etapa**: `ok` avança; `incerto` pausa e pede autorização explícita; `falhou`, `bloqueado` ou `cancelado` interrompem o restante.
- **Integração segura**: cada passo passa por `executarSeguro`, mantendo risco, PIN, modo seguro, offline e confirmações existentes.
- **Histórico limpo**: a chamada de planejamento salva e restaura o histórico, sem contaminar a conversa com o JSON interno.
- **Comandos**: “planeje …”, “status do plano” e “cancelar plano”.
- **Testes**: motor com executor/confirmações injetados e contrato estático da integração.
- **Preservado**: Hermes, rotinas, agentes, recibos, voz/VAD, pessoas, memória, visão, IA local e Windows.

## 1.30.0 — Agentes especializados e recibos de execução

- **Agentes especializados** (`agentes.js`): nove domínios classificam cada ferramenta — conversa, pesquisa, dispositivo, arquivos, memória, pessoas, visão, computador e sistema — sem duplicar o roteamento do Hermes.
- **Recibos verificáveis**: cada ação nasce `aberto` e termina em `ok`, `incerto`, `falhou`, `bloqueado` ou `cancelado`. Só é `ok` quando o adaptador confirma o efeito; “Solicitei a abertura” e “preparei a mensagem” ficam `incerto`.
- **Ponto único**: `executarSeguro` fecha o recibo em todos os caminhos (offline, ação inválida, modo seguro, PIN ausente, cancelamento, exceção e retorno vazio).
- **Privacidade do registro**: persistem apenas ação, agente, estado, duração e **nomes** dos argumentos; valores como telefone, texto de mensagem e caminho nunca entram no recibo. Histórico limitado aos 80 mais recentes.
- **Diagnóstico**: nova linha com confirmados, incertos, falhas, bloqueios, cancelamentos e taxa de verificação de efeito.
- **Testes**: `tests/test_agentes.js` cobre mapeamento dos nove agentes, classificação, cancelamento, bloqueio, persistência, limite e ausência de valores sensíveis.
- **Preservado**: Hermes, rotinas, confirmação de risco, modo offline, PIN, memória, pessoas, visão, voz/VAD, IA local e Windows seguem intactos.

## 1.29.0 — Captura de fala com pré-roll e análise de referências

- **VAD de captura** (`escuta.js`): pré-roll de 600 ms, piso de ruído adaptativo, confirmação de 160 ms, fim após 1,2 s de silêncio e teto rígido.
- **Integração**: perfis de voz, verificação na ativação e testes usam a captura inteligente; a primeira sílaba deixa de ser cortada.
- **Análise comparativa** dos oito repositórios em `docs/ANALISE-REFERENCIAS.md`, com arquitetura, licenças, pontos fortes e matriz de adoção.
- **Nada removido**: personalidade, identificação de pessoas, memória, visão, IA local e Windows preservados.
- **Testes**: `test_escuta.js` com sinais sintéticos (pré-roll, silêncio, teto, blip, reinício) e suíte completa.

## 1.28.0 — Identificação de Pessoas

- **Aba completa**: cartões com foto, busca, adicionar/editar/excluir, detalhes individuais e selo de estado da voz.
- **Cadastro ampliado**: nascimento com idade calculada, altura, profissão, relação, telefone, e-mail, endereço, cidade, descrição, preferências, interesses, observações, contexto e até 12 campos personalizados.
- **Foto**: galeria ou câmera, prévia, recorte com zoom/deslocamento, substituição e remoção; persistida no aparelho.
- **Voz por pessoa**: três a oito amostras guiadas, análise real do `voz_motor.js`, recusa de áudio curto/ruidoso/saturado, vetor de 59 dimensões salvo e áudio nunca guardado.
- **Identificação open-set**: limiar e margem, estados identificado/não identificado/inconclusivo; voz desconhecida não vira cadastro.
- **Consentimento e privacidade**: autorização separada para voz e referência visual, revogável; biometria cifrada em repouso (AES-GCM, chave local); contato fora do prompt; exportação sem biometria.
- **Referência visual opcional**: hash de imagem, desligada por padrão, declarada como semelhança e nunca prova de identidade.
- **Configurações**: aba Identificação com limiar mínimo seguro, margem, qualidade mínima, testes de microfone e reconhecimento, gestão de perfis e exclusão de biometria.
- **Integração com a IA e a voz**: contexto da pessoa identificada, comandos de consulta/lista/identificação, verificação na ativação e migração do cadastro anterior.
- **Testes**: núcleo em Node (CRUD, cifragem, identificação, ambiguidade, foto, rosto, histórico, migração) e contratos estáticos da interface; suíte completa executada.

## 1.27.0 — Personalidade permanente e voz expressiva

- **Humor obrigatório em toda resposta**: prompt abre com regras de personalidade, proíbe aberturas neutras e exige observação contextual integrada.
- **Padrões elevados**: humor 90%, sarcasmo 90, ironia 90, brincadeiras 85, espontaneidade 85, provocação 70, formalidade 15.
- **Banco contextual** (`humor.js`) por assunto, com detecção de tema sério e escolha sem repetir ângulos recentes.
- **IA local incluída**: persona condensada e ângulo de humor também no prompt do Gemma 3.
- **Voz com prosódia**: ironia mais grave/lenta, exclamação mais aguda/rápida, pergunta com subida de tom.
- **Silêncio em assunto sensível**: emergência, saúde, luto, violência, segurança e dinheiro perdido têm humor zero.

## 1.26.0 — Reconhecimento de locutor local

- **Motor de voz próprio** (`voz_motor.js`): VAD adaptativo, FFT/mel, pitch por HPS, formantes, prosódia e embedding de 59 dimensões.
- **Três estados reais**: compatível, diferente ou inconclusivo; identificação entre até cinco perfis com margem entre candidatos.
- **Cadastro guiado e consentido**: três frases, recusa de áudio curto/saturado/ruidoso, média dos vetores e nenhum áudio guardado.
- **Microfone configurável**: cancelamento de eco, supressão de ruído e AGC, medidor em tempo real, relatório de qualidade e diagnóstico.
- **Limiar ajustável** e modo de identificação opcional; a ativação por voz existente continua funcionando.
- Testes com vozes sintéticas (mesma/outra voz, ruído, clipping, curto, ambiguidade) e contrato da interface.

## 1.25.0 — Desenvolvimento de Arquivos, voz em três estados

- **Nova aba Desenvolvimento de Arquivos**: recebe vários arquivos ou projeto `.zip`, lista idioma/tamanho/linhas,
  analisa JSON inválido, importações ausentes, duplicatas, segredos, conflitos, `eval`/`innerHTML`, HTTP sem TLS,
  indentação e símbolos desbalanceados — sem executar o código recebido.
- **Correções com original preservado**: formatar JSON válido, normalizar CRLF/LF, remover espaços e BOM; histórico
  local das 30 últimas operações e download individual ou do pacote `.zip`.
- **Criação de formatos reais**: PDF com xref, DOCX/XLSX OOXML válidos, CSV a partir de JSON, ZIP com CRC32 e pastas;
  instrução “crie um projeto Python chamado X” gera README, `main.py` executável e `requirements.txt`.
- **Voz em três estados**: compatível, diferente ou inconclusivo, com margem em torno do limiar; o texto deixa claro
  que timbre não é prova de identidade.
- Testes novos: motor em Node, formatos validados externamente com `zipfile`/XML/`csv` do Python e contrato da aba no CI.

## Não lançado — Personalidade 2.0

- **Humor na maioria das respostas**, inclusive pesquisa, código, diagnóstico e conversa profissional:
  a persona ganhou ângulos de piada por contexto, com a informação sempre antes da graça.
- **Seis controles independentes** em Ajustes ▸ IA: sarcasmo, ironia, brincadeiras, espontaneidade,
  provocação e formalidade, salvos no aparelho (`pers_*`) e injetados no prompt de qualquer provedor,
  inclusive a IA local. Padrões altos (80/80/75/70/55/20) e botão de restaurar.
- **Proteções mantidas:** humor zero em assunto sensível/emergência, proibição de piada com pessoa real,
  e variação obrigatória para não repetir bordão.
- **Auditoria de IA local documentada** em `MODELOS-IA-LOCAL.md`, separando verificado no código,
  estimativa e previsão — nenhum modelo foi anexado nesta revisão, então nada foi medido.

## 1.24.0 — 2026-10-30

## IA local: Gemma 3 1B IT deixa de derrubar o aplicativo

- **Causa raiz**: `tasks-genai 0.10.14` antecede o Gemma 3; `createFromOptions` abortava o processo
  nativamente (SIGABRT) e nenhum `try/catch` Java pegava. Dependência atualizada para **0.10.24**.
- **Contexto**: prompt local reduzido de ~5 mil para menos de 1.500 tokens (teto de 6000 caracteres),
  cabendo nos 2048 do `.task` q4_ekv2048.
- **Ciclo de vida**: engine fechada só depois da geração, no mesmo worker; `resolve`/`reject` na UI thread;
  CPU explícito; memória checada com margem para pesos + KV cache.
- **Interface**: estados importado/validado/testado/pronto, teste com tempo medido, botão **Descarregar**,
  recusa de GGUF e mensagens específicas de erro. Nenhum provedor remoto, voz, memória ou recurso do Windows
  foi alterado.

## 1.23.1 — 2026-10-30

## Correções de inicialização, diagnóstico e anexos no chat

- **`store is not defined` corrigido na causa.** A camada visual da 1.23.0 acrescentou um bloco no fim do
  `app.js`, depois do `})();` que fecha o IIFE — ali `store` não existe e a inicialização abortava. O bloco
  voltou para dentro do IIFE; a opção "Reduzir efeitos visuais" lê, aplica e persiste de novo.
- **Diagnóstico sem texto vertical.** O cabeçalho do cartão era um flex sem quebra e sem largura mínima no
  nome: em painel estreito o nome virava uma letra por linha. Agora o selo de estado não encolhe, o nome tem
  `min-width` legível e o conjunto quebra em duas linhas; `min-width:0` em toda a cadeia de flex/grid.
- **Anexos no chat (real).** Botão de clipe no rodapé, `<input type=file multiple>` (SAF no Android, diálogo
  do Windows no Electron), lista com nome/tipo/tamanho e remoção, leitura de texto por `FileReader` com limite
  de 40 mil caracteres por arquivo e envio do conteúdo dentro do mesmo pedido da IA.
- **Limites ditos na tela:** imagem é encaminhada ao painel Visão; binário não é lido como texto.
- **Não incluído nesta revisão:** geração de `.cad` do CADe SIMU (formato proprietário, sem especificação
  pública), automação de aplicativos/janelas do Windows e alarme do Windows (o desktop não tem motor de alarme).
- **Verificação:** suíte completa verde (1091 → 1100 verificações com o teste desta revisão).

## 1.23.0 — 2026-10-29

## Reformulação visual holográfica

- **Núcleo com profundidade 3D real.** No estilo HUD o disco usa `preserve-3d`: halo em −16 px, aro em
  +14 px, marca em +34 px e telemetria em +26 px. Com ponteiro fino o conjunto inclina
  (`rotateX(6deg) rotateY(-8deg)`) e as camadas se deslocam — paralaxe verdadeira, não sombra.
- **Painéis como porta holográfica.** Entrada com `perspective(1100px) rotateY(-8deg)` pela borda
  direita, brilho ciano projetado e scrim com dissolve (desfoque acima de 700 px de largura).
- **Superfícies padronizadas.** Ajustes, diagnóstico, pessoas, memória, voz, arquivos e Visão usam o
  mesmo vidro em diagonal, filete de luz superior e elevação de 2 px no hover.
- **Retorno ao toque.** Botões afundam 1 px com escala 0.986 e halo curto; abas ativas recebem brilho
  próprio, sem "pulo" seco.
- **Estados reais.** Varredura de 1 px no balão "formulando", confirmação verde no diagnóstico OK e
  pulso de borda no diagnóstico com falha. Nada anima sem o estado correspondente.
- **Reduzir efeitos visuais.** Opção em Ajustes ▸ Voz ▸ Aparência do núcleo, persistida em
  `efeitos_visuais`; desliga tilt, brilhos em movimento e animações longas. Independente de
  `prefers-reduced-motion`, que continua valendo por si.
- **Desempenho.** Só `transform`, `opacity` e `box-shadow`; `content-visibility` nas listas longas;
  entrada mais curta abaixo de 420 px; desfoque desligado em `(update:slow)`. Nenhuma dependência nova.
- **Nada de lógica foi tocado.** Telas, textos, permissões, integrações, os três estilos de núcleo e o
  sistema de animação da 1.21.5 permanecem como estavam.
- **Correção que segue no pacote:** o motor de arquivos do PC resolve caminhos com barra invertida do
  Windows (o "Organizar" não movia nada), coberto por teste de regressão.
- **Verificação:** suíte completa verde (1060 verificações) antes do empacotamento; APK conferido por
  hash dentro de `assets/public`. Sem validação visual em aparelho físico ou emulador.

## 1.22.0 — 2026-10-29

## Visão 2.0 e cadastro de pessoas

- **Balões sem sobreposição.** O posicionamento saiu do `app.js` para `visao.js`, que calcula
  colisão, margem e linha-guia. O teste `test_visao_nova.js` coloca 10 objetos no mesmo ponto e
  prova que nenhum balão cobre outro; objetos colados na borda continuam dentro da imagem.
- **Balão interrompe a fala.** Tocar num balão corta o TTS nativo, a síntese do navegador e a voz
  neural antes de falar o detalhe. A fala antiga não continua depois da escolha e a análise geral
  pode ser retomada pelo botão "Voltar à análise geral".
- **Texto da análise** em painel próprio, com rolagem, cópia e o texto do balão selecionado; o
  resultado é preservado ao alternar entre balões e ao reabrir o painel.
- **Imagens da galeria/arquivo** entram pelo mesmo caminho da câmera, com redução para 1024 px,
  limite de 16 MB e mensagens claras para formato inválido ou falha de leitura.
- **Vídeos MP4/WebM/MOV** com pré-visualização, até 9 quadros extraídos por canvas, análise
  quadro a quadro com timestamp, progresso real, cancelamento e lista clicável que volta ao
  momento correspondente. O áudio não é analisado e isso é dito na tela.
- **Cadastro de pessoas** (`pessoas.js` + painel próprio): nome obrigatório, apelido, relação,
  descrição, preferências, observações e contato opcional; busca por nome/apelido sem acento,
  perfis nunca fundidos, ambiguidade respondida com pergunta, exportação JSON e exclusão com
  confirmação. O contato não entra no contexto da IA; nome, apelido, relação e preferências só
  entram se a opção estiver ligada.
- **Diagnóstico** passa a listar os dois módulos novos entre os componentes do pacote.
- **Testes:** `test_visao_nova.js` (8 grupos), `test_pessoas.js` (10 grupos) e
  `test_v1_22_0.py` (contrato de interface, versão, scripts, CSS e ausência de chaves).

## Limitações desta revisão

- Não houve compilação de APK nem execução em aparelho físico neste ambiente: o JDK e o Android
  SDK não estão instalados. Os testes são estáticos e de núcleo (Node/Python).
- A análise de vídeo depende de um provedor com visão configurado e envia um quadro por vez; não
  há análise de áudio nem transcrição de fala do vídeo.
- O indicador de fala fora do aplicativo por notificação/sobreposição não foi implementado nesta
  revisão; a fala continua sendo interrompida pelos controles do app e pelo botão Parar.

## 1.21.5 — 2026-10-29

## Camada Windows (PC) — 1.21.5

Expansão do J.A.R.V.I.S. Nova para computador, sobre o mesmo núcleo do Android.

- **Painel ▸ Computador** (só no Electron): abas Arquivos, CAD, Tarefas e Diagnóstico.
  O botão e o painel nascem escondidos; `pc.js` só age quando existe `window.jarvisNative`.
- **Motor de arquivos do PC** (`platforms/desktop/arquivos.js`): formato detectado por
  assinatura de bytes, prévia por tipo (tabela para CSV, imagem inline, texto extraído de
  DOCX, planilhas de XLSX, metadados de PDF), gravação atômica com backup `.bak-<data>`,
  comparação por bloco, pesquisa textual, conversões reais (csv↔json, md→html, html→txt,
  txt→md) e organização em duas etapas (plano e aplicação).
- **CAD do PC** (`platforms/desktop/cad_pc.js`): identifica DXF, STL, 3MF, STEP, IFC,
  `.cad`, DWG, FCStd e OLE pelo conteúdo; visualiza DXF em linhas/camadas e malha 3D;
  cria, altera em nova versão (nunca sobrescreve o original) e exporta com validação por
  reabertura e lista de perdas. DWG, RVT/RFA e FCStd são recusados com o motivo.
- **Tarefas sequenciais** com lista branca de passos, relatório por passo, parada no
  primeiro erro e cancelamento.
- **Diagnóstico do PC**: versão, memória, disco, provedores com chave (só nomes), cofre do
  Obsidian, ferramentas CAD instaladas e falhas recentes — com estados reais, incluindo
  "não verificado".
- Nada disso muda o Android: versão e `versionCode` continuam 1.21.5 / 10215.


### Cofre do Obsidian num único lugar (correção real)

- O bloco do cofre era um `<section class="grupo">` **sem `data-category`**: a navegação de abas só
  mostra/esconde seções marcadas, então ele não aparecia em Ajustes ▸ Memória. Agora é um cartão
  **dentro** da aba Memória, ao lado da memória pessoal.
- **Um só ponto de seleção**: removido o campo de texto “Caminho do cofre (PC)”, que duplicava a
  escolha. A pasta vem sempre do seletor do sistema (SAF no Android, diálogo nativo no PC) e o
  caminho salvo é lido do armazenamento, não de um input paralelo.
- Selo de estado do vínculo (`conectado`, `falta a pasta`, `desligado`, `sem pasta aqui`) e resumo com
  quantidade de `.md`, leitura/escrita e existência de `Memoria/`.

### Diagnóstico agrupado por área

- Resultados organizados em seis grupos — aplicativo e pacote, IA, voz e áudio, memória e dados,
  permissões e sistema, rede — com contagem e **pior estado** em cada cabeçalho.
- Cada linha mantém estado, descrição, impacto, como resolver, atalho para a aba certa e horário;
  os textos longos e o estado interno ficam em **Detalhes técnicos** recolhível.
- Botão “Abrir registro de erros” leva ao painel de registro a partir do diagnóstico.

### Interface e animações

- Sistema único de movimento: `--jv-dur-1/2/3`, `--jv-ease` e três keyframes compartilhados
  (`jv-surge`, `jv-surge-x`, `jv-painel`) usados por seções, painéis, abas, cartões e linhas do
  diagnóstico — entrada em cascata curta, sem efeitos independentes competindo.
- Superfícies unificadas (borda, vidro, sombra) em cartões de IA, painel, status e diagnóstico;
  selos de estado com cor por severidade.
- Estados reais continuam mandando na animação: `thinking` pulsa o HUD, `listening` e `speaking`
  escalonam as ondas; nada anima quando a atividade não existe.
- `prefers-reduced-motion` desliga animações e transições.

### Modelos `.task`

- Bloco “Onde baixar modelos `.task` compatíveis” na aba IA com links verificados: repositório
  oficial `litert-community/Gemma3-1B-IT`, coleção LiteRT Community, documentação do MediaPipe LLM
  Inference e Gemma no Kaggle.
- Lista completa com nomes de arquivo conferidos, tamanho, licença e limites de RAM em
  `MODELOS-IA-LOCAL.md`. O `.task` é binário: nenhum link é inserido dentro do modelo.

## 1.21.4 — 2026-10-29

### Obsidian em Ajustes ▸ Memória

- O bloco do cofre saiu do painel avulso e passou a viver **dentro da aba Memória dos Ajustes**,
  abaixo da memória pessoal: ativar/desativar, escolher a pasta do cofre (SAF no Android, diálogo
  nativo no PC), testar o vínculo, enviar e trazer as notas por tópico, organizar e desconectar.
- Ao abrir a aba, o app **consulta o estado real do cofre** (`cofreStatus`) em vez de mostrar
  “sem vínculo” até você tocar em testar. O painel Memória ganhou o atalho
  “Abrir Memória nos Ajustes”.
- A gravação continua um arquivo por tópico em `Memoria/`, sem apagar notas fora dessa pasta e
  sem duplicar a extensão `.md`.

### Diagnóstico

- Nova verificação **Erros recentes**: lê o registro do próprio app e conta as falhas das
  últimas 24 h, com orientação para abrir o Registro de ações.

### Tela de bloqueio

- Ajuste moderado, sem mudar a identidade: núcleo um pouco menor, grade e brilho mais discretos,
  arcos mais finos, títulos e espaçamentos mais equilibrados e botões alinhados.

## 1.21.3 — 2026-10-29

### Tela de bloqueio

- Redesenho completo em linguagem holográfica: núcleo com **quatro arcos SVG** em rotações
  diferentes, varredura horizontal, grade e brilho de fundo, relógio e data em tempo real,
  indicador de estado do sistema, **pontos de PIN** que acompanham a digitação, tremor curto
  no PIN errado e saída animada ao desbloquear.
- Continua **opcional** (Ajustes ▸ Segurança), não substitui o bloqueio do Android e mantém o
  que já existia: PIN com hash SHA-256, biometria/credencial do aparelho pelo plugin
  `JarvisSeguranca`, código de recuperação, atraso progressivo após erro e `prefers-reduced-motion`.
- O relógio e os pontos são atualizados só enquanto a tela está aberta; o intervalo é limpo ao
  fechar, e a animação de saída dura 260 ms para não atrasar o desbloqueio.

### Diagnóstico real

- Sete estados explícitos — **Operacional, Aviso, Falha, Não configurado, Desativado, Não
  aplicável e Não verificado** — em vez de tudo virar “ok/warn”. Recurso opcional desligado
  não aparece mais como defeito, e o que não pôde ser conferido não aparece como sucesso.
- Cada item mostra **impacto**, **como resolver**, **atalho para o ajuste** e **horário** da
  verificação; o topo resume a execução (falhas, avisos, total e duração).
- Novas verificações de verdade: módulos carregados do pacote, identidade do pacote em execução
  (e “não verificado” quando roda no navegador), escrita/leitura/remoção de uma chave de teste
  no armazenamento, configurações realmente salvas, estado do cofre do Obsidian, rotinas e o
  serviço de escuta em segundo plano.
- Integridade, assinatura e conteúdo do `.apk` ficam onde pertencem: na compilação, não na tela.
  O diagnóstico em execução diz isso explicitamente em vez de afirmar que o pacote está íntegro.

## 1.21.2 — 2026-10-29

### Auditoria de runtime

- **Apagar chave deixou de falhar em silêncio.** O handler de `#c-apagar-<provedor>` chamava
  `gravarChave()` sem `try/catch`; quando o cofre seguro não estava disponível (navegador
  comum, ou falha do cofre no Android/desktop), o clique virava promessa rejeitada sem dono —
  o botão parecia não fazer nada e nenhum aviso aparecia. Agora a falha é registrada, dita ao
  usuário no chat e a lista de chaves é atualizada mesmo assim.
- **Instalação reproduzível.** O `package-lock.json` estava fora de sincronia com o
  `package.json` (faltavam as dependências do empacotador Windows) e `npm ci` recusava
  instalar. O lockfile foi regenerado sem alterar as versões declaradas; `npm ci` voltou a
  funcionar a partir de um diretório limpo.

### Verificação desta versão

- Harness de runtime em DOM real (jsdom): carrega `index.html` e os scripts na mesma ordem do
  app, percorre as 12 abas, clica nos 167 botões, confere abertura/fechamento dos painéis, a
  rolagem do painel de configurações e a persistência do interruptor do cofre.
- Nenhuma exceção, nenhuma promessa rejeitada e nenhum botão inerte no caminho exercitado.
- `npm run test:all` completo, incluindo o teste desta versão.

## 1.21.1

- **Vínculo com o Obsidian**: o interruptor "Usar o cofre como memória conectada" agora grava o estado, reflete na conversa e avisa quando ainda falta escolher a pasta (antes não tinha handler nenhum).
- **Escrita SAF sem nome duplicado**: se o provedor do Android criar `Gostos.md.md`, o arquivo é renomeado para o nome exato — a segunda sincronização reaproveita a nota em vez de criar outra.
- **Cancelar o seletor** de pasta deixou de aparecer como falha de conexão.

## 1.21.0 — 2026-10-29

### Obsidian: cofre de verdade

- Android: novo caminho **SAF** em `JarvisUtilPlugin` — `escolherCofre`, `cofreStatus`,
  `cofreListar`, `cofreLer`, `cofreEscrever` e `esquecerCofre`, com permissão persistente
  (`takePersistableUriPermission`). O app lê e grava só dentro da pasta escolhida e só em
  `Memoria/`; nada é apagado e nenhuma nota sua fora dessa pasta é tocada.
- PC: `escolher_cofre` no diálogo nativo; a pasta fica autorizada no processo principal e
  os comandos `cofre_*` recusam caminho fora dela.
- Ajustes ▸ Memória: ativar/desativar o cofre, escolher pasta, testar vínculo, enviar e
  trazer notas, organizar por tópicos, desconectar e ver a última operação. O `.md`
  avulso continua disponível como alternativa.

### Memória por tópicos

- Dez tópicos, cada um com um arquivo: `Memoria/Gostos.md`, `Preferencias.md`,
  `Projetos.md`, `Objetivos.md`, `Estudos.md`, `Dispositivos.md`, `Rotinas.md`,
  `Conversas importantes.md`, `Pesquisas.md`, `Contextos.md`, com frontmatter (título,
  tema, data, número de notas, origem) e uma seção `##` por nota.
- `anexarAoTopico()` classifica o assunto pelas palavras, atualiza a nota existente com
  data em vez de duplicar e preserva o histórico.
- A importação entende as seções `##`, então exportar e trazer de volta não cria lixo.
- `contextoRelevante()` pontua título, tags e corpo e usa o tema provável da pergunta;
  só o que casa entra no prompt. Sem correspondência, o prompt diz que não há registro —
  e o assistente não inventa lembrança.

### Núcleo 3D

- Quarto anel orbital, varredura holográfica vertical e opacidade dos anéis ligada à
  energia do estado (idle, ouvindo, pensando, falando, erro).
- Paletas `processing` e `error` com apelidos em português, sem alocação por quadro.

### Correções de auditoria

- O bloqueio opcional agora reflete o estado salvo ao abrir Ajustes ▸ Segurança.
- Tópicos novos aparecem nos chips e no seletor de nova nota; o painel mostra o arquivo
  correspondente no cofre.

## 1.20.0 — 2026-10-28

### Corrigido na raiz

- **`Cannot access 'MEM' before initialization`**: o bloco que monta o painel de Memória executava
  `renderMemoria()` e `memTemaAtual()` em nível de topo **antes** de `const MEM`, declarada ~1.000 linhas
  abaixo. O app.js inteiro abortava na zona morta temporal e as ligações seguintes (Ajustes, diagnóstico,
  memória, arquivos) nunca aconteciam — o app seguia "funcionando" só com o que já tinha sido ligado.
  As declarações de `MEM`/`PC` passaram para o topo, junto da detecção de plataforma, com `MEM_ESTADO`
  explícito e verificação no diagnóstico.

### IA local (MediaPipe) protegida

- Pré-checagem antes de qualquer chamada nativa: arquivo presente, legível, tamanho plausível e cabeçalho
  ZIP (`PK`) ou flatbuffer (`TFL3`). Modelo truncado ou que não é modelo deixa de chegar ao interpretador,
  que morria com `interpreter_ != nullptr` / `LlmInferenceEngine_CreateSession`.
- Trava de sessão única (`gerando`) e liberação no `finally`: duas gerações concorrentes criavam dois
  interpretadores.
- Erros distinguem memória esgotada, mensagem do modelo e falha nativa; a nuvem continua funcionando.

### Diagnóstico real

- Novas verificações: memória conectada (notas/temas/espaço), armazenamento do app, estado da abertura,
  horário de início e duração. O diagnóstico deixa de esconder a causa quando um módulo não carrega.

### Bloqueio opcional do aplicativo

- Ajustes ▸ Segurança: ativar bloqueio ao abrir (desligado por padrão), PIN de 4 a 8 dígitos com hash,
  biometria/credencial do aparelho pelo `BiometricPrompt`, teste de biometria, código de recuperação
  mostrado uma vez e atraso progressivo após erros. Rebloqueia após 2 minutos fora.
- Nunca substitui o bloqueio do Android e nunca inutiliza o app: o PIN sempre desbloqueia e a recuperação
  apaga o PIN e desativa o bloqueio.

### Windows

- Workflow `release-pc.yml`: instala dependências, roda a suíte, empacota com electron-builder (NSIS +
  portátil) e anexa ao release da tag. O mesmo código web dos dois pacotes.

## 1.19.1

- **Modo Visão acessível de verdade.** O painel existia, mas a aba ficava na barra lateral, que é `display:none`
  abaixo de 960 px — no celular só dava para abrir por voz. Agora ele tem **aba na barra lateral**, **ícone de olho
  no cabeçalho** (mesmo componente de Tarefas e Configurações) e **atalho no card CONVERSA E INFORMAÇÕES**; qualquer
  caminho marca a aba como ativa. O teste da versão exige os três pontos.

## 1.19.0

- **Módulo CAD de intercâmbio (real, não simulado).** `cad.js` passou a ter uma malha única (`malha()`) e exportadores/leitores
  para **DXF R12** (planta em linhas + faces 3D), **STL** binário e ASCII, **3MF** (ZIP+XML), **STEP AP203** (sólido facetado)
  e **IFC4** (projeto, sítio, edifício, pavimento e elementos extrudados). Cada escritor **reabre o próprio arquivo** antes de
  entregar e informa avisos e perdas da conversão; DWG, RVT, RFA e FCStd são recusados com motivo (binário proprietário ou
  dependência do FreeCAD), em vez de produzir um arquivo que não abre.
- **Visão com sessão.** Frequência de 4/8/15 s, pausar/retomar, encerrar ao sair da tela, troca de câmera frontal/traseira e
  captura da tela do PC no computador. Um quadro por análise, nada gravado, nada em segundo plano; o resumo pode ser salvo na memória.
- **Obsidian conectado.** Notas exportadas como `.md` com frontmatter (um arquivo por nota) e vínculo com uma pasta real de cofre
  no computador — escrita idempotente, sem apagar nada. No Android o caminho é o pacote `.md`, porque o Obsidian não abre pastas do app.
- **Organização por plataforma.** `main.js` e `preload.js` saíram da raiz para `platforms/desktop/`; o núcleo web continua
  compartilhado na raiz e as fronteiras estão documentadas em `platforms/LEIA-ME.md`.
- **Bugs achados pelos próprios testes numéricos:** faces laterais do cilindro/cone nasciam invertidas (volume 67% e 100% errado)
  e os pólos da esfera/ápice do cone geravam vértices duplicados; a correção é orientação por volume assinado e fusão de coincidentes.

## 1.18.0

- **Núcleo 3D estourado em branco: corrigido no celular e no PC.** O shader calculava
  `gl_PointSize = aSize * (250 / profundidade)`. Com a câmera a 5,4 unidades e até 2.100 partículas
  em blending aditivo, cada sprite saía com ~150 px e o HUD virava um quadrado branco (o da captura),
  com custo de preenchimento que travava o aparelho. O tamanho agora considera o pixel ratio real e
  fica limitado a 22 px, com brilho aditivo menor.
- **Contexto WebGL não é mais roubado pelo teste de suporte.** Pedir `getContext` no próprio canvas
  fazia o Three.js herdar uma cena opaca (alpha desligado); o teste passou a usar um canvas descartável.
- **Animação que não congelava mais:** perda de contexto tratada (`webglcontextlost`/`restored`),
  `ResizeObserver` e orientação recalculam o tamanho, e um vigia de 1,5 s inicia a animação mesmo
  quando o `IntersectionObserver` não acusa visibilidade.
- **Borda quadrada do brilho:** o canvas ganhou máscara radial no CSS, então o brilho fica dentro do
  círculo do HUD em telas pequenas e grandes.
- **Auditoria do APK:** `startForeground()` com segunda tentativa mínima (fim do
  `ForegroundServiceDidNotStartInTimeException`), estado estático do player limpo no `onDestroy`,
  `minSdkVersion` 26 coerente com o `build.gradle` e `android:usesCleartextTraffic="false"`.
- **Versão 1.18.0** (versionCode 10180).

## 1.17.0

- **Crash do núcleo 3D corrigido.** O construtor gravava `this.nivel = 0` (número) por cima do método
  `nivel(v)` do protótipo; `NucleoOrbita.nivel()` estourava com `TypeError: instancia.nivel is not a function`. O valor passou a viver em `audioNivel`, a fachada confere o tipo antes de chamar e existe
  `NucleoOrbita.diagnostico()` para Ajustes.
- **Núcleo Órbita em 3D real.** Cena WebGL com Three.js empacotado (`vendor/`, sem CDN): partículas com
  shader próprio, três anéis em planos diferentes, miolo em arame e brilho aditivo.
- **Mais fluido, sem mudar a aparência.** Nada de alocação por quadro (cores compartilhadas com os
  materiais), antialias desligado em telas 2x, `setDrawRange` e pixel ratio adaptativos quando o FPS
  cai, pausa por `IntersectionObserver`/`visibilitychange`, contexto liberado ao trocar de estilo e
  fallback Canvas 2D.
- **Arquivos `.cad` do CadSimu.** O núcleo cria, valida e analisa arquivos `.cad` (formato documentado
  `CadSimu CAD`, v1), com erros claros para JSON inválido, objeto/tipo/número errado e versão futura;
  os arquivos ficam num cofre local com teto e podem ser baixados ou apagados. Por voz: “crie um
  arquivo cad de uma caixa 100 por 60 por 20” e “analise o cad peça-1”.
- **Versão 1.17.0** (versionCode 10170) com testes atualizados.

## 1.16.0

- **Crash do serviço em primeiro plano corrigido.** O Android encerrava o processo com
  `ForegroundServiceDidNotStartInTimeException` (`com.jarvis.nova/.JarvisService`) porque os caminhos
  de parar, pausar e de microfone não autorizado retornavam de `onStartCommand` sem chamar
  `startForeground()`. Agora o serviço se promove no `onCreate` e no topo do `onStartCommand`, e o tipo
  é `microphone` só com RECORD_AUDIO concedida (senão `dataSync`, declarado no manifesto).
- **Núcleo Órbita.** Adaptação do visualizador enviado para o app: esfera de partículas com três anéis,
  núcleo pulsante e paletas por estado, em Canvas 2D — sem Three.js, sem CDN, dentro da CSP. Convive com
  HUD e plasma em Ajustes ▸ Voz, com prévia e troca imediata; pausa com a tela oculta.
- **Memória conectada (estilo Obsidian).** Cofre local com temas (gostos, pesquisas, projetos,
  contextos, rotinas, mensagens), busca, criação por voz ou painel, edição, exclusão com PIN, backup e
  importação, deduplicação e controle de espaço (240 notas / 512 kB, liberar espaço, esvaziar).
- **Humor brasileiro com níveis.** Personalidade, tratamento e exemplos de referência; níveis Discreto,
  Equilibrado e Avançado; humor suspenso em assunto sério e nunca antes da tarefa.
- **Multiplataforma.** `plataforma.js` centraliza detecção, capacidades e chamadas nativas; layout
  adapta celular e computador; no desktop, status do PC e arquivos (listar, ler, criar, apagar para a
  lixeira, abrir pastas) restritos à pasta do usuário.
- **Testes.** `tests/test_v1_16_0.py` roda os módulos de verdade e cobre crash, órbita, memória, humor e
  desktop.

## 1.13.0 — 2026-10-27
O detector de ativação passou a ser nosso, as respostas passaram a ser roteadas e o assistente ganhou olhos.

- **Picovoice removido por completo.** Saíram a dependência `ai.picovoice:porcupine-android`, os imports e o `PorcupineManager` do serviço, o cofre da AccessKey em `JarvisPrefs` (com o AES/GCM que só existia para ela), o campo e o botão da chave na tela, o nome `picovoice` do cofre do desktop e as menções no patch do Gradle e nos workflows. Nada de SDK de palavra de ativação entra no APK — e nenhum áudio sai do aparelho.
- **`JarvisAtivacao.java` (novo): o detector próprio.** Três degraus, todos locais: variantes conhecidas (26 formas medidas em transcrições reais com voz brasileira, incluindo “já vi”, “javis”, “charvis”, “garvis”), distância de edição pequena para tolerar sotaque e vogal trocada, e comparação pelo esqueleto consonantal (“ch”/“sh”/“x” viram “j”, “z” vira “s”, vogais saem — “charvis” e “jarvis” chegam ao mesmo “jrvs”). As formas toleradas só valem na família “jarv-” (J inicial **e** a letra “v”), e é isso que impede “jardim”, “jardineiro” e “jargão” de acordar o assistente. `Hermes.ativacao` roda as mesmas regras no WebView e o teste da versão compara as duas listas, para não divergirem.
- **Latência da ativação.** O detector confere **todas** as hipóteses devolvidas e o resultado **parcial** já vale: o assistente é chamado antes de a frase terminar, em vez de esperar o silêncio. Os reinícios entre sessões caíram (350 ms depois de fala, 700 ms em silêncio), a sessão continua longa (5 s mínimos, 1,6 s de silêncio tolerado) e o reconhecedor no dispositivo é preferido quando existe.
- **Calibragem e porteiro de ruído.** `JarvisPrefs.sensibilidade` (0–100) e `JarvisPrefs.variantes` (palavras extras) são lidos a cada sessão: mudar o slider vale na hora, sem reiniciar o serviço. A sensibilidade vira tolerância (0/1/2 letras), aceitação de parcial, mínimo de caracteres e **piso de voz**; `onRmsChanged` alimenta esse piso e transcrição que aparece com som baixo demais (televisão, conversa ao fundo) é descartada com contagem própria — `JarvisPrefs.rejeitadas`, exibida no diagnóstico.
- **Roteador de motores de IA (`Hermes.planejarIA`).** Cada provedor tem nota por tipo de tarefa (rápida, conversa, raciocínio, pesquisa, visão), ajustada pela latência medida no aparelho (`registrarLatencia`, média móvel 70/30), por falhas recentes e por indisponibilidade (cota/erro → pausa). A ordem devolvida é a fila de tentativas: o primeiro responde, os seguintes são o fallback automático. O roteador também escolhe o **modelo** (modelo forte em raciocínio, modelo que enxerga em visão) e o **tempo-limite** por tarefa. `chamar()` passou a usar essa fila em vez da ordem fixa do arquivo.
- **Visão pela câmera, com balões.** Painel novo (`#painel-visao`): câmera ao vivo no WebView (o Capacitor já trata a permissão de câmera do WebChromeClient, e o manifesto já declara `CAMERA`), captura de **um** quadro em JPEG 1024 px, envio ao provedor que reconhece imagens na ordem do roteador (Gemini → Groq `llama-4-scout` → Mistral `pixtral`) e desenho de **balões** nas caixas normalizadas devolvidas pelo modelo; sem caixa válida, o objeto vira botão em lista. Tocar no balão fala o detalhe (`Hermes.visao.descrever`, com o tom do turno). Fechar o painel — ou mandar o app para segundo plano — desliga a câmera na hora. Por voz: “o que você está vendo”, “analise isso”, “reconheça esse objeto”, “leia isso”.
- **Diagnóstico integrado maior.** Entraram câmera (permissão, dispositivo e caminho de visão), motores de IA (quem tem chave, latência medida de cada um e a última escolha do roteador) e a calibragem da ativação com os descartes por ruído; a fala de resumo do núcleo passou a citar as checagens de verdade.
- **Área de mensagens.** Balão de carregamento “formulando” com três pontos animados (removido na primeira fala, anunciado a leitor de tela), espaçamento e contraste ajustados, `scroll-padding` no fim da lista e rolagem que só acompanha quando você já está no fim. A navegação lateral com um item a mais passou a rolar sem cortar atalho.
- **Personalidade.** O prompt de sistema descreve o humor como “sarcasmo seco, irônico e levemente debochado, sempre educado no fundo”, com limites explícitos (nunca rude, nunca sobre pessoas/aparência/religião/tragédia, nunca duas piadas seguidas, suspenso por completo em assunto sensível) e duas frases próprias novas (`visaoSemObjeto`, `roteadorTroca`), que passam pelo mesmo portão de humor.
- **Versão 1.13.0 (versionCode 10130)**, mesmo pacote e mesma assinatura: instalável por cima da 1.12.0 e atualizável pelo próprio app.

## 1.15.0

- **Núcleo em plasma, opcional.** Ajustes ▸ Voz ganhou “Aparência do núcleo”, com dois estilos: o
  **HUD técnico** de sempre (anéis, marcas e grades do painel) e o **plasma**, um anel de energia
  irregular esverdeado girando devagar em volta de um miolo pequeno — o desenho pedido na imagem de
  referência. A escolha vale na hora, fica salva no aparelho e a abertura (splash) nasce com o
  mesmo estilo, para não piscar entre as telas. No estilo plasma os rótulos técnicos do HUD saem de
  cena e sobra o núcleo com a marca.
- **Animação própria do núcleo, em camadas.** Quatro filamentos giram em velocidades diferentes
  enquanto a forma de cada um se deforma (é isso que dá o contorno irregular, com cara de plasma, e
  não um círculo perfeito), uma névoa e o miolo respiram fora de fase e um ponto central pulsa. O
  conjunto reage ao **nível real do microfone**, pela mesma medida que alimenta as ondas de voz:
  quando você fala, o anel cresce e os filamentos ficam mais vivos; no silêncio ele volta ao
  repouso. Com a tela fora de vista a animação pausa (bateria) e, com `prefers-reduced-motion`, o
  CSS reduz tudo a uma fração de milissegundo.
- **Prévia na própria tela de ajustes.** Ao lado do seletor há uma miniatura que muda junto com a
  escolha, para conferir o estilo antes de sair da configuração.


## 1.14.0

- **Escuta contínua pela transcrição da Groq.** Além do detector próprio, o app pode ouvir com o
  microfone aberto: o áudio é cortado em pedaços de 2,5 s e cada pedaço vai para a transcrição da
  Groq (Whisper); o texto volta e **as mesmas regras de fonética do núcleo** decidem se a palavra de
  ativação foi dita. Um porteiro de ruído medido no microfone descarta trecho sem voz dirigida ao
  aparelho antes de gastar cota. `Hermes.transcricaoGroq.erro` traduz o que a API responde em
  mensagem clara: limite de uso (HTTP 429) espera e tenta de novo, chave recusada (401/403) avisa e
  não insiste, áudio grande demais, serviço fora do ar, falta de rede e permissão de microfone negada
  também têm texto próprio. Limites ditos na própria tela: roda com o app aberto, exige chave,
  consome cota e envia áudio para fora — por isso é opcional e desligado por padrão, e o detector do
  Android continua sendo o caminho de segundo plano, sem chave e sem áudio saindo do aparelho.
- **Variações de pronúncia ampliadas.** A lista de variantes ganhou as formas curtas que o usuário
  dita rápido — “jerves”, “gerves”, “garves”, “jaive”, “jaives”, “jaivi” — e continua idêntica no
  Java (`JarvisAtivacao`) e no JavaScript (`Hermes.ativacao`), com teste comparando as duas.
- **Menu Informações.** Nova tela com bateria, memória, armazenamento, conexão, aparelho, temperatura
  da bateria, clima da cidade configurada e as manchetes do momento (com os links das fontes). Abre
  pelo card da central, pela barra lateral e por voz (“Jarvis, informações”). Cada linha é consulta
  real ao aparelho; o que falhou aparece dito, sem “tudo certo” inventado.
- **Conversa em tela própria e histórico inteiro.** O chat saiu do menu principal, onde o espaço era
  curto e o fim das mensagens ficava cortado: a conversa tem a tela dela, com altura cheia e rolagem
  completa. Junto disso, a área de mensagens deixou de usar clip de pintura e limite de altura em
  `dvh`, e a rolagem ganhou uma segunda passada depois do layout (link e fonte que mudam a altura
  não cortam mais a última fala).
- **Mensagens e falas não se repetem.** `Hermes.eco.unico` é o portão único: a mesma fala e o mesmo
  balão não saem duas vezes em sequência (com registro do descarte). Era o sintoma de dois caminhos
  disparando o mesmo turno — o usuário via a resposta duas vezes e ouvia a fala repetida.
- **Conjunto de animações coeso.** Verificação do sistema (usada no diagnóstico, no menu Informações
  e na abertura), ondas de voz que reagem ao microfone enquanto ele ouve e enquanto o assistente
  fala, entrada animada ao trocar de categoria do painel, destaque do HUD por estado e transições
  entre central e conversa. Tudo com `prefers-reduced-motion` respeitado.

## 1.12.0 — 2026-10-26
O núcleo Hermes Agent entra como motor único de linguagem e decisão, e o assistente ganhou a rotina de abertura do dia.
- **Núcleo Hermes (hermes.js).** Todo turno passa por um só lugar, com as rotas declaradas em ordem: habilidade própria do núcleo → comando resolvido no aparelho → IA. O arquivo não toca no DOM nem conhece o aplicativo: `Hermes.instalar()` recebe falar, ler/gravar preferências, clima, notícias, diagnóstico e o resolvedor de comandos locais. Consequência prática: "bom dia" deixou de gastar uma chamada de IA e resposta local não depende mais da nuvem.
- **Telemetria de rota.** O núcleo conta quantos turnos cada rota resolveu (`Hermes.metricas()`), e isso aparece no diagnóstico integrado e no comando de voz "status do núcleo": dá para ver, com número, quanto é resolvido no aparelho e quanto vai para a IA.
- **Decisão da IA validada.** A resposta do modelo passa por `Hermes.validarDecisao()` antes de virar ação: ação inventada, desconhecida ou indisponível nesta plataforma é descartada (e a fala recebe uma frase honesta do próprio app), em vez de o assistente anunciar algo que não será executado. Argumentos com formato errado viram `{}`.
- **Briefing diário no "bom dia".** Na primeira saudação do dia ele fala a temperatura atual (Open-Meteo, já em cache desde a abertura) **e** as manchetes do momento, com clima e notícias buscados em paralelo; se um dos dois falhar, a fala sai com o que existe e diz o que não conseguiu confirmar. Depois disso, cumprimenta curto. Em modo offline avisa e não consulta nada. Chave `briefing_auto` liga/desliga.
- **Autodiagnóstico por voz.** "Verifique o sistema", "faça um diagnóstico completo" ou "como estão os sistemas" rodam as checagens e respondem falando: núcleo Hermes (versão, turnos e proporção resolvida no aparelho), reconhecimento de voz, síntese (com voz neural quando baixada), IA local, rede/CORS, chaves configuradas e permissão de microfone pelo lado nativo. O resumo falado é montado pelo núcleo (`resumoDiagnostico`), com as pendências e o primeiro detalhe útil. O diagnóstico da escuta em segundo plano continua no seu comando próprio.
- **Abertura com reconhecimento de voz.** O app abre com a animação do núcleo (anéis, barra de progresso e etapas reais). Com perfil de voz cadastrado e a conferência ligada, a animação não termina até reconhecer quem falou: ao confirmar, ela conclui e libera as demais opções do app. Sem perfil — ou com o reconhecimento desabilitado — roda apenas a animação inicial e libera. Ninguém fica preso: há "continuar sem reconhecer", limite de 25 segundos e um comando por voz libera a tela na hora. A conferência da abertura não fala em voz alta (a própria animação explica o que está acontecendo) e continua valendo uma vez por sessão.
- **Fluidez das animações.** As camadas do HUD passam a ser compostas na GPU (`transform`/`will-change`) e as mudanças de estado usam apenas transform/opacity, que não forçam relayout; a tela de abertura e o reconhecimento respeitam `prefers-reduced-motion`.
- **Humor por contexto, no código.** As frases próprias do aplicativo ganharam novas variantes (resposta vazia, saudação curta, fecho do briefing, fecho do núcleo) e continuam passando pelo mesmo portão: humor do slider ≥ 40%, sem pressa e sem assunto sensível. O tom do turno agora é do núcleo (`Hermes.tom`), usado tanto pelo prompt da IA quanto pelas frases do app.
- **Comandos rápidos novos** na central: "Bom dia" e "Diagnóstico".
- Versão 1.12.0 (versionCode 10120), mesmo pacote `com.jarvis.nova` e mesma assinatura de CI: instala por cima da 1.11.0 e é atualizável pelo próprio app.

## 1.11.0 — 2026-10-25
Revisão de fluidez e de comportamento, sem mexer na arquitetura: os plugins nativos, os provedores de IA e os comandos continuam os mesmos.
- **A resposta passa a ser falada antes de terminar de chegar.** O app lê o corpo da resposta em streaming (SSE): assim que o campo `"fala"` fecha no JSON parcial, ele começa a falar enquanto a IA ainda gera o resto. O caminho normal de antes continua existindo como fallback — provedor sem streaming, corpo sem leitor, rede caindo ou resposta vazia voltam para `postChat` com todos os tratamentos de erro de sempre, e nada é pausado por engano; provedor que recusa o formato não é tentado de novo a cada pergunta.
- **Pré-aquecimento que nunca tinha sido ligado.** `aquecer()` (abre a conexão com a API enquanto você ainda fala) existia desde a 1.9 mas não era chamado em lugar nenhum. Agora ele roda na ativação, na transcrição e no comando digitado, junto com o aquecimento mudo do motor de voz do Android — a primeira resposta deixa de pagar DNS, TLS e a inicialização do TTS.
- **O gravador não trava mais o app.** `gravar()` usava um executor async dentro de `new Promise`: se o `AudioContext` ou o `MediaRecorder` falhasse depois de o microfone abrir, o erro se perdia e a promessa ficava pendurada para sempre em "ouvindo". Agora a falha vira `reject`, libera microfone, contexto e gravação, e o app segue.
- **Humor que reage ao contexto, no código.** `tomDoTurno()` classifica cada pergunta como comum, **com pressa** ou **sensível/urgente** (saúde, segurança, emergência). O resultado entra no prompt ("CONTEXTO DO TURNO") e nas frases próprias do app: com pressa a resposta vai direto ao ponto e sem humor; em assunto sensível o humor some mesmo com o slider no máximo — inclusive na piada.
- **Frases próprias com variação.** `FRASES` + `fraseApp()` concentram o texto fixo do aplicativo num ponto só, com rotação para não repetir a mesma frase em chamadas seguidas e escolha entre a variante seca e a com humor conforme a configuração e o contexto.
- **Sessão longa não cresce sem fim.** O histórico guarda no máximo 120 mensagens em memória (o prompt usa as últimas 8) e a lista de vozes do Android é cacheada com janela de reteste, em vez de uma chamada nativa por pedaço falado.
- **Voltar ao app religa a ativação na hora.** Se a escuta deveria estar ligada e o Android a encerrou no fundo, o `visibilitychange` reabre o detector em vez de esperar o próximo alarme do vigia (15 min).
- **Código morto removido.** `JarvisWatchdog.garantir()`, `JarvisService.pararTeste()` e os métodos de plugin `pausarEscuta`, `pararTesteEscuta` e `statusEscuta` não tinham nenhum chamador.
- Versão 1.11.0 (versionCode 10110), mesma assinatura de CI: instala por cima da 1.10.1.

## 1.10.1 — 2026-10-25
Revisão do segundo plano. Nada de funcionalidade nova: são os defeitos que impediam a escuta de continuar viva e o player de rodar sem derrubar o processo.
- **Player de música derrubava o processo em alguns comandos.** "Pausar", "próxima" e "parar" chamavam `startForegroundService()`, mas o serviço tratava o comando sem chamar `startForeground()` — o Android encerra o processo com `ForegroundServiceDidNotStartInTimeException`. Agora toda ação promove o serviço a primeiro plano e, sem player, ele encerra em vez de ficar pendurado.
- **O "tenta de novo em 8 s" do vigia nunca acontecia.** `JarvisWatchdog.agendar()` usava o mesmo `PendingIntent` do alarme periódico, então cada agendamento sobrescrevia o anterior: fechar o app pelos recentes caía no ciclo de 15 minutos. O alarme rápido ganhou request code próprio (`90211`) e `cancelar()` limpa os dois.
- **Escuta presa em "Escuta em espera" ao fechar o app no meio de um comando.** A interface pausa a escuta para gravar o comando; se ela morresse antes de religar (app fechado pelos recentes, WebView morto), o serviço continuava vivo e o vigia não fazia nada, porque só reinicia serviço parado. Agora `onTaskRemoved` retoma a escuta na hora e ainda agenda a recuperação rápida.
- **Falha fatal deixava primeiro plano e notificação para sempre.** Sem escuta e com o app fechado ninguém religava, mas o serviço seguia em primeiro plano. Ele agora sai sozinho depois de dois minutos se ninguém religar.
- **Lembretes não voltavam depois de reiniciar o celular.** `JarvisAlarmScheduler.restaurar()` abortava no Android 12+ sem `SCHEDULE_EXACT_ALARM`, mas `setAlarmClock()` é isento dessa permissão (é tratado como alarme do usuário). A checagem saiu e a restauração volta a acontecer.
- **Interface e serviço discordavam quando o Android recusava o primeiro plano.** O plugin agora desfaz `desejaOuvir` e cancela o vigia quando o serviço não sobe, e o app não desliga mais a ativação por uma falha temporária de primeiro plano — ele avisa e tenta de novo em 20 s.
- **Evento "a escuta parou" com o app fechado** agora também desliga a chave na interface, em vez de abrir o app dizendo "ligado" com o microfone já liberado.
- Versão 1.10.1 (versionCode 10101), mesma assinatura de CI: instala por cima da 1.10.0.

## 1.10.0 — 2026-10-25
- **Personalidade num único ponto.** O tom do assistente passou a viver no objeto `PERSONALIDADE` (app.js): identidade, papel, traços, lealdade, tratamento, conversa, humor e limites. O prompt de sistema da nuvem e o do modelo local são montados a partir dele, então mudar o jeito do J.A.R.V.I.S. é editar um bloco — sem mexer na palavra de ativação, no perfil de voz ou nos comandos. O texto agora diz o que se espera dele: **formal, espirituoso e leal**, com humor seco e respeito formal sem servilismo.
- **A voz agora é conferida em voz alta, e vem ligada.** Com um perfil cadastrado (3 amostras) a conferência já começa ativa; dá para desmarcar. Na ativação, ele **fala** “Analisando sua voz, senhor. Um instante.”, só depois grava os 4 segundos e compara com o perfil salvo; se não reconhecer, recusa com uma frase e volta a esperar “Jarvis”.
- **Menos cobrança para o usuário.** Além do botão de desligar a escuta, a conferência de voz passou a ser exigida **uma vez por sessão** — no primeiro acesso e depois de ligar o celular (o `JarvisBootReceiver` avança o token em `JarvisPrefs`). Quem quiser em toda ativação troca em Ajustes ▸ Voz, no seletor “Quando conferir a voz”.
- **“Ligue para X” liga de verdade.** Antes o app montava `tel:` e caía no discador. Agora `JarvisUtilPlugin.ligar` usa `Intent.ACTION_CALL` com a permissão `CALL_PHONE` (pedida na hora), completando a chamada; se o Android negar ou o aparelho não tiver telefonia, abre o discador e **diz** que a ligação não foi completada, em vez de dar a entender que ligou.
- **“Coloque a música This I Love” começa a tocar.** A ação `tocar_musica` procura o arquivo na biblioteca do aparelho (`MediaStore`, ignorando acentos, pontuação e a ordem das palavras, com tolerância a erro de transcrição) e inicia a reprodução num **serviço em primeiro plano** com notificação, controles de tela bloqueada e `MediaSession` — continua tocando com o app fechado. As ações “pausar/continuar/próxima/anterior” passam a obedecer esse player antes de tentar a sessão de mídia do Android. Se a faixa **não existe no aparelho**, o app abre a busca de um app de streaming e diz com todas as letras que ali é preciso tocar no resultado: nenhum aplicativo de streaming aceita iniciar uma faixa sem conta autenticada, então prometer isso seria mentira.
- **O comando de voz de música deixou de abrir só a busca.** “Toca aquela música”, “coloca a música …” e “põe a faixa …” agora limpam o artigo e o substantivo do pedido (“a música”) e vão para o player local.
- **Economia em segundo plano.** Com o app fora da tela, o reconhecimento do WebView é encerrado e a fala em andamento é cancelada; quem continua escutando é só o serviço nativo, esperando a palavra de ativação. Nada de microfone aberto à toa.
- **Uma exceção não fecha mais o app.** `window.onerror` e `unhandledrejection` viraram um aviso no chat e uma linha no registro (até três avisos, para não virar enxurrada). A IA local, antes de carregar o modelo, confere a memória livre e transforma um `OutOfMemoryError` nativo — que fechava o processo sem explicação — em mensagem com o número de MB que faltam.
- **Permissões novas, todas justificadas:** `CALL_PHONE` (completar a ligação), `READ_MEDIA_AUDIO`/`READ_EXTERNAL_STORAGE` até o Android 12 (achar a música no aparelho) e `FOREGROUND_SERVICE_MEDIA_PLAYBACK` (tocar com o app fechado). O player só lê áudio; nenhum arquivo é enviado para fora.
- Versão 1.10.0 (versionCode 10100), mesmo pacote `com.jarvis.nova` e mesma assinatura de CI: instala por cima da 1.9.0.

## 1.9.0 — 2026-10-24
- **Voz neural no próprio aparelho (offline, sem chave).** O APK passou a embarcar o **sherpa-onnx 1.13.8** (Next-gen Kaldi, Apache-2.0): um AAR de ~50 MB com ONNX Runtime e espeak-ng compilados, baixado no build e conferido por SHA-256 (`baixar_sherpa.py`). Os **modelos de voz não vão dentro do APK** — somariam 200 MB por atualização. Cada voz é baixada uma vez, extraída para o armazenamento privado do app e depois usada sem internet; dá para apagar quando quiser.
- **Três vozes, com número medido e não com promessa.** Rodei as três neste mesmo sherpa-onnx, sintetizando “Boa noite, senhor. Todos os sistemas estão operacionais”:
  - **Cadu** (`vits-piper-pt_BR-cadu-medium`, 67 MB, 22,05 kHz, licença CC0): voz masculina brasileira, frequência fundamental mediana **127 Hz** (a mais grave das brasileiras) e **RTF 0,06** — ou seja, ~17× mais rápida que o tempo real nesta máquina. É a recomendada.
  - **Faber** (`vits-piper-pt_BR-faber-medium`, 67 MB, CC0): timbre mais claro, **155 Hz**, mesmo RTF. Fica como alternativa para quem achar a Cadu grave demais.
  - **Kokoro** (`kokoro-int8-multi-lang-v1_0`, 132 MB, Apache-2.0, 24 kHz): as vozes britânicas masculinas do Kokoro-82M. Medido: `bm_fable` **129 Hz**, `bm_george` **145 Hz**, `bm_lewis` **86 Hz**; **RTF 1,2–1,5** nesta máquina, isto é, mais lento que o tempo real — por isso a interface diz que essa voz é para respostas curtas e que num celular ela demora alguns segundos. É o timbre mais parecido com o do filme, mas **só fala inglês**.
- **O que não deu para fazer com o Kokoro, dito na cara.** `en-gb` **não existe** no espeak-ng empacotado com este modelo: com `lang=en-gb` a síntese volta **vazia** (testado). Com `lang=en` funciona, então o sotaque é americano e o timbre britânico vem do falante. O app usa `en` e explica isso na tela.
- **Tom e cadência ajustáveis.** O slider “Profundidade da voz neural” (0,70–1,10, padrão 0,90) reamostra o áudio gerado: abaixo de 1,00 a fala fica mais grave **e** mais lenta, que é exatamente a cadência arrastada do J.A.R.V.I.S. do cinema. A voz Piper já sai de fábrica com o `length_scale` neutro; o “peso” vem do tom.
- **Download com progresso, cancelamento e limpeza.** Barra com MB baixados/total, aviso de extração, botão de apagar a voz e “Liberar memória” (descarta o modelo da RAM sem apagar o arquivo). Falha de rede apaga o que ficou pela metade para não deixar um modelo corrompido no aparelho.
- **Queda automática para o TTS do Android.** Se o motor não estiver no aparelho, se a voz não estiver baixada ou se a síntese falhar, a resposta sai pela voz do sistema e o registro guarda o motivo. A voz neural nunca é obrigatória: o seletor começa em “Desligada — usar a voz do Android”.
- **Por que o detector de palavra-chave do sherpa-onnx continua desligado.** O único modelo público de KWS do projeto é o `kws-zipformer-gigaspeech` (17 MB), treinado em inglês; a 1.7.0 mediu **1 de 4** acertos em “Jarvis” falado em português e nenhum no limiar padrão. Além disso a palavra precisa ser codificada à mão em tokens BPE (`▁JA R VI S`) e um segundo laço de microfone brigaria com o detector atual. Então ele fica **opcional e fora**, com o motivo escrito na própria aba Voz — em vez de um botão que promete e não entrega.
- **APK maior, e por quê.** As bibliotecas nativas (arm64-v8a + armeabi-v7a) somam ~53 MB. Para não crescer mais, `abiFilters` corta as ABIs de emulador (x86/x86_64), que nenhum aparelho real usa. A assinatura de CI é a mesma: instala por cima da 1.8.0.
- Versão 1.9.0 (versionCode 1900), mesmo pacote `com.jarvis.nova`.

## 1.8.0 — 2026-10-24
- **Por que a palavra de ativação “não detectava” (causa medida, não suposição).** Rodei o Vosk de português com voz masculina brasileira (Piper Faber, 12 frases com “Jarvis” e 8 sem): a frase inteira é transcrita, mas “Jarvis” sai como **“já vi”**, **“aviso”**, **“javis”** ou **“charvis”** — a palavra não existe no vocabulário do transcritor. O detector grátis do Android usa esse mesmo tipo de transcritor, então ele abria o microfone, não achava a palavra e fechava. O laço não estava “quebrado”; o motor é que era surdo ao nome.
- **Detector grátis mais tolerante.** Agora pede **5 hipóteses** ao Android e confere **todas** (a palavra costuma aparecer numa delas), aceita mais variantes fonéticas (`javis`, `jarvy`, `jarves`, `charves`, `jar vis`…) e usa **sessões de até 15 s** com mais silêncio tolerado. Isso também acaba com o “pisca-pisca” do ícone de microfone, que antes abria e fechava a cada 200 ms.
- **Fim do religa-e-falha.** Quando a escuta falhava de forma fatal (idioma offline ausente, permissão negada, rede), o vigia continuava religando a cada 15 minutos para falhar de novo — microfone ligando e desligando sem nunca responder. Agora a falha desliga a preferência e cancela o vigia; só você religa.
- **Botão “Desligar escuta em segundo plano”** em Ajustes ▸ Voz, além do toggle do topo e do botão da notificação (agora “Desligar escuta”). Ele encerra o serviço, solta o microfone e cancela o vigia — nada volta sozinho. “Pausar” continua sendo a pausa momentânea.
- **A voz salva não muda mais sozinha.** A escolha era recalculada a cada abertura do app e podia trocar quando o motor de voz mudava. Agora é fixada; só é substituída se a voz realmente não estiver mais instalada, com aviso no registro. Se você escolher uma voz de outro idioma, o texto é falado nesse idioma em vez de misturar voz e idioma.
- **Perfil “Jarvis completo”** (tom 0,55 e velocidade 0,88) e busca de voz masculina ampliada (nomes brasileiros e britânicos, além de `pt_BR-faber`, `pt_BR-cadu` e `pt_BR-jeff`). A aba Voz explica como instalar uma voz masculina brasileira offline via Piper/SherpaTTS — é o caminho honesto para um timbre mais próximo do filme, porque o app não inventa um timbre que o motor do aparelho não tenha.
- **IA mais conversadora e com mais humor.** O prompt ganhou regras explícitas de fio da conversa, pergunta de esclarecimento quando o pedido é ambíguo, explicação causa/efeito, pesquisa com fontes primárias e o que não foi confirmado, e opinião própria. O humor seco/irônico entra a partir de 40% e fica mais afiado em 70%+. “Respostas curtas” deixou de vir ligado por padrão (era o que deixava tudo em 1 frase e sem personalidade).
- **Substitutos do Picovoice pesquisados e não embarcados, com motivo.** `sherpa-onnx`: o runtime Android tem KWS, mas **não existe modelo oficial de português** (só chinês, inglês e zh-en) — testado antes, erra a pronúncia brasileira. `openWakeWord`: treinado em inglês e os pesos prontos são **CC BY-NC-SA** (não comercial). `Voicute`: modelo “Jarvis” em inglês, download de modelo customizado é pago. `DaVoice`: modelo `.dm` licenciado pelo fornecedor, preço não público. `Rhino`/`Cheetah`: são intent/STT, não wake word, e também pedem AccessKey. Sem modelo pt-BR livre e confiável, embarcar 50 MB de engine que erra a palavra seria pior que dizer isso com clareza.
- Versão 1.8.0 (versionCode 1800), mesmo pacote `com.jarvis.nova` e mesma assinatura de CI: instala por cima da 1.7.2.

## 1.7.2 — 2026-10-23
- **“Baixar e instalar” consertado.** O erro `Failed to find configured root that contains /data/data/com.jarvis.nova/files/updates/jarvis-update.apk` vinha de **dois** `FileProvider` com a mesma authority: o template do Capacitor já declara um apontando para `@xml/file_paths` (sem `files/`), e o patch adicionava outro. O Android ficava com o do template e recusava o APK baixado. `patch_manifest.py` agora remove qualquer `FileProvider` existente e deixa **um só**, apontando para `@xml/jarvis_paths` (`files-path updates/`), com teste de regressão em `tests/test_fileprovider.py`.
- Quem está na 1.5.1 precisa instalar esta versão uma vez pelo release (o botão interno ainda está quebrado nessa versão); da 1.7.2 em diante a atualização pelo app funciona.
- Versão 1.7.2 (versionCode 1702).

## 1.7.1 — 2026-10-23
- **Assinatura de release agora é fixa de verdade.** O workflow copiava `ci/debug.keystore` para `~/.android/debug.keystore`, mas o Gradle não usava esse arquivo em todos os casos: cada build de CI gerava uma chave de debug nova e as releases 1.6.0 (`40f8280e…`) e 1.7.0 (`b45d3f43…`) saíram com assinaturas diferentes entre si — o Android recusaria a atualização por cima. `patch_gradle.py` passou a declarar `signingConfigs.debug` apontando para `ci/debug.keystore` com as credenciais do keystore, e um teste garante que isso não se perca. Verificado com `HOME` limpo, sem `~/.android/debug.keystore`: o APK sai com o certificado `04e04712…`, o mesmo do app já instalado.
- Versão 1.7.1 (versionCode 1701). Nada de comportamento mudou em relação à 1.7.0.

## 1.7.0 — 2026-10-23
- **Motor da palavra de ativação escolhível** em Ajustes ▸ Voz: `Automático` (Porcupine quando há AccessKey, senão Android), `Android (grátis)` e `Porcupine`. A escolha fica em `JarvisPrefs`, sobrevive ao reinício e o serviço a respeita; se o Porcupine estiver selecionado sem chave, o app avisa em vez de cair calado no outro detector. Trocar o motor com a escuta ligada reinicia o detector na hora.
- **Sherpa-ONNX avaliado e descartado com medição, não por opinião.** O modelo oficial `sherpa-onnx-kws-zipformer-gigaspeech-3.3M` (Apache 2.0, int8 ≈ 5,4 MB, AAR de 50 MB) foi executado aqui: reconhece “Jarvis”/“Hey Jarvis” em inglês, mas em português acertou 1 de 4 frases com limiar 0,10 e 0 de 4 no limiar padrão (0,25) — mesmo com voz masculina brasileira. O `hey_jarvis` do openWakeWord é treinado em inglês e o modelo é **CC BY-NC-SA** (não comercial). Por isso a 1.7.0 não embute 50 MB de engine que erraria a sua pronúncia: o motor gratuito continua sendo o reconhecedor do Android, agora selecionável e diagnosticável.
- **Voz estilo filme.** Perfis prontos em Ajustes ▸ Voz — `JARVIS do filme` (tom 0,60 e velocidade 0,90), `Ultra grave` (0,50/0,85) e `Padrão` — que ajustam tom e cadência de uma vez, sem travar o ajuste fino dos sliders. A busca por voz masculina ganhou nomes britânicos e brasileiros (Arthur, George, James, Joaquim, Duarte…).
- **Sinal do HUD:** duas notas curtas antes de cada resposta falada, opcional (desligado por padrão). É gerado por WebAudio, sem arquivo de áudio, e nunca impede a fala.
- **Comandos de voz:** “voz do filme”, “voz ultra grave”, “voz normal”, “liga/desliga o sinal do HUD”.
- **Mídia pelo player de verdade.** `controleMidia` passou a usar a sessão de mídia do Android (`MediaSessionManager`), que funciona com Spotify e YouTube Music; o envio de teclas virou fallback para quem não deu acesso às notificações. Antes só existiam as teclas, que o Android moderno ignora na maioria dos aparelhos. Novo `midiaAtual` responde app, faixa e artista.
- **Spotify:** novo `tocarNoSpotify` abre a busca (`spotify:search:`), as curtidas (`spotify:collection`) ou o player, com fallback para o player web. Comandos: “toca Evidências”, “toca Bohemian Rhapsody no Spotify”, “abre minhas curtidas”, “o que está tocando”, além de pausar/continuar/próxima/anterior. O app diz com clareza que o Spotify não aceita iniciar a faixa sozinho — o toque no resultado é seu.
- Versão 1.7.0 (versionCode 1700), mesmo pacote `com.jarvis.nova` e mesma assinatura de CI: instala por cima da 1.6.0.

## 1.6.0 — 2026-10-22
- **Escuta que sobrevive ao app fechado e ao reinício.** O estado desejado saiu do `localStorage` e foi para `JarvisPrefs` (armazenamento privado), com a AccessKey do Porcupine cifrada em AES/GCM no Android Keystore. O serviço voltou a ser `START_STICKY`: ao ser reiniciado sem comando, lê o estado e retoma com o mesmo detector. Se o Keystore for invalidado, a chave é descartada em vez de cair para texto puro.
- **Vigia de recuperação (`JarvisWatchdog`).** Alarme inexato (`setAndAllowWhileIdle`) a cada 15 minutos reinicia o serviço quando o fabricante o encerra; o alarme concede a isenção que o Android 12+ exige para subir um serviço de microfone a partir do fundo. Também é agendado em `onTaskRemoved`, na falha do serviço e ~20 s após o boot (o Android 14+ bloqueia microfone direto do BOOT_COMPLETED).
- **Auto-rearme de 9 s** quando o Android bloqueia a abertura da tela na ativação, para a escuta não ficar muda até o próximo alarme — respeitando a pausa pedida pela interface.
- **Notificação acionável:** botões “Ouvir agora” (abre o app e começa a ouvir, mesmo com o processo morto, via `JarvisOuvirReceiver`) e “Parar”.
- **Diagnóstico do segundo plano** em Ajustes ▸ Voz: microfone, notificações, isenção de bateria, sobreposição, acesso às notificações, serviço/detector, última ativação, último erro e dica do fabricante — cada linha com o botão que resolve. Comandos: “Jarvis, diagnóstico do segundo plano” e “por que a escuta parou”.
- **Teste da palavra de ativação (20 s)** que conta acertos sem abrir o app, com resumo de calibração e falsos positivos.
- **Atalho de início automático por fabricante** (Xiaomi, Samsung, Motorola, Huawei, Oppo/Realme/OnePlus, Vivo, Asus), com fallback para as informações do app.
- **Lembretes de tarefas:** prazo agenda aviso às 09:00 do dia pelo agendador persistente; concluir ou excluir cancela.
- **Removido o checkbox “Serviço em segundo plano”**, que podia parar o serviço com a escuta ligada — uma das causas de a ativação morrer em silêncio.
- Versão 1.6.0 (versionCode 1600), mesmo pacote e mesma assinatura de CI da 1.5.1.

## 1.5.0 — 2026-10-21
- Código-fonte movido para a raiz do repositório (fim do ZIP obrigatório) e removidos relatórios/checklists/auditorias obsoletos, `__pycache__` e LEIA-MEs duplicados. O workflow continua compatível com `JARVIS-NOVA-*-fonte.zip`.
- **Palavra de ativação sem Picovoice:** detector livre no `JarvisBackgroundPlugin` — sessões curtas do `SpeechRecognizer` do Android (preferindo o reconhecimento no dispositivo do Android 12+, offline) com backoff progressivo e pausa durante música; Porcupine continua sendo o detector preferido quando há AccessKey. A interface deixa de exigir AccessKey para escutar e informa qual detector está ativo.
- **Reconhecimento do dono:** após a ativação, o perfil acústico (3 amostras) é comparado com quem falou; sem correspondência ele recusa com humor e volta a esperar “Jarvis”. Controle em Ajustes ▸ Voz (experimental, não é autenticação).
- **Novas ações:** lanterna (permissão de câmera), brilho (Modificar configurações), painel de notificações/quick settings com fallback honesto, volume por stream e percentual, e-mail pelo app do aparelho, fechar app pela tela de detalhes, versão instalada e atualização; novos apps Configurações/Galeria/Play/Relógio com fallback por fabricante; comandos rápidos correspondentes.
- **Atualizador (Atualizador + ApkProvider + release no GitHub):** plugin `JarvisUpdate` consulta o release mais novo, baixa o APK para `files/updates/`, verifica SHA-256 quando o GitHub informa o digesto e instala via FileProvider com `REQUEST_INSTALL_PACKAGES`; aba “Atualização” na interface; workflow `release-apk.yml` publica o APK por tag `v*`; assinatura de CI fixa em `ci/debug.keystore` para manter a atualização por cima viável.
- **Cérebro local básico:** sem chave e sem modelo `.task`, hora/data/contas/versão/comandos ainda respondem (chip “IA: local básica”) nos três fallbacks (sem chave, APIs falhando e modo offline).
- **Humor:** piadas próprias por comando, saudação variada conforme o nível de humor e bordões discretos, suspensos em assuntos sensíveis.
- **Interface:** central de comando lateral (telas largas), dashboard com medidores de bateria/RAM/armazenamento, tira de comandos rápidos no celular, marca central e varredura no HUD, acabamento sci-fi (cantos acesos e scanline sutil).
- Testes: suíte ampliada com `tests/test_novos_recursos.py` (34 verificações); versão 1.5.0/versionCode 1500 em `VERSAO.json`, `package.json` e workflows. Compilação Android e testes físicos das funções novas permanecem pendentes de validação.

## 1.5.0 — HUD refinado — 2026-10-21
- Núcleo central no estilo reator: centro escuro com aro aceso, coroa pontilhada, anel interno girando em sentido inverso e marca “JARVIS” legível sobre o miolo.
- Grade radial de 30 setores, eixos cardinais com arco de canto e anel duplo de marcas (finas + quatro marcas fortes).
- Satélites luminosos orbitando em duas velocidades opostas, mantendo a varredura de arco na borda.
- Telemetria curta em volta do anel (AUDIO / LINK / SYS / CORE) e subtítulo de versão dentro do núcleo; escondidas em telas estreitas ou baixas.
- Cores continuam reagindo ao estado (ouvindo/processando/falando) via `--rgb`, e todas as animações novas respeitam `prefers-reduced-motion`.

## 1.5.0 — revisão de correções — 2026-10-21
- Detector livre agora pausa **durante chamadas telefônicas e VoIP** (antes só a mídia pausava), devolvendo o microfone ao usuário e retomando a escuta sozinho quando a chamada termina.
- Instalador do atualizador deixa de recusar instalação por engano em Android 11+: `resolveActivity` retornava nulo sem `<queries>`; foi adicionada a visibilidade da intent `application/vnd.android.package-archive` e o código passa a tratar somente `ActivityNotFoundException`.
- Corrigido “deste origem” → “desta origem” na mensagem de permissão de instalação.
- `JarvisService` não lança mais NPE quando o pacote não expõe intent de lançamento.
- Pedido de notificação só é feito com Activity disponível (evita crash ao iniciar em segundo plano).
- Fala de “verificar atualização” mostra o tamanho do APK em MB (antes exibia um `build ?` sem sentido).
- Interface explica que o detector livre mantém o microfone em uso e o indicador verde do Android visível, e que chamadas têm prioridade.

## 1.2.7 — auditoria final pré-repositório — 2026-10-16
- Corrigido escape do comando `find -exec` no workflow, que poderia interromper a extração da fonte no GitHub Actions.
- Ajustados os rótulos visuais para “Hey Jarvis”, correspondentes ao modelo openWakeWord configurado.
- O salvamento de novas chaves no Android agora falha de forma explícita se o cofre nativo não estiver disponível, em vez de gravar silenciosamente em texto puro.
- Chaves legadas em texto puro no Android são migradas para o cofre quando possível; se a migração falhar, a cópia insegura é removida e o usuário é avisado.
- Tornado idempotente o patch de versão Android e adicionados testes de prontidão de release.
- Build debug real concluído com sucesso no GitHub Actions em 2026-10-16; testes físicos continuam pendentes.

## 1.2.5 — 16/10/2026
- Corrigidas definições duplicadas de métodos Java no plugin nativo de ativação por voz.
- Validador agora procura assinaturas Java duplicadas.
- Workflow e metadados atualizados para versionCode 1205.
- Build Android e testes físicos continuam pendentes.

## 1.2.3 — 2026-10-15 (fonte em revisão; sem APK)

- Habilitada como opção manual a ativação experimental pela palavra “Jarvis”, usando o `SpeechRecognizer` do Android e podendo reconhecer a palavra seguida do comando.
- O modo permanece desligado por padrão e a interface explica que não é detector dedicado de baixo consumo.
- O serviço em primeiro plano só é iniciado para a escuta experimental quando a preferência de segundo plano está ativa; alarmes/lembretes continuam independentes.
- Removido o `PARTIAL_WAKE_LOCK` incondicional de até 12 horas, reduzindo consumo desnecessário quando a escuta não está ativa.
- Ajustados os textos da notificação, a declaração de tipo do serviço e a documentação para não sugerir reprodução de mídia nem eficiência de bateria não medida.
- Pendente: detector local dedicado (ex.: engine compatível/licença validada), execução robusta com processo encerrado/tela bloqueada, testes em dispositivos reais, bateria e conflito com música.

# Changelog

## 1.5.1 — 2026-10-22

- **Segundo plano real:** a detecção da palavra “Jarvis” foi movida do plugin (que morria junto da
  Activity) para o `JarvisService`, com notificação de estado, ponte `JarvisWakeBus`, parada
  explicada por falha e tentativa de reabrir o app quando o nome é chamado.
- **Atualizador:** `/releases/latest` com 404 deixou de ser tratado como erro de conexão; há busca
  na lista de releases, mensagens por código HTTP (401/403/404) e botão “Ver releases no navegador”.
- **Reconhecimento de voz:** `EXTRA_PREFER_OFFLINE` só é usado no modo local; troca automática entre
  reconhecedor local e de rede (códigos 12/13/14, sem rede) e mensagens específicas. Sem chave de
  transcrição, o Android é usado direto, sem gravar duas vezes. O detector livre para com explicação
  depois de falhas seguidas, em vez de repetir em silêncio.
- **Perfil acústico:** vetor de 6 características calculado apenas sobre quadros com fala, DFT
  corrigida (bins pares não são mais ignorados) e comparação por distância normalizada. Silêncio e
  ruído são recusados; a exigência de voz passou a vir desligada (limiar 60%).
- **Medidor de áudio:** a barra passou a usar escala em decibéis; antes `rms * 6` saturava em
  100% com qualquer som acima de 0,17, então o medidor não distinguia voz de ruído.
- **Ajustes:** botões “Impedir suspensão pela bateria” e “Permitir abrir na tela”; permissão
  `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` no manifesto.
- Versão 1.5.1 (versionCode 1501), mesmo pacote e mesma assinatura de CI da 1.5.0.

## 1.2.2 — 2026-10-15
- Adicionada importação explícita e consentida de contatos do Android para a lista local.
- A permissão READ_CONTACTS é solicitada apenas ao tocar em “Importar contatos do Android”.
- Importação limitada a 500 entradas por execução; números e nomes não são enviados automaticamente ao provedor de IA.
- Abertura do WhatsApp já existente via atalho nativo; mensagens continuam exigindo revisão/envio manual.
- Palavra de ativação dedicada de baixo consumo continua pendente; o SpeechRecognizer contínuo não é apresentado como detector equivalente ao “Ok Google”.


## 1.2.1 — 2026-10-15 (fonte em desenvolvimento; sem APK validado)

- Contatos: normaliza emojis, pontuação, acentos e letras repetidas em nomes ditados (ex.: “Biaa🩵🩵” pode corresponder a “Bia”). Correspondência por prefixo só é aceita quando há um único resultado; em casos ambíguos, não escolhe um contato automaticamente.
- Personalidade: instruções mais consistentes para competência, humor seco e ironia leve inspirados no arquétipo de assistente tecnológico; evita imitar falas de filmes e reduz humor em situações sensíveis.
- Bateria/rede: removidas chamadas extras de pré-aquecimento à API que ocorriam na inicialização e antes de iniciar a escuta.
- Privacidade/bateria: ativação experimental por fala desligada por padrão. O mecanismo atual continua baseado em `SpeechRecognizer` e não satisfaz o requisito de um detector dedicado de baixo consumo semelhante ao “Ok Google”.
- PENDENTE: integrar detector local de palavra-chave com modelo/licença verificados, áudio de baixa potência quando suportado, ciclo de vida Android e testes físicos. Não declarar essa função concluída nem gerar release até validar.
- Voz, calibração de microfone, chamadas, SMS/WhatsApp, notificações, alarmes, temporizadores, tarefas, rotinas, provedores de IA e diagnóstico já possuem partes implementadas na base 1.2.0; precisam de testes de regressão e validação por aparelho antes de serem considerados totalmente confiáveis.

## 1.2.0 — 2026-10-15 (patch de escuta; requer compilação e teste físico)

- Adicionada opção “Priorizar música e vídeos”: quando ativada, a escuta experimental da palavra “Jarvis” é suspensa enquanto o Android reporta reprodução de mídia e retomada quando ela termina. Durante a reprodução, o usuário deve tocar no microfone para dar um comando.
- Corrigido o agendamento de reinício da escuta para usar uma única tarefa pendente, evitando acumular reinícios concorrentes.
- Limitação conhecida: isto é uma proteção intermediária, não o comportamento completo do “Ok Google”. A detecção por palavra ainda usa `SpeechRecognizer`; para ativação por voz enquanto a música toca sem disputa de áudio, falta integrar um detector local de palavra-chave dedicado e validá-lo em aparelhos reais.
- O APK não foi recompilado nem testado em aparelho físico nesta alteração.

- Revalidação estática completa do pacote-fonte; testes automatizados e sintaxe JavaScript aprovados.
- Corrigida a inicialização da voz TTS no listener de notificações, que impedia o anúncio de chamadas.
- Adicionada verificação e solicitação de acesso especial para alarmes exatos no Android 12 ou posterior.
- A restauração de alarmes preserva lembretes válidos quando o sistema bloqueia temporariamente o agendamento e tenta restaurá-los novamente ao abrir o app.
- Adicionado `.gitignore` para excluir dependências locais, builds e cache Python do controle de versão.
- APK não foi compilado nem testado em aparelho físico neste ambiente.

## 1.1.0 — 2026-10-14 (código-fonte; APK depende de compilação/teste)

- Mantém Groq como prioridade e as opções de chave Gemini, Cerebras e Mistral existentes, com fallback já presente no projeto.
- Adiciona modo offline que bloqueia chamadas de IA e testes de rede; comandos locais continuam disponíveis.
- Usa reconhecimento de voz nativo em modo estritamente local quando o Android oferece esse recurso. Palavra de ativação offline exige reconhecimento on-device; se indisponível, a função não deve recorrer silenciosamente à rede.
- Adiciona comandos locais para pausar/retomar mídia, faixa seguinte/anterior, volume, status de bateria/conexão, sair para a tela inicial e reabrir aplicativos conhecidos.
- Adiciona composição de SMS com texto preparado; o usuário revisa e toca em enviar. Mensagens de WhatsApp continuam abrindo com texto preparado, sem envio silencioso.
- Adiciona leitura de até dez resumos de notificações recentes após autorização explícita do Android e tentativa de resposta rápida à última notificação que exponha RemoteInput.
- Adiciona anúncio opcional de chamadas apenas quando o Android classifica a notificação como chamada e o usuário ativa a opção.
- Adiciona abertura da agenda e criação de evento por meio do editor de calendário do Android, para revisão e salvamento pelo usuário.
- Mantém alarmes e lembretes persistentes, rotinas, memória configurável, diagnóstico e modo de conversa ampliada.
- Ações sensíveis continuam sujeitas ao modo seguro e à confirmação. O modo seguro pode bloquear ligações e mensagens até ser desligado em Ajustes; a confirmação permanece obrigatória.
- O encerramento forçado de outros apps não é oferecido: o comando de saída volta à tela inicial e o comando de retorno tenta reabrir o app conhecido.

### Limitações conhecidas a testar no aparelho

- A disponibilidade de reconhecimento local em português varia conforme versão do Android, serviço de voz e pacotes instalados.
- Leitura de notificações exige ativação manual do acesso especial. O conteúdo lido é apenas o que aparece na notificação, não o histórico completo de conversas.
- Resposta por voz só funciona se a notificação ativa fornecer ação de resposta rápida compatível.
- Anúncio de chamada depende de o aplicativo de telefone emitir notificação categorizada como chamada; fabricantes podem variar.
- Controles de mídia dependem do aplicativo de reprodução.
- O evento de calendário é aberto para revisão e precisa ser salvo pelo usuário.
- O Android pode impedir o reinício automático de serviço com microfone após reinicialização; alarmes são restaurados, mas o usuário pode precisar abrir o J.A.R.V.I.S. novamente para reativar escuta.
- Ainda não há validação física de chamadas, notificações, mídia, voz offline ou build Android nesta etapa.


## 1.2.4 — 16/10/2026
- Substituída a detecção contínua por `SpeechRecognizer` por um detector local dedicado Porcupine 4.0.2 para a palavra integrada JARVIS.
- O reconhecimento completo começa somente depois da palavra de ativação; o fluxo orienta o usuário a aguardar o bipe antes de falar o comando.
- Adicionado campo para AccessKey Picovoice com armazenamento no cofre nativo do Android quando disponível e ação para apagar a chave.
- Pausa opcional do detector durante música/vídeo para reduzir conflito de áudio.
- Refinada a personalidade: cortesia impecável, calma, humor seco e sarcasmo sutil e ocasional, sem reproduzir diálogos dos filmes.
- Incluída dependência nativa Porcupine no workflow de build e verificações estáticas específicas.
- Pendente: compilação Gradle no CI, validação com AccessKey, testes em aparelho Android e medição de bateria.


## 1.2.6 — evolução baseada na fonte 1.2.5

- Detector local openWakeWord sem AccessKey, com modelo “Hey Jarvis” (inglês); precisa de teste físico e verificação da licença do modelo antes de distribuição comercial.
- Mini-interface compacta de ativação ao detectar a palavra de ativação.
- Aba “Celular” com bateria, temperatura reportada pela bateria, armazenamento, RAM, conectividade, dados do aparelho e atalhos para configurações do Android.
- Avisos básicos quando armazenamento/bateria estão baixos ou a temperatura reportada está elevada.
- Links oficiais para cadastro de chaves de IA e avisos de cotas/limites.
- Mantidos os limites de segurança do Android: mensagens e chamadas não são enviadas silenciosamente e controle irrestrito de outros apps não é prometido.
- Build Gradle e validação em aparelho ainda pendentes.


## 1.2.7 — personalidade configurável e fluxo WhatsApp
- Corrigida a resposta falada do status do aparelho para não anunciar “Bateria: -1%” quando a leitura não está disponível.

- Adicionados controles de intensidade de humor e estilo de resposta (equilibrado, formal, amigável ou técnico).
- Preferências de personalidade são salvas localmente e usadas na instrução de sistema da IA.
- Adicionado comando para abrir a conversa do WhatsApp com um contato cadastrado.
- Comandos que mencionam chamada de voz/vídeo pelo WhatsApp abrem a conversa e explicam que o usuário precisa confirmar e tocar no controle de chamada dentro do WhatsApp; não há chamada silenciosa.
- Atualizados versão, validador e workflow de compilação para 1.2.7.
- Build debug confirmado como concluído com sucesso no GitHub Actions em 2026-10-16.
- Limitações mantidas explicitamente: “Hey Jarvis” em inglês; não há controle universal de qualquer app nem leitura automática do app em primeiro plano sem permissão especial. Testes físicos continuam pendentes.


## Ajuste de preparação do APK (1.2.7)

- Definida API mínima Android 26 no patch Gradle, necessária para openWakeWord Android.
- Adicionado teste automatizado de idempotência para dependência, JitPack e API mínima.
- Build debug confirmado como compilado com sucesso no GitHub Actions; a validação física continua pendente.

## Revisão incremental pós-1.2.7 — status rápido e Picovoice
- Adicionado atalho clicável “Status do celular” na tela principal para abrir diretamente o painel de estado.
- Painel de status agora separa a conexão ativa, Wi-Fi e dados móveis, além de bateria, temperatura da bateria, armazenamento com alertas, RAM, modelo/Android e último app iniciado pelo próprio JARVIS.
- Adicionado campo de AccessKey Picovoice com link oficial, instruções e opção para apagar; no Android, a chave é guardada pelo mesmo cofre nativo.
- Importante: guardar a AccessKey não ativa Picovoice. O detector desta versão continua sendo openWakeWord (“Hey Jarvis”); integração nativa Porcupine, modelo de wake word e testes em dispositivo são trabalhos separados.
- Testes estáticos `npm run test:all` aprovados após as mudanças. O APK existente não contém estas alterações; é necessária uma nova execução do GitHub Actions.


## 1.2.9 — integração de wake word e inteligência comportamental

- Integra SDK Porcupine Android 4.0.2 e usa a palavra integrada “Jarvis” quando há AccessKey.
- Mantém openWakeWord “Hey Jarvis” como fallback sem AccessKey.
- O estado visual e a orientação falada refletem qual detector está selecionado.
- Personalidade/humor têm prévia e orientação explícita para salvar as preferências.
- Build Android e testes de microfone/AccessKey ainda precisam ser confirmados no GitHub Actions e em aparelho físico.


## 1.3.0 — Base de segurança e configurações
- Desktop Electron: migração de chaves de API e Picovoice para o `safeStorage` do sistema operacional, com arquivo cifrado no diretório privado do aplicativo.
- Falha fechada se o cofre do sistema não estiver disponível; o app não grava novas chaves em texto puro no navegador comum.
- Migração de chaves legadas em texto puro: tenta protegê-las e remove a cópia antiga; se a proteção falhar, remove a cópia insegura e pede recadastro.
- Interface de AccessKey Picovoice esclarece que a chave é salva ao sair do campo, separadamente do botão geral de configurações.
- Adicionados testes estáticos para as regras de armazenamento de segredos.
- Ainda pendente: integração real de inferência de modelo de linguagem local no Android, build Android desta versão e validação em dispositivo físico.


## 1.3.1 — IA local Android experimental
- Adicionada integração nativa experimental com MediaPipe LLM Inference para gerar texto no próprio aparelho a partir de um modelo `.task` compatível importado pelo usuário.
- Adicionada tela de importação, teste e exclusão do modelo local. O modelo fica no armazenamento privado do aplicativo e não é incluído no APK.
- Adicionado fallback local quando nenhuma API está configurada ou quando os provedores configurados falham; o modo offline tenta o modelo local e mantém comandos locais como prioridade.
- A inferência local não recebe chaves de API. O runtime MediaPipe usado nesta etapa está em manutenção; avaliar migração para LiteRT-LM após prova de conceito e build real.
- Build Android e teste em aparelho ainda pendentes.

## 1.4.2 — 2026-10-20
- Adicionado perfil acústico experimental local, com captura iniciada pelo usuário, comparação indicativa e exclusão do vetor salvo.
- Melhorada a troca de modelo MediaPipe com arquivo temporário e tentativa de rollback.
- Workflow agora registra checksum e metadados de compilação no artefato.
- Criados auditoria técnica e checklist específico para validação no POCO X7.
- Limitações mantidas explícitas: Porcupine exige AccessKey; IA local depende de modelo .task compatível; perfil acústico não é autenticação biométrica; APK e dispositivo físico ainda precisam ser validados.


## 1.46.0 — desenvolvimento
- Adicionado OpenRouter como provedor de reserva com DeepSeek como modelo inicial, mantendo Groq como prioridade e chave separada no cofre seguro Android/Windows.
- Adicionado motor KWS acústico sherpa-onnx ao serviço Android: AudioRecord, PCM 16 kHz mono, inferência CPU e sem fallback de rede antes da palavra-chave.
- Incluídos preparação do modelo GigaSpeech e geração de palavras-chave no pipeline de APK/CI.
- Interface de voz atualizada para informar limiar KWS, palavras adicionais e limitação do modelo inglês.
- Removido o contador de descarte por ruído que não era produzido pelo novo motor.
- Corrigida a documentação do formato interno Jarvis CAD versus CADeSIMU nativo.
- **Ainda pendente:** CI executado, compilação e instalação de APK, teste KWS com pronúncia PT-BR, testes de segundo plano/HyperOS, Flutter, segurança AND/OR, CADeSIMU nativo e paridade Windows. Não é release estável.

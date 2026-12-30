# Roteiro de propostas do usuário — J.A.R.V.I.S. Nova 4.4.1

**Base analisada:** repositório `erossilva-byte/JARVIS-0.3.1`, versão postada no Release: **4.4.1** (tag `v4.4.1`, APK `jarvis-nova-4.4.1-arm64.apk`). Clone local em `/workspace/chats/f5745b94ddf266ad8778b84a/repo`, HEAD `b6f2dce`.
**Origem:** solicitação direta do usuário (propostas no início da conversa).
**Idioma:** português. **Nada foi commitado nem enviado.**
**Revisão:** 28/12/2026 — conferido contra o código. Correções aplicadas: contagens, causa do bloqueio no web, arquivos que já existem (visão com balões, acessibilidade, overlay, treinos em `cultura`), nomes de testes e fases simplificadas.
**Decisões do usuário (29/12/2026):** ver seção 2.8. **Adição de 30/12/2026:** Área de Chat integrada e modos do JARVIS (Personal, Estudo, ENEM, Investimento) na seção 11.

---

## 1. Resumo executivo

O JARVIS Nova 4.4.1 já é um produto maduro: 90 arquivos `.js` na raiz, 214 arquivos Dart em `lib/core` e 153 em `lib/services`, 175 casos no `tests/test_dart_core.py`, suíte Python/Node verde. (O número de 976 testes Flutter vem do levantamento anterior e não foi reconferido nesta revisão.) As propostas do usuário tocam em 7 áreas. Quatro já têm base no código (palma, estudo com treinos em `cultura`, visão com balões e câmera, automação de tela e overlay). São novas de fato: detecção em tempo real (rosto/objetos), gestos de mão, cursor de mão e o fluxo específico de academia. O bloqueio de senhas existe e o problema foi confirmado no código.

**Resposta curta ao que é possível agora:**

1. **Corrigir o bloqueio de senhas (timeout de 5 minutos):** possível em código, precisa de investigação do temporizador e do armazenamento do último acesso. É a tarefa de menor risco.
2. **Palma para ativar o JARVIS:** o detector puro já existe (`palma_voz.dart`, `escuta_voz.js`). Falta ligar ao microfone em espera e validar em aparelho. Possível em código puro; validação em aparelho é necessária.
3. **Chat com câmera + detecção de usuário/objetos + balões:** parcialmente possível. A visão por foto já existe (`visao.js`, `visao_contexto.js`) e já mostra balões sobre a imagem, inclusive no Flutter (`visao_page.dart`). O que falta é o fluxo de conversa por voz e a exibição contínua. Detecção em tempo real de rosto/objetos exige um modelo (MediaPipe ou similar) que não está no projeto. O overlay sobre outros apps já existe (núcleo flutuante/HUD com `SYSTEM_ALERT_WINDOW`).
4. **Gestos de mão (pinça, direita/esquerda, dois toques):** não existe no projeto. Exige MediaPipe Hands (ou similar) rodando em tempo real. É possível em pesquisa, mas depende de runtime nativo/JS que não está instalado. Custo de bateria e desempenho alto.
5. **Mexer no celular com as mãos (cursor de mão):** depende dos gestos de mão (item 4) mais um cursor e toque por coordenada. O serviço de acessibilidade (`JarvisAcessibilidade.java`) e o overlay já existem, mas o serviço só clica por texto e um teste atual proíbe clique por coordenada (`tests/test_v1_32_0.py`). É o item de maior risco e custo e precisa de decisão do usuário.
6. **Modo Academia com treino e imagens:** a base de estudo já existe (`estudo.js`, `estudo_page.dart`) e já há treinos prontos em `cultura.js` / `cultura.dart` (5 treinos por nível; `memoria_regras` já liga "academia" a "exercicio"). Falta o fluxo de foco, imagens e a tela própria (a criar só se o usuário quiser uma aba nova). Possível em código puro.
7. **Tudo conectado ao comando de voz:** a infraestrutura já existe (Hermes, `comandoRapido`, `intencao.js`). Falta mapear os comandos novos e garantir execução real. Possível.

---

## 2. Estado atual (o que já existe e pode ser reutilizado)

### 2.1 Bloqueio de senhas
- `flutter_app/lib/core/bloqueio.dart` e `bloqueio_store.dart`: bloqueio com PIN (PBKDF2), biometria, NFC, modos combinados.
- `bloqueio_gate.dart`, `bloqueio_page.dart`: telas de bloqueio.
- `bloqueio.js` (raiz): bloqueio web.
- Tempo de inatividade configurável em Ajustes ▸ Segurança (`c-bloq-timeout`, min 15, max 3600, padrão 120 s).
- **Problema relatado pelo usuário:** a opção "deixa o app aberto por no máximo 5 minutos e depois pede a senha novamente" não funciona de forma coerente e pede senha toda vez que entra.
- **Causa confirmada no código:**
  - Flutter: `_carregar()` em `bloqueio_gate.dart` (linha ~100) chama `controladorBloqueio.bloquear()` sempre que `lido.ativo == true` ao abrir. O `deveBloquearAoVoltar()` (que usa `config.espera`) só roda no evento `resumed` (volta do segundo plano), nunca na abertura a frio. Não existe tempo de inatividade persistido.
  - Web: `liberarApp()` em `app.js` (linha ~10737) faz `if (bloqueioAtivo()) abrirBloqueio();` — o mesmo comportamento de pedir senha em toda abertura. O `BLOQ_ULTIMO` só é gravado ao esconder a página e ao desbloquear.
  - Opções diferentes nas duas plataformas: o Flutter usa opções fixas `esperasBloqueio` = 0 s, 30 s, 1 min, 5 min, 15 min e 30 min (`core/seguranca.dart`); o web usa segundos livres de 15 a 1800 (máximo de 30 minutos), padrão 300 s (`index.html` `c-bloq-timeout`, `seguranca.js` `normalizar`).

### 2.2 Palma para ativar
- `flutter_app/lib/core/palma_voz.dart`: `DetectorPalma`, `detectarPalma`, `nivelAudioPalma`, `dbMinimoPalma` — port do detector de `escuta_voz.js`.
- `escuta_voz.js`: `criarDetectorPalma` / `detectarPalma` — detector puro sensível a transiente.
- `app.js`: `armarPalma` / `fecharPalma` / `atualizarPalma` — ligado ao laço com opção "Acordar com uma palma" (Ajustes ▸ Voz, `palma_ativar`, desligada por padrão).
- **Status:** detector puro pronto, ligação no web/PC feita. Falta validação em aparelho Android e paridade Flutter (o detector Dart existe, mas não está ligado ao serviço de microfone em espera).

### 2.3 Visão (foto)
- `visao.js`: análise de imagem por IA (identificação de objetos, texto, contexto).
- `visao_contexto.js`: memória visual da sessão ("ele é bom para corrida?").
- `imagem_zoom.js`: overlay de imagem com zoom 1–8x, pan, regiões destacadas, `destacar` para apontar.
- `flutter_app/lib/services/visao_service.dart`: serviço de visão no Flutter.
- **Status:** visão por foto pronta. Não há detecção em tempo real de rosto/objetos.

### 2.4 Modo de estudo
- `estudo.js`: explicar conceito, resumir, flashcards, quiz, plano de estudo.
- `flutter_app/lib/core/estudo.dart` e `estudo_page.dart`: tela de estudo no Flutter.
- `cultura.js` / `flutter_app/lib/core/cultura.dart`: acervo local com 5 treinos prontos por nível (`C.treino`, `treinoCultura`). `core/memoria_regras.dart` já mapeia "academia" para "exercicio".
- `agentes.js`: agente de estudo.
- **Status:** modo de estudo pronto e treinos básicos prontos. Não há "modo academia" específico com imagens e fluxo de foco.

### 2.5 Comando de voz
- `hermes.js`: roteamento de ações, `comandoRapido`, `validarDecisao`.
- `intencao.js`: classificador de intenção (pedido/pergunta/comentário/ambíguo).
- `comandos_compostos.js`: divisão de fala composta.
- `app.js`: `ciclo()`, `executar()`, `executarSeguro()`.
- Flutter: `core/mapa_voz.dart`, `core/pedido_abrir.dart` e `core/fluxo_voz.dart` (abertura de telas e comandos por voz). A frase "abre a câmera e fala o que você vê" já existe em `mapa_voz.dart`.
- **Status:** infraestrutura robusta. Novas ações precisam ser registradas em `ACOES` e no `comandoRapido` no web, e no mapa de voz no Flutter.

### 2.6 Gestos atuais (não confundir com gestos de mão)
- `flutter_app/lib/core/gestos.dart` e `gestos_page.dart`: tela "Gestos e modo noturno". É o gesto de virar o celular para calar a voz, não gestos de mão.
- Um comando de voz "modo gestos" pode colidir com esse recurso; o nome falado deve ser mais específico (ex.: "modo gestos de mão").

### 2.7 Automação de tela e overlay
- `JarvisAcessibilidade.java` (raiz) e `acessibilidade_service.dart`: serviço de acessibilidade já existe. Lê a tela, clica por texto, digita, rola, volta, vai ao início e espera. Não usa coordenadas.
- O teste `tests/test_v1_32_0.py` exige que o serviço não use `dispatchGesture`/`GestureDescription` ("clique por coordenada").
- Overlay sobre outros apps já existe (núcleo flutuante/HUD, `SYSTEM_ALERT_WINDOW`; `tests/test_nucleo_flutuante.py`).

### 2.8 Decisões do usuário (29/12/2026)

| Tema | Decisão |
|---|---|
| Timeout no Flutter | Opções fixas: 0 s, 30 s, 1 min, 5 min, 15 min e 30 min (máximo de 30 minutos). O web segue o mesmo máximo (1800 s) e o padrão de 5 min (300 s). |
| Pedir senha ao abrir | Ligado por padrão nas duas plataformas (PC e celular). Desligado, o PIN só é pedido depois do tempo de inatividade. |
| Academia e chat visual | Dentro das telas existentes (Estudo/Cultura e Visão), sem aba nova. Precisam de entrada visível e clara ("nítida"). Observação: hoje o modo Estudo só abre por voz/comando e não tem tela visível no web; a entrada precisa ser criada também para o Estudo. |
| Toque por coordenada (P5) | Autorizado pelo usuário. O teste `tests/test_v1_32_0.py` será ajustado na fase P5. |
| Ordem | Começar por P0 (revisões e correções), seguindo as regras do roteiro. |

---

## 3. Análise de cada proposta

### 3.1 Corrigir o bloqueio de senhas (timeout de 5 minutos)

**Problema:** a opção que deixa o app aberto por no máximo 5 minutos e depois pede senha não funciona de forma coerente; toda vez que entra pede senha.

**Causa (confirmada na revisão):**
- Flutter: `_carregar()` em `bloqueio_gate.dart` chama `bloquear()` sempre ao abrir se o bloqueio estiver ativo. O tempo só é olhado no retorno do segundo plano (`deveBloquearAoVoltar`).
- Web: `liberarApp()` em `app.js` abre o bloqueio sempre ao carregar. Só o retorno de aba (`visibilitychange`) usa `BLOQ_ULTIMO` e o `timeoutSeg`.
- Opções diferentes: Flutter usa `esperasBloqueio` (0 s, 30 s, 1 min, 5 min, 15 min, 30 min); web usa segundos de 15 a 1800, padrão 300 s.

**O que é possível:**
- Separar "pedir senha ao abrir" (opcional) de "bloquear após X minutos de inatividade" (tempo persistido entre sessões).
- Persistir o último acesso no aparelho e só bloquear se o tempo configurado tiver passado.
- **Decisões do usuário:** opções fixas no Flutter (0 s, 30 s, 1 min, 5 min, 15 min, 30 min; máximo 30 min) e "pedir senha ao abrir" ligado por padrão nas duas plataformas.
- **Correção de paridade:** a tarefa vale para Flutter e web. O web usa `seguranca.js` (`normalizar`, `timeoutSeg`), `index.html` (`c-bloqueio`, `c-bloq-timeout`) e `app.js` (`liberarApp`, `visibilitychange`). `bloqueio.js` só tem a política do PIN, não o tempo.

**O que não é possível sem aparelho:**
- Validar o comportamento real de bloqueio/desbloqueio no Android (biometria, NFC, tempo de inatividade medido).

**Arquivos envolvidos:**
- `flutter_app/lib/core/seguranca.dart` (`ConfigBloqueio`, `deveBloquearAoVoltar`)
- `flutter_app/lib/core/bloqueio.dart`
- `flutter_app/lib/services/bloqueio_store.dart`
- `flutter_app/lib/services/bloqueio_gate.dart`
- `flutter_app/lib/services/bloqueio_page.dart`
- `flutter_app/lib/services/seguranca_page.dart`
- `seguranca.js`, `app.js`, `index.html` (web)
- Testes: `flutter_app/tool/bloqueio_test.dart`, `flutter_app/test/bloqueio_page_test.dart`, `tests/test_seguranca_flutter.py`, `tests/test_seguranca_android.py`, `tests/test_seguranca.js`, `tests/test_bloqueio.js` (o arquivo `test_bloqueio_flutter.py` citado antes não existe)

**Critério de aceite:**
- Com "Pedir senha ao abrir" desligado e timeout de 5 min, o app não pede senha ao abrir se o último acesso foi há menos de 5 min.
- Com o timeout excedido, pede senha.
- A opção é configurável e persiste entre sessões.

---

### 3.2 Opção de ativar/desativar "palma" para ativar o JARVIS

**Estado:** detector puro pronto (JS + Dart). Ligação no web/PC feita. Falta paridade Flutter e validação em aparelho.

**O que é possível:**
- Ligar o detector Dart ao microfone em espera no Flutter (a opção está no web em `index.html` `c-palma` / `palma_ativar`; no Flutter falta a chave e a tela).
- Escolher um só detector Dart: `palma_voz.dart` e `escuta_voz.dart` (`DetectorPalmaEscutaVoz`) têm lógica parecida; manter os dois aumenta a manutenção.
- Adicionar a opção "Acordar com uma palma" na tela Flutter "Voz e palavra de ativação" (`kws_settings_page.dart`; hoje não existe opção de palma no Flutter).
- Garantir que não rode junto com a palavra de ativação (KWS) nem com a escuta Groq.
- Testar a lógica pura (já testada em `palma_voz_test.dart`).

**O que não é possível sem aparelho:**
- Validar falso disparo (porta, tosse, música).
- Validar consumo de bateria com microfone aberto em espera.
- Validar o limiar de detecção em diferentes ambientes.

**Arquivos envolvidos:**
- `flutter_app/lib/core/palma_voz.dart` (ou `core/escuta_voz.dart`, escolher um)
- `flutter_app/lib/services/kws_settings_page.dart` (opção na tela)
- Serviço de microfone/escuta do Flutter (ligar ao existente; indicar no início da fase qual é)
- `escuta_voz.js` (detector web)
- `app.js` (ligação web já feita)
- `tests/test_palma.js`, `flutter_app/tool/palma_voz_test.dart`

**Critério de aceite:**
- Com a opção ligada, uma palma ativa a escuta.
- Com a opção desligada, nada acontece.
- Não conflita com a palavra de ativação nem com a escuta Groq.

---

### 3.3 Chat com câmera, detecção de usuário, objetos, balões de informação

**Estado:** a visão por foto já existe nas duas plataformas e já tem câmera ao vivo, cobrança de autorização, análise de imagem e de quadros de vídeo, pergunta sobre a análise e **balões sobre a imagem** (`visao.js`, `visao_page.dart`, `_ImagemComBaloes` no Flutter; `visao-baloes` no web). O `mapa_voz.dart` já abre a visão com "abre a câmera e fala o que você vê". Detecção em tempo real de rosto/objetos não existe.

**O que falta de verdade:**
- Conferir se a frase "Jarvis, o que você vê?" no web já abre a visão e captura a foto; se não, ligar o comando a esse fluxo existente. Não faz sentido criar um módulo `chat_visual` e uma tela novos que repetem o que a visão já faz.
- Balões permanentes sobre a câmera (acompanhar objetos), que depende de modelo em tempo real.
- **Simplificação decidida:** estender `visao.js`/`visao_page.dart` em vez de criar `chat_visual.js`, `chat_visual.dart` e `chat_visual_page.dart`, com entrada visível e clara dentro da Visão (decisão em 2.8).

**O que NÃO é possível sem runtime/modelo externo:**
- Detecção de rosto em tempo real (requer MediaPipe Face Detection ou similar).
- Detecção de objetos em tempo real (requer MediaPipe Object Detection ou YOLO on-device).
- Rastreamento contínuo de mãos/objetos na câmera.

**Estratégia honesta (sem fingir):**
- Fase 1: chat visual por foto (captura → análise → balões). Já quase existe; falta o overlay de balões e a integração com voz.
- Fase 2 (depende de ambiente): detecção em tempo real com MediaPipe (se o runtime estiver disponível no WebView/Flutter).
- A interface deve dizer claramente: "análise por foto" vs "análise em tempo real" (que requer modelo).

**Arquivos envolvidos:**
- `visao.js`, `visao_contexto.js`, `app.js` (web)
- `flutter_app/lib/services/visao_page.dart`, `flutter_app/lib/core/mapa_voz.dart`
- Nenhum arquivo novo obrigatório; `chat_visual.js`/`chat_visual_page.dart` só se o usuário pedir tela própria
- `tests/test_visao_nova.js`, `tests/test_visao_integracao.py`, `tests/test_visao_flutter.py` (já existem)

**Critério de aceite:**
- "Jarvis, o que você vê?" captura uma foto, analisa e mostra balões com informação.
- Os balões são pequenos, não bloqueiam a tela inteira.
- O JARVIS fala o que detectou.

---

### 3.4 Leitores de mão e interação com gestos

**Estado:** não existe gesto de mão. Requer MediaPipe Hands. Atenção: já existe "Gestos e modo noturno" (`gestos_page.dart`), que é virar o celular para calar a voz — outro recurso. O nome falado "modo gestos" deve ser "modo gestos de mão" para não colidir.

**O que é possível em código puro:**
- Criar o módulo de "gestos" que define os gestos suportados (pinça, mão direita, mão esquerda, dois toques) e as ações associadas (zoom, voltar, avançar, clique).
- Criar a lógica de mapeamento gesto → ação, independente do detector.
- Criar a infraestrutura de "modo gestos" (ativar/desativar, timeout, feedback visual).

**O que NÃO é possível sem runtime:**
- Detecção de mãos em tempo real (requer MediaPipe Hands).
- Rastreamento de 21 pontos da mão.
- Reconhecimento de gestos específicos (pinça, swipe, tap).

**Estratégia honesta:**
- Fase 1: módulo puro de gestos + modo gestos (sem detector real). Testável sem câmera.
- Fase 2 (depende de ambiente): integrar MediaPipe Hands (se disponível no WebView ou via plugin Flutter).
- Se MediaPipe não estiver disponível, ser honesto: "detecção de mãos requer modelo que não está instalado".

**Arquivos envolvidos:**
- Novo: `gestos_mao.js` (núcleo web) e `gestos_mao.dart` (Flutter)
- `visao.js` (integração com câmera)
- `tests/test_gestos_mao.js` (a criar)

**Critério de aceite:**
- O módulo define os 4 gestos e as ações associadas.
- O modo gestos pode ser ativado/desativado por voz.
- A lógica de mapeamento é testável sem câmera.

---

### 3.5 Mexer no celular com as mãos (cursor de mão)

**Estado:** não existe o cursor de mão. O serviço de acessibilidade (`JarvisAcessibilidade.java`), a ponte Flutter (`acessibilidade_service.dart`) e o overlay sobre outros apps (núcleo flutuante/HUD) **já existem**. O que falta é o toque por coordenada e a detecção de mão em tempo real.

**Conflito que precisa de decisão do usuário antes de implementar:**
- O serviço hoje só clica por texto. O teste `tests/test_v1_32_0.py` exige que `JarvisAcessibilidade.java` não use `dispatchGesture` nem `GestureDescription` ("clique por coordenada"). Um cursor que toca em qualquer ponto exige esse recurso e obriga a mudar essa regra de segurança e o teste. Sem o "sim" do usuário, esta fase não deve começar.

**O que é possível em código puro (sem detector):**
- Módulo de mapeamento gesto → posição/clique/arrastar (testável sem câmera).

**O que NÃO é possível sem runtime + mudança de regra:**
- Toque sintético em coordenada (requer `dispatchGesture` e liberar a regra atual).
- Detecção de mão em tempo real (MediaPipe Hands).

**Estratégia honesta:**
- Este item é o mais complexo e de maior risco. Deve ser o último.
- Só começar depois de P4 e depois do "sim" do usuário sobre a regra de clique por coordenada.
- Enquanto isso, o usuário já tem a automação por texto/voz (`acessibilidade_service.dart`), que cobre clicar em botões por nome.

**Arquivos envolvidos:**
- Novo: `cursor_mao.js` e `cursor_mao.dart`
- `JarvisAcessibilidade.java` (existente; mudar só com aprovação)
- `tests/test_v1_32_0.py` (regra atual a revisar, só com aprovação)
- `tests/test_cursor_mao.js` (a criar)

---

### 3.6 Modo Academia (treino com imagens)

**Estado:** modo de estudo existe. Há 5 treinos prontos em `cultura.js` / `cultura.dart` (por nível) e `memoria_regras` já mapeia "academia" para "exercicio". Modo academia específico com imagens não existe.

**O que é possível:**
- Reaproveitar `cultura` (treinos) + `estudo` (quiz/plano/progresso) em vez de escrever um gerador novo do zero. Criar `academia.js`/`academia.dart` só para o que falta: foco (peito, costas, pernas, corpo todo), lista de exercícios por foco, ligação com imagens e progressão.
- Fluxo: JARVIS pergunta o foco, monta um treino com exercícios, cada um com imagem (do Modo Palco/Wikimedia ou base local) e instruções.
- Guardar o treino no aparelho (memória local).
- Integrar com voz: "Jarvis, modo academia", "Jarvis, treino de peito", "Jarvis, próximo exercício".
- Integrar com a visão: "Jarvis, como fazer este exercício?" → mostra a imagem com destaque.
- **Decisão do usuário (2.8):** dentro de Estudo/Cultura, sem aba nova, com entrada visível e nítida. O modo Estudo também precisa de entrada visível (hoje só abre por voz/comando e não tem tela no web).

**O que NÃO é possível sem ambiente:**
- Download de imagens de exercícios (requer rede e fonte de imagens).
- Animação de exercícios (requer GIF/vídeo).
- Contagem de repetições por câmera (requer detecção de pose — MediaPipe Pose).

**Arquivos envolvidos:**
- `cultura.js`, `estudo.js`, `memoria.js` (base)
- `flutter_app/lib/core/cultura.dart`, `core/estudo.dart`, `services/estudo_page.dart`
- Novo: `academia.js` e `academia.dart` (só o que falta); `academia_page.dart` só se o usuário quiser tela própria
- `imagem_zoom.js` (exibir imagens de exercícios)
- `app.js` e `flutter_app/lib/core/mapa_voz.dart` (integração com voz)
- `tests/test_academia.js` (a criar)

**Critério de aceite:**
- "Jarvis, modo academia" inicia o fluxo.
- JARVIS pergunta o foco.
- Gera um treino com exercícios e imagens.
- "Próximo exercício" avança.
- O treino é guardado no aparelho.

---

### 3.7 Tudo conectado ao comando de voz

**Estado:** infraestrutura robusta. Falta mapear os comandos novos.

**O que é possível:**
- Registrar todas as novas ações em `ACOES` (app.js) e no `comandoRapido` no web.
- Registrar aberturas de tela e comandos no Flutter (`core/mapa_voz.dart`, `core/pedido_abrir.dart`, `core/fluxo_voz.dart`) para manter a paridade.
- Garantir que cada ação tenha um executor real (não apenas resposta de texto).
- Usar o classificador de intenção (`intencao.js`) para distinguir pedido de pergunta.
- Testar com `test_comandos_compostos.js` e `test_intencao.js`.

**Comandos a mapear (exemplos):**
- "Jarvis, modo academia" → abrir modo academia
- "Jarvis, treino de peito" → gerar treino de peito
- "Jarvis, próximo exercício" → avançar no treino
- "Jarvis, o que você vê?" → capturar foto e analisar
- "Jarvis, ativar palma" → ligar detecção de palma
- "Jarvis, desativar palma" → desligar detecção de palma
- "Jarvis, modo gestos de mão" → ativar modo de gestos de mão (evita confusão com "Gestos e modo noturno", que é virar o celular)
- "Jarvis, desativar gestos de mão" → desativar modo de gestos de mão

---

## 4. O que é possível vs o que não é (resumo honesto)

| Funcionalidade | Possível em código puro | Depende de ambiente | Não é possível |
|---|---|---|---|
| Corrigir bloqueio de senhas | ✅ Sim | Validação em aparelho | — |
| Palma para ativar | ✅ Detector puro já pronto | Validação de falso disparo, bateria | — |
| Chat com câmera (por foto) | ✅ Já existe (visão com balões) | Fluxo de voz a conferir | — |
| Detecção em tempo real (rosto/objetos) | ❌ | MediaPipe/runtime | Sem modelo |
| Balões sobre a imagem | ✅ Já existe (web e Flutter) | — | — |
| Overlay sobre outros apps | ✅ Já existe (núcleo flutuante/HUD) | Permissão do usuário | — |
| Gestos de mão (lógica) | ✅ Sim | MediaPipe Hands | Sem modelo de mãos |
| Mexer no celular com as mãos | ❌ | MediaPipe + `dispatchGesture` | Regra atual proíbe clique por coordenada |
| Modo academia (treino + imagens) | ✅ Sim (reaproveita `cultura` + `estudo`) | Download de imagens | — |
| Tudo conectado à voz | ✅ Sim | — | — |

---

## 5. Roteiro de implementação por fases

### Fase P0 — Corrigir bloqueio de senhas (primeira tarefa)

**Objetivo:** corrigir o timeout de 5 minutos e o pedido de senha em toda abertura.

| # | Tarefa | Arquivos | Teste | Critério de aceite |
|---|---|---|---|---|
| P0.1 | Regra pura: "pedir senha ao abrir" (opcional) + "bloquear após X de inatividade" usando último acesso persistido | `core/seguranca.dart` (`ConfigBloqueio`, `deveBloquearAoVoltar`), `bloqueio_store.dart` (gravar último acesso); web: `seguranca.js` (`normalizar`, `timeoutSeg`) e `app.js` (`BLOQ_ULTIMO`, `segCfg`) | `tool/bloqueio_test.dart`, `test_seguranca.js`, `test_bloqueio.js` | Abertura não pede senha se o tempo não passou; pede se passou ou se "pedir ao abrir" estiver ligado |
| P0.2 | Aplicar a regra na abertura e no retorno do segundo plano | `bloqueio_gate.dart` (`_carregar`, `didChangeAppLifecycleState`); web: `app.js` (`liberarApp`, `visibilitychange`) | `test_bloqueio.js`, `test_seguranca_flutter.py` | Web e Flutter se comportam igual |
| P0.3 | Opção "Pedir senha ao abrir" nas duas telas de segurança + opções de 15 e 30 min no Flutter (máximo 30 min) | `seguranca_page.dart`, `seguranca.js`, `index.html` (`c-bloqueio`, `c-bloq-timeout`, novo `c-bloq-abrir`) | `test_seguranca_android.py`, `bloqueio_page_test.dart`, `seguranca_test.dart` | Opção visível, salva e aplicada; padrão ligado |
| P0.4 | Testes e regressão | — | `flutter test`, `npm run test:all` | Sem regressão |

### Fase P1 — Ligar palma ao Flutter e validar

**Objetivo:** completar a paridade Flutter do detector de palma e ligar ao microfone em espera.

| # | Tarefa | Arquivos | Teste | Critério de aceite |
|---|---|---|---|---|
| P1.1 | Escolher um detector Dart e ligar ao microfone em espera do Flutter | `core/palma_voz.dart` ou `core/escuta_voz.dart` + serviço de mic existente | `tool/palma_voz_test.dart` | Detector recebe áudio |
| P1.2 | Adicionar a opção "Acordar com uma palma" na tela "Voz e palavra de ativação" | `kws_settings_page.dart` (+ chave salva no aparelho) | contrato | Opção visível e salva |
| P1.3 | Garantir que não rode junto com KWS nem Groq | serviço de mic | `tool/palma_voz_test.dart` | Sem conflito |
| P1.4 | Testar lógica pura | — | `flutter test`, `npm run test:all` | Sem regressão |

### Fase P2 — Chat visual por voz (reaproveitando a visão existente)

**Objetivo:** fazer "Jarvis, o que você vê?" capturar a foto, analisar, mostrar os balões já existentes e falar o resultado, no web e no Flutter.

| # | Tarefa | Arquivos | Teste | Critério de aceite |
|---|---|---|---|---|
| P2.1 | Conferir se o comando "o que você vê" abre a visão e captura a foto no web | `app.js`, `hermes.js`, `visao.js` | `test_visao_nova.js` | Comando executa o fluxo real |
| P2.2 | Ligar o comando no Flutter e falar o resumo dos objetos | `core/mapa_voz.dart`, `services/visao_page.dart` | `test_visao_flutter.py` | Tela abre e fala o resultado |
| P2.3 | (Se o usuário pedir tela separada) criar `chat_visual`; senão, seguir sem arquivo novo | — | — | Decisão registrada |
| P2.4 | Testar e verificar | — | `npm run test:all`, `flutter analyze` | Sem regressão |

### Fase P3 — Modo academia (treino com imagens)

**Objetivo:** montar o modo academia reaproveitando os treinos de `cultura` e a base de `estudo`, com foco, imagens e voz. Fica dentro de Estudo/Cultura, com entrada visível (decisão do usuário em 2.8).

| # | Tarefa | Arquivos | Teste | Critério de aceite |
|---|---|---|---|---|
| P3.0 | Decisão registrada: dentro de Estudo/Cultura, sem aba nova; entrada visível e nítida (também para o modo Estudo) | `index.html`, `pages.dart`, `estudo_page.dart` | contrato | Entrada visível nas duas plataformas |
| P3.1 | Criar `academia.js` com foco, exercícios por foco e uso dos treinos de `cultura.js` | novo `academia.js`, `cultura.js` | `test_academia.js` (a criar) | Módulo puro testável |
| P3.2 | Paridade Dart `academia.dart` | novo `academia.dart` | `academia_test.dart` (a criar) | Paridade JS/Dart |
| P3.3 | Ligar imagens (Modo Palco/Wikimedia ou base local) e `imagem_zoom.js` | `imagem_zoom.js`, `cultura.js` | `test_academia.js` | Exercício mostra imagem |
| P3.4 | Voz no web e no Flutter ("modo academia", "treino de peito", "próximo exercício") | `app.js`, `hermes.js`, `comandos_compostos.js`, `core/mapa_voz.dart` | `test_comandos_compostos.js`, `test_pedidos_app.py` | Comandos executam nas duas plataformas |
| P3.5 | Guardar treino no aparelho | `memoria.js` | `test_academia.js` | Treino persistido |
| P3.6 | Entrada visível no modo Estudo (web e Flutter) em vez de tela própria | `estudo.js`, `estudo_page.dart`, `index.html`, `pages.dart` | `test_estudo*.js`, contrato | Entrada nítida, sem aba nova |
| P3.7 | Registrar módulo em `index.html`, `package.json` e o teste em `package.json` (`test:all`) | `index.html`, `package.json` | `test_empacotamento.py` | Módulo e teste carregados |
| P3.8 | Testar e verificar | — | `npm run test:all`, `flutter analyze` | Sem regressão |

### Fase P4 — Módulo puro de gestos de mão (sem detector real)

**Objetivo:** criar a lógica de gestos e o modo de gestos, testável sem câmera.

| # | Tarefa | Arquivos | Teste | Critério de aceite |
|---|---|---|---|---|
| P4.1 | Criar módulo `gestos_mao.js` (gestos, ações, mapeamento) | novo `gestos_mao.js` | `test_gestos_mao.js` (a criar) | Módulo puro testável |
| P4.2 | Criar paridade Dart `gestos_mao.dart` | novo `gestos_mao.dart` | `gestos_mao_test.dart` (a criar) | Paridade JS/Dart |
| P4.3 | Definir os 4 gestos (pinça, direita, esquerda, dois toques) e ações | `gestos_mao.js` | `test_gestos_mao.js` | Gestos definidos |
| P4.4 | Criar modo de gestos (ativar/desativar, timeout, feedback) | `gestos_mao.js` | `test_gestos_mao.js` | Modo funcional |
| P4.5 | Integrar com voz ("Jarvis, modo gestos de mão") | `app.js`, `hermes.js`, `core/mapa_voz.dart` | `test_intencao.js` | Comando executa |
| P4.6 | Registrar módulo em `index.html` e `package.json` e o teste em `package.json` (`test:all`) e `tests/test_dart_core.py` | `index.html`, `package.json`, `tests/test_dart_core.py` | `test_empacotamento.py` | Módulo e testes carregados |
| P4.7 | Testar e verificar | todos | `npm run test:all`, `flutter analyze` | Sem regressão |

**Limite declarado:** a detecção real de mãos (MediaPipe) não está disponível. O módulo define a lógica e o mapeamento, mas a detecção real depende de runtime externo. Se o runtime não estiver disponível, o modo gestos deve dizer isso honestamente.

### Fase P5 — Módulo puro de cursor de mão (sem detector real)

**Objetivo:** criar a lógica do cursor de mão, testável sem câmera. O usuário autorizou o toque por coordenada em 29/12/2026 (seção 2.8); o teste `tests/test_v1_32_0.py` será ajustado nesta fase.

| # | Tarefa | Arquivos | Teste | Critério de aceite |
|---|---|---|---|---|
| P5.0 | Decisão registrada: toque por coordenada autorizado; ajustar `tests/test_v1_32_0.py` para permitir `dispatchGesture` só no cursor de mão | `tests/test_v1_32_0.py` | `test_v1_32_0.py` | Regra revisada e registrada |
| P5.1 | Criar módulo `cursor_mao.js` (posição, clique, arrastar) | novo `cursor_mao.js` | `test_cursor_mao.js` (a criar) | Módulo puro testável |
| P5.2 | Criar paridade Dart `cursor_mao.dart` | novo `cursor_mao.dart` | `cursor_mao_test.dart` (a criar) | Paridade JS/Dart |
| P5.3 | Integrar com `gestos_mao.js` | `gestos_mao.js` | `test_cursor_mao.js` | Gestos → cursor funcionam |
| P5.4 | Registrar em `index.html`, `package.json` e `tests/test_dart_core.py` | `index.html`, `package.json`, `tests/test_dart_core.py` | `test_empacotamento.py` | Módulo e testes carregados |
| P5.5 | Testar e verificar | — | `npm run test:all`, `flutter analyze` | Sem regressão |

**Limite declarado:** o controle real do celular com a mão requer serviço de acessibilidade (dispatchGesture) e detecção de mãos (MediaPipe), que não estão disponíveis neste ambiente. O módulo define a lógica; a execução real depende de ambiente.

### Fase P6 — Conferência final da voz (os comandos já são criados em cada fase)

**Objetivo:** conferir que todos os comandos novos funcionam nas duas plataformas. Não repetir o que P1, P2, P3 e P4 já fizeram.

| # | Tarefa | Arquivos | Teste | Critério de aceite |
|---|---|---|---|---|
| P6.1 | Conferir `ACOES` e `comandoRapido` com todas as ações novas | `app.js` | `test_execucao_resultado.js`, `test_comandos_compostos.js` | Nenhum comando sem executor real |
| P6.2 | Conferir o mapa de voz do Flutter para as telas novas | `core/mapa_voz.dart`, `core/pedido_abrir.dart` | `test_pedidos_app.py` | Mesmas frases no web e no Flutter |
| P6.3 | Conferir intenção (pedido vs pergunta) e comandos compostos | `intencao.js`, `hermes.js`, `comandos_compostos.js` | `test_intencao.js`, `test_comandos_compostos.js` | Sem conflito com "gestos" antigo |
| P6.4 | Testar e verificar | — | `npm run test:all`, `flutter analyze` | Sem regressão |

### Fase P7 — Revisão final e publicação

**Objetivo:** revisão rigorosa de tudo e publicação do release.

| # | Tarefa | Arquivos | Teste | Critério de aceite |
|---|---|---|---|---|
| P7.1 | Revisar todos os arquivos alterados | toda a raiz + flutter_app | `node --check`, `flutter analyze` | Sem erros |
| P7.2 | Executar suíte completa | todos | `npm run test:all` | EXIT 0 |
| P7.3 | Executar `flutter analyze` e `flutter test` | flutter_app | `flutter analyze`, `flutter test` | No issues, todos passam |
| P7.4 | Definir o número da versão com o usuário (ex.: 4.4.0) e atualizar VERSAO.json, pubspec.yaml, package.json | versão | contrato | Versão consistente |
| P7.5 | Atualizar CHANGELOG.md e LEIA-ME.md | docs | contrato | Documentação atualizada |
| P7.6 | Criar tag e publicar release | git | esteira | APK publicado |

---

## 6. Arquivos novos a criar

| Arquivo | Camada | Descrição |
|---|---|---|
| `academia.js` | web (raiz) | Modo academia (foco, exercícios, imagens) usando `cultura`/`estudo` |
| `academia.dart` | Flutter (core) | Paridade Dart do modo academia |
| `gestos_mao.js` | web (raiz) | Lógica de gestos de mão |
| `gestos_mao.dart` | Flutter (core) | Paridade Dart dos gestos |
| `cursor_mao.js` | web (raiz) | Lógica do cursor de mão (só com aprovação em P5.0) |
| `cursor_mao.dart` | Flutter (core) | Paridade Dart do cursor de mão |

Não criar `academia_page.dart`: decisão do usuário = dentro das telas existentes (2.8).

**Proposta de simplificação:** não criar `chat_visual.js`, `chat_visual.dart` nem `chat_visual_page.dart`. A visão já faz câmera, análise, balões e pergunta sobre a imagem; a fase P2 só liga o comando de voz e, se o usuário pedir, uma tela separada.

---

## 7. Testes a criar

| Teste | Camada | Descrição |
|---|---|---|
| `tests/test_academia.js` | Node | Lógica do modo academia |
| `tests/test_gestos_mao.js` | Node | Lógica dos gestos de mão |
| `tests/test_cursor_mao.js` | Node | Lógica do cursor de mão (só com aprovação em P5.0) |
| `flutter_app/tool/academia_test.dart` | Dart | Paridade Dart do modo academia |
| `flutter_app/tool/gestos_mao_test.dart` | Dart | Paridade Dart dos gestos |
| `flutter_app/tool/cursor_mao_test.dart` | Dart | Paridade Dart do cursor de mão |

**Passo que faltava no roteiro anterior:** todo teste JS novo precisa entrar na lista do `test:all` em `package.json`, e todo teste Dart novo em `tool/` precisa entrar na tupla `CASOS` de `tests/test_dart_core.py`. Sem isso o teste não roda na esteira.

---

## 8. Riscos e limites

1. **Detecção de mãos/rostos/objetos em tempo real:** não está disponível neste ambiente. Os módulos de gestos e cursor definem a lógica, mas a detecção real requer MediaPipe (ou similar) que não está instalado. Ser honesto sobre isso.
2. **Overlay sobre outros apps:** requer serviço de acessibilidade no Android, que é complexo e tem restrições de segurança. Pode não funcionar em todos os aparelhos.
3. **Consumo de bateria:** microfone aberto em espera (palma) e câmera em tempo real (gestos) consomem muita bateria. Validar em aparelho real.
4. **Privacidade:** câmera em tempo real e detecção de rosto tocam em privacidade. Deve ser opt-in, com aviso claro e sem enviar dados para a nuvem.
5. **Dois apps em paralelo:** cada nova funcionalidade precisa de paridade JS/Dart. O custo de manutenção dobra. Priorizar módulos puros.
6. **Escopo:** as propostas são ambiciosas. Recomendo começar pelas Fases P0 (senhas) e P3 (academia), que são as de maior valor e menor risco, e deixar P4/P5 (gestos/cursor) para quando o runtime de detecção estiver disponível.
7. **Regra de segurança do clique por coordenada:** P5 exige mudar o teste `test_v1_32_0.py` e a regra atual do serviço de acessibilidade. O usuário autorizou em 29/12/2026; a mudança fica restrita ao P5.
8. **Paridade de voz:** o roteiro anterior só citava `app.js`/`hermes.js`; o Flutter também precisa do comando em `mapa_voz.dart` e `pedido_abrir.dart`.

---

## 9. Recomendação de prioridade

1. **P0 — Corrigir bloqueio de senhas** (menor risco, maior impacto na experiência diária; inclui o web).
2. **P3 — Modo academia** (alto valor, baixo risco, reutiliza `cultura` e `estudo`; perguntar antes sobre aba nova).
3. **P2 — Chat visual por voz** (alto valor, reaproveita a visão existente; sem módulo novo, com entrada visível).
4. **P1 — Ligar palma ao Flutter** (detector pronto, falta ligação e opção na tela).
5. **P4 — Gestos de mão (lógica)** (definir gestos, sem detector real).
6. **P6 — Conferência final da voz** (os comandos entram em cada fase).
7. **P5 — Cursor de mão** (toque por coordenada autorizado em 29/12/2026).
8. **P7 — Revisão final e publicação.**

---

## 10. Repositórios de referência

Para os itens que dependem de detecção de mãos/rostos/objetos:
- **adewaskar/jarvis** (`src/lib/hands.ts`): gestos de mão com MediaPipe (pinça, hold, histerese, suavização One Euro).
- **adewaskar/jarvis** (`src/lib/clap.ts`): acordar por palma (silêncio antes, subida rápida, queda rápida).
- **AnaaySampat/jarvis** (`WakeWordService.kt`): serviço foreground com wake word e reciclagem.
- **VarsshanCoder/JARVIS-OS** (`AssistantOverlayService.kt`): overlay de assistente sobre outros apps.

**Licenças:** adewaskar (MIT), AnaaySampat (MIT), Varsshan (Apache-2.0). O caminho seguro é reimplementar as ideias no código próprio, sem copiar blocos.

---

*Gerado em 28/12/2026 a partir da análise da versão 4.4.1 do JARVIS Nova e das propostas do usuário. Revisado em 28/12/2026 contra o código. Nada foi commitado nem enviado.*

---

## 11. Adição de 30/12/2026 — Área de Chat integrada e modos do JARVIS

Esta seção registra novas propostas do usuário recebidas em 30/12/2026, com capturas da tela Comando (celular) e do Modo de estudo. Nada foi implementado ainda. O texto abaixo é a proposta para o roteiro.

### 11.1 O que o usuário pediu

1. **Tela principal como Área de Chat.** Hoje, ao digitar algo no campo de conversa da tela Comando, o app abre outra tela (`VoiceConversationPage`). A ideia é conversar com o JARVIS sem essa troca de tela: remover a área circulada na captura (cartões “Núcleo de IA”, “Voz e palavra de ativação”, “Módulos do sistema”, “Comandos rápidos” e “Microfone ligado”) e colocar no lugar uma **Área de Chat**. O **botão de Mudo** deve continuar.
2. **Modos do JARVIS dentro da área principal do Chat.** A escolha do modo fica visível na própria conversa, não em telas separadas de ferramentas.
3. **Modo Estudo como um chat.** Ao entrar no modo Estudo, o JARVIS conversa de forma normal, mas com a postura de ensinar e aprofundar qualquer assunto pedido.
4. **Modo Academia / Personal como um chat com aba de treinos.** O JARVIS conversa normalmente sobre academia (emagrecimento, calistenia, hipertrofia etc.). Quando o usuário pede para montar um treino, ou para ajudar em como fazer, o JARVIS monta um **treino completo em outra aba**, com:
   - dias da semana em que cada treino deve ser feito;
   - exercícios com exemplos de execução;
   - opção de remover ou pedir sugestão de outro exercício ou de outro treino (tanto de um dia quanto da semana);
   - edição de treinos, horários e intervalo entre exercícios;
   - possibilidade de o usuário montar o próprio treino na aba;
   - botão (e comando de voz) para o JARVIS **analisar o treino**, apontar o que melhorar, adicionar, remover ou repensar, e montar outro treino semanal inspirado no treino enviado pelo usuário.
5. **Troca de modo.** Pode ser manual (“coloca o modo Personal”) ou automática: o JARVIS detecta que o assunto é academia e troca para o modo Personal. O mesmo vale para os demais modos.
6. **Novos modos específicos:** modo Personal (academia), modo Estudo, modo ENEM e modo Investimento.

### 11.2 Como está hoje (o que existe e pode ser reutilizado)

- **Tela Comando (celular):** `flutter_app/lib/command_center.dart` monta os cartões Núcleo de IA, Voz e palavra de ativação, Módulos do sistema, os Comandos rápidos e o cartão do microfone com o botão Mudo. A captura do usuário corresponde a essa tela.
- **Digitar abre outra tela:** `home_screen.dart` (linha ~444) abre `VoiceConversationPage(initialCommand: command, fromVoice: fromVoice)` ao enviar texto ou voz. `VoiceConversationPage` é o chat real, com histórico, provedores e comandos.
- **PC/web:** `index.html` já tem `#chat-area` com campo de conversa, botão de enviar e microfone; o painel de configurações fica em `#painel-config`. A Área de Chat do web já está na tela principal; a diferença é que no celular ela fica em outra tela.
- **Modo de estudo:** `estudo.js` e `estudo_page.dart` são uma tela de ferramenta (chips explicar, resumir, flashcards, quiz, plano, progresso e academia). Não é um chat com postura de ensino.
- **Academia (P3):** `academia.js`, `academia.dart` e a seção dentro de `estudo_page.dart` já têm focos, exercícios, imagens, voz e sessão guardada. Ainda não há treino semanal, edição, análise nem reconstrução.
- **Voz:** `mapa_voz.dart`, `pedido_abrir.dart`, `comandos_compostos.js` e `hermes.js` já abrem telas e executam comandos.
- **ENEM e Investimento:** não existem como modos. Não há base própria; o que existe é o modo Estudo e a conversa geral com provedor de IA.
- **Memória e provedor:** as respostas livres dependem de um provedor de IA configurado ou do motor local. Sem provedor, o JARVIS responde com regras locais e comandos prontos.

### 11.3 Desenho proposto da Área de Chat

1. **Uma única área de conversa na tela principal do celular.** O campo de conversa, as mensagens e o botão de enviar passam a viver na tela principal (ou em um painel que sobe e desce dentro dela), sem abrir outra tela ao digitar. O botão de Mudo fica sempre visível ao lado do campo.
2. **O que sai da tela principal (área circulada):** cartões Núcleo de IA, Voz e palavra de ativação, Módulos do sistema, Comandos rápidos e o cartão grande do microfone. Esses acessos **não somem do app**:
   - Núcleo de IA, Voz e palavra de ativação e Módulos do sistema continuam no menu lateral (gaveta) e nas configurações;
   - Comandos rápidos podem virar sugestões dentro do chat vazio ou continuar no menu.
   - Confirmar com o usuário se todos esses acessos devem sair da tela principal ou se algum deve ficar em forma de ícone compacto.
3. **Barra de modos no topo do chat.** Botões (chips) visíveis: **Normal**, **Estudo**, **Personal (Academia)**, **ENEM** e **Investimento**. O modo ativo fica destacado. O usuário troca com um toque ou por fala (“modo Personal”, “modo ENEM”, “modo Investimento”, “modo Estudo”, “modo normal”).
4. **O modo muda a postura, não a tela.** A conversa continua a mesma. O que muda é como o JARVIS responde: instruções de comportamento (prompt do modo) e atalhos locais (por exemplo, “montar treino” no Personal; “explicar”, “resumo”, “quiz” no Estudo/ENEM).
5. **Troca automática de assunto com aviso.** Se o usuário fala de treino no modo Normal, o JARVIS pode sugerir ou trocar para Personal. Para não confundir, mostrar um aviso claro (“Modo Personal ativado porque o assunto é academia — toque para voltar”) e permitir desligar a troca automática nos ajustes.
6. **Paridade PC/celular.** No web, a Área de Chat já está na tela principal; falta aplicar a barra de modos, a postura de cada modo e a aba de treino do Personal no mesmo padrão do celular. O texto digitado e o histórico devem ser os mesmos nas duas plataformas.

### 11.4 Modos do JARVIS

| Modo | Postura do JARVIS | Exemplos de pedido | Base que já existe |
|---|---|---|---|
| Normal | Atendente geral, como hoje. | “Que horas são?”, “Resuma este texto”. | Conversa atual (`app.js`, `VoiceConversationPage`). |
| Estudo | Professor paciente: explica do zero, aprofunda, dá exemplos, pergunta se entendeu, propõe revisão. Não vira formulário de ferramenta. | “Me explique fotossíntese”, “Aprofunde em inequações”. | `estudo.js`/`estudo.dart` para comandos de explicar, resumir, flashcards, quiz e plano; prompts do modo são novos. |
| ENEM | Professor focado no exame: competências, temas que mais caem, resolução passo a passo, redação (estrutura, repertório, proposta de intervenção), simulados e correção. | “Como cai porcentagem no ENEM?”, “Corrija minha redação sobre mobilidade urbana”. | Reaproveita `estudo.js` e o modo Estudo; o conteúdo específico do ENEM (regras da redação, matriz de referência) vem de regras locais e do provedor de IA. |
| Investimento | Educador financeiro: explica conceitos, riscos, juros compostos, tipos de investimento, diversificação e impostos. **Não promete rendimento e não recomenda compra/venda individual sem aviso de risco.** | “Explique renda fixa e renda variável”, “Quero entender CDB e Tesouro Direto”. | Novo módulo de regras locais + prompts; calculadoras locais (juros compostos, comparação de taxas) podem ser reaproveitadas das Utilidades. |
| Personal (Academia) | Treinador: conversa sobre objetivo, rotina, nível e limitações. Monta e ajusta treinos; explica execução e cuidados. Não substitui médico ou fisioterapeuta. | “Meu foco é perder peso”, “Quero treinos dedicados para calistenia”, “Monta meu treino”. | `academia.js`/`academia.dart` (focos, exercícios, sessão), `cultura.js` (treinos prontos), `estudo_page.dart` (seção academia) e a imagem da Wikimedia. |

**Regra de honestidade dos modos:** os modos são instruções de conversa e atalhos. Sem provedor de IA configurado, Estudo/ENEM/Investimento/Personal respondem com as regras e os conteúdos locais e avisam quando a resposta completa precisa do provedor. Nunca inventar que a resposta veio de um professor ou de um analista humano.

### 11.5 Modo Personal / Academia em detalhe

**Duas abas dentro do modo Personal:**
- **Conversa:** chat normal com a postura de treinador.
- **Treinos:** aba com o plano semanal montado, aberta quando o usuário pede ou toca em “Treinos”. No PC/web, o mesmo conteúdo pode ficar em um painel lateral ou em uma aba da área de chat.

**Dados do treino semanal (novo, guardado no aparelho):**
- objetivo do usuário (perder peso, ganhar massa, resistência, calistenia, saúde geral etc.);
- dias da semana com treino ou descanso;
- para cada dia: nome do treino, horário, duração aproximada, intervalo entre exercícios em segundos;
- para cada exercício: id do exercício no acervo (ou nome livre), séries, repetições ou tempo, intervalo, observação e exemplo de execução (texto do `academia.js`/`academia.dart` + imagem sob demanda);
- origem: montado pelo JARVIS, montado pelo usuário, ou sugerido a partir de análise;
- versão anterior, para permitir “voltar ao treino anterior” depois de uma análise/reconstrução.

**Ações na aba Treinos:**
1. **Montar treino completo** pelo pedido em conversa ou por voz (“monta um treino de calistenia”, “monta um treino para perder peso”). O JARVIS gera a semana e abre a aba Treinos.
2. **Remover exercício ou treino do dia**, com opção de **pedir sugestão de outro** exercício ou de outro treino para aquele dia.
3. **Sugerir outro treino para a semana** (reposição de um dia ou troca do plano).
4. **Editar** treino, dias, horários, série/repetições e intervalo entre exercícios. Também por voz (“muda o treino de quarta para 19 horas”, “aumenta o intervalo para 60 segundos”).
5. **Montar o próprio treino** na aba, escolhendo dias e exercícios do acervo ou escrevendo o nome livre.
6. **Analisar treino (botão “Analisar treino” e voz “analisa meu treino”):** o JARVIS aponta o que deve ser melhorado, adicionado, removido e repensado, com base em regras locais (volume por grupo muscular, dias seguidos do mesmo foco, equilíbrio empurrar/puxar, intervalos, descanso, frequência) e, se houver provedor, com análise escrita mais detalhada. Em seguida oferece **“Montar treino inspirado neste”**, que gera um novo treino semanal inspirado no treino do usuário, sem apagar o original.
7. **Trocar o treino/sessão de hoje** (o P3 já mostra o exercício atual e o próximo; agora fica ligado ao dia da semana do plano).

**Limites:** o JARVIS não faz diagnóstico médico nem tratamento de lesão. Em pedidos de dor, lesão, gravidez ou condição de saúde, avisa para procurar um profissional e sugere apenas treino leve ou adaptação genérica.

### 11.6 Fluxo por texto e por voz

**Exemplos de fala/escrita (devem funcionar no PC e no celular):**
- “modo Estudo”, “modo Personal”, “modo academia”, “modo ENEM”, “modo Investimento”, “modo normal”;
- “monta um treino para perder peso”, “quero treinos dedicados para calistenia”, “monta meu treino”;
- “próximo exercício”, “qual o exercício atual”, “parar treino” (já existem no P3);
- “muda o horário do treino de quarta para 19 horas”, “tira a flexão de sexta”, “sugere outro exercício para sexta”, “aumenta o intervalo para 60 segundos”;
- “analisa meu treino”, “monta um treino inspirado no meu treino”;
- “me explica fração”, “modo ENEM: como cai porcentagem?”, “me explica renda fixa”.

As frases entram em `comandos_compostos.js`/`hermes.js` no web e em `mapa_voz.dart`/`pedido_abrir.dart` no Flutter. A detecção de assunto (academia → Personal) fica em um classificador local simples, com lista de palavras-chave e confirmação visual quando a troca for automática.

### 11.7 Fases novas do roteiro

**Fase P8 — Área de Chat na tela principal (celular e PC).**
- Tirar os cartões da área circulada da tela Comando e colocar a conversa ali, sem abrir outra tela ao digitar.
- Manter o botão de Mudo visível.
- Realocar Núcleo de IA, Voz e palavra de ativação e Módulos do sistema para o menu lateral/configurações, com teste de acesso.
- Barra de modos no topo do chat e texto de boas-vindas com sugestões.
- No web, aplicar a mesma barra de modos na `#chat-area`.
- Não apagar `VoiceConversationPage`: ela passa a ser a área de conversa reutilizada (ou embutida) na tela principal; o histórico e a voz continuam funcionando.

**Fase P9 — Modos de conversa (Estudo, ENEM, Investimento).**
- Criar a base de modos (id, nome, instruções de postura, atalhos) em JS e Dart, com paridade.
- Estudo vira chat de professor reutilizando os comandos de `estudo.js`/`estudo.dart` por baixo.
- ENEM e Investimento entram com regras locais e prompts próprios; Investimento com aviso de risco e sem promessa de rendimento.
- Troca manual por toque, texto e voz; troca automática de assunto com aviso e opção de desligar.

**Fase P10 — Modo Personal com aba de treinos semanal.**
- Modelo de treino semanal guardado no aparelho (PC e celular), com dias, horários, exercícios, intervalos e origem.
- Montar treino pela conversa/voz e abrir a aba Treinos.
- Editor: remover, sugerir outro, editar horários/intervalos, montar treino próprio.
- Botão e voz “analisar treino”, com apontamentos e “montar treino inspirado neste” (guarda a versão anterior).
- Reaproveitar `academia.js`/`academia.dart` para exercícios, exemplos e imagens.

**Fase P11 — Testes, voz e validação no aparelho.**
- Testes puros JS/Dart dos modos e do modelo semanal.
- Testes de widget do fluxo: digitar na tela principal sem abrir outra tela; trocar modo por toque e por voz; “monta um treino para calistenia” abre a aba; “analisa meu treino” gera apontamentos e novo treino.
- Contratos Python de paridade e de registros no `test:all`.
- Validar no aparelho: fala ao vivo, teclado, rolagem e troca de modo.

### 11.8 Testes a criar (proposta)

| Teste | Camada | Descrição |
|---|---|---|
| `tests/test_modos_jarvis.js` | Node | Modos, palavras-chave e troca automática |
| `tests/test_treino_semanal.js` | Node | Modelo semanal: montar, editar, remover, sugerir, analisar e reconstruir |
| `flutter_app/tool/modos_jarvis_test.dart` | Dart | Paridade dos modos |
| `flutter_app/tool/treino_semanal_test.dart` | Dart | Paridade do treino semanal |
| `flutter_app/test/chat_principal_test.dart` | Widget | Digitar na tela principal não abre outra tela; botão Mudo presente |
| `flutter_app/test/modos_chat_test.dart` | Widget | Troca de modo por toque e voz; postura visível |
| `flutter_app/test/personal_treino_test.dart` | Widget | Aba Treinos: montar, editar, remover, sugerir, analisar e treino inspirado |
| `tests/test_chat_modos_contrato.py` | Python | Entradas, voz no web e no Flutter, registros no `test:all` |

### 11.9 Riscos e limites

1. **Dependência de provedor de IA:** conversa livre em Estudo, ENEM, Investimento e Personal precisa de um provedor configurado ou do motor local. Sem isso, os modos respondem com regras locais e atalhos; é preciso deixar isso claro na tela.
2. **Detecção automática de assunto pode errar:** mostrar aviso da troca e deixar voltar com um toque. A troca automática deve poder ser desligada.
3. **Remoção dos cartões da tela principal:** Núcleo de IA, Voz e Módulos são acessos importantes. Se saírem da tela Comando, precisam de lugar claro no menu e testes que garantam que continuam alcançáveis.
4. **Treino não é prescrição médica:** avisos de segurança e limites em dores/lesões. A análise do treino é uma sugestão educativa, não um laudo.
5. **Investimento:** sem recomendação individual garantida, sem promessa de retorno e com aviso de risco em toda resposta.
6. **Volume de trabalho:** a proposta é grande. Dividir nas fases P8 a P11 e validar cada uma antes da próxima.
7. **Paridade PC/celular:** todo modo e ação de treino precisa de implementação JS e Dart, com o mesmo texto e o mesmo comportamento.

### 11.10 Decisões a confirmar com o usuário antes de implementar

1. Os acessos Núcleo de IA, Voz e palavra de ativação e Módulos do sistema podem sair da tela principal e ficar só no menu lateral/configurações, ou algum deve ficar como ícone compacto?
2. Os Comandos rápidos podem virar sugestões dentro do chat vazio, ou devem ficar no menu?
3. A troca automática para Personal (e para outros modos) pode acontecer sozinha com aviso, ou o JARVIS deve só perguntar antes de trocar?
4. O modo Normal continua sendo o padrão ao abrir o app?
5. No modo Personal, a aba Treinos deve ser uma aba de verdade dentro do chat ou um painel lateral no PC e uma aba no celular?
6. Para “analisar treino”, a análise deve funcionar só com regras locais (sem provedor) e melhorar com provedor, ou só deve existir com provedor configurado?

*Adição feita em 30/12/2026. P8 implementada em 30/12/2026 (não commitada).*


### 11.11 Decisões do usuário (30/12/2026) e status da P8

Respostas às perguntas de 11.10:

1. **Acessos compactos no menu:** Núcleo de IA, Voz e palavra de ativação e Módulos do sistema saem da tela principal e ficam no menu lateral (gaveta) e nas configurações.
2. **Comandos rápidos:** viram sugestões dentro da Área de Chat (mudam conforme o modo); não ficam mais como cartão na tela principal.
3. **Troca automática:** acontece sozinha **com aviso** e com ação para voltar ao Normal; o usuário pode desligar nos ajustes.
4. **Modo padrão:** **Normal** ao abrir o app.
5–6. Aba Treinos e análise local do treino serão decididas na P10.

**P8 — CONCLUÍDA em 30/12/2026 (não commitada).** Entregue:
- Celular: `command_center.dart` sem os cartões antigos, com Área de Chat, chips de modos, sugestões e botão de Mudo; `home_screen.dart` embute a conversa (`VoiceConversationPage(embutida: true)`) sem abrir outra tela, com cabeçalho de voltar e Mudo; troca automática com aviso e opção de voltar; `drawer.dart` com os acessos no menu (chaves de teste); `modo_chat_store.dart` guarda o modo (padrão Normal) e a opção de troca automática.
- PC/web: `index.html` com `#chat-modos` e `#modo-chat-status`; `style.css` com os estilos; `app.js` com troca por toque, persistência e detecção de assunto com aviso.
- Núcleo puro: `modos_chat.js` e `flutter_app/lib/core/modos_chat.dart` (5 modos, sugestões, detecção e mensagem de troca).
- Testes: `tests/test_modos_chat.js`, `flutter_app/tool/modos_chat_test.dart`, `flutter_app/test/chat_principal_test.dart` e `tests/test_chat_area_p8.py`; os três primeiros estão registrados no `test:all`/`test_dart_core.py`/`flutter test` e `modos_chat.js` entrou em `build.files`.
- Observação: a postura de conversa de cada modo (prompts e atalhos) entra na P9; a P8 entrega a barra, o estado padrão Normal, a persistência e a troca automática com aviso.


### 11.12 P9 — CONCLUÍDA em 30/12/2026 (não commitada)

- **Núcleo puro (paridade JS/Dart):** `instrucaoModo`, `intencaoModoChat`, `respostaLocalModo` e `descricaoModo` em `modos_chat.js` e `modos_chat.dart`.
  - Postura própria para Estudo (professor que explica e aprofunda), ENEM (foco no exame e na redação, sem inventar edital/nota), Investimento (educador financeiro: riscos, sem prometer rendimento e sem recomendação individual) e Personal (treinador de academia/calistenia, sem diagnóstico ou tratamento de lesão). Normal não acrescenta instrução.
  - Troca por texto e voz: “modo Estudo”, “coloca o modo Personal”, “muda para o modo ENEM”, “modo investimento”, “volta para o normal”, “sair do modo” e ligar/desligar a troca automática. “modo academia” continua abrindo a tela do Modo Academia (P3).
  - Sem provedor, cada modo responde com regra local e avisa que a resposta completa precisa dele.
- **PC/web:** `promptSistema()` inclui a postura do modo ativo; `comandoRapido` troca o modo por texto e voz (com fala de confirmação e atualização da barra); `brainLocal` usa a resposta local do modo.
- **Celular:** `montarMensagens` recebe a instrução do modo; `voice_conversation_page.dart` troca o modo por texto/voz (antes de abrir telas), guarda em `ModoChatStore`, avisa a tela principal e, sem provedor, responde localmente. `home_screen.dart` repassa a troca de modo do chat embutido.
- **Testes:** `tests/test_modos_chat.js` e `flutter_app/tool/modos_chat_test.dart` ampliados; novo `flutter_app/test/modos_chat_p9_test.dart` (6 testes de widget, incluindo troca por texto/voz e resposta local dos quatro modos); novo `tests/test_modos_postura_p9.py` registrado no `test:all`.
- **Observação:** a P9 entrega postura, troca por texto/voz e resposta local. O treino semanal completo, editor e análise do treino no modo Personal ficam para a P10.

### 11.13 P10 — CONCLUÍDA em 30/12/2026 (não commitada)

- **Núcleo puro (paridade JS/Dart):** `treino_semanal.js` e `flutter_app/lib/core/treino_semanal.dart`.
  - Plano semanal com os 7 dias, objetivo, origem, horário, intervalo e exercícios do acervo do modo Academia; modelos para perder peso, calistenia, ganhar massa e saúde e resistência.
  - Editar dia (horário, intervalo, nome), remover dia, remover exercício, sugerir outro exercício, sugerir outro treino, adicionar exercício (inclusive em dia de descanso, virando treino próprio), análise local com pontos e sugestões (sem substituir profissional de saúde), treino inspirado que guarda o anterior e opção de voltar.
  - Comandos de texto/voz: “monta um treino para perder peso”, “quero treinos dedicados para calistenia”, “monta meu treino”, “meus treinos/abre treinos”, “analisa meu treino”, “monta um treino inspirado no meu treino”, “muda o treino de quarta para 19 horas”, “aumenta o intervalo para 60 segundos”, “sugere outro exercício para sexta” e “tira a flexão de sexta”. “treino de peito”, “próximo exercício” e “modo academia” continuam na Academia (P3).
- **PC/web:** painel `#painel-treino-semanal` e botão `#btn-treino-semanal` (visível no modo Personal) em `index.html`; estilos em `style.css`; `app.js` carrega `treino_semanal.js`, liga o comando a `comandoRapido`, renderiza o painel e guarda o plano em `localStorage` (`jarvis_treino_semanal`).
- **Celular:** `treino_semanal_store.dart` (SharedPreferences `jarvis_treino_semanal`), `treino_semanal_page.dart` (aba Treinos com montar, edição, remoção, sugestão, adicionar exercício, análise, inspirado e voltar ao anterior), aba “Treinos da semana” no `CommandCenter` e botão no cabeçalho do chat embutido quando o modo é Personal; `voice_conversation_page.dart` trata o treino semanal antes da Academia e abre a aba.
- **Testes:** `tests/test_treino_semanal.js`, `flutter_app/tool/treino_semanal_test.dart`, `flutter_app/test/personal_treino_test.dart` e `tests/test_treino_semanal_p10.py`; registrados em `test:all`, `test:syntax`, `test_dart_core.py`, `build.files` e descobertos pelo `flutter test`.

### 11.14 P11 — CONCLUÍDA em 30/12/2026 (não commitada)

- **Testes dos modos e do treino semanal ampliados (paridade JS/Dart):** `tests/test_modos_chat.js`, `flutter_app/tool/modos_chat_test.dart`, `tests/test_treino_semanal.js` e `flutter_app/tool/treino_semanal_test.dart` agora exercitam as mesmas frases de comando (`FRASES_MODOS_P11` e `FRASES_TREINO_P11`), casos de entrada vazia/nula, limites de horário e intervalo, índices inválidos, exercício inexistente, análise de plano vazio e treino inspirado/voltar.
- **Testes de fluxo (widget):** novo `flutter_app/test/fluxo_modos_treino_p11_test.dart` com 5 testes: chip Personal mostra a aba Treinos e abre a página sem nova rota; sequência “modo Personal” + “monta meu treino”; voz monta calistenia, analisa e monta treino inspirado; conversa embutida com comando de treino sem AppBar; regra de troca automática Normal → Personal com aviso e comando de volta.
- **Conferência de paridade e registros:** novo `tests/test_p11_paridade_registros.py`, registrado em `test:all` e `test:syntax`. Confere frases iguais JS/Dart, textos e ids dos modos e do treino semanal, reaproveitamento do acervo da Academia, chaves de armazenamento iguais, arquivos e registros na esteira.
- **Lista de validação no aparelho:** `docs/VALIDACAO-P11-APARELHO.md` (cópia em `files/VALIDACAO-P11-APARELHO.md`) com itens para celular (tela principal, teclado, rolagem, Mudo, modos, Modo ENEM, troca automática saindo de qualquer modo, treino semanal, voz ao vivo), computador (barra de modos, painel, persistência, Modo ENEM, troca automática de qualquer modo, paridade) e como registrar problemas. Atualizada depois das fases 11.16 (ENEM) e 11.17 (P13).
- **Pendências mantidas fora da P11:** o item “trocar o treino/sessão de hoje” ligado ao dia da semana e a validação em aparelho real continuam dependentes de decisão do usuário; a lista da P11 cobre a conferência manual.

### 11.15 P12 — CONCLUÍDA em 30/12/2026 (não commitada)

- **Núcleo puro (paridade JS/Dart):** `treino_semanal.js` e `flutter_app/lib/core/treino_semanal.dart` agora ligam o treino/sessão de hoje ao dia da semana do plano semanal (item 7 da P10).
  - `diaDaSemana(data)`, `diaDeHoje(plano, data)`, `definirDiaDeHoje(plano, dia, data)`, `proximoDiaTreino(plano, dia)`, `treinoDeHoje(plano, data)`, `criarSessaoDoDia(plano, dia)` e `trocarTreinoDeHoje(plano, dia, data)` (Dart: `diaDaSemanaTreino`, `diaDeHojeTreino`, `definirDiaDeHojeTreino`, `proximoDiaTreino`, `treinoDeHojeSemanal`, `criarSessaoDoDiaTreino`, `trocarTreinoDeHojeSemanal`).
  - O plano guarda `hojeDia` e `hojeData`: a troca do treino de hoje vale só no dia em que foi feita e expira no dia seguinte, voltando ao dia da semana atual.
  - Dia de descanso mostra “Hoje (Dia) é dia de descanso no seu treino semanal.” e o próximo treino do plano.
  - A sessão do dia reaproveita o acervo da Academia (`ACAD.exercicio` / `exercicioAcademiaPorId`), com origem `semanal`; a frase da sessão passou a mostrar “Treino da semana: <nome do treino>.” nos dois lados (`academia.js` e `academia.dart`).
  - Comandos de texto/voz: “treino de hoje”, “qual o treino de hoje”, “o que eu treino hoje”, “abre o treino de hoje”, “troca o treino de hoje para quinta” e “muda a sessão de hoje para sexta”. “treino de peito”, “próximo exercício”, “modo academia” e “o que faço agora” continuam na Academia (P3).
- **PC/web:** novo cartão `#treino-hoje` no painel `#painel-treino-semanal` (mensagem do dia, seletor `#treino-hoje-trocar` com os dias de treino e botão `#treino-hoje-abrir`), estilos `.treino-hoje` em `style.css`; em `app.js`, `renderTreinoHoje`, `abrirTreinoDeHoje` e o tratamento de `sessao` em `responderComandoTreinoSemanal` guardam a sessão em `academia_sessao`, abrem o painel da Academia e falam o resultado.
- **Celular:** cartão “Treino de hoje” em `treino_semanal_page.dart` (chaves `treino-hoje`, `treino-hoje-mensagem`, `treino-hoje-trocar`, `treino-abrir-hoje`); o botão guarda a sessão em `AcademiaStore` e abre `EstudoPage(iniciarEmAcademia: true)`. Em `voice_conversation_page.dart`, quando o comando devolve sessão (“treino de hoje”), ela é guardada e a Academia abre; o resto segue abrindo a aba de treinos.
- **Testes:** `tests/test_treino_semanal.js` e `flutter_app/tool/treino_semanal_test.dart` ganharam a cobertura da P12 com as mesmas frases (`FRASES_HOJE_P12`), datas fixas (segunda, terça, quarta e domingo) e casos de limite (plano vazio, dia de descanso, dia inválido, troca expirada no dia seguinte); novo `flutter_app/test/treino_hoje_p12_test.dart` (6 testes de widget e voz); novo `tests/test_p12_treino_hoje.py` registrado em `test:all` e `test:syntax`, conferindo paridade, telas, voz, registros e roteiro.

### 11.16 ENEM — CONCLUÍDA em 30/12/2026 (não commitada)

- **Núcleo puro novo (paridade JS/Dart):** `enem.js` e `flutter_app/lib/core/enem.dart`.
  - `listarMaterias`, `acharMateria`, `temasMateria` e `perguntasMateria` (Dart: `listarMateriasEnem`, `acharMateriaEnem`, `temasEnem`, `perguntasEnem`) com 12 matérias: Matemática, Português, Biologia, História, Geografia, Artes, Filosofia, Sociologia, Inglês, Física, Química e Redação. Cada matéria tem de 5 a 7 temas que mais caem e 3 perguntas sugeridas.
  - `intencaoEnem` e `responderEnem` reconhecem “matérias do ENEM”, “quais matérias caem no enem”, “o que mais cai em Matemática?”, “temas de biologia do enem”, “me dá uma pergunta de química”, “sugere questões do enem”, além das contas.
  - `resolverContaEnem` resolve contas passo a passo: porcentagem (“25% de 80”), desconto (“desconto de 10% em 90”), aumento (“aumento de 20% em 150”) e expressões com + − × ÷ e parênteses (“12 + 7 * 3”, “(12 + 8) × 2”, “48 dividido por 6”), mostrando cada passo e o resultado. Divisão por zero recebe aviso próprio.
  - Fora do modo ENEM e sem pista no texto, a conta comum segue no cérebro local de sempre; no modo ENEM (ou com “passo a passo”, “conta” ou “como resolver”), a conta sai detalhada.
- **Modos de conversa:** sugestões do modo ENEM atualizadas nos dois lados (“Matérias do ENEM”, “O que mais cai em Matemática?”, “Me dá uma pergunta de Química”, “Como resolver 25% de 80?”, “Corrija minha redação”, “Monte um simulado”; a sugestão antiga “Como cai porcentagem no ENEM?” foi mantida); a resposta local sem provedor agora cita matérias, temas, perguntas e contas passo a passo.
- **PC/web:** `index.html` carrega `enem.js` antes de `app.js`; em `app.js`, `responderComandoEnem` atende os comandos no `comandoRapido` (depois da troca de modo) e `brainLocal` usa `responderEnem` quando o modo ativo é ENEM, antes da resposta local genérica do modo.
- **Celular:** `voice_conversation_page.dart` importa `core/enem.dart`, atende `responderEnem` como comando local depois da troca de modo e, no modo ENEM sem provedor, responde com `responderEnem` antes da mensagem local do modo.
- **Testes:** novo `tests/test_enem.js` e `flutter_app/tool/enem_test.dart` (catálogo, matérias, temas, perguntas, contas passo a passo, casos inválidos e as mesmas frases em `FRASES_ENEM`); novo `flutter_app/test/enem_modo_test.dart` (8 testes de widget e voz sem provedor); novo `tests/test_enem_paridade.py`, registrado em `test:all` e `test:syntax`, conferindo paridade JS/Dart, telas, voz, registros e roteiro. `build.files` ganhou `enem.js` e `test_dart_core.py` ganhou `tool/enem_test.dart`.

### 11.17 P13 — CONCLUÍDA em 30/12/2026 (não commitada)

- **Troca automática saindo de qualquer modo:** antes a detecção por assunto só rodava quando o modo ativo era o Normal. Agora funciona a partir de qualquer modo (Normal, Estudo, Personal, ENEM ou Investimento), trocando para o modo do assunto detectado com aviso e opção de voltar ao modo anterior. Se o assunto for do próprio modo ativo, nada muda e nenhum aviso aparece; comandos explícitos de modo (“modo Estudo”, “volta para o normal”, ligar/desligar a troca automática) continuam com o comando próprio e não passam pela troca automática.
- **Núcleo puro (paridade JS/Dart):** `detectarTrocaModo(texto, modoAtual)`, `rotuloVoltarModo(anterior)` e `avisoTrocaModo(modo, anterior)` em `modos_chat.js`; `detectarTrocaModoChat`, `rotuloVoltarModoChat` e `avisoTrocaModoChat` em `modos_chat.dart`.
  - Textos do aviso: “Modo Personal ativado porque o assunto é academia. Toque em Estudo para voltar.” e “Modo Estudo ativado. Toque em Personal para voltar.” (o nome do modo anterior entra na frase).
  - Rótulos do botão: “Voltar ao Normal”, “Voltar ao Estudo”, “Voltar ao Personal”, “Voltar ao ENEM”, “Voltar ao Investimento”.
- **PC/web:** `talvezTrocarModoChat` em `app.js` não exige mais o modo Normal; ignora comandos explícitos de modo, detecta a troca com `detectarTrocaModo(t, atual)` e mostra o aviso de `avisoTrocaModo(detectado, atual)`; os botões de modo continuam servindo para voltar ao anterior.
- **Celular:** `home_screen.dart` troca a partir de qualquer modo com `detectarTrocaModoChat(texto, atual)`, mostra o aviso `avisoTrocaModoChat(detectado, atual)` e o botão do aviso usa `rotuloVoltarModoChat(atual)`; `_voltarModoAnterior` restaura e guarda o modo anterior no aparelho. A trava do modo Normal e o antigo `_voltarModoNormal` foram removidos.
- **Testes:** `tests/test_modos_chat.js` e `flutter_app/tool/modos_chat_test.dart` ganharam o bloco P13 com a troca a partir de cada modo, o mesmo modo sem troca, os textos de aviso e os rótulos de voltar; novo `flutter_app/test/troca_modo_auto_test.dart` (4 testes de regra e de tela com aviso, guarda e botão de voltar); novo `tests/test_troca_modo_auto.py` registrado em `test:all` e `test:syntax`, conferindo núcleo, PC, celular, teste de widget, registros e roteiro. O contrato da P8 foi ajustado para os novos nomes usados na tela principal.

### 11.18 P2 — CONCLUÍDA em 30/12/2026 (não commitada)

- **Decisão P2.3 registrada (sem arquivo novo):** não foi criado `chat_visual.js`, `chat_visual.dart` nem `chat_visual_page.dart`. A P2 usa a visão que já existe (câmera, análise, balões sobre a imagem e pergunta sobre a análise) e só liga o comando de voz "o que você vê".
- **PC/web (`hermes.js`, `app.js`):**
  - `RX_VISAO` passou a reconhecer "o que você vê", "o que você está vendo", "o que está vendo", "me diz o que você vê", "fala o que você vê" e variações com "vc"; `Hermes.visao.pedido(texto)` expõe a mesma regra para os testes.
  - `analisarVisao` agora espera o primeiro quadro da câmera (`esperarQuadroVisao`, até 2 s) antes de tirar a foto; o fluxo real abre a visão, liga a câmera, captura e analisa o quadro, desenha os balões sobre a imagem e fala o resumo (via `Hermes.visao.descrever`).
  - Frases comuns ("o que você acha do filme", "como faço um bolo") continuam indo para a conversa, sem abrir a câmera.
- **Celular (`core/mapa_voz.dart`, `services/abrir_tela.dart`, `services/visao_page.dart`, `services/voice_conversation_page.dart`):**
  - `frasesChatVisual` e `pedeChatVisual(texto)` reconhecem as mesmas frases do PC; `voice_conversation_page.dart` trata o pedido antes de abrir tela e chama `AbrirTela.abrir(TelaJarvis.visao, assunto: 'olhar')`.
  - `abrir_tela.dart` abre `VisaoPage(analisarAoAbrir: true)`; a tela Visão abre a câmera, tira a foto, analisa, mostra os balões e fala o resumo por `resumoFaladoVisao` (mesma frase base "Identifiquei …" do web), com voz do JARVIS ou função injetada nos testes.
  - Sem consentimento de imagens ou sem provedor com visão, a câmera não abre, nada é enviado e o JARVIS avisa e fala o motivo.
- **Testes:** `tests/test_visao_nova.js` e `flutter_app/tool/mapa_voz_test.dart` ganharam a mesma lista `FRASES_CHAT_VISUAL` (frases que pedem a visão e frases comuns que não pedem); novo `flutter_app/test/chat_visual_test.dart` (4 testes: regra e resumo falado, fluxo com câmera e analisador falsos, sem consentimento e sem provedor); novo `tests/test_p2_chat_visual.py`, registrado em `test:all` e `test:syntax`, conferindo PC, celular, paridade das frases, testes, registros e roteiro.
- **Lista de validação:** `docs/VALIDACAO-P11-APARELHO.md` (cópia em `files/`) agora tem itens de chat visual por voz no celular e no computador (abre a visão, balões, fala o resumo, frases iguais, sem autorização e sem provedor).

### 11.19 P1 — CONCLUÍDA em 30/12/2026 (não commitada)

- **Decisão:** o detector Dart puro já existia (`core/palma_voz.dart`, paridade com `escuta_voz.js`); a P1 liga esse detector ao microfone, à opção no aparelho e à tela principal do Flutter, com a mesma regra do PC.
- **Núcleo puro (`core/palma_voz.dart`):** `chavePalmaAtivar` (`palma_ativar`, a mesma do PC), `palmaPermitida` (ligada, sem KWS, sem escuta pela Groq, sem mudo e sem microfone ocupado — a condição do `armarPalma` do PC), `pcm16ParaAmostrasPalma` e `DetectorPalmaPcm` (alimenta o `DetectorPalma` em blocos de 20 ms a partir de PCM16, guardando o resto e o byte ímpar entre pedaços).
- **Serviço (`services/palma_service.dart`):** `PalmaController` com a opção desligada por padrão e gravada em `palma_ativar`; usa o microfone pelo gravador do app (PCM16, 16 kHz, mono, sem ganho automático); `atualizar` arma só quando permitido e solta o microfone ao detectar a palma ou ao perder a condição; `aoDetectar` recebe o evento com pico e nível em dB. `jarvisPalmaController` fica único em `ui_common.dart` e é exportado em `main.dart`.
- **Tela “Voz e palavra de ativação” (`kws_settings_page.dart`):** interruptor “Acordar com uma palma” com o mesmo texto do PC (consumo de bateria, conflito com a palavra de ativação e com a escuta pela Groq, nenhum áudio gravado ou enviado), gravando a opção no aparelho e armando/soltando na hora; o erro de permissão aparece na própria tela.
- **Tela principal (`home_screen.dart`):** arma a palma ao abrir, quando o KWS não está ouvindo (`KwsPhase.listening`), a conversa não está aberta, o microfone não está mudo e a aba de treinos não está aberta; ao detectar, toca o bipe, vibra e abre a conversa já ouvindo (`ouvirAoAbrir` em `voice_conversation_page.dart`); ao fechar a conversa, voltar ao app ou sair, solta o microfone e rearma quando permitido. Não há escuta contínua pela Groq no celular; o indicador segue falso e quem bloqueia é o KWS ou o microfone ocupado.
- **Testes:** `tool/palma_voz_test.dart` ampliado (regra de conflito, chave igual ao PC, PCM16 fatiado em pedaços ímpares, byte ímpar e limpeza) e novo `test/palma_flutter_test.dart` (6 testes de controlador e tela: padrão desligado, gravação, detector recebendo áudio e disparando uma vez, conflitos, permissão negada e interruptor na tela de voz); novo `tests/test_p1_palma_flutter.py`, registrado em `test:all` e `test:syntax`, conferindo paridade PC/celular, serviço, telas, testes, registros e roteiro.
- **Lista de validação:** `docs/VALIDACAO-P11-APARELHO.md` (cópia em `files/`) ganhou a seção de acordar com uma palma no celular e no PC (opção visível e desligada por padrão, guardada, sem conflito com KWS/Groq, bipe e conversa, falso disparo e bateria).

### 11.20 P4 — CONCLUÍDA em 30/12/2026 (não commitada)

- **Decisão:** a P4 é só lógica pura, sem detector real. A detecção de mãos por câmera (MediaPipe Hands) não está instalada; o módulo define os gestos, o mapeamento e o modo, e diz isso com honestidade (“Detecção de mãos requer modelo que não está instalado.”).
- **Núcleo web (`gestos_mao.js`):** 4 gestos (pinça → zoom, mão direita → avançar, mão esquerda → voltar, dois toques → clique), 4 ações, `mapearGestoGestosMao`, e o modo gestos de mão com `ativarModoGestosMao`, `desativarModoGestosMao`, `expirarGestosMao` (timeout de 5 minutos = 300000 ms), `reconhecerGestoGestosMao` (gesto desconhecido é recusado, gesto não renova o timeout) e feedback visual em texto em cada passo. Não acessa a câmera e não grava imagem (`LIMITES_GESTOS_MAO`).
- **Paridade Dart (`core/gestos_mao.dart`):** mesmos ids, nomes, descrições, textos, timeout, regras de estado e reconhecimento de voz; mesmas funções em camelCase. `tests/test_gestos_mao.js` e `tool/gestos_mao_test.dart` rodam as mesmas 79 verificações e as mesmas frases (`FRASES_VOZ_GESTOS_MAO`).
- **Voz no PC (`app.js`, `hermes.js`, `index.html`):** “Jarvis, modo gestos de mão” ativa, “desativar gestos de mão” desliga e “estado dos gestos de mão” informa o tempo restante e o limite. `GESTOS_MAO` fica registrado em `index.html` e no pacote (`build.files`); o Hermes ganhou a habilidade `gestos_mao`; o comando não confunde com “Gestos e modo noturno” (virar o celular).
- **Voz no celular (`core/mapa_voz.dart`, `voice_conversation_page.dart`):** as mesmas frases (`frasesGestosMao`) passam pelo mesmo núcleo puro e respondem com a mesma fala e o mesmo registro; o mapa da voz cita “modo gestos de mão e desativar gestos de mão”. “modo gestos de mão” vem antes de abrir tela para não cair em “gestos e modo noturno”.
- **Testes e registros:** `tests/test_gestos_mao.js` (79 verificações), `tool/gestos_mao_test.dart` (79 verificações, em `tests/test_dart_core.py`), `tests/test_intencao.js` (frases, habilidade do Hermes e `index.html`) e novo contrato `tests/test_p4_gestos_mao.py`, registrado em `test:all` e `test:syntax`. `test_empacotamento.py` confere o script no pacote.
- **Lista de validação:** `docs/VALIDACAO-P11-APARELHO.md` (cópia em `files/`) ganhou a seção de gestos de mão no PC e no celular (ativar/desativar/estado, texto honesto sem modelo, 5 minutos, gestos e ações, nada de câmera). A detecção real com a câmera continua fora desta fase.

### 11.21 P5 — CONCLUÍDA em 30/12/2026 (não commitada)

- **Decisão (P5.0):** o usuário autorizou o toque por coordenada em 29/12/2026 (seção 2.8). A P5 fica só na lógica pura: não altera `JarvisAcessibilidade.java` e não usa `dispatchGesture` de verdade. O toque por coordenada só registra o pedido e cita o aviso honesto ("Toque por coordenada requer serviço de acessibilidade (dispatchGesture), que não está disponível neste ambiente."). A regra de `tests/test_v1_32_0.py` foi revisada para permitir `dispatchGesture` apenas no cursor de mão (`cursor_mao`).
- **Núcleo web (`cursor_mao.js`):** 5 ações (mover, clicar, arrastar, tocar por coordenada, zoom); estado do cursor com posição, visibilidade, arrasto, alvo, último gesto, última ação e feedback; `estadoInicialCursorMao` (centro da tela 1920x1080), `moverCursorMao`, `clicarCursorMao`, `iniciarArrastoCursorMao`, `soltarArrastoCursorMao`, `tocarCoordenadaCursorMao`, `definirAlvoCursorMao`, `gestoParaAcaoCursorMao`, `aplicarGestoCursorMao`, `pedidoVozCursorMao`, `textoEstadoCursorMao`. Coordenadas fora da área visível são recusadas.
- **Paridade Dart (`core/cursor_mao.dart`):** mesmos ids, nomes, descrições, textos, regras de área e mapeamento de voz; mesmas funções em camelCase. `tests/test_cursor_mao.js` e `tool/cursor_mao_test.dart` exercitam as mesmas frases (`FRASES_VOZ_CURSOR_MAO`).
- **Integração com `gestos_mao.js` (P5.3):** pinça → zoom, dois toques → clique, mão direita → mover 40 px à direita, mão esquerda → mover 40 px à esquerda. A lógica não acessa câmera e não grava imagem.
- **Registros:** `index.html` carrega `cursor_mao.js` depois de `gestos_mao.js` e antes de `app.js`; `package.json` (`build.files`, `test:all`, `test:syntax`) e `tests/test_dart_core.py` incluem o módulo e o teste puro. Novo contrato `tests/test_p5_cursor_mao.py`, registrado em `test:all` e `test:syntax`.
- **Limite declarado:** o controle real do celular com a mão requer serviço de acessibilidade (dispatchGesture) e detecção de mãos (MediaPipe), que não estão disponíveis neste ambiente. O módulo define a lógica; a execução real depende do ambiente.

### 11.22 P6 — CONCLUÍDA em 30/12/2026 (não commitada)

- **Conferência final da voz:** academia, ENEM, Investimento, modos de conversa, gestos de mão e cursor de mão estão ligados à voz no PC (`app.js`, `hermes.js`) e no celular (`mapa_voz.dart`, `voice_conversation_page.dart`), com as mesmas frases exercitadas nos testes puros dos dois lados.
- **Cursor de mão (P5/P6):** ganhou ligação de voz nos dois lados (`CURSOR_MAO`/`cursorMao` no PC, `_modoCursorMao`/`executarPedidoVozCursorMao` no celular), com habilidade `cursor_mao` no Hermes e frases em `mapa_voz.dart` (`frasesCursorMao`).
- **Sem conflito:** “modo gestos” e “abre os gestos” continuam sendo a tela “Gestos e modo noturno”; “modo cursor de mão” não confunde com gestos antigos.
- **Registros:** `tests/test_intencao.js` e `tests/test_p6_voz.py` (registrado em `test:all` e `test:syntax`) conferem o wiring; `tests/test_comandos_compostos.js` segue verde.
- **Limite honesto mantido:** gestos e cursor dizem que a detecção real (MediaPipe) e o toque por coordenada (dispatchGesture) não estão disponíveis neste ambiente.

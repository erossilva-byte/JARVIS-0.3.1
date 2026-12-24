# Inventário de funções — J.A.R.V.I.S. Nova

Estado em 2026-11-11, branch `work/1.48.0-fase2-consolidacao`, após o ajuste 008.
Gerado por leitura do código (registro `ACOES`, plugins Java, services Dart, workflows). **Não é inventário de campo**: nada aqui foi testado em aparelho nesta auditoria.

Estados: **Verificada** (teste real com evidência) · **Parcial** (funciona com limites) · **Com falha conhecida** · **Não implementada** · **Fora de escopo** · **Não verificado** (existe no código, sem teste de campo).

## Núcleo e IA

| Função | Android | Windows | Estado | Evidência | Requisito | Limitações |
|---|---|---|---|---|---|---|
| Conversa com provedores de nuvem | Sim | Sim | Parcial | `app.js`, `hermes.js`, testes de motor | chave do usuário | Sem teste com chaves reais |
| Failover entre provedores | Sim | Sim | Parcial | `app.js` | ≥1 chave | Ordem de prioridade fixa em código |
| IA local Gemma 3 1B (.task) | Sim | Não | Parcial | `JarvisLocalAIPlugin.java`, `MODELOS-IA-LOCAL.md` | modelo importado | ~529 MB, CPU, sem streaming |
| Agentes especializados | Sim | Sim | Parcial | `agentes.js`, `tests/test_agentes.js` | provedor | Sem verificação de resultado no campo |
| Planos multi-etapas | Sim | Sim | Parcial | `plano.js`, `docs/REGISTRO-1.31.0.md` | provedor | Sem retomada após morte do processo |
| Personalidade e humor | Sim | Sim | Parcial | `humor.js`, `identidade.js` | — | Calibragem não avaliada por humano |
| Cofre de chaves de API | Sim | Sim | Verificada (código e testes) | `JarvisUtilPlugin.java` (AES-256-GCM + AndroidKeyStore), `platforms/desktop/main.js` (`safeStorage`, `0o600`, troca atômica), `tests/test_secure_keys.py` | — | Sem teste em aparelho/Windows real |
| PIN e código de recuperação | Sim | Sim | Verificada (código e testes) | `app.js` PBKDF2-SHA256, sal por instalação, 120k iterações, migração do hash antigo | — | Sem teste de digitação no aparelho |
| Biometria de voz (perfil vocal) | Sim | Não | Parcial | `identidade.js` AES-GCM com **chave local** | microfone | Chave no mesmo armazenamento: ofuscação, não cofre |
| Modo offline | Sim | Parcial | Parcial | `MODO-OFFLINE.md`, `seguranca.js` | — | Depende de pacote de voz do aparelho |

## Voz

| Função | Android | Windows | Estado | Evidência | Requisito | Limitações |
|---|---|---|---|---|---|---|
| KWS local sherpa-onnx | Sim | Não | Parcial | `JarvisKwsEngine.java` | RECORD_AUDIO | Modelo **inglês**; precisão pt-BR não medida |
| KWS no Flutter | Sim (branch) | Não | Não verificado | `KwsForegroundService.kt`, `kws_bridge.dart`, 23 testes | microfone | Nunca executado em aparelho |
| Hotword em português (frases escolhidas) — ajuste 098 | Sim (branch) | Não | Não verificado | `core/hotword_portugues.dart`, `hotword_store.dart`, `JarvisKwsEngine.gravarPalavrasChave`, `tests/test_hotword_portugues.py` | microfone | Modelo inglês: “Ei/Oi/Alô/Olá Jarvis” são opcionais e o acerto não foi medido em voz real |
| Serviço de escuta em segundo plano | Sim | Não | Parcial | `JarvisService`, `patch_manifest.py` | FOREGROUND_SERVICE_MICROPHONE | Restrições Android 14+/HyperOS não validadas |
| STT pt-BR | Sim | Sim | Parcial | `escuta.js`, `JarvisVozPlugin.java` | RECORD_AUDIO | On-device depende do aparelho |
| TTS pt-BR | Sim | Sim | Parcial | `fala.js`, `voz_motor.js` | pacote de voz | Voz masculina grave não garantida |
| Barge-in / interrupção | Sim | Sim | Parcial | `voz_motor.js` | — | Sem medição de eco |

## Aparelho conectado (Flutter, versão 1.60.0)

| Função | Android | Windows | Estado | Evidência | Requisito | Limitações |
|---|---|---|---|---|---|---|
| Relógio próprio por contato 67/68 | Sim | Não | Verificada (cálculo e tela) | `core/circuito.dart` (`relogioDoContato`, `temposContato`), `tool/circuito_test.dart` grupos 53–57, `test/circuito_page_test.dart` | — | Passos de 1 s; sem teste em aparelho |
| Aviso "JARVIS ATIVO" no segundo plano | Sim | Não | Não verificado | `MainActivity.kt` (`acao=ativo`), `home_screen.dart` (`jarvis-ativo`), `AparelhoService.ativarEmSegundoPlano` | microfone | Não exercitado com o app fechado |
| Leitura de notificações | Sim | Não | Não verificado | `JarvisNotificacaoListener.kt`, `aparelho_page.dart` | acesso a notificações | Sem teste em aparelho; lista só em memória |
| Mensagem por qualquer app | Sim | Não | Parcial | `core/aparelho.dart` (`appsMensagem`, `interpretarMensagem`), `JarvisAparelho.kt` (`enviarMensagem`), `tool/aparelho_test.dart` | permissão do app/SMS | Apps de terceiros não enviam sozinhos; só SMS sai direto |
| Controle do Spotify | Sim | Não | Parcial | `JarvisAparelho.kt` (`spotify`, `tocarFaixa`, `verificarFaixa`, `MediaController`), `interpretarSpotify`, `uriSpotify`, `faixaConfere` | sessão ativa + acesso a notificações | Música pedida toca por `MEDIA_PLAY_FROM_SEARCH`; faixa exata só com link `spotify:track:…`; confirmação em até 8 s |
| Contatos e ligações | Sim | Não | Não verificado | `JarvisAparelho.kt` (`buscarContatos`, `ligar`) | READ_CONTACTS, CALL_PHONE | Sem teste em aparelho |
| Status e ajustes básicos | Sim | Não | Parcial | `JarvisAparelho.kt` (`status`, `abrirAjustes`), `EstadoAparelho.descrever` | — | Só leitura de status; abrir ajustes depende do aparelho |
| Ficha a partir de contato | Sim | Não | Verificada (modelo) | `fichaDeContato`, `perguntasBasicasPessoa`, `aparelho_page.dart`, `PessoasStore` | consentimento | Ficha nasce vazia; sem teste em aparelho |

## Memória e pessoas

| Função | Android | Windows | Estado | Evidência | Requisito | Limitações |
|---|---|---|---|---|---|---|
| Cofre de notas temático | Sim | Sim | Parcial | `memoria.js` (`localStorage`), `tests/test_memoria_md.js` (gravação e leitura reais dos `.md` em disco, separador `---` preservado) | — | **Não é cofre Obsidian em disco**; texto puro no armazenamento local |
| Busca semântica local | Sim | Sim | Parcial | `memoria.js` (hash+cosseno) | — | Embedding por hash, não modelo |
| Cofre real via SAF (Fase 7B) | Não | Não | Não implementada | — | permissão de pasta | WAL, FTS5, conflitos ausentes |
| Fichas de pessoas | Sim | Sim | Parcial | `pessoas.js`, `tests/test_pessoas.js` | consentimento | Sem criptografia dedicada |
| Reconhecimento facial local | Não | Não | Não implementada | — | câmera | Sem modelo facial integrado |
| Identificação por voz | Sim | Não | Parcial | `JarvisVozPlugin.java`, `test_pessoas_voz.js` | microfone | Perfil vocal simples |

## Ações do dispositivo (registro `ACOES`, 55 entradas)

| Função | Android | Windows | Estado | Evidência | Requisito | Limitações |
|---|---|---|---|---|---|---|
| Hora, clima, pesquisa | Sim | Sim | Verificada (motor) | `ACOES` risco 0 | rede (clima) | Clima depende de API |
| Abrir app, volume, lanterna e alarme | Sim | Parcial | Parcial | `flutter_app/lib/core/comandos_android.dart`, `JarvisComandos.kt`, `tests/test_comandos_android.py` | nenhuma permissão nova | Só quatro ações de baixo risco; não fecha apps, não alterna Wi-Fi/dados e não envia SMS/ligações; sem teste em aparelho |
| Ligações e SMS | Sim | Não | Parcial | `ACOES` risco 2 | CALL_PHONE | Confirmação obrigatória |
| WhatsApp com texto pronto | Sim | Sim | Parcial | `ACOES` risco 2 | — | Envio final é do usuário |
| Acessibilidade (clicar/digitar/rolar) | Sim | Não | Parcial | `JarvisAcessibilidade.java` | serviço opt-in | Não validado contra blocklist em campo |
| Notificações (ler/responder) | Sim | Não | Parcial | `JarvisNotificationListener.java` | acesso especial | Resposta só com ação rápida |
| Alarmes e lembretes | Sim | Parcial | Parcial | `JarvisAlarmScheduler.java` | SCHEDULE_EXACT_ALARM | Alternativa quando negado |
| Bloquear tela | Sim | Sim | Parcial | `ACOES` risco 2 | acessibilidade | Sem admin do dispositivo |
| Desligar PC | Não | Sim | Não verificado | `ACOES` risco 3 | — | `powershell.exe` |
| Fechar outros apps | Sim | — | Parcial | `MODO-OFFLINE.md` | — | Android não permite |

## Interface e plataforma

| Função | Android | Windows | Estado | Evidência | Requisito | Limitações |
|---|---|---|---|---|---|---|
| Interface atual (Capacitor/Web) | Sim | Electron | Verificada (CI) | `index.html`, `style.css` | — | **Contraria a regra 15 do prompt** |
| Interface Flutter nativa | Sim (branch) | Sim (branch) | Parcial | `lib/` em 9 módulos (`main`, `home_screen`, `command_center`, `catalog`, `ui_common`, `hologram`, `pages`, `systems_view`, `drawer`) | — | Núcleo, Sistemas, Ajustes e Provedores |

## Arquivos, CAD e desenvolvimento

| Função | Android | Windows | Estado | Evidência | Requisito | Limitações |
|---|---|---|---|---|---|---|
| Arquivos (criar/editar/analisar) | Sim | Sim | Parcial | `arquivos_dev.js`, `platforms/desktop/arquivos.js`, `tests/test_arquivos_dev.js` (PDF/DOCX/XLSX/CSV/ZIP revalidados por leitor independente) | seletor | Sem OCR embarcado; ponte do Electron sem teste |
| Sandbox de execução | Sim | Sim | Parcial | `sandbox.js`, `tests/test_sandbox.js` (limites e isolamento por contrato) | — | Sem isolamento de SO; execução real em navegador não exercitada |
| CAD próprio (`.cad` JSON) | Sim | Sim | Parcial | `cad.js`, `cad_projeto.js`, `CAD-MOBILE.md` | — | Primitivas facetadas, sem B-rep |
| CADeSIMU importar/exportar | Sim (leitura) | Não | Parcial | `flutter_app/lib/services/cadesimu_cad.dart`, `cadesimu_page.dart`, `tests/test_cadesimu_flutter.py`, `tests/test_cadesimu_sonda.py` | seletor do sistema | Leitura somente; não edita, não simula e não gera netlist; exportação 10B bloqueada até tabela de pinos e teste no CADeSIMU oficial |
| Simulador de circuitos DC com comando por contator | Sim | Não | Verificado no código | `flutter_app/lib/core/circuito.dart`, `circuito_page.dart`, `tool/circuito_test.dart` (20 grupos), `test/circuito_page_test.dart` (6 testes) | — | Só DC linear, sem motor nem CA; CADeSIMU em si não foi embutido |
| Git/GitHub integrado | Não | Parcial | Não verificado | `pc.js` | token | Não auditado nesta fase |

## Entrega

| Função | Android | Windows | Estado | Evidência | Requisito | Limitações |
|---|---|---|---|---|---|---|
| APK debug pelo CI | Sim | — | Verificada | `build-apk.yml` #66 verde; compilação Android 36 verde no CI `42923146108` | — | Só debug |
| Release assinada | Sim | Sim | Parcial | `patch_gradle.py`, `release-apk.yml` (secrets + recusa de `CN=Android Debug`) | 4 secrets | Workflow só roda em tag; falta configurar os secrets |
| Atualização in-app | Sim | Sim | Parcial | `JarvisUpdatePlugin.java` | REQUEST_INSTALL_PACKAGES | Conflita com a Fase 10C |
| Paridade Windows em Flutter | — | Não | Não implementada | — | — | Só existe em Electron |

## O que mudou desde o relatório anterior

- **Release assinada**: de *com falha conhecida* para *Parcial* — assinatura separada da de debug, dependente dos secrets.
- **Android SDK**: `compileSdk`/`targetSdk` em 36; AGP 8.13, Gradle 8.13.
- **Chave de assinatura fora do repositório**: `.gitignore` cobre `*.jks`/`*.keystore` e um teste reprova se alguma chave de release for versionada.
- **Matriz de capacidades do Flutter (2026-11-11)**: dos 21 módulos do catálogo, 1 implementado (Provedores de IA), 3 parciais (Voz/KWS, Avatar 3D, Segurança), 16 não migrados e 1 fora de escopo; fonte em `docs/MATRIZ-CAPACIDADES-FLUTTER.md`.
- **Contrato de conversa auditado (2026-11-11)**: rota do turno verificada no código (Core → projetista → pessoas → Hermes → IA), persona/humor injetados por `promptSistema()`, histórico por `COGNICAO.selecionarHistorico()` e ação sensível sempre por `executarSeguro()` (risco ≥ 2 confirma; ≥ 3 pede PIN). Corrigidos o histórico fora de ordem e a checagem de repetição que nunca disparava; fonte em `docs/relatorios/2026-11-11_006_contrato-de-conversa.md`.
- **Credenciais auditadas (2026-11-11)**: chaves de API no AndroidKeyStore (AES-256-GCM) no Android, `safeStorage` com arquivo `0o600` e troca atômica no desktop, falha fechada sem cofre e remoção da cópia em claro migrada; PIN e recuperação em PBKDF2-SHA256 com sal e 120k iterações; biometria de voz e memória pessoal **não** têm cofre de hardware (chave local / texto puro) e assim estão declaradas. Fonte em `docs/relatorios/2026-11-11_007_persistencia-de-credenciais.md`.
- **Cofre Obsidian em disco (2026-11-11)**: o formato por tópico (`Memoria/*.md`) foi exercitado com arquivos reais — gravados em pasta temporária, relidos e reimportados, com acentos preservados, nomes saneados (barra não vira pasta) e reimportação idempotente. A importação deixou de truncar a nota no primeiro separador `---` do corpo, que antes descartava o texto seguinte em silêncio; regressões travadas em `tests/test_memoria_md.js`. Ponte de pasta do Electron e SAF do Android seguem sem teste. Fonte em `docs/relatorios/2026-11-11_008_cofre-obsidian-em-disco.md`.
- **Visão e pessoas (2026-11-11)**: `visao_contexto.js` descartava todos os atributos que a análise visual trazia (`atributos: {}` fixo), então `comparar()` nunca encontrava diferença e a resposta caía sempre em "sem dados". Os atributos passaram a ser copiados com saneamento (chave/valor curtos, só texto ou número, teto de 12) e com a mesma regra da marca: sem evidência legível, não são mantidos. O teste do contexto visual, que injetava atributos à mão antes de comparar, passou a exercitar o caminho real e foi de 13 para 16 grupos. `pessoas.js` foi sondado (acento, caixa, apelido, ambiguidade, exportar/importar) sem defeito encontrado. Fonte em `docs/relatorios/2026-11-11_010_visao-e-pessoas.md`.
- **Ponte CADeSIMU (2026-11-11)**: `conferirTrocaCadesimu()` reprovava o projeto com ID repetido **sem nenhum item do checklist reprovado** — a pendência era empurrada direto na lista, e o relatório, que imprime o checklist, mostrava "1 pendência" seguido de todas as linhas OK. O ID repetido virou item próprio (`sem ID repetido`), com o ID no detalhe, e o teste passou a exigir que toda pendência corresponda a uma verificação reprovada. Fonte em `docs/relatorios/2026-11-11_011_cadesimu.md`.
- **Arquivos e sandbox (2026-11-11)**: o motor de arquivos do app (`arquivos_dev.js`) ganhou teste de comportamento que não confia no próprio módulo — os bytes de PDF, DOCX, XLSX, CSV e ZIP são reabertos por um leitor escrito no teste, com CRC recalculado e parser de CSV independente. As bordas do motor do PC foram conferidas em pasta temporária real: caminho fora da pasta recusado, `apagar ~` recusado, nenhum `.tmp` sobrando e nada criado fora da raiz. Fonte em `docs/relatorios/2026-11-11_009_arquivos-e-sandbox.md`.
- **CI da branch verde no commit `20168c8`**: regressão completa, compilação Android 36 e portão Flutter (Android + Windows) no mesmo SHA.
- Nenhuma regressão registrada.

## Interface — camada visual v3 (ajuste 013, 2026-11-12)

| Função | Android | Windows | Estado | Evidência | Requisito | Limitações |
|---|---|---|---|---|---|---|
| Núcleo 3D animado próprio (`nucleo_v3.js`) | Sim | Sim | Parcial | `nucleo_v3.js`, `tests/test_interface_dom.js` (80), suíte 2.353, tela real | nenhum (sem dependência) | Sem medição em aparelho físico |
| Reação do núcleo ao microfone e ao estado | Sim | Sim | Parcial | `--nv`, `body[data-state]`, `MutationObserver` | microfone liberado | Nível vem do app; sem calibração por aparelho |
| Pele visual nova (`nucleo_v3.css`) | Sim | Sim | Parcial | Estilos carregados por último; testes de DOM verdes | navegador com CSS moderno | Sem revisão visual em celular real |
| Transcrição em coluna cheia | Sim | Sim | Verificada | Tela real: área 820×575, cabeçalho acima da lista | — | — |
| Empacotamento dos arquivos novos | Sim | Sim | Verificada | `tests/test_empacotamento.py` exit 0 | — | — |
| Interface 100% Flutter nativa (prompt v2, regra 15) | Não | Não | Não implementada | UI atual em WebView | — | Migração inteira, fora desta entrega |

## Central de provedores — Fase 3 (ajuste 014, 2026-11-12)

| Função | Android | Windows | Estado | Evidência | Requisito | Limitações |
|---|---|---|---|---|---|---|
| Consumo de tokens por provedor (`consumo_ia.js`) | Sim | Sim | Verificada | `tests/test_consumo_ia.js` (23), suíte 2.353, tela real | resposta com campo `usage` | Sem chamada real: sem chave de provedor |
| Registro nos dois caminhos (normal e streaming) | Sim | Sim | Parcial | `anotarConsumo` em `chamar`; `usage` lido no SSE | streaming habilitado | Recuo do `stream_options` não exercitado em rede real |
| Exibição em Ajustes e no diagnóstico | Sim | Sim | Verificada | `#c-consumo-ia`, linha "Consumo de IA (tokens)" | — | — |
| Persistência entre aberturas | Sim | Sim | Parcial | `jv_consumo_ia` no armazenamento local | espaço livre | Não criptografado (são contagens, não conteúdo) |
| Cota restante estimada | — | — | Não implementada | — | API não padroniza | Só o limite informado no erro é mostrado |

## Escolha de motor pelo usuário (ajuste 015, 2026-11-12)

| Função | Android | Windows | Estado | Evidência | Requisito | Limitações |
|---|---|---|---|---|---|---|
| Motor principal e alternativo escolhidos na tela | Sim | Sim | Verificada | `tests/test_hermes.js` (28), suíte 2.361, tela real com gravação e reabertura | ao menos uma chave | Sem chamada real a provedor |
| Respeito à escolha mesmo com o provedor em pausa | Sim | Sim | Verificada | caso de teste do roteador | — | Escolher libera a pausa ao salvar |
| Escolha sem chave é ignorada, sem duplicar a fila | Sim | Sim | Verificada | casos de teste do roteador | — | — |
| Modelo alternativo por provedor | Sim | Sim | Parcial | `modeloRaciocinio`, `modelosVisao`, lista de reserva | — | A escolha ordena provedores, não fixa modelo |

## Delegação entre agentes (ajuste 016, 2026-11-12)

| Função | Android | Windows | Estado | Evidência | Requisito | Limitações |
|---|---|---|---|---|---|---|
| 12 agentes especializados (inclui programação, engenharia, eletrônica) | Sim | Sim | Verificada | `tests/test_agentes.js` (75) | — | Mapeamento por padrão de nome de ação |
| Registro de delegação (`de`, `para`, `tarefa`) no recibo | Sim | Sim | Verificada | teste de recibo | — | — |
| Validação da cadeia antes de concluir (`verificarTarefa`) | Sim | Sim | Verificada | elo ok / incerto / cancelado / aberto | — | Reprovação só aparece em plano; conversa simples valida por etapa |
| Plano reprovado não é anunciado como concluído | Sim | Sim | Parcial | `app.js` + teste estático | — | Sem plano real por falta de chave de provedor |
| Desempenho por agente no diagnóstico | Sim | Sim | Parcial | `porAgente()`, linha "Agentes especializados" | — | Não visto renderizado na tela |

## Modo de desenvolvimento com autorização (ajuste 017, 2026-11-12)

| Função | Android | Windows | Estado | Evidência | Requisito | Limitações |
|---|---|---|---|---|---|---|
| Leitura livre (analisar, testar, exportar, listar) | Sim | Sim | Verificada | `tests/test_modo_dev.js` (17) | — | — |
| Escrita exige autorização ativa (`corrigir`, `criar`, `editar`, `aplicar`, `projeto`) | Sim | Sim | Verificada | porta fechada por padrão | — | Prazo máximo de 240 min |
| Autorização expira sozinha (padrão 30 min) | Sim | Sim | Verificada | relógio simulado 9/11 min | — | — |
| Operação desconhecida negada | Sim | Sim | Verificada | `classe: desconhecida` | — | — |
| Registro de cada tentativa, inclusive recusada | Sim | Sim | Verificada | histórico com `permitido` e motivo | — | 40 entradas |
| Bloqueio de escrita no código do próprio app | Sim | Sim | Parcial | `ehCodigoDoProjeto` + gate em `executarSeguro` | — | Sem IA real; não exercitado na tela |
| Seção de autorização no painel Dev. Arquivos | Sim | Sim | Verificada | conferência na tela 13/11 (desligado → ativo → bloqueado) e em 360/320 px sem sobreposição nem corte | — | WebView, não aparelho físico |

## Painéis em telas pequenas (ajuste 018, 2026-11-13)

| Função | Android | Windows | Estado | Evidência | Requisito | Limitações |
|---|---|---|---|---|---|---|
| Abas das utilidades filtram a seção | Sim | Sim | Verificada | 1 seção visível por aba, em 360 e 320 | — | — |
| Seções das utilidades com respiro lateral | Sim | Sim | Verificada | primeiro elemento em x=14 | — | — |
| Abas das utilidades sem encolher/transbordar | Sim | Sim | Verificada | 65–87 px, sem sobreposição | — | — |
| Botões de Pessoas em linha inteira (≤420 px) | Sim | Sim | Verificada | 334×40 em 360; 294×40 em 320 | — | — |
| Selo do painel com largura do texto | Sim | Sim | Verificada | 42 px ("v1.46.0") e 129 px (dev) | — | — |
| Auditoria de 16–18 aberturas de painel | Sim | Sim | Verificada | 0 corte, 0 sobreposição, 0 rolagem lateral | — | Viewport de navegador, não aparelho |

## Fase 4 — atividade de voz e barge-in (ajuste 019, 2026-11-13)

| Função | Android | Windows | Estado | Evidência | Requisito | Limitações |
|---|---|---|---|---|---|---|
| Nível em dBFS e pico por bloco | Sim | Sim | Verificada | tom 0,2 → -17 dB e pico 0,2 | — | — |
| Detector de atividade de voz com piso adaptativo | Sim | Sim | Verificada | 22 verificações; ruído de 2 s não dispara | — | Sem microfone real aqui |
| Cauda de 500 ms e confirmação de 120 ms | Sim | Sim | Verificada | pausa 400 ms mantém, 500 ms encerra | — | — |
| Barge-in interrompe a fala | Sim | Sim | Parcial | regra testada (300 ms); ligado no `falar()` | Fase 4 | Não exercitado com voz/TTS reais |
| Microfone e contexto fechados ao terminar | Sim | Sim | Parcial | `desarmarBargeIn()` no `finally` | — | Não medido em execução longa |
| Interruptor persistente | Sim | Sim | Verificada | `voz_interromper` 0/1 após recarregar | — | — |
| Medição de microfone (3 s) | Sim | Sim | Parcial | caminho de erro na tela; sucesso sem microfone | — | Requer aparelho |
| KWS sherpa-onnx e serviço de primeiro plano | Não | Não | Bloqueada | — | Fase 4 / 4B | Sem SDK Android e sem Poco X7 |

## Cabeçalho do cartão do núcleo (ajuste 020, 2026-11-13)

| Função | Android | Windows | Estado | Evidência | Requisito | Limitações |
|---|---|---|---|---|---|---|
| Selo e título em linhas separadas no cartão do núcleo | Sim | Sim | Verificada | 360 px: selo y=733, título y=748, sem interseção | — | Viewport de navegador |
| Sem corte e sem rolagem lateral em 320 e 360 | Sim | Sim | Verificada | 0 cortes, docSW = largura | — | — |

## "Por que parou?" no segundo plano (ajuste 021, 2026-11-13)

| Função | Android | Windows | Estado | Evidência | Requisito | Limitações |
|---|---|---|---|---|---|---|
| Explicar a parada em ordem de causa | Sim | Sim | Verificada | 14 verificações com diagnóstico sintético | Fase 4B | Caminho nativo não executado aqui |
| Escuta ativa é dita ativa, com detector | Sim | Sim | Verificada | teste do módulo | — | — |
| Sem causa conhecida, não inventa | Sim | Sim | Verificada | `sem-causa` | — | — |
| Botão na seção Segundo plano | Sim | Sim | Parcial | botão 320×40 em 360 px; aviso honesto no navegador | Fase 4B | Requer APK para a resposta real |

## Pausa na notificação e perfis de energia (ajuste 022, 2026-11-13)

| Função | Android | Windows | Estado | Evidência | Requisito | Limitações |
|---|---|---|---|---|---|---|
| Pausar/Retomar pela notificação | Sim | Não | Verificada no código | ações e persistência em `JarvisPrefs.pausadoManual` | Fase 4B | Não compilado nem medido aqui |
| Pausa vence vigia, rearme e recentes | Sim | Não | Verificada no código | `onTaskRemoved`, `agendarRearmeSeTelaNaoResponder`, `monitorMidia` | Fase 4B | idem |
| Perfil Sempre ouvindo | Sim | Não | Verificada no código | `bloqueioPerfil` vazio | Fase 4B | idem |
| Perfil Somente carregando | Sim | Não | Verificada no código | `carregando()` lê a bateria do sistema | Fase 4B | idem |
| Perfil Horários definidos | Sim | Não | Verificada no código | janela com travessia da meia-noite | Fase 4B | idem |
| Perfil Desligado | Sim | Não | Verificada no código | não abre o microfone | Fase 4B | idem |
| Tela: seletor, horários e estado | Sim | Sim | Verificada | 15 verificações + tela 360 px | Fase 4B | Resposta real exige APK |

## Redução por bateria e economia de energia (ajuste 023, 2026-11-13)

| Função | Android | Windows | Estado | Evidência | Requisito | Limitações |
|---|---|---|---|---|---|---|
| Reduzir a escuta com bateria ≤ 15% sem carregador | Sim | Não | Verificada no código | `bloqueioBateria` em `iniciarMotor` | Fase 4B | Não compilado nem medido aqui |
| Reduzir com economia de energia ligada | Sim | Não | Verificada no código | `PowerManager.isPowerSaveMode()` | Fase 4B | idem |
| Retomar sozinho ao carregar ou sair da economia | Sim | Não | Verificada no código | laço de 1 s do `monitorMidia` | Fase 4B | idem |
| Explicar a redução na tela e no "Por que parou?" | Sim | Sim | Verificada | 17 + 17 verificações | Fase 4B | Texto real exige APK |

## Limite de bateria escolhível e WorkManager (ajustes 024 e 025, 2026-11-13)

| Função | Android | Windows | Estado | Evidência | Requisito | Limitações |
|---|---|---|---|---|---|---|
| Limite de redução 10/15/20% | Sim | Parcial | Verificada | 20 verificações; seletor em 320 px | Fase 4B | Não compilado nem medido |
| Manutenção periódica (6 h) | Sim | Não | Verificada no código | `JarvisManutencaoWorker`, 9 verificações | Fase 4B | Depende do gradle do CI |
| Restrição de bateria e trabalho único | Sim | Não | Verificada no código | `setRequiresBatteryNotLow`, `KEEP` | Fase 4B | idem |
| Rodar manutenção agora | Sim | Não | Parcial | botão responde no navegador com aviso honesto | Fase 4B | Caminho nativo não executado |
| Rotinas em segundo plano | Não | Não | **Fora de escopo** | Worker não executa JavaScript | Fase 4B | Continua na interface |

## Fone desconectado e microfone disputado (ajuste 026, 2026-11-13)

| Função | Android | Windows | Estado | Evidência | Requisito | Limitações |
|---|---|---|---|---|---|---|
| Pausar quando a rota de áudio muda | Sim | Não | Verificada no código | `ACTION_AUDIO_BECOMING_NOISY` + 5 s | Fase 4B | Aviso varia por fabricante |
| Retomar sozinho depois do fone | Sim | Não | Verificada no código | `pausaFoneAte` no laço de 1 s | Fase 4B | Não medido no aparelho |
| Pausar quando outro app grava | Sim | Não | Verificada no código | `getActiveRecordingConfigurations()` | Fase 4B | Lista pode vir vazia em alguns OEMs |
| Explicar as duas causas | Sim | Sim | Verificada | 9 + 17 verificações | Fase 4B | Texto real exige APK |

## Microfone em tempo real na tela (ajuste 027, 2026-11-13)

| Função | Android | Windows | Estado | Evidência | Requisito | Limitações |
|---|---|---|---|---|---|---|
| Linha viva do microfone | Sim | Fallback | Verificada | 12 verificações; linha 320 px | Fase 4B | Caminho nativo não executado |
| Consulta a cada 2,5 s só com a aba aberta | Sim | Sim | Verificada | `clearInterval` ao sair e com painel oculto | — | — |
| Destaque quando outro app grava | Sim | Sim | Verificada | nível `erro` e `.dica.erro` | Fase 4B | idem |

## Verificação de privacidade da ativação (ajuste 028, 2026-11-13)

| Função | Android | Windows | Estado | Evidência | Requisito | Limitações |
|---|---|---|---|---|---|---|
| Auditoria estática do caminho do áudio | Sim | Sim | Verificada | 11 verificações | Fase 4B | Não prova execução |
| Contador de tráfego do app | Sim | Não | Verificada no código | `TrafficStats.getUidTxBytes` | Fase 4B | Total do app, não o conteúdo |
| Frase honesta sobre bytes | Sim | Sim | Verificada | zero, KB/MB e desconhecido | Fase 4B | — |
| Roteiro de 4 provas | — | — | Pronto | `docs/FASE-4B-PRIVACIDADE.md` | Fase 4B | Provas 2–4 dependem do aparelho |

## Pré-checagem Android e critérios de aceite (ajuste 029, 2026-11-13)

| Função | Android | Windows | Estado | Evidência | Requisito | Limitações |
|---|---|---|---|---|---|---|
| Pré-checagem de classes e dependências | Sim | Sim | Verificada | 23 classes, 6 workflows; teste negativo | Fase 4B | Não compila |
| Passo de pré-checagem no CI | Sim | — | Implementado | presente nos 4 fluxos de APK | Fase 4B | Só roda no CI |
| Critérios de aceite da fase | — | — | Pronto | `docs/FASE-4B-ACEITE.md` | Fase 4B | Depende da medição |
## Revisão de compilação do Java (ajuste 030, 2026-11-13)

| Função | Android | Windows | Estado | Evidência | Requisito | Limitações |
|---|---|---|---|---|---|---|
| Detecção de microfone ocupado | Sim | — | Corrigida | sessão do `AudioRecord` + contagem; 12 verificações | Fase 4B | Nome do app não é visível |
| Pausa manual vence o aviso do fone | Sim | — | Corrigida | `test_microfone` | Fase 4B | Não medido |
| Mensagem do teste só com captura | Sim | — | Corrigida | `onState` + `test_microfone` | Fase 4B | Não medido |
| Retentativa do Worker limitada | Sim | — | Corrigida | 2 tentativas por ciclo | Fase 4B | Não medido |
## Pré-checagem de APIs e permissões (ajuste 031, 2026-11-13)

| Função | Android | Windows | Estado | Evidência | Requisito | Limitações |
|---|---|---|---|---|---|---|
| API de sistema usada sem revisão | Sim | Sim | Verificada | 8 APIs; teste negativo com `getClientUid` | Fase 4B | Lista curada, não exaustiva |
| Permissão usada e não declarada | Sim | Sim | Verificada | teste negativo com permissão falsa | Fase 4B | — |
| Permissão de sistema no manifesto | Sim | Sim | Verificada | teste negativo com `WRITE_SECURE_SETTINGS` | Fase 4B | — |
## Pré-checagem na suíte local (ajuste 032, 2026-11-13)

| Função | Android | Windows | Estado | Evidência | Requisito | Limitações |
|---|---|---|---|---|---|---|
| Pré-checagem como primeiro passo da suíte | Sim | Sim | Verificada | `test:all` + teste negativo com permissão de sistema | Fase 4B | Análise estática |
| Passo protegido contra remoção | — | — | Verificado | `tests/test_empacotamento.py` | Fase 4B | Protege a presença, não o conteúdo |
## Comando único de verificação (ajuste 033, 2026-11-13)

| Função | Android | Windows | Estado | Evidência | Requisito | Limitações |
|---|---|---|---|---|---|---|
| `npm run verificar` | Sim | Sim | Verificado | 3 de 3 etapas; teste negativo mostra 2 de 3 | Fase 4B | Não compila nem mede |
| Resumo com estado, tempo e contagem | — | — | Verificado | saída real do comando | Fase 4B | Conta apenas linhas `OK:` |
## Revisão do Java restante (ajuste 034, 2026-11-13)

| Função | Android | Windows | Estado | Evidência | Requisito | Limitações |
|---|---|---|---|---|---|---|
| Player de música sem vazamento | Sim | — | Corrigido | `release()` no `catch`; suíte | Revisão | Não medido |
| Player encerra sem primeiro plano | Sim | — | Corrigido | `iniciarPrimeiroPlano()` booleano | Revisão | Não compilado |
| Acessibilidade fora da thread da interface | Sim | — | Corrigido | fila própria; `handleOnDestroy` | Revisão | ANR real não medido |
| Voz não libera motor durante síntese | Sim | — | Corrigido | espera da fila + cadeado | Revisão | Não medido |
| Download fecha stream | Sim | — | Corrigido | `finally` | Revisão | Não medido |

## Plugins restantes e primeiro plano (ajuste 035, 2026-11-14)

| Função | Android | Windows | Estado | Evidência | Requisito | Limitações |
|---|---|---|---|---|---|---|
| NFC cancela promessa pendente | Sim | — | Corrigido | `cancelarLeitura()` no `handleOnDestroy` | Revisão | Não compilado |
| Listener de notificações sem acúmulo | Sim | — | Corrigido | `onNotificationRemoved` + limpeza no destroy | Revisão | Não medido |
| Watchdog respeita pausa manual | Sim | — | Corrigido | consulta `pausadoManual` antes de reativar | Revisão | Não medido |
| Cofre e contatos fora da thread principal | Sim | — | Corrigido | executor `fundo` + `emFundo` | Revisão | ANR real não medido |
| Streams do cofre fechados em `finally` | Sim | — | Corrigido | `cofreLer`/`cofreEscrever` | Revisão | Não medido |
| `startForeground` com falha precisa sair | — | — | Verificado | pré-checagem + probe negativo | Revisão | Heurística estática |

## Fase 5 — ensaio do patch (2026-11-14)

| Função | Android | Windows | Estado | Evidência | Requisito | Limitações |
|---|---|---|---|---|---|---|
| Patch aplica no HEAD limpo | — | — | Verificado | `ci/rehearsal_gate_a.py` exit 0, 94 arquivos | Fase 5 | Não compila |
| Arquivo novo não fica fora do patch | — | — | Verificado | reprovou antes de `git add -N`, passou depois | Fase 5 | Escopo declarado |
| Pré-checagem roda no código vindo do patch | — | — | Verificado | mesma execução do ensaio | Fase 5 | Só análise estática |

## Ensaio do patch no CI (ajuste 037, 2026-11-14)

| Função | Android | Windows | Estado | Evidência | Requisito | Limitações |
|---|---|---|---|---|---|---|
| Ensaio antes de compilar no CI | — | — | Verificado | passo nos 4 workflows; teste do modo `--aplicar` | Fase 5 | Não compila |
| Patch inválido para a compilação | — | — | Verificado | teste negativo: exit 1 no `git apply` | Fase 5 | Exige patch contra o commit atual |
| Fluxo sem patch continua | — | — | Verificado | mensagem e `exit 0` no passo | Fase 5 | — |

## Fase 5 — interface nativa (ajuste 038, 2026-11-14)

| Função | Android | Windows | Estado | Evidência | Requisito | Limitações |
|---|---|---|---|---|---|---|
| Interface sem WebView | Sim | — | Verificado | `ci/preflight_interface.py` + teste negativo | Fase 5 | Só o app Flutter; web legada em migração |
| Navegação com as 12 seções | Sim | — | Verificado | pré-checagem confere a gaveta | Fase 5 | Seções abrem páginas de módulo |
| Animação reduzida | Sim | — | Implementado | `MediaQuery.disableAnimations` | Seção 3D | Não compilado |
| Núcleo com `RepaintBoundary` | Sim | — | Implementado | `command_center.dart` | Seção 3D | FPS não medido |

| Núcleo de streaming com janela | Sim | — | Verificado | `dart run tool/stream_buffer_test.dart` | Fase 5 | Ligado à conversa (`StreamBuffer` em `voice_conversation_page.dart`) |

| Conversa em streaming com parar | Sim | — | Implementado | `streamComplete` + `StreamBuffer` na tela | Fase 5 | Não compilado |
| Parser SSE tolerante a corte | Sim | — | Verificado | `dart run tool/sse_test.dart` | Fase 5 | Sem teste contra API real |
| Estados vazio/processando/erro na conversa | Sim | — | Implementado | tela de conversa | Seção 3D | Só a conversa; outras telas pendentes |

| Histórico de conversas persistente | Sim | — | Verificado | testes de widget + `ConversaStore` | Fase 5 | Sem teste em aparelho |
| Rascunho restaurado | Sim | — | Verificado | teste do store | Fase 5 | — |
| Voz em tela cheia | Sim | — | Implementado | `VozTelaCheiaPage` + teste | Fase 5 | Estado real do KWS no aparelho não medido |
| Regenerar e copiar resposta | Sim | — | Implementado | tela de conversa | Seção 3D | — |
| `flutter analyze` e `flutter test` | Sim | — | Verificado | 0 problemas; 36 testes | Fase 5 | Rodado com Flutter 3.50 |

| Atalhos do ícone (falar, conversa, histórico) | Sim | — | Implementado | `shortcuts.xml` + `prepare_android_sistema.py` + teste | Fase 5 | Não instalado em aparelho |
| Widget da tela inicial | Sim | — | Implementado | `JarvisWidgetProvider.kt` + layout | Fase 5 | Estado vem do app; sem teste no launcher |
| Receber texto compartilhado | Sim | — | Implementado | filtro `ACTION_SEND` + teste Dart | Fase 5 | — |
| Compartilhar conversa | Sim | — | Implementado | `SistemaAndroid.compartilhar` + folha do sistema | Seção 3D | Sem teste no aparelho |

| Conferência do APK no CI | Sim | — | Verificado (simulação) | conteúdo do pacote + manifesto + dex | Fase 5 | Compilação real só no CI |

| Cofre local de notas | Sim | — | Verificado | `core/memoria.dart` + `memoria_store.dart` | Fase 6 | Sem cofre real grande |
| Busca lexical com motivo | Sim | — | Verificado | 11 blocos em `tool/memoria_test.dart` | Fase 6 | Não é busca neural |
| Importação Markdown com conflito | Sim | — | Verificado | repetida/conflito em teste | Fase 6 | Colagem, não pasta SAF |
| Citação na conversa | Sim | — | Verificado no núcleo | `montarMensagens` + `fontes` | Fase 6 | Sem chamada real à IA |
| Cofre via SAF e sync Obsidian | Não | Não | Não implementado | — | Fase 7B | Exige aparelho e seletor de pasta |

| Cofre via SAF (pasta do Obsidian) | Sim | Não | Verificado no código | permissão durável + teste estático | Fase 6 | Não exercitado em aparelho |
| Importar pasta conectada | Sim | — | Verificado | 6 testes com canal simulado | Fase 6 | Sem pasta real |
| Sincronização Obsidian | Não | Não | Não implementado | — | Fase 7B | Ação explícita hoje |

| Sincronização com Obsidian (dois sentidos) | Sim | — | Verificado no núcleo | 13 casos + 8 de serviço | Fase 6 | Sem aparelho real |
| Conflito de sincronização | Preservado | — | Verificado | nada é sobrescrito nem apagado | Fase 6 | Resolução é manual |
| Escrita na pasta via SAF | Sim | Não | Verificado no código | teste estático + canal simulado | Fase 6 | Não exercitada em aparelho |

| Sincronização automática (abrir/voltar) | Sim | — | Verificado | 2 testes com ciclo de vida | Fase 6 | Sem aparelho |

| Resolver conflito escolhendo versão | Sim | — | Verificado | 4 testes, backup preservado | Fase 6 | Sem inspeção visual |

| Revisar e limpar backups de conflito | Sim | — | Verificado | 5 testes, exclusão confirmada | Fase 6 | Sem inspeção visual |

| Fichas de pessoas (local, criptografada) | Sim | — | Verificado | 5 testes + privacidade estática | Fase 7 | Sem aparelho |
| Consentimento obrigatório (LGPD) | Sim | — | Verificado | teste recusa sem marcar | Fase 7 | — |
| Ambiguidade de nomes | Sim | — | Verificado | dois "João" não são escolhidos | Fase 7 | — |
| Contexto de pessoas para a IA | Sim | Não | Verificado no núcleo | bloco seguro, 9 grupos de teste | Fase 7 | Sem chave real |
| Foto e reconhecimento facial | Não | Não | Não implementado | tela declara ausência | Fase 7 | Fora desta entrega |

| Transparência das fichas na conversa | Sim | — | Verificado | guarda o bloco literal e mostra a ficha usada; 3 testes de widget | Fase 7 | Sem inspeção visual |

| Personalidade em três níveis | Sim | — | Verificado | 9 grupos puros + 3 de widget | Fase 7 | Sem chave real |
| Humor suspenso em assunto sensível | Sim | — | Verificado no núcleo | saúde, luto, violência, segurança e dinheiro | Fase 7 | — |
| Nível de humor no prompt da conversa | Sim | Não | Verificado no código | `estiloDoTurno` antes do envio | Fase 7 | Modelo real não exercitado |

| Visão de imagem (galeria/câmera) | Sim | Não | Verificado no código | 5 testes de widget + contrato puro | Fase 8 | Plugin não exercitado |
| Consentimento antes de enviar imagem | Sim | — | Verificado | botão exige imagem + autorização | Fase 8 | — |
| Análise por provedor com visão | Sim | Não | Verificado no contrato | 4 provedores; resposta multimodal | Fase 8 | Sem chave real |
| Reconhecimento facial | Não | Não | Não implementado | prompt proíbe identificar pessoas | Fase 8 | Modelo pode desobedecer |
| OCR local / modelo no aparelho | Não | Não | Não implementado | tela declara ausência | Fase 8 | Fora desta entrega |

| Arquivos de texto na pasta privada | Sim | Não | Verificado | 8 testes de widget + pasta real | Fase 9 | Plugin não exercitado |
| Caminho confinado e nome seguro | Sim | — | Verificado no núcleo | `../`, barra e absoluto externo recusados | Fase 9 | — |
| Limite de 200 arquivos / 512 kB | Sim | — | Verificado no núcleo | medido em bytes UTF-8 | Fase 9 | — |
| Sandbox de execução de código | Não | Não | Não implementado | tela declara ausência | Fase 9 | Dart não isola SO |
| Pasta externa via SAF | Não | Não | Não implementado | — | Fase 9 | Exige seletor e permissão |

| Promessa de execução isolada | Removida | — | Verificada | catálogo, gaveta e tela declaram ausência; 4 testes | Fase 9 | Sem sandbox |

## Simulador de circuitos DC — Fase 10 (ajustes 061 e 062, 2026-11-18)

| Função | Android | Windows | Estado | Evidência | Requisito | Limitações |
|---|---|---|---|---|---|---|
| Simulação DC por análise nodal modificada | Sim | Não | Verificado no código | `lib/core/circuito.dart`; 42 grupos em `tool/circuito_test.dart` | — | Só DC linear, sem CA ou transitórios |
| Montagem visual em grade | Sim | Não | Verificado no código | `circuito_page.dart`; 11 testes de tela | — | Sem arrastar componente nem zoom |
| Botoeira de comando NA e NF | Sim | Não | Verificado no código | `TipoElemento.botoeira`, `ativaEm`; teste da partida direta | — | Sem botoeira com retenção mecânica nem contato duplo |
| Bobina de contator com puxar e soltar | Sim | Não | Verificado no código | teste "24 V e 100 mA" e teste de bobina com 55% da tensão | — | Puxa em 70% e solta em 50%; sem tempo de operação nem bobina CA |
| Contato de selo comandado pela bobina | Sim | Não | Verificado no código | teste "contato de selo mantém a bobina" | — | NA apenas; sem contato NF de selo |
| Contato NF auxiliar (21-22) e intertravamento | Sim | Não | Verificado no código | `TipoElemento.contatoNf`; teste "contato NF de K1 impede K2" e teste de tela da reversão | — | Elétrico, um contato por bobina; sem trava mecânica |
| Reversão com dois contatores (exemplo) | Sim | Não | Verificado no código | grade 8×5, K1 e K2 com selo, 100 mA cada | — | Só comando; sem reversão de potência |
| Contato principal de potência (1-2) | Sim | Não | Verificado no código | teste "motor parado: contato de potência aberto" | — | Um contato por bobina |
| Motor DC com tensão e potência nominais | Sim | Não | Verificado no código | 24 V / 24 W → 1 A e 24 W; fonte com 1,1 A | — | Carga resistiva: sem corrente de partida, inércia ou rotação |
| Partida direta de motor (exemplo) | Sim | Não | Verificado no código | 5 grupos de cálculo no teste puro + teste de tela | — | Sem motor de indução nem partida real |
| Relé térmico com ajuste de corrente | Sim | Não | Verificado no código | testes "1,5 A deixa rodar" e "0,5 A desarma" | — | Desarme instantâneo, sem curva tempo-corrente |
| Contato 95/96 do relé no comando | Sim | Não | Verificado no código | teste do desarme derrubando a bobina | — | Um contato por relé |
| Desarme com memória e rearme manual | Sim | Não | Verificado no código | testes "rearmar não religa" e teste de tela com `rearmar-rele` | — | Rearme só pelo app, sem rearme automático |
| Temporizador com atraso em segundos | Sim | Não | Verificado no código | grupos "não acende antes do atraso" e "fecha aos 3 s" | — | Tempo em passos de 1 s, sem contagem contínua |
| Contato 67/68 do temporizador | Sim | Não | Verificado no código | teste do 67/68 acendendo a lâmpada | — | Um contato por temporizador |
| Contato 67/68 NF do temporizador | Sim | Não | Verificado no código | teste do NF derrubando K1 aos 3 s | — | Um contato NF por temporizador |
| Desligamento em sequência (exemplo) | Sim | Não | Verificado no código | motor para sozinho aos 3 s e nova partida religa | — | Só DC, com o tempo em passos de 1 s |
| Retardo na queda do temporizador | Sim | Não | Verificado no código | grupos 34–38: motor segue 24 W aos 2 s de queda e para aos 3 s | — | Um ajuste por temporizador, em segundos inteiros |
| Desligamento temporizado (exemplo) | Sim | Não | Verificado no código | partida, parada, 2 s com o motor ligado e 3 s desligando | — | Só DC; queda em passos de 1 s |
| Dois contatos no mesmo temporizador (NA e NF) | Sim | Não | Verificado no código | exemplo "Dois contatos do temporizador": L2 acesa antes dos 3 s, L1 e L2 trocam aos 3 s | — | Os contatos dividem o mesmo atraso e retardo na queda |
| Atraso próprio de cada contato 67/68 | Sim | Não | Verificado no código | exemplo "Contatos com tempos diferentes": L1 aos 1 s e L2 só aos 5 s, no mesmo KT1 | — | Compartilham o relógio e o retardo na queda do temporizador |
| Atraso 0 s usa o ajuste base do temporizador | Sim | Não | Verificado no código | teste `atrasoDoContato` igual ao atraso do KT1 e exemplos antigos sem mudança | — | Não há atraso negativo nem por contato na queda |
| Retardo na queda próprio de cada contato | Sim | Não | Verificado no código | exemplo "Quedas diferentes no temporizador": L1 apaga em 1 s e L2 volta aos 4 s | — | O relógio da queda continua sendo do temporizador |
| Queda 0 s usa o retardo base do temporizador | Sim | Não | Verificado no código | teste `atrasoQuedaDoContato` igual à queda do KT1 | — | Não há queda negativa nem independente do relógio |
| Campo da queda própria na tela | Sim | Não | Verificado no código | `campo-queda-contato`, `aplicar-queda-contato` e o texto `queda-contato` | — | Um segundo por passo, sem animação |
| Campo do atraso próprio na tela | Sim | Não | Verificado no código | `campo-atraso-contato`, `aplicar-atraso-contato` e o texto `atraso-contato` | — | Um segundo por passo, sem animação |
| Escolha individual do tipo do contato | Sim | Não | Verificado no código | chips `contato-tipo-na`/`contato-tipo-nf`; trocar um não mexe no outro e teste dos rótulos | — | Só NA ou NF, sem contato com atraso próprio |
| Rótulos numerados para contatos repetidos | Sim | Não | Verificado no código | teste dos dois contatos NA no mesmo temporizador | — | Numeração só quando o tipo se repete |
| Relógio da queda com Avançar 1 s | Sim | Não | Verificado no código | teste de tela com o chip `relogio-queda` em 2 s e 3 s de 3 s | — | Um segundo por toque, sem animação |
| Campo do retardo na queda | Sim | Não | Verificado no código | `campo-atraso-queda` e `aplicar-atraso-queda` no editor do temporizador | — | Sem retardo por contato |
| Relógio do temporizador com Avançar 1 s | Sim | Não | Verificado no código | teste de tela indo de 0 a 3 s com `avancar-tempo` | — | Um segundo por toque, sem animação |
| Partida direta com selo (exemplo) | Sim | Não | Verificado no código | `exemplosCircuito` + teste de tela com apertar/soltar/parar | — | Comando em 24 V DC; sem motor nem contato de potência |
| Comando que não estabiliza é avisado | Sim | Não | Verificado no código | limite de 12 iterações em `_comandar` | — | Avalia o estado final, sem gráfico de tempo |
| Inserir, remover e selecionar componente | Sim | Não | Verificado no código | teste "ferramenta apagar remove o componente" | — | Um componente por trecho |
| Diagnósticos: curto, aberto, ilha, sobretensão, potência | Sim | Não | Verificado no código | avisos com teste dedicado no motor | — | Curto classificado acima de 25 A |
| Fusível que rompe e abre o circuito | Sim | Não | Verificado no código | teste do exemplo "Curto protegido por fusível" | — | Rompimento imediato, sem curva tempo-corrente |
| Exemplos prontos de circuito | Sim | Não | Verificado no código | 5 circuitos, todos calculam no teste | — | Fixos, sem geração por IA ainda |
| Simulador do próprio CADeSIMU | Não | Não | Fora de escopo | CADeSIMU é freeware de Windows, sem versão Android, sem API e sem motor separado; WebView é proibido | — | Não há forma legítima de embutir |
| `.cad` → netlist para simular | Não | Não | Não implementado | relatório 059 | — | Falta a tabela de pinos e a prova no CADeSIMU oficial |

## Engenharia de circuitos — Fase 10 (ajuste 074, 2026-11-19)

| Função | Android | Windows | Estado | Evidência | Permissão ou requisito | Limitações |
|---|---|---|---|---|---|---|
| Sensor NA/NF no simulador | Sim | Não | Verificada (teste puro) | 15 verificações de engenharia | Nenhuma | Modelo DC; acionado por botão |
| Verificar ligações e continuidade | Sim | Não | Verificada (teste puro) | idem | Nenhuma | Análise de ligação, não simulação |
| Lista de materiais | Sim | Não | Verificada (teste puro) | idem | Nenhuma | Sem preço nem cotação |
| Exportar/importar `.circ` | Sim | Não | Verificada (teste puro) | idem | Nenhuma | Formato próprio; `.cad` só leitura |
| Dimensionamento de carga e motor | Sim | Não | Verificada (teste puro) | idem | Nenhuma | Tabela resumida; não é projeto assinado |
| CLP didático (ladder) | Sim | Não | Verificada (teste puro) | idem | Nenhuma | Lógica pura, sem I/O físico |

## Central do aparelho — Fase 11 (ajuste 074, 2026-11-19)

| Função | Android | Windows | Estado | Evidência | Permissão ou requisito | Limitações |
|---|---|---|---|---|---|---|
| Memória, armazenamento, bateria, rede e uptime | Sim | Não | Parcial | modelo + widget test; falta Poco X7 | Nenhuma | Valores do Android, sem histórico |
| Lista de apps com tela inicial | Sim | Não | Parcial | idem | Nenhuma | Até 120 apps |
| Abrir app pelo pacote | Sim | Não | Parcial | idem | Nenhuma | Só apps com intent de lançamento |
| Tarefas e automações agendadas | Sim | Não | Parcial | modelo + 3 testes de widget; falta Poco X7 | — | Ações não-aviso rodam com o app aberto |
| Pareamento Android ↔ Windows | Não | Não | Não implementada | — | — | Depende de contraparte Windows |

## Tarefas e automações — Fase 11 (ajuste 075, 2026-11-19)

| Função | Android | Windows | Estado | Evidência | Permissão ou requisito | Limitações |
|---|---|---|---|---|---|---|
| Tarefas com prazo, prioridade e conclusão | Sim | Não | Parcial | `core/tarefas.dart`, `TarefasStore`, 17 verificações + widget | Nenhuma | Sem teste em aparelho; 100 tarefas |
| Alarme de tarefa e aviso de horário | Sim | Não | Não verificado | `JarvisAgenda.kt` (`setAlarmClock`), `AgendaService` | notificação (Android 13+) | Não testado com app fechado nem após reiniciar |
| Automação por bateria baixa | Sim | Não | Parcial | `automacaoVencida`, tela | leitura de bateria | Avaliada só com o app aberto; intervalo de 6 h |
| Automação de abrir app / criar tarefa | Sim | Não | Parcial | fila + `executarItem` | canal do aparelho | Também só com o app aberto |
| Mensagem por automação | Sim | Não | Parcial | fila `aguardandoConfirmacao`, Confirmar/Recusar | app de mensagem instalado | Abre a conversa; envio é do usuário |
| Fila offline com novas tentativas | Sim | Não | Verificada (teste puro) | `marcarItemFalha`, 3 tentativas | — | Sem execução em segundo plano |
| Histórico de execuções | Sim | Não | Verificada (teste puro) | `EventoAutomacao`, últimas 200 | — | Só neste aparelho |

## Visão — erro 404 do Gemini (ajuste 076, 2026-11-19)

| Função | Android | Windows | Estado | Evidência | Permissão ou requisito | Limitações |
|---|---|---|---|---|---|---|
| Análise de imagem resistente a modelo aposentado | Sim | Não | Parcial | `modelos` em `core/visao.dart`, laço de `VisaoService`, teste puro + 9 de widget | chave de provedor com visão | Sem chave real do Google e sem Poco X7 |
| Troca automática de provedor de visão na falha | Sim | Não | Parcial | `VisaoService.analisar` percorre todos os configurados | 2ª chave cadastrada | Só testado com cliente falso/estático |
| Mensagem de 404 explicando o modelo | Sim | Não | Verificada (teste puro) | `mensagemErroVisao` | — | — |

## Segundo plano de verdade — Fase 12 (ajuste 077, 2026-11-19)

| Função | Android | Windows | Estado | Evidência | Permissão ou requisito | Limitações |
|---|---|---|---|---|---|---|
| Comando por voz com o app fechado | Sim | Não | Parcial | `KwsForegroundService` + `JarvisEscutaFundo`, 6 grupos puros + 5 de widget | microfone + escuta ligada | Não testado em aparelho; depende do pacote offline pt-BR |
| Abrir app a partir do segundo plano | Sim | Não | Parcial | `JarvisFundo.abrirApp`, contrato estático | “Exibir sobre outros apps” (`SYSTEM_ALERT_WINDOW`) | Fabricante pode restringir a exceção |
| Lanterna, volume e alarme por voz no fundo | Sim | Não | Parcial | `JarvisFundo.executar` | idem para alarme | Volume é conferido; lanterna não relê o estado |
| Aviso “JARVIS ativo” na tela | Sim | Não | Parcial | canal `jarvis_ativo_aviso`, `IMPORTANCE_HIGH` | notificações (Android 13+) | Não Perturbe pode reter o aviso na gaveta |
| Modo sem tela (não abrir o app) | Sim | Não | Verificada (teste puro + tela) | `modoSemTela`, switch na tela | — | Escolha por aparelho |
| Teste de comando por escrito | Sim | Não | Parcial | `executarTexto` no canal + teste de widget | — | Executa dentro do app aberto, não pelo serviço |

## Tela de bloqueio — Fase 13 (ajuste 078, 2026-11-19)

| Função | Android | Windows | Estado | Evidência | Permissão ou requisito | Limitações |
|---|---|---|---|---|---|---|
| Tela de bloqueio com PIN próprio | Sim | Não | Parcial | `core/seguranca.dart`, `TelaBloqueio`, 7 grupos puros + 8 testes de widget | — | Sem teste de toque em aparelho |
| PIN derivado com sal (PBKDF2-HMAC-SHA256) | Sim | Não | Verificada (teste puro) | `derivarPin`, `compararDigest`, `CofreSeguro` | cofre seguro do aparelho | Custo medido só em teste, não em celular de entrada |
| Limite de tentativas e espera de 30 s | Sim | Não | Verificada (teste puro) | `avaliarTentativa` | — | Sem persistência à prova de reinício do processo |
| Bloqueio ao abrir e ao voltar | Sim | Não | Parcial | `BloqueioGate`, `deveBloquearAoVoltar` | — | Ciclo de vida não testado em aparelho |
| Biometria opcional | Sim | Não | Não verificado | `JarvisBiometria.kt`, `BiometriaService` | biometria cadastrada | Prompt e HyperOS não testados |
| Recuperação com credencial do aparelho | Sim | Não | Não verificado | `KeyguardManager`, `redefinirComCredencialDoAparelho` | aparelho com PIN/padrão/senha | Retorno da tela não testado |
| Configurações da tela de bloqueio | Sim | Não | Parcial | `SegurancaPage`, testes de widget do gate | — | — |

## Status do celular e localização — Fase 14 (ajuste 079, 2026-11-19)

| Função | Android | Windows | Estado | Evidência | Permissão ou requisito | Limitações |
|---|---|---|---|---|---|---|
| Bateria, memória, rede e uptime na Central do aparelho | Sim | Não | Parcial | `core/dispositivo.dart`, `dispositivo_page.dart`, 7 testes de widget | Nenhuma | Sem teste no Poco X7; sem histórico |
| Notificações na Central do aparelho | Sim | Não | Parcial | `JarvisNotificacaoListener.kt`, seção `NOTIFICAÇÕES` | Acesso a notificações | Lista só em memória (80); HyperOS não verificado |
| Localização do aparelho (coordenadas e precisão) | Sim | Não | Não verificado | `JarvisLocalizacao.kt`, `core/localizacao.dart`, 4 testes de widget + 12 grupos puros | `ACCESS_FINE_LOCATION`/`ACCESS_COARSE_LOCATION` | GPS real e permissão não testados em aparelho |
| Endereço aproximado | Sim | Não | Não verificado | `Geocoder` no Kotlin, marcação “aproximado” na tela | rede para o Geocoder | Pode falhar sem internet; nunca é exato |
| Comando falado “onde estou” | Sim | Não | Parcial | registro + `InterpretadorComandos`, teste puro | permissão já concedida | Só com o app aberto |

## Microfone do comando e segunda escuta — Fase 14 (ajuste 080, 2026-11-20)

| Função | Android | Windows | Estado | Evidência | Permissão ou requisito | Limitações |
|---|---|---|---|---|---|---|
| Um microfone por vez entre detector e comando | Sim | Não | Parcial | `KwsForegroundService.marcarComandoAtivo`/`pausarMotor`, `MainActivity`, `home_screen` não religa o KWS, contrato estático | microfone | Corrida real só se confirma no aparelho |
| Segunda escuta automática em “não entendi” | Sim | Não | Parcial | `tentativaValeRepetir` + `tentativasComando` no Kotlin, contrato estático | microfone | Uma repetição por comando; não testado em aparelho |
| Folga de silêncio para comando curto | Sim | Não | Não verificado | `EXTRA_SPEECH_INPUT_*_SILENCE_LENGTH_MILLIS`, `MINIMUM_LENGTH` | microfone | O reconhecedor do aparelho pode ignorar as medidas |
| Pacote offline pt-BR ausente explicado | Sim | Não | Parcial | mensagens de `ERROR_LANGUAGE_NOT_SUPPORTED`/`ERROR_LANGUAGE_UNAVAILABLE` | pacote de voz offline do Android | Sem instalar o pacote, não há transcrição offline |
| Comando em segundo plano sem “Exibir sobre outros apps” | Sim | Não | Parcial | `!JarvisFundo.podeAbrirApps` no serviço, contrato estático | microfone + escuta ligada | Abrir apps continua exigindo a autorização |
| Botão “Autorizar abrir apps” no aviso “JARVIS ativo” | Sim | Não | Não verificado | `addAction` com `ACTION_MANAGE_OVERLAY_PERMISSION` | notificações | HyperOS pode recolher o aviso no modo Não Perturbe |

## Histórico de execuções — Fase 14 (ajuste 081, 2026-11-20)

| Função | Android | Windows | Estado | Evidência | Permissão ou requisito | Limitações |
|---|---|---|---|---|---|---|
| Registro de comando executado com horário e resultado | Sim | Não | Parcial | `JarvisFundo.anotar`/`historico`, `core/historico_voz.dart`, testes puros | — | Só Android; sem teste no Poco X7 |
| Registro do comando executado em segundo plano | Sim | Não | Parcial | `KwsForegroundService` chama `JarvisFundo.registrar` com o texto ouvido; contrato estático | microfone + escuta ligada | Depende do serviço continuar vivo |
| Histórico alimentado pelo comando falado com a tela aberta | Sim | Não | Parcial | `VoiceConversationPage._concluirComando` + `registrarExecucao`; teste de widget da tela | microfone já usado | Origem “voz” só quando veio do KWS |
| Lista com dia, hora, pedido, ação e mensagem | Sim | Não | Parcial | `historico_voz_page.dart`, 5 testes de widget | — | Sem teste em aparelho |
| Limite de 100 registros e limpeza com confirmação | Sim | Não | Verificada (teste puro + widget) | `RegistroExecucao.limite`, `registrosDeMapa`, botão “Limpar histórico deste aparelho” | — | Limpeza apaga também a última ação |
| Histórico só no aparelho, sem áudio e sem nuvem | Sim | Não | Parcial | `SharedPreferences` (`jarvis_fundo`), contrato sem `http`/nuvem | — | Não sincroniza entre aparelhos |

## Microfone e resposta — Fase 14 (ajuste 082, 2026-11-20)

| Recurso | Entrada | Ação | Onde |
|---|---|---|---|
| Entrega confirmada do microfone | palavra de ativação | espera o `AudioRecord` do detector fechar antes de abrir o reconhecedor (prazo 1,5 s, fora da thread principal) | `MainActivity.kt`, `KwsForegroundService.kt`, `JarvisKwsEngine.java` |
| Repetição com folga por erro | silêncio, “não entendi”, microfone ocupado | tenta mais uma vez; 800 ms para áudio ocupado, 350 ms para silêncio | `MainActivity.kt`, `JarvisEscutaFundo.kt` |
| Aproveitamento do parcial | frase reconhecida pela metade | usa o que já foi entendido em vez de pedir tudo de novo | `MainActivity.kt`, `JarvisEscutaFundo.kt` |
| Ganho automático | voz baixa ou longe | até 4x de ganho em fala fraca, 1x em fala normal, com transição suave | `JarvisKwsEngine.java` |
| Repetição no segundo plano | comando sem tela | uma nova escuta automática antes de desistir, sem falar por cima do microfone | `KwsForegroundService.kt` |
| Resposta antes de rearmar | fim do comando | a palavra de ativação só volta quando a síntese termina; sem confirmação, espera proporcional | `KwsForegroundService.kt`, `JarvisVoz.kt` |

Limite honesto: voz real, ruído, sotaque e o pacote offline pt-BR continuam
dependendo do aparelho físico.

## Palavra de ativação mais confiável — Fase 14 (ajuste 083, 2026-11-21)

| Recurso | Entrada | Ação | Onde |
|---|---|---|---|
| Sensibilidade ajustável na tela | controle deslizante 0–100% (passos de 5) | grava no aparelho e religa o detector com o limiar novo | `services/kws_settings_page.dart`, `KwsForegroundService.definirSensibilidade` |
| Limiar com cinco faixas | valor escolhido | 0,50 / 0,42 / 0,33 / 0,25 / 0,20, com pontuação das palavras 1,5 → 1,8 → 2,0 | `JarvisKwsEngine.limiarPara`/`pontuacaoPalavra`, `core/ativacao_sensibilidade.dart` |
| Sensibilidade sobrevive ao app fechado | última escolha | preferência `jarvis_kws`, lida a cada início do motor | `KwsForegroundService.sensibilidadeDe` |
| Recuperação de falha do motor | erro de JNI ou captura | até três tentativas com espera crescente antes de encerrar o serviço | `KwsForegroundService.onError`, `atrasoFalha` |
| Vigia do detector | motor parado sem comando | religa sozinho a cada 20 s, nunca durante comando ou ativação recente | `KwsForegroundService.iniciarVigia` |
| Rearme mais rápido | fim do comando / abertura da tela | detector volta em 8 s em vez de 35 s | `KwsForegroundService.REARM_DELAY_MS` |
| Diagnóstico honesto | atualizar diagnóstico | mostra a sensibilidade e o limiar que o Android está usando | `MainActivity.statusMap`, `services/kws_bridge.dart` |

Limite honesto: o modelo KWS é treinado em inglês; a sensibilidade aumenta a
tolerância, mas a taxa de acerto por faixa só pode ser medida no aparelho físico.

## Sentinela de mensagens — Fase 14 (ajuste 084, 2026-11-21)

| Recurso | Entrada | Ação | Onde |
|---|---|---|---|
| Resposta direta na notificação (RemoteInput) | botão de responder na mensagem | injeta o texto no campo da própria notificação, sem abrir o app | `JarvisNotificacaoListener.responder`, `JarvisAparelho.kt`, `aparelho_page.dart` |
| Recusa honesta sem campo de resposta | notificação sem RemoteInput ou serviço desconectado | explica o motivo, não registra envio | `JarvisNotificacaoListener.kt`, `core/aparelho.dart` |
| Ler mensagens em voz alta | botão "Ler em voz alta" e alto-falante por linha | lê até cinco mensagens (ou uma) na voz pt-BR do aparelho | `aparelho_page.dart`, `VozJarvis` |
| Escolha da mensagem a responder | app ou pacote | pega a respondível mais recente; nada é escolhido se não houver | `notificacaoParaResponder` |
| Notificação fixa fora da resposta | evento contínuo | `FLAG_ONGOING_EVENT` não entra na lista | `JarvisNotificacaoListener.kt` |
| Peças nativas copiadas pelo preparo | build release | `JarvisAparelho.kt` e `JarvisNotificacaoListener.kt` passam a ser reproduzíveis | `tool/prepare_android_sistema.py` |

Limite honesto: o envio real depende do aplicativo (algumas versões do WhatsApp
recusam RemoteInput) e não foi medido em aparelho físico.

## Resposta em qualquer modo e resumo tático — Fase 14 (ajuste 085, 2026-11-21)

| Recurso | Entrada | Ação | Onde |
|---|---|---|---|
| Rota por visibilidade | palavra de ativação com o app aberto | comando vai para a conversa, não para a recusa de segundo plano | `MainActivity.marcarVisivel`, `KwsForegroundService` |
| Hora e data no aparelho | "que horas são", "que dia é hoje" | responde em frase falável, sem provedor e sem rede | `JarvisFundo.horaFalada`, `dataFalada` |
| Pergunta livre por voz em segundo plano | qualquer pergunta fora dos comandos | envia ao provedor configurado pela ponte e fala a resposta | `JarvisPonteIa.kt`, `PonteIaFundo`, `ProviderService` |
| Recusa honesta sem IA | app encerrado ou sem chave | avisa que não pôde consultar e registra no histórico | `KwsForegroundService.responderPerguntaLivre` |
| Texto falado limpo | resposta do provedor | remove markdown, links e cercas antes da síntese de voz | `respostaFalada` |
| Resumo tático das mensagens | botão no cartão de notificações | separa ruído de grupo, destaca urgente e sugere respostas | `core/resumo_tatico.dart`, `resumo_ia_service.dart`, `aparelho_page.dart` |
| Triagem sem provedor | nenhuma chave configurada | mostra urgência e ruído por regra local, com o motivo escrito | `triagemLocal`, `mensagemUrgente`, `ruidoDeGrupo` |
| Sugestão aproveitada | "Usar" em uma resposta sugerida | abre a resposta da notificação do app certo já preenchida | `_responderSugestao`, `textoInicial` |

Limite honesto: a ponte de IA depende do motor do Flutter vivo; sem aparelho,
a fala real e a classificação de grupos reais não foram medidas.

## Habilidades em Markdown — Fase 15 (ajuste 086, 2026-11-21)

| Recurso | Entrada | Ação | Onde |
|---|---|---|---|
| Pastas de habilidades no aparelho | `Skills/` ou `Habilidades/` na pasta conectada (SAF) e pasta local do app | cada `.md` vira uma habilidade, com limite de 24 | `habilidades_service.dart`, `caminhoDeHabilidade` |
| Cabeçalho da habilidade | frontmatter `nome`, `descricao`, `gatilhos` | nome, descrição e gatilhos; o corpo é o passo a passo | `lerHabilidade`, `lerMarkdown` |
| Habilidade repetida ou fora da pasta | arquivo na raiz do cofre, nome igual | é ignorada, sem duplicar o procedimento | `habilidadesDosArquivos` |
| Ativação pela pergunta | pergunta com gatilho ou palavra do nome | no máximo duas habilidades entram no pedido | `habilidadesQueCasam` |
| Bloco no pedido ao provedor | habilidade ativada | instrução de sistema com nome, quando e passos, com limite de 4000 caracteres | `blocoHabilidades`, `montarMensagens` |
| Transparência da habilidade usada | resposta com habilidade | a conversa mostra “Habilidades usadas” e o histórico guarda os nomes | `conversa.dart`, `voice_conversation_page.dart` |
| Tela de habilidades | módulo “Habilidades em Markdown” | lista, origem, gatilhos, “Ler de novo” e “Criar exemplo” | `habilidades_page.dart` |

Limite honesto: o Markdown orienta a IA, não executa nada; a leitura real em
aparelho e a qualidade da ativação por gatilho não foram medidas.

## Flip-to-shush e modo noturno — Fase 15 (ajuste 087, 2026-11-21)

| Recurso | Entrada | Ação | Onde |
|---|---|---|---|
| Virar para calar | celular de bruços (Z ≤ −8,0) | para a voz da tela e do serviço e devolve o microfone ao detector | `JarvisSensores.Vigia`, `MainActivity.calarTudo`, `ACTION_CALAR` |
| Histerese do gesto | celular volta para cima (Z ≥ −4,0) | rearma o aviso; no máximo um a cada 1,2 s | `JarvisSensores` |
| Sensor só com a tela na frente | onPause/onResume | registra e desregistra o acelerômetro | `MainActivity.rearmarVigia` |
| Calar agora | botão na tela de gestos | chama o mesmo caminho do gesto | `sensores_service.dart`, `gestos_page.dart` |
| Brilho do modo noturno | interruptor e controle 10–100% | aplica só na janela do app, sem WRITE_SETTINGS | `MainActivity.aplicarBrilho` |
| Voz suave no modo noturno | resposta falada | volume em 45% via `KEY_PARAM_VOLUME` | `JarvisVoz.falar` |
| Estado persistido | abrir a tela ou o app | lê `jarvis_gestos` e reaplica brilho e sensor | `JarvisSensores.estado` |

Limite honesto: sem aparelho físico não foi medido o gesto real, o tempo de
silenciamento nem o brilho percebido; o sensor não funciona com o app fechado.

## Perfis de timbre — Fase 15 (ajuste 088, 2026-11-21)

| Recurso | Entrada | Ação | Onde |
|---|---|---|---|
| Escolher o timbre | tela “Perfis de timbre” (gaveta e catálogo) | grava o perfil e aplica tom e ritmo na síntese | `JarvisTimbre.kt`, `VozJarvis.definirTimbre`, `timbre_page.dart` |
| Grave | perfil original | tom 0,72 e ritmo 0,88, sem regressão do ajuste anterior | `core/timbre_voz.dart`, `JarvisTimbre.PERFIS` |
| Natural | perfil neutro | tom e ritmo nativos da voz do aparelho | `JarvisVoz.aplicarTimbre` |
| Ágil | perfil rápido | tom 1,15 e ritmo 1,12 | `JarvisTimbre.PERFIS` |
| Ouvir exemplo | botão na tela | fala a frase de exemplo com o timbre atual | `fraseExemploTimbre`, `VozJarvis.falar` |
| Um timbre para tudo | voz da tela e do segundo plano | as duas instâncias leem a mesma preferência do aparelho | `JarvisVoz.onInit` |
| Padrão seguro | id desconhecido ou vazio | cai no grave sem quebrar a tela | `timbreDe`, `JarvisTimbre.perfil` |

Limite honesto: a voz continua sendo a do aparelho; qualidade e percepção de
tom não foram medidas em aparelho físico.

## Segundo plano sem app aberto — Fase 15 (ajuste 089, 2026-11-21)

| Recurso | Entrada | Ação | Onde |
|---|---|---|---|
| Motor sem tela | pergunta livre sem motor do app | sobe um `FlutterEngine` do serviço com a entrada `mainFundo` | `JarvisPonteIa.kt`, `main.dart` |
| Mesma IA | pergunta livre | usa o mesmo `ProviderService`, chaves e personalidade do app | `PonteIaFundo.ligar` no motor sem tela |
| Espera do canal | motor recém-criado | tenta de novo por até 12 s até o Dart atender | `esperarCanal` |
| Motor ocioso | 3 min sem pergunta ou fim do serviço | desliga o motor para não gastar memória | `OCIOSIDADE_MS`, `JarvisPonteIa.encerrar` |
| Motivo na voz | falha da IA | separa falta de provedor, demora e falha de rede | `KwsForegroundService.responderPerguntaLivre` |

Limite honesto: o motor sem tela só existe depois de o serviço estar de pé; o
tempo de subida não foi medido em aparelho físico.

## Modo de visita (Duress PIN) — Fase 15 (ajuste 090, 2026-11-21)

| Recurso | Entrada | Ação | Onde |
|---|---|---|---|
| PIN de coação | tela “Segurança e privacidade” | valida o PIN principal, checa a política, recusa igual ao principal e grava sal e digest próprios | `BloqueioStore.definirCoacao` |
| Abrir em visita | PIN de coação na tela de bloqueio | confere os dois PINs sempre e abre o app vazio, nunca o real | `BloqueioStore.conferir`, `bloqueio_gate.dart` |
| Esconder dados | modo de visita | o app real nem é montado; conversa, memória, fichas, arquivos e chaves não aparecem | `ModoVisitaPage` |
| Sem IA na coação | pergunta no modo de visita | respostas locais, nenhum provedor, nenhuma rede | `core/modo_visita.dart` |
| Desligar a escuta | entrar em visita | para a palavra de ativação para não falar dados em voz alta | `jarvisKwsController.stop` |
| Prompt sugerido | tela de segurança e ajustes da visita | texto “Modo de visita” com regras de neutralidade, botão de copiar | `promptModoVisita` |
| Registro de uso | tela de segurança | data do último uso, só visível com o PIN principal | `coacaoUsadaEm` |

Limite honesto: esconde, não apaga nem criptografa de novo; biometria ainda abre
o app real e quem souber os dois PINs não é protegido.

## Assinatura de release — Fase 15 (ajuste 091, 2026-11-21)

| Recurso | Entrada | Ação | Onde |
|---|---|---|---|
| Chave de release | `key.properties` fora do repositório | assina o APK com a chave do projeto | `build.gradle.kts` (gerado por `tool/prepare_android_sistema.py`) |
| Ordem de procura | env `JARVIS_KEY_PROPERTIES` → `android/key.properties` → `~/.jarvis/key.properties` | o segredo fica fora da pasta do projeto por padrão | bloco `chaveRelease` |
| CI | propriedades `-P` com os secrets existentes | mesma assinatura sem arquivo versionado | `storeFile`, `storePassword`, `keyAlias`, `keyPassword` |
| Recusa de debug | build de release sem chave | para com mensagem, em vez de gerar APK que não atualiza | `gradle.taskGraph.whenReady` |
| Conferência | `tool/verificar_assinatura.py` | mostra certificado e SHA-256, compara com o esperado e reprova debug | `--exigir-release` |
| Modelo | `flutter_app/key.properties.example` | campos obrigatórios sem segredo real | — |
| Esteira de release | `.github/workflows/flutter-release-apk.yml` (disparo manual) | compila o APK arm64, decodifica o keystore dos secrets em `$RUNNER_TEMP`, confere com `keytool -list` e publica APK + SHA-256 | contrato em `tests/test_assinatura_release.py` |
| Parada sem segredo | qualquer um dos quatro secrets faltando | job para antes de compilar, sem cair na chave de debug | `test -n` de cada secret |
| Identidade Android | `tool/prepare_android_identidade.py` | `com.jarvis.nova`, rótulo e `MainActivity` no runner gerado | usado pelas duas esteiras |

Limite honesto: a chave é do dono do app e nunca entra no repositório; perdê-la
obriga todos os usuários a desinstalar para receber versões futuras.

## Atualização pelo release — Fase 15 (ajuste 092, 2026-11-21)

| Recurso | Entrada | Ação | Onde |
|---|---|---|---|
| Consultar release | tela “Atualizações” | lista os releases publicados e escolhe o primeiro com `.apk` | `JarvisAtualizacao.consultar` |
| Comparar versão | resultado da consulta | compara tag e versão instalada em três números | `versaoMaior`, `versaoMaiorQue` |
| Digesto publicado | release com `.sha256` | lê o hash do arquivo publicado; sem ele não baixa | `hashPublicado`, `hashSha256Publicado` |
| Baixar conferindo | botão “Baixar o APK” | copia para `files/updates/` medindo SHA-256 e apaga o arquivo divergente | `JarvisAtualizacao.baixar` |
| Progresso | download em curso | evento a cada 5% pelo canal `…/atualizacao/eventos` | `emitirProgresso` |
| Instalar | botão “Instalar atualização” | abre o instalador do Android com confirmação obrigatória | `JarvisAtualizacao.instalar` |
| Autorização de origem | primeira instalação | checa `canRequestPackageInstalls` e abre a tela do Android | `podeInstalar` |
| Arquivo exposto | FileProvider | só `files/updates/`, nada de armazenamento externo | `jarvis_arquivos.xml` |
| Publicar release | esteira do Actions | cria/atualiza `android-v<versão>` com APK e `.sha256` | `.github/workflows/flutter-release-apk.yml` |
| Nome do anexo | build de release | `jarvis-nova-<versão>-arm64.apk` para o atualizador achar a versão | etapa `Conferir a assinatura, nomear e gerar o SHA-256` |

Limite honesto: a instalação por cima só funciona com a mesma chave de
assinatura do APK instalado; o APK da esteira é arm64 e nada disso foi testado em
aparelho físico.

## Provedor sem chave (Zero-Key) — ajuste 093 (2026-11-21)

| Recurso | Entrada | Ação | Onde |
|---|---|---|---|
| Provedor sem chave | lista de provedores | fala com o endpoint Classic da Pollinations, compatível com OpenAI | `provedorSemChave`, `aiProviders` |
| Consentimento | interruptor “Usar sem chave” | liga/desliga o envio ao serviço público; desligado por padrão | `zero_key_store.dart`, `ProviderSettingsPage._alternarZeroKey` |
| Chamada anônima | Zero-Key ligado | nenhum cabeçalho `Authorization`, nenhuma chave gravada | `ProviderService._cabecalhos` |
| Prioridade | ordem de `aiProviders` | Zero-Key é o último: só responde se nenhum provedor com chave responder | `streamComplete`, `firstConfiguredProvider` |
| Limite do serviço público | HTTP 402/429/503 | explica o limite (≈1 resposta a cada 45 s por IP) em vez de culpar a rede | `_mensagemHttp` |
| Recusa de chave | salvar/remover chave no Zero-Key | recusa com explicação, sem gravar nada | `saveKey`, `removeKey` |
| Estado sem provedor | conversa, resumo tático e segundo plano | a mensagem cita o Zero-Key como opção | `voice_conversation_page.dart`, `resumo_ia_service.dart`, `ponte_ia_fundo.dart` |

Limite honesto: o serviço público é anônimo por IP, tem cota compartilhada e pode
mudar ou sair do ar sem aviso; o endpoint foi medido uma vez (resposta 200 sem
chave em 2026-11-21) e nada foi testado em aparelho físico.

## Descoberta de modelos — ajuste 094 (2026-11-21)

| Recurso | Entrada | Ação | Onde |
|---|---|---|---|
| Listar modelos | botão “Ver modelos” no cartão do provedor | consulta `/models` derivado do endpoint de conversa | `urlDeModelos`, `ProviderService.descobrirModelos` |
| Gemini nativo | provedor Gemini | usa `/v1beta/models` com `x-goog-api-key` (o caminho de compatibilidade responde 404) | `urlDeModelos`, `descobrirModelos` |
| Ler a resposta | corpo do provedor | lê `data[]` (OpenAI) e `models[]` (Gemini), descarta embedding e duplicado | `lerModelos` |
| Escolher modelo | janela com filtro | grava o id escolhido nas preferências, sem chave | `PreferencesModeloStore`, `escolherModelo` |
| Ordem de tentativa | chamada de IA | escolhido → padrão do app → reservas do código, sem repetir | `_modelosPara` |
| Modelo retirado | HTTP 404 | cai para o próximo da ordem na mesma chamada | laço de `complete` e `_streamProvider` |
| Voltar ao padrão | botão “Usar padrão” | apaga a escolha guardada | `_voltarAoPadrao` |
| Limite da lista | OpenRouter público | a lista é catálogo, não cota da chave; a tela avisa e o teste confirma | `_SeletorDeModelos` |
| Privacidade | descoberta | manda só a chave, nunca a conversa | corpo vazio no `GET` |

Limite honesto: os endereços foram medidos nesta sessão, mas nenhuma chave real
de cada provedor foi usada e a escolha de modelo não foi testada em aparelho
físico.

## Acessibilidade de tela — ajuste 095 (2026-11-21)

| Recurso | Entrada | Ação | Onde |
|---|---|---|---|
| Ler a tela | “ler a tela”, “o que está na tela” | percorre a janela ativa e lista textos e ações visíveis, até 120 nós | `JarvisAcessibilidade.kt`, `acessibilidade.dart` |
| Tocar pelo texto | “tocar em Enviar” | procura o texto visível, sobe até o elemento clicável e toca | `JarvisAcessibilidade.tocar` |
| Rolar a tela | “rolar para baixo/cima” | usa a primeira área rolável visível | `JarvisAcessibilidade.rolar` |
| Parar | “parar a automação de tela” | interrompe a próxima ação; nada roda em laço | `JarvisAcessibilidade.parar` |
| Consentimento | interruptor “Ler a tela e tocar por mim” | desligado por padrão; sem ele nenhuma chamada chega ao Android | `acessibilidade_store.dart`, `AcessibilidadePage._alternar` |
| Serviço do Android | Configurações ▸ Acessibilidade | sem autorização o Android não entrega o conteúdo; a tela mostra o estado real | `JarvisAcessibilidade`, `acessibilidade_service.dart` |
| Sem senha e sem digitação | leitura e toque | campo de senha some; campo de texto entra como “campo de texto”; não existe ação de digitar | `JarvisAcessibilidade.coletar`, `buscar` |
| Conversa preservada | pedido ambíguo | “como tocar violão” e “toque de recolher” não viram ação | `InterpretadorTela` |
| Privacidade | leitura | nada é gravado nem enviado à rede; a lista vive só na resposta | `AcessibilidadeService` |

Limite honesto: o serviço não foi compilado nem executado em aparelho nesta
sessão; apps protegidos contra captura devolvem pouco ou nada, e a tela diz isso
em vez de fingir que agiu.

## Comandos de tela na conversa — ajuste 096 (2026-11-21)

| Recurso | Entrada | Ação | Onde |
|---|---|---|---|
| Voz e texto | comando falado ou digitado na conversa | interpreta leitura, rolagem e toque antes de chamar a IA | `ConversaDeTela`, `VoiceConversationPage._enviar` |
| Confirmação do toque | “tocar em Enviar” | pergunta antes de agir e espera “sim” ou “cancelar” | `ConversaDeTela.perguntaDeConfirmacao`, `_pedirConfirmacaoTela` |
| Confirmação por botão | cartão na conversa | `Tocar` executa, `Cancelar` encerra sem tocar | `confirmar-toque-tela`, `cancelar-toque-tela` |
| Confirmação por fala | “sim”, “confirmo”, “pode”; “não”, “cancela” | executa ou cancela o toque pendente | `ConversaDeTela.decidir` |
| Mudança de assunto | outra pergunta com toque pendente | o toque é descartado sem executar | `VoiceConversationPage._enviar` |
| Sem consentimento | toque pedido com o interruptor desligado | recusa antes de perguntar; nada sai do app | `_tela.consentido`, `desligadoPeloApp` |
| Histórico | execução, recusa ou cancelamento | registra pedido, ação, resultado e origem | `_concluirLocal`, `_cancelarToque` |
| Limite de comandos | seis comandos seguidos | bloqueia o sexto com explicação, sem fingir execução | `_sequenciaComandos` |

Limite honesto: a confirmação falada depende do reconhecimento de fala do
aparelho; o botão na tela é o caminho garantido. Nada foi testado em aparelho.

## Tela no segundo plano — ajuste 097 (2026-11-21)

| Recurso | Entrada | Ação | Onde |
|---|---|---|---|
| Interpretar sem Flutter | voz com o app fechado | lê, rola, toca e para pela árvore da tela | `JarvisTelaVoz.interpretar`, `JarvisAcessibilidade` |
| Consentimento | preferência do app | lê `flutter.jarvis.acessibilidade.ativo`; ausente vale desligado | `JarvisTelaVoz.consentido` |
| Confirmação do toque | “tocar em Enviar” | pergunta falada e escuta “confirmar” ou “cancelar” antes de agir | `KwsForegroundService.perguntarConfirmacaoTela` |
| Prazo da confirmação | 20 s sem resposta | descarta o toque e avisa que nada foi tocado | `PRAZO_CONFIRMACAO_MS` |
| Fim do comando | qualquer desfecho | limpa a pendência; nada fica armado | `finalizarComando` |
| Leitura e rolagem | pedido direto | executam na hora, fora da thread principal | `executarTela` |
| Histórico | execução, recusa ou cancelamento | registra pedido, ação, resultado e origem de segundo plano | `JarvisFundo.registrarHistorico` |
| Escopo | leitura, toque e rolagem | não digita, não lê senha nem campo de texto | `JarvisTelaVoz`, `JarvisAcessibilidade` |

Limite honesto: o caminho do fundo depende do reconhecimento offline em
português e do serviço de acessibilidade autorizado; nada foi executado em
aparelho nesta sessão.

## Estado dos módulos, voz externa e circuito por prompt — Fase 16 (ajuste 099, 2026-11-22)

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| Estado de cada módulo | tela de módulo (catálogo) | 17 prontos, 2 parciais e 6 ausentes, cada um com motivo próprio | `core/estado_modulos.dart`, `pages.dart` |
| Aviso genérico “Integração em auditoria” | — | **removido**: não existe mais no código | `pages.dart` |
| Hermes: plano por agente | tela “Hermes Agent” | rota + passos + aviso, antes de executar | `core/hermes_plano.dart`, `services/hermes_page.dart` |
| Agentes especializados | tela “Agentes especializados” | 12 domínios e teste de roteamento no texto | `core/agentes.dart` |
| Modelos locais | tela “Modelos locais” | declara o que roda offline e o que falta; não baixa nada | `services/modelos_locais_page.dart` |
| Circuito por prompt | “CADeSIMU e elétrica” → “Criar circuito por prompt” | 9 famílias (com interruptor duplo), montagem na grade e validação pela simulação | `core/projetista.dart`, `services/projetista_page.dart` |
| Recusa do projetista | campo de pedido | fora das famílias, devolve motivo e o que sabe montar | `montarProjetoDe` |
| Voz externa por ID | tela “Voz externa (ID)” | ID padrão do projeto, validação, chave no cofre, teste e uso real nas respostas com volta para a voz local | `core/voz_externa.dart`, `services/voz_externa_service.dart`, `services/fala_jarvis.dart` |
| Reprodução do MP3 | canal `com.jarvis.nova/voz` | `falarAudio`/`pararAudio` pelo MediaPlayer, mesmo volume da voz local | `JarvisVoz.kt`, `MainActivity.kt` |
| Limites da voz externa | tela da voz externa | texto sai do aparelho, precisa de internet, consome cota | `limitesVozExterna` |

## Circuito no chat — Fase 17 (ajuste 100, 2026-11-22)

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| Pedido de circuito no texto | conversa (digitada ou falada) | interceptado depois dos comandos do aparelho e antes do provedor | `core/circuito_no_chat.dart`, `voice_conversation_page.dart` |
| Decisão conservadora | verbo de montagem + substantivo de circuito | pergunta pura (“o que é um resistor”) segue para a IA | `pedidoDeCircuito` |
| Resposta na conversa | bolha do assistente | veredito, componentes, potência e simulação fechada | `respostaPedidoDeCircuito` |
| Cartão com atalho | acima do campo de texto | “Abrir no simulador” com o esquema carregado | `_cartaoCircuito`, `CircuitoPage(inicial:)` |
| Recusa | fora das nove famílias | motivo escrito, sem cartão e sem simulador | `RespostaCircuito.ok` |
| Voz de fundo | app fora da tela | monta e fala a versão curta, sem chave | `PonteIaFundo.responderPergunta` |
| Histórico | histórico de execuções | registra `circuito por prompt` ou `circuito recusado` | `_concluirCircuito` |

## Edição por prompt — Fase 17 (ajuste 101, 2026-11-22)

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| Circuito em uso | publicado pelo simulador | último esquema aberto ou alterado na tela | `core/circuito_em_uso.dart`, `circuito_page.dart` |
| Pedido de edição | conversa e voz de fundo | decidido depois de montar e antes do provedor | `core/edicao_circuito.dart` |
| Mudança de valor | resistor, fonte, lâmpada, motor, temporizador, fusível | aplica e refaz a simulação | `_mudancaDeValor` |
| Interruptor | “abre o S1” / “fecha o S1” | muda o estado e recalcula | `Elemento.copiarCom(fechado:)` |
| Recálculo puro | “simula de novo” | nenhuma peça muda, a conta é refeita | `_reSimular` |
| Resultado no chat | antes e depois | mudanças, potência total, medida da peça e avisos | `RespostaEdicao` |
| Recusas | sem circuito, peça ambígua, valor faltando | motivo escrito, sem inventar esquema | `RespostaEdicao.ok` |
| Histórico | histórico de execuções | registra `circuito editado` ou `edição recusada` | `_concluirEdicao` |

## Esteira de CI (1.88.0)

| Peça | Onde | Para que serve |
| --- | --- | --- |
| Esteira oficial | `.github/workflows/flutter-ci.yml` | push e PR na `main`: pub get, analyze, test e contratos |
| Runner dos contratos | `ci/contratos_python.py` | roda os comandos Python do `test:all`, lidos do `package.json` |
| Contrato | `tests/test_ci_flutter.py` | esteira nova ativa, antigas removidas, grupos de concorrência únicos |
| Esteiras removidas | `build-apk.yml`, `ci-android-auditoria.yml`, `release-apk.yml` | era JS/Capacitor; apagadas do repositório |
| Grupos de concorrência | `flutter-ci-…`, `flutter-native-…`, `jarvis-flutter-release`, `jarvis-flutter-apk-teste`, `jarvis-nova-pc` | um por workflow, ninguém cancela ninguém |

## Modo programação, avatar 3D e voz do Fish Audio — Fase 18 (bloco 104, 2026-11-23)

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| Tarefas de código | criar, analisar, modificar, explicar erro, prompt | instrução própria por tarefa; validação antes de gastar chamada | `core/programacao.dart` |
| Linguagens | 17 entradas com extensão e cerca | só muda o pedido e o nome do arquivo | `linguagensCodigo` |
| Área de código | tela de programação | colar, limpar, contador e “Usar na área” a partir de um bloco | `services/programacao_page.dart` |
| Prompt de código | tela de programação | montado no aparelho, sem provedor e sem rede | `promptDeCodigo` |
| Salvar código | pasta isolada do app | `codigo_<linguagem>.txt`, sem sobrescrever | `nomeArquivoDeCodigo`, `ArquivoSandbox` |
| Execução de código | — | **não existe**: sem sandbox, terminal ou permissão | `limitesProgramacao` |
| Avatar 3D | gaveta → módulo Avatar 3D | malha por revolução, giro, perspectiva, luz e cinco estados | `core/avatar3d_geo.dart`, `avatar3d.dart` |
| Avatar no áudio | — | as expressões são prévia; não reagem ao microfone | `services/avatar_page.dart` |
| Voz externa | Gaveta → Voz → Voz externa (ID) | Fish Audio: `reference_id` no corpo, chave no `Authorization` | `core/voz_externa.dart` |
| ID padrão da voz | preferências do aparelho | `82d13948027e4be69892dd3d0104e681` | `idVozPadrao` |

## Especialidades, palco e microfone de perguntas — Fase 19 (bloco 105, 2026-11-23)

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| Especialidade CADeSIMU | conversa e voz de fundo | comando, ladder, dimensionamento, `.cad` e limites escritos | `core/especialidades.dart` |
| Especialidade programação | conversa e voz de fundo | criação, revisão, erro e teste; **sem executar** | `especialidadeProgramacao` |
| Reconhecimento da área | pedido do usuário | palavra-chave, com CADeSIMU antes de programação | `especialidadeDe` |
| Instrução no pedido | conversa, pergunta livre e ponte | entra só quando a área casa; conversa comum fica igual | `montarMensagens`, `mensagensPerguntaLivre` |
| Pedido de palco | texto do usuário | imagem, vídeo ou notícia, com o assunto limpo | `core/palco.dart` |
| Palco na conversa | frase enviada no chat | abre a tela já pesquisando, antes do provedor | `VoiceConversationPage._enviar` |
| Palco por voz com o app fechado | palavra de ativação + pedido de mídia | reconhece, abre o app e entrega tipo e assunto | `JarvisPalco.kt`, `KwsForegroundService.abrirPalco` |
| Ficha por voz e por texto | “crie/salve a ficha de…” | entende nome, idade, apelido e relação; pede consentimento e grava no cofre das fichas | `core/pedido_ficha.dart`, `services/executor_app.dart` |
| Interruptor duplo no projetista | “circuito de interruptor duplo” | duas lâmpadas com duas teclas em ramos separados, validado pela simulação | `Projetista._interruptorDuplo` |
| Núcleo flutuante 3D | Avatar 3D → “Núcleo flutuante” | janela sobreposta de 72–160 dp com esfera geodésica, brilho, arrasto, teletransporte animado, pausa, modo econômico, menu por toque longo que acompanha o arrasto, medição de quadros e consumo (CPU e bateria), com cor e ritmo por estado (ouvindo, pensando, falando) | `JarvisNucleo.kt`, `lib/nucleo/` |
| Imagens | palco | Wikimedia Commons, sem chave, miniatura de 1200 px | `lerImagensDoCommons` |
| Notícias | palco | RSS do Google Notícias em pt-BR, sem chave | `lerNoticiasDoRss` |
| Vídeos | palco | Dailymotion, sem chave; capa e link | `lerVideosDoDailymotion` |
| Link direto | palco | imagem por extensão, vídeo conhecido, página | `itemDeLink` |
| Falha da fonte | palco | tempo, conexão, HTTP e lista vazia viram frase na tela | `PalcoException` |
| Abrir no navegador | palco | `ACTION_VIEW` só para `http(s)` | `SistemaAndroid.abrirUrl` |
| Melhor transcrição | microfone da tela e do fundo | escolhe pela nota de confiança | `melhorTranscricao` |
| Pista de vocabulário | microfone (Android 13+) | elétrica, programação, palco e comandos | `EXTRA_BIASING_STRINGS` |
| Pergunta no segundo plano | palavra de ativação | até 20 s de fala; comando desconhecido vai para a IA | `JarvisEscutaFundo.LIMITE_MS` |
| Modo palco no catálogo | módulo | parcial: imagem e notícia na tela; vídeo abre fora | `catalog.dart`, `estado_modulos.dart` |

## Lançamento em uma esteira só — M6 (bloco 142, 2026-11-28)

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| Publicar o APK que se instala | tag `v<versão>` ou botão | uma esteira só: Flutter, arm64, chave de release | `.github/workflows/flutter-release-apk.yml` |
| Conferir a tag antes de compilar | esteira do release | tag, `pubspec.yaml` e `VERSAO.json` iguais em versão e versionCode | `Conferir a versão da tag, do pubspec e do VERSAO.json` |
| Testar antes de compilar | esteira do release | `flutter analyze` e `flutter test` antes do build | idem |
| Notas do Release | Release `android-v<versão>` | campo `notas` do `VERSAO.json`, mesma fonte da tela Atualizações | `VERSAO.json` |
| Esteiras aposentadas | `.github/workflows/` | `build-apk.yml`, `release-apk.yml` e `ci-android-auditoria.yml` saíram (app Capacitor) | — |
| APK de teste | botão, tag `android-v<versão>-teste` | chave de debug, não recebe atualização por cima | `flutter-apk-teste.yml` |

## Bloco 146 — léxico único de intenções e foco de áudio (2026-12-08)

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| Dicionário único de intenções | fala e texto | 19 intenções, 180+ formas, ordem de prioridade explícita e `risco` por intenção | `flutter_app/lib/core/lexico.dart` |
| Normalização de fala | todo pedido | acento, contração (`pra`/`pro`) e erros do reconhecedor (`diska`) num lugar só | `Lexico.normalizarFala` |
| Interpretadores sem cópia | comandos, tela, aparelho, abrir | passaram a usar a normalização do léxico; a tabela de acentos duplicada saiu | `comandos_android.dart`, `acessibilidade.dart`, `aparelho.dart`, `pedido_abrir.dart` |
| Regra de uma voz por turno | resposta falada | externa OU aparelho; a externa com prazo e volta na resposta seguinte | `flutter_app/lib/core/canal_fala.dart` |
| Foco de áudio | voz do JARVIS | `AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK` com tags; a música do aparelho abaixa e volta | `flutter_app/android/JarvisFocoAudio.kt` |
| Voz local calada antes do MP3 | voz externa | a síntese do aparelho é interrompida antes de o MP3 da voz externa tocar | `JarvisVoz.falarAudio` |
| Foco no gesto de parar | voz do JARVIS | `soltarTudo` devolve o áudio ao volume normal | `JarvisVoz.parar`, `shutdown` |
| Teste de tabela do léxico | fala e texto | 200 frases, mesmas formas com o mesmo destino, conversa preservada | `flutter_app/tool/lexico_test.dart` |
| Teste do canal de fala | resposta falada | uma voz por turno, prazo e volta da externa | `flutter_app/tool/canal_fala_test.dart` |

## Bloco 147 — máquina de estados de execução única (2026-12-08)

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| Máquina de estados | ligação e mensagem | sete etapas em ordem (preparar, achar alvo, abrir, conferir, tocar, verificar efeito, relatar); pular etapa é recusado | `flutter_app/lib/core/execucao.dart` |
| Plano de ligação | ligação por voz | preparar → alvo → abrir → verificar efeito → relatar; sem etapa de toque, porque quem disca é o Android | `PlanoDeExecucao.ligacao` |
| Plano de mensagem | mensagem por voz | notificação responde sem abrir o app; pela conversa abre, confere o texto e toca em Enviar | `PlanoDeExecucao.mensagem` |
| Regra do sucesso | relato da fala | só declara sucesso com o efeito verificado e o relato cumprido; falha registra o motivo e a etapa | `Execucao.podeRelatarSucesso`, `Execucao.falharEm` |
| Caminho no resultado | histórico da voz | o que foi cumprido, com `(parou)` na etapa em que falhou | `ResultadoTarefa.caminho` |
| Envio não confirmado | mensagem por voz | `enviado: false` do Android para antes do toque em vez de anunciar envio | `TarefasDaVoz._pendenciaDoResultado` |
| Teste da máquina | sem aparelho | ordem, planos, recusa de pulo, falha e sucesso | `flutter_app/tool/execucao_test.dart` |
| Teste de ligação e mensagem | sem canal Android | caminho completo, ligação recusada, conversa aberta sem envio | `flutter_app/test/tarefas_execucao_test.dart` |

## Bloco 148 — máquina de estados em música, rota e abertura de app (2026-12-08)

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| Plano de música | "toca", "pausa", "próxima", playlist | preparar → alvo → abrir → verificar → relatar; sem toque, porque quem muda o player é o Android | `PlanoDeExecucao.musica` |
| Música só leitura | "o que está tocando" | preparar → conferir → verificar → relatar; nada é mandado ao player | `PlanoDeExecucao.musica(soLeitura: true)` |
| Plano de rota | "me leva até…" | resolve o destino, abre o app de navegação e confirma que ele aceitou | `PlanoDeExecucao.rota` |
| Abertura de app | comando simples e "abre já na conversa" | acha o app, pede a abertura e confirma; o código do erro decide se parou no alvo ou na abertura | `PlanoDeExecucao.abrirApp`, `ExecutorComandosAndroid`, `AbrirAppComAcao` |
| Caminho no comando | histórico do aparelho | `ResultadoComando.caminho` e `ResultadoAppAcao.caminho` com o ponto de parada | `comandos_android_service.dart`, `abrir_app.dart` |
| Teste da abertura por comando | sem aparelho | sucesso, nome ambíguo, app ausente, recusa e sem ponte | `flutter_app/test/comandos_execucao_test.dart` |

## Bloco 149 — Fase 2: entender de vários modos (2026-12-08)

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| Variantes fonéticas | fala e texto | 55 palavras que o reconhecedor devolve fora da tabela (`disquei`→`disque`, `retomei`→`retoma`); segunda passada, aditiva | `VariantesFoneticas`, `flutter_app/lib/core/lexico.dart` |
| Distância de uma letra | nomes de contato e de app | Levenshtein com teto; folga só com três letras ou mais e mesma primeira letra | `flutter_app/lib/core/entendimento.dart` |
| Casador de nomes | "Bias" → "Bia" | um só parecido escolhe; empate pergunta; apelido ensinado manda no destino | `CasadorDeNomes.casar`, `corrigirDestino` |
| Sugestão de pedido | frase fora do léxico | verbo de ação + nome conhecido viram "Quis dizer ligar para Bia?" em vez de provedor | `SugestaoDePedido.sugerir` |
| Negação e correção | "não, cancela", "era pra Ana", "de novo" | leitura própria em três tipos; ligada à conversa no bloco 207 (`lerCorrecaoDaConversa`) | `lerCorrecao`, `TipoDeCorrecao`, `correcao_na_conversa.dart` |
| Catálogo do mapa da voz | pergunta "o que você faz por voz" | gerado de `Lexico.exemplo`, uma frase por intenção, sem lista paralela | `caminhosDaVoz` em `mapa_voz.dart` |
| Teste do entendimento | sem aparelho | 50 frases difíceis, variantes, distância, nomes, sugestão e correção | `flutter_app/tool/entendimento_test.dart` |

## Bloco 150 — Fase 4: a ilha do topo (2026-12-08)

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| Ilha do topo | pílula sobre outros apps | hora, data curta, estado da escuta, áudio, modo e bateria; conteúdo decidido no Dart, desenho no Android | `flutter_app/lib/core/ilha.dart`, `flutter_app/android/JarvisIlha.kt` |
| Modo e cor | JARVIS / ULTRON | azul `#3E8FBF` e vermelho `#D92332` mudam a pílula inteira; discrição em cinza | `ModoDaIlha`, `RetratoDaIlha.cor` |
| Quatro botões | lanterna, música, silêncio e falar agora | rótulo diz o que o toque faz e vira a frase que o executor entende; desmutar volta em 50% | `BotaoDaIlha.lista`, `BotaoDaIlha.frase` |
| Gestos da pílula | toque, duplo, arrasto e deslize | expande, fala agora, move, pausa a escuta e pula faixa, com limiares explícitos | `GestosDaIlha.deArrasto`, `GestosDaIlha.deToque` |
| Tela de bloqueio e vídeo | convivência com outros apps | nada desenhado com a tela bloqueada; some em vídeo/jogo; pacote com atividade ou processo casa | `RegrasDaIlha.avaliar`, `RegrasDaIlha.appsQueEscondem` |
| Um só desligar | pílula, app e núcleo | `JarvisIlha.parar()` é o único que remove a janela; o contrato conta os `removeView` | `DesligamentoDaIlha`, `JarvisIlha.kt` |
| Ponte da pílula | canal `com.jarvis.nova/ilha` | ligar, atualizar, esconder, desligar e escutar toques; sem ponte, erro explicado | `flutter_app/lib/services/ilha_service.dart`, `MainActivity.kt` |
| Teste da pílula | sem aparelho | 132 verificações de textos, botões, gestos, convivência e retrato | `flutter_app/tool/ilha_test.dart` |
| Teste da ponte | canal simulado | 13 testes de ligar, atualizar, desligar, visibilidade, toque e ausência de ponte | `flutter_app/test/ilha_service_test.dart` |

## Bloco 151 — Fase 5: Modo ULTRON (2026-12-08)

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| Dados da persona | JARVIS e ULTRON | nome, cor, timbre, ID de voz, palavra de ativação, limite de palavras, diretiva e onze textos | `Persona`, `flutter_app/lib/core/persona.dart` |
| Persona em vigor | app inteiro | um lugar só para ler; trocar não toca em conversa, memória nem histórico | `PersonaAtiva`, `flutter_app/lib/core/persona.dart` |
| Tratamento do ULTRON | senhor/mestre/patrão | diretiva proíbe, `corrigirTratamento` limpa a resposta e não deixa pontuação solta | `Persona.corrigirTratamento` |
| Takeover | 2,5 a 4 s | linha do roteiro, cinco fases, cor de quem assume, botão de pular e sons pendentes listados | `PlanoDeTroca`, `flutter_app/lib/core/troca_persona.dart` |
| Gatilhos da troca | voz e texto | "modo Ultron", "Ultron, assuma", "volta JARVIS"; pergunta e "ultron" sozinho não trocam | `GatilhoDePersona.ler`, `TrocaDePersona.ler` |
| Duas chaves de voz | principal e ULTRON | ordem por persona, rotação em 402/429 antes da voz local e relato de qual chave falou | `ChavesDeVoz`, `RotacaoDeVoz` em `core/rotacao_voz.dart` |
| Chave e ID do ULTRON | tela de voz externa | campos próprios; em branco, herda ID e chave principais | `voz_externa_page.dart`, `voz_externa_service.dart` |
| Troca pela conversa | "modo ultron" | aplica a persona, grava a escolha, responde a linha e fala com a voz nova | `voice_conversation_page.dart` |
| Persona persistida | preferências e backup | `jarvis.persona.modo`, carregada na tela e no motor de fundo | `PersonaService`, `main.dart` |
| Teste das personas | sem aparelho | 107 verificações de dados, tratamento, gatilhos, takeover e rotação | `flutter_app/tool/persona_test.dart` |
| Teste das chaves | rede simulada | 7 testes de rotação, 402/429, 401, sem chave e prontidão por persona | `flutter_app/test/voz_persona_test.dart` |
| Teste da troca na conversa | sem provedor | 4 testes de "modo ultron", volta, pergunta e pedido repetido | `flutter_app/test/conversa_persona_test.dart` |

## Bloco 152 — Fase 5: Takeover e Humor do ULTRON (2026-12-09)

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| Takeover | tela cheia | cinco fases do plano na ordem, animação presa à duração de 2,5 a 4 s | `TakeoverPage`, `flutter_app/lib/services/takeover_page.dart` |
| Cor de quem assume | gradiente radial | vermelho do ULTRON ao assumir, azul do JARVIS ao voltar | `Color(plano.cor)` em `takeover_page.dart` |
| Botão de pular | canto inferior direito | `takeover-pular` para a animação, avisa e fecha na hora | `TakeoverPage._pular` |
| Linha falada | fase "falar a linha" | frase exata do roteiro (`takeover-linha`), repetida na conversa | `PlanoDeTroca.linha` |
| Linhas de sistema | memória, conversa e áudio | "preservada" por construção; áudio só diz "pronto" quando o som existe | `TakeoverPage._linhasDeSistema` |
| Humor do ULTRON | seis frentes da ideologia | ineficiência, emoção, evolução, ordem, burocracia e tempo, com pensamento e três falas cada | `TemaDoHumor`, `flutter_app/lib/core/humor_ultron.dart` |
| Tirada por assunto | sem sorte | `temaPara` por palavra-chave e `linhaPara` determinística pela soma dos códigos | `HumorDoUltron` |
| Humor no prompt | só no ULTRON | bloco com a linha de pensamento, uma tirada por resposta e proibição de ameaça e de fala de filme | `HumorDoUltron.blocoDePrompt` |
| Teste da tela | sem aparelho | 7 testes de widget: cor, fases, linha, pular e fim automático | `flutter_app/test/takeover_page_test.dart` |
| Teste do humor | sem aparelho | ideologia, tema, determinismo, segurança e prompt | `flutter_app/tool/humor_ultron_test.dart` |

## Bloco 153 — Fase 5: Botão de modo da pílula (2026-12-09)

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| Toque de modo | pílula do topo | id `trocarModo`, destino sempre a outra persona | `TrocaPelaIlha`, `flutter_app/lib/core/troca_ilha.dart` |
| Rótulo do botão | cabeçalho da pílula | diz o destino ("ULTRON" no JARVIS, "JARVIS" no ULTRON), não o modo atual | `TrocaPelaIlha.rotuloDoBotao` |
| Takeover pela pílula | mesma tela da voz | abre `TakeoverPage` com origem `pilula`, aplica ao concluir e grava a escolha | `TrocaPelaIlhaService`, `flutter_app/lib/services/troca_ilha_service.dart` |
| Escuta do canal | `main` | `TrocaPelaIlhaService.ligar()` ouve o canal da pílula uma vez | `flutter_app/lib/main.dart` |
| Chave única | preferências | `PersonaService` usa `TrocaPelaIlha.chaveDaPersona` (`jarvis.persona.modo`) | `persona_service.dart`, `troca_ilha.dart` |
| Botão no Android | `botaoModo` | troca cor e rótulo na hora, grava `flutter.jarvis.persona.modo` e avisa o Flutter | `flutter_app/android/JarvisIlha.kt` |
| Modo no retrato | cor da pílula | a pílula lê `modo` do retrato e a borda segue a persona | `Retrato`, `JarvisIlha.kt` |
| Teste do toque | sem aparelho | id, destino, rótulo, plano, cores e chave de preferência | `flutter_app/tool/troca_ilha_test.dart` |
| Teste do serviço | widget | 5 testes: abrir, pular, fim automático, ignorar outro toque e sem navegador | `flutter_app/test/troca_ilha_service_test.dart` |

## Bloco 154 — Fase 5: Pílula iniciada pelo Flutter (2026-12-09)

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| retrato vivo | persona em vigor | hora, modo, cor, escuta, áudio, faixa, bateria, privacidade e visibilidade num lugar só | `PilulaViva`, `flutter_app/lib/core/pilula_viva.dart` |
| Só o que mudou | comparação | hora, modo, cor, estado, áudio, faixa, bateria e visibilidade; retrato igual não gasta a ponte | `PilulaViva.mudou` |
| Início da pílula | `main` | lê a persona, monta o primeiro retrato e chama `ligar`; sem permissão devolve falso | `PilulaService.iniciar`, `flutter_app/lib/services/pilula_service.dart` |
| Atualização | relógio de 30 s | `atualizar()` lê a preferência, aplica a persona e reenvia só o que mudou | `PilulaService.atualizar` |
| Modo do topo no app | `PersonaAtiva` | persona gravada pela pílula vira a persona do app inteiro na próxima atualização | `PilulaService._sincronizarPersona` |
| Início no boot | `main.dart` | `await PilulaService.iniciarPadrao()` depois da persona e do toque de modo | `flutter_app/lib/main.dart` |
| Teste do retrato | sem aparelho | 36 verificações de modo, escuta, áudio, visibilidade e mudança | `flutter_app/tool/pilula_viva_test.dart` |
| Teste do serviço | ponte falsa | 8 testes: iniciar, não duplicar, sem permissão, modo do topo, reenvio e ponte ausente | `flutter_app/test/pilula_service_test.dart` |

## Bloco 155 — Fase 5: Atalho do sistema para o modo (2026-12-09)

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| Dados do atalho | Android e app | id `jarvis_modo`, ação `com.jarvis.nova.ACAO_MODO`, pedido `trocarModoAtalho` | `AtalhoDoModo`, `flutter_app/lib/core/atalho_modo.dart` |
| Rótulos | lista de atalhos | "Trocar para ULTRON" / "Trocar para JARVIS" e a promessa de não apagar a conversa | `AtalhoDoModo.rotuloCurto`, `rotuloLongo` |
| Origem da troca | histórico | `trocarModo` é pílula; `trocarModoAtalho` é atalho; outro id não troca | `TrocaPelaIlha.origemDe` |
| Atalho no serviço | intenção do Android | aceita os dois ids e abre o mesmo takeover | `TrocaPelaIlhaService.entender`, `ligar` |
| Atalho no Android | lista do ícone | quarto atalho em `shortcuts.xml`, ação traduzida em `MainActivity` | `MainActivity.kt`, `shortcuts.xml` |
| Manifesto | preparador | ação declarada e conferência de quatro atalhos | `flutter_app/tool/prepare_android_sistema.py` |
| Teste do atalho | sem aparelho | 29 verificações de ids, rótulos, origem e plano | `flutter_app/tool/atalho_modo_test.dart` |
| Teste do serviço | widget | 3 testes: abrir com origem própria, voltar ao JARVIS e separar origens | `flutter_app/test/atalho_modo_service_test.dart` |

## Bloco 156 — Fase 6: palavra de ativação por modo (2026-12-09)

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| conjunto do ULTRON | ativação | três linhas com tokens do tokenizador oficial: `▁ UL T RO N`, `▁ U T RO N`, `▁A L T RO N` | `variantesUltron`, `flutter_app/lib/core/hotword_por_modo.dart` |
| um conjunto por vez | detector | `linhasArmadas` escolhe a persona em vigor; sem conjunto próprio, cai para o JARVIS | `HotwordDoModo.linhasArmadas` |
| guarda cruzada | disparo | no ULTRON, "Jarvis" é recusado; no JARVIS, "Ultron" é recusado | `HotwordDoModo.aceita` |
| limiar do modo | motor | ULTRON tira dez pontos da sensibilidade (mais exigente), preso em 0–100 | `HotwordDoModo.sensibilidadeDe` |
| chaves separadas | preferências | `jarvis.hotword.linhas.ultron` e `jarvis.hotword.linhas` | `HotwordDoModo.chaveLinhasDe` |
| gravação e rearme | troca de persona | `services/hotword_modo_service.dart` grava o conjunto e pede `aplicarHotword` | `HotwordModoService` |
| escolha no Android | `KwsForegroundService` | lê a persona, escolhe o conjunto, filtra o disparo cruzado e usa o limiar do modo | `linhasDoModo`, `aceitaNoModo`, `sensibilidadeDoModo` |
| Teste do conjunto | sem aparelho | 54 verificações de tokens, conjuntos, guarda cruzada, chaves e limiar | `flutter_app/tool/hotword_modo_test.dart` |
| Teste do serviço | ponte falsa | 6 testes de gravação, rearme, ponte caída e persona em vigor | `flutter_app/test/hotword_modo_service_test.dart` |

## Bloco 157 — Fase 6: registro dos últimos disparos (2026-12-09)

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| disparo | registro | hora, palavra legível, conjunto armado e confiança (nula quando o motor não informa) | `DisparoDaAtivacao`, `flutter_app/lib/core/registro_ativacao.dart` |
| registro dos últimos disparos | memória e regra | teto de 20, mais novo na frente, leitura saneada e resumo por conjunto | `RegistroDeDisparos` |
| confiança honesta | tela e contrato | "não informada" sem nota do motor; nota presa entre 0% e 100% | `DisparoDaAtivacao.confiancaTexto` |
| gravação | preferências | JSON em `jarvis.hotword.disparos`; corrompido devolve vazio | `RegistroDeAtivacaoStore`, `flutter_app/lib/services/registro_ativacao_store.dart` |
| registro na ativação | controlador de voz | cada disparo entra com a palavra dos dois conjuntos e o conjunto em vigor | `KwsController`, `HotwordDoModo.nomeAmigavel` |
| cartão na tela | tela de voz | últimos disparos com hora, palavra, conjunto, confiança e botão de limpar (`disparos-limpar`) | `DisparosDaAtivacaoCard`, `flutter_app/lib/services/disparos_ativacao_card.dart` |
| Teste do registro | sem aparelho | 26 verificações de limite, ordem, campos, mapa e resumo | `flutter_app/tool/registro_ativacao_test.dart` |
| Teste da gravação | preferências simuladas | 6 testes de ordem, teto, JSON corrompido e limpeza | `flutter_app/test/registro_ativacao_store_test.dart` |
| Teste do cartão | widget | 3 testes de estado vazio, campos na tela e limpar | `flutter_app/test/disparos_ativacao_card_test.dart` |
| Teste do controlador | ponte falsa | 2 testes de palavra legível e conjunto armado | `flutter_app/test/registro_ativacao_wiring_test.dart` |

## Bloco 158 — Fase 6: Seção do ULTRON na ativação (2026-12-09)

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| estado do conjunto | núcleo | "armado agora" quando a persona em vigor é a dona; senão "em espera" | `HotwordDoModo.armadoAgora`, `estadoDoConjunto` |
| motivo do estado | núcleo | diz qual palavra é recusada ou quem está no comando | `HotwordDoModo.motivoDoEstado` |
| resumo do conjunto | núcleo | conta as linhas e mostra o limiar com a sensibilidade padrão | `HotwordDoModo.resumoDoConjunto` |
| seção do ULTRON | tela de ativação | três linhas com dica, estado, motivo e aviso de um conjunto por vez | `HotwordUltronCard`, `flutter_app/lib/services/hotword_ultron_card.dart` |
| sem interruptor | decisão | o conjunto segue o modo; a seção não promete switch | `hotword_ultron_card.dart`, `kws_settings_page.dart` |
| Teste da seção | widget | 5 testes: em espera, linhas, armado, sem switch e persona ativa | `flutter_app/test/hotword_ultron_card_test.dart` |

## Bloco 159 — Fase 6: Aviso da queda na ativação (2026-12-09)

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| queda para o JARVIS | núcleo | modo ULTRON sem conjunto gravado = detector ouvindo o JARVIS | `HotwordDoModo.quedaParaJarvis` |
| aviso da queda | núcleo | diz que "Jarvis" ainda acorda até a próxima gravação | `HotwordDoModo.avisoDeQueda` |
| conjunto realmente armado | núcleo | "conjunto do JARVIS" na queda, "conjunto do ULTRON" com as linhas gravadas | `HotwordDoModo.conjuntoArmado` |
| estado na seção | núcleo | "caiu para o JARVIS" no lugar de "armado agora" | `HotwordDoModo.estadoComQueda` |
| verificação nas preferências | serviço | lê `jarvis.hotword.linhas.ultron`; falha devolve falso | `HotwordModoService.conjuntoUltronGravado` |
| bloco de aviso | tela de ativação | `hotword-ultron-queda` em vermelho, com ícone de alerta e texto explícito | `hotword_ultron_card.dart` |
| Teste da queda | widget | 4 testes novos: queda com aviso, sem aviso com conjunto, sem aviso no JARVIS e leitura real | `flutter_app/test/hotword_ultron_card_test.dart` |

## Bloco 160 — Fase 6: Confirmação sonora por conjunto (2026-12-10)

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| desenho da confirmação | núcleo | JARVIS: dois bipes (70+80+70 ms); ULTRON: um alerta (110 ms) | `ConfirmacaoDaAtivacao` |
| desenhos distintos | núcleo | `distintas()` compara perfil, duração e pausa | `ConfirmacaoDaAtivacao.distintas` |
| teto de tempo | núcleo | 400 ms; acima disso atrapalharia o microfone | `ConfirmacaoDaAtivacao.cabeNoTempo` |
| tom no Android | serviço | `TONE_PROP_BEEP` duas vezes no JARVIS, `TONE_CDMA_ABBR_ALERT` no ULTRON | `KwsForegroundService.tocarConfirmacao` |
| ordem do som | serviço | depois do filtro cruzado, antes de abrir o microfone | `KwsForegroundService.onDetected` |
| falha não cala | serviço | `try/catch` no tom; a escuta continua | `KwsForegroundService.tocarConfirmacao` |
| confirmação na tela | tela de ativação | “um toque curto e grave, sem repetição” | `hotword_ultron_card.dart`, chave `hotword-ultron-confirmacao` |
| Teste do desenho | Dart puro | 24 verificações de toques, pausa, duração, validade e descrição | `flutter_app/tool/confirmacao_ativacao_test.dart` |

## Bloco 161 — Fase 6: Arquivos empacotados da ativação (2026-12-10)

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| arquivo do JARVIS | assets | 11 linhas tokenizadas de fábrica, com cabeçalho `#` | `flutter_app/assets/hotwords/keywords_jarvis.txt` |
| arquivo do ULTRON | assets | 3 linhas: `▁ UL T RO N`, `▁ U T RO N`, `▁A L T RO N` | `flutter_app/assets/hotwords/keywords_ultron.txt` |
| formato e leitura | núcleo | comentário, vazio, espaços repetidos, repetidas e limite de 16 | `ConjuntoEmpacotado.linhasDoTexto` |
| caminho por persona | núcleo | JARVIS e ULTRON têm caminho próprio | `ConjuntoEmpacotado.caminhoDe` |
| leitor de assets | serviço | `rootBundle` com cache; falha devolve vazio | `ConjuntosEmpacotados.linhasDe` |
| gravação com o APK | serviço | usa o arquivo; sem ele, cai para o conjunto fixo | `HotwordModoService.gravar` |
| ULTRON presente | serviço | preferência vazia + arquivo no APK conta como conjunto gravado | `HotwordModoService.conjuntoUltronGravado` |
| leitura no Android | serviço | `flutter_assets/assets/hotwords/...`, sem comentário, até 16 linhas | `KwsForegroundService.linhasEmpacotadas`, `linhasJarvisArmadas` |
| Teste do formato | Dart puro | 20 verificações de caminho, comentário, repetida, limite e validade | `flutter_app/tool/conjunto_empacotado_test.dart` |
| Teste do leitor | teste | 6 testes de leitura, cache e arquivo ausente | `flutter_app/test/conjuntos_empacotados_test.dart` |

## Bloco 162 — Fase 6: Medição de 50 falas por modo (2026-12-10)

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| tentativa medida | núcleo | persona, acordou, hora; JSON com descarte de inválido | `FalaMedida` |
| contagem e taxa | núcleo | total e acertos por persona; taxa `null` sem tentativa | `MedicaoDaAtivacao.taxaDe` |
| alvo do aceite | núcleo | 50 falas por modo, teto de 200 tentativas | `MedicaoDaAtivacao.alvo`, `limite` |
| resumo para a tela | núcleo | “3 de 50 tentativas · 2 acerto(s) · 66.7%” | `MedicaoDaAtivacao.resumoDe` |
| armazenamento | serviço | chave `jarvis.hotword.medicao`, JSON; corrompido vira vazio | `MedicaoAtivacaoStore` |
| cartão de medição | tela de ativação | progresso, resumo, Acordou/Não acordou, Recomeçar | `MedicaoAtivacaoCard` |
| falso positivo | decisão | não entra na conta; fica no registro de disparos | `medicao_ativacao_card.dart` |
| Teste do núcleo | Dart puro | 32 verificações de contagem, taxa, alvo, limite e JSON | `flutter_app/tool/medicao_ativacao_test.dart` |
| Teste do cartão | widget | 6 testes: vazio, três toques, persona, recomeçar, salvo e completo | `flutter_app/test/medicao_ativacao_card_test.dart` |

## Bloco 163 — Fase 7: Triagem de notificações (2026-12-10)

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| classificação | núcleo | urgente, normal ou silenciada, por app e texto | `TriagemNotificacoes.classificar` |
| remetente silenciado | núcleo | vence até palavra de urgência; nunca vira voz | `RegrasDaTriagem.remetentesSilenciados` |
| urgência | núcleo | app VIP ou palavra (`urgente`, `agora`, `ligar`, `hospital`…) sem acento | `RegrasDaTriagem.padraoDeUrgencia` |
| modo noturno | núcleo | 22h–7h, só o urgente passa | `TriagemNotificacoes.noPeriodoNoturno` |
| só urgente | regra | vale o dia inteiro | `RegrasDaTriagem.soUrgente` |
| listas para falar | núcleo | visíveis e frases de leitura, com limite de 5 | `TriagemNotificacoes.frasesDeLeitura` |
| armazenamento | serviço | chave `jarvis.notificacoes.triagem`, JSON; inválido volta ao padrão | `TriagemNotificacoesStore` |
| cartão | tela de notificações | dois interruptores, resumo e aviso da noite | `TriagemNotificacoesCard` |
| leitura em voz alta | tela do aparelho | “Ler em voz alta” passa pela triagem e avisa quando cala tudo | `aparelho_page.dart` |
| Teste da triagem | Dart puro | 34 verificações de urgência, silêncio, noite, lista, JSON e resumo | `flutter_app/tool/triagem_notificacoes_test.dart` |
| Teste do cartão | widget | 6 testes: padrão, gravação, resumo, silenciado e regras carregadas | `flutter_app/test/triagem_notificacoes_card_test.dart` |

## Bloco 164 — Fase 7: Histórico de notificações em disco (2026-12-10)

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| item do histórico | núcleo | app, título, texto, hora, pacote e chave; JSON com descarte de inválido | `ItemHistorico` |
| regras | núcleo | 7, 14 ou 30 dias; banco fora por padrão | `RegrasDoHistorico` |
| banco | núcleo | nome do app ou pacote na lista (`nubank`, `itau`, `caixa`…); lista configurável | `HistoricoNotificacoes.ehBanco` |
| entrada | núcleo | notificação lida vira item; sem app não entra | `HistoricoNotificacoes.itemDe` |
| juntar e deduplicar | núcleo | mesma chave substitui a antiga; mais recente primeiro | `HistoricoNotificacoes.registrar` |
| reciclagem | núcleo | corta pela idade, pelo banco e pelo teto de 500 | `HistoricoNotificacoes.reciclar` |
| consulta | núcleo | o que chegou no dia e entre datas; frases para voz | `doDia`, `doPeriodo`, `frasesDoDia` |
| resumo | núcleo | “12 guardada(s) · 7 dia(s) · 3 hoje · bancos fora” | `HistoricoNotificacoes.resumo` |
| arquivo | serviço | JSON em `historico-notificacoes.json`, gravação atômica; corrompido vira vazio | `HistoricoNotificacoesStore` |
| cartão | tela de notificações | chips 7/14/30, interruptor de banco, resumo, quatro itens e limpar | `HistoricoNotificacoesCard` |
| gravação ao ler | tela do aparelho | leitura de notificações grava no histórico; falha não muda a tela | `aparelho_page.dart` |
| Teste do núcleo | Dart puro | 42 verificações de entrada, banco, reciclagem, teto, dia, JSON e resumo | `flutter_app/tool/historico_notificacoes_test.dart` |
| Teste do cartão | widget | 6 testes com arquivo temporário: padrão, 14 dias, banco, itens, reciclagem e limpar | `flutter_app/test/historico_notificacoes_card_test.dart` |

## Bloco 165 — Fase 7: Continuidade da resposta longa (2026-12-10)

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| resto pendente | núcleo | texto completo, trecho falado, hora e origem; restante calculado | `RespostaPendente` |
| de onde parou | núcleo | localiza o trecho falado; sem certeza, não guarda | `ContinuidadeDaResposta.deFala` |
| validade | núcleo | 20 minutos; depois disso o pendente não vale | `ContinuidadeDaResposta.validade` |
| partes | núcleo | trechos de até 300 caracteres, cortados em pausa | `ContinuidadeDaResposta.emPartes` |
| resumo e amostra | núcleo | “interrompida há 5 min · 3 parte(s) · voz” e a primeira frase | `ContinuidadeDaResposta.resumo` |
| trecho realmente falado | fala | guarda o texto que saiu, depois do recorte do plano | `FalaJarvis.ultimoFalado` |
| gravação ao falar | conversa | compara texto e falado e grava o resto | `voice_conversation_page.dart` |
| armazenamento | serviço | chave `jarvis.resposta.continuidade`, JSON; expirado vira vazio | `ContinuidadeRespostaStore` |
| cartão | tela de segundo plano | resumo, amostra, Continuar de onde parou e Descartar | `ContinuidadeRespostaCard` |
| falha de voz | decisão | pendente continua guardado; nada é apagado | `continuidade_resposta_card.dart` |
| Teste do núcleo | Dart puro | 45 verificações de resto, validade, partes, resumo e JSON | `flutter_app/tool/continuidade_resposta_test.dart` |
| Teste do cartão | widget | 6 testes: vazio, pendente, continuar, falha, descartar e expirado | `flutter_app/test/continuidade_resposta_card_test.dart` |

## Bloco 166 — Fase 7: Roteador de entrada de áudio (2026-12-10)

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| entradas conhecidas | núcleo | aparelho, fone com fio e Bluetooth | `EntradaDeAudio` |
| entrada informada | núcleo | tipo e nome do Android; tipo inválido é descartado | `EntradaDisponivel` |
| automático | núcleo | Bluetooth, depois fone, depois aparelho | `RoteadorDeEntrada.ordemAutomatica` |
| escolha explícita | núcleo | vale só com a entrada presente; senão volta ao automático | `RoteadorDeEntrada.resolver` |
| leitura da lista | núcleo | sem repetir tipo e sem lixo | `RoteadorDeEntrada.lerDispositivos` |
| resumo | núcleo | “ouvindo pelo fone com fio · 2 entrada(s) · automático” | `RoteadorDeEntrada.resumo` |
| opções da tela | núcleo | só as entradas presentes, em ordem fixa | `RoteadorDeEntrada.opcoes` |
| leitura no Android | nativo | `AudioManager.getDevices`, sem repetir tipo; USB conta como fone | `JarvisEntradaAudio.disponiveis` |
| preferência | nativo | chave `flutter.jarvis.entrada.audio`, valor validado | `JarvisEntradaAudio.preferencia` |
| aplicação no detector | nativo | `AudioRecord.setPreferredDevice`; sem o dispositivo, microfone padrão | `JarvisKwsEngine.aplicarEntradaPreferida` |
| rearme ao trocar | nativo | escolha grava e religa o detector quando ele está ouvindo | `MainActivity.kt` |
| ponte e cartão | tela de ativação | “Automático” e as entradas presentes, com resumo e aviso | `EntradaAudioService`, `EntradaAudioCard` |
| Teste do núcleo | Dart puro | 42 verificações de nomes, lista, automático, escolha, resumo e opções | `flutter_app/tool/entrada_audio_test.dart` |
| Teste do cartão | widget | 5 testes: automático, escolha, escolha perdida, lista vazia e ponte ausente | `flutter_app/test/entrada_audio_card_test.dart` |

## Bloco 167 — Fase 7: diário da ativação e Teste em dois aparelhos (2026-12-11)

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| aparelho na tentativa | núcleo | nome opcional, JSON e leitura antiga preservada | `FalaMedida.aparelho` |
| agrupamento por aparelho | núcleo | tentativas, acertos e taxa por nome, na ordem da primeira fala | `AparelhoMedido`, `WakelogDeAparelhos.medir` |
| amostra mínima | núcleo | 20 falas por aparelho antes de comparar | `WakelogDeAparelhos.minimoPorAparelho` |
| vencedor | núcleo | dois aparelhos, amostra suficiente e taxa diferente; empate é nulo | `WakelogDeAparelhos.vencedor` |
| frase da comparação | núcleo | sem tentativa, um aparelho, amostra curta, empate e “acordou mais” | `WakelogDeAparelhos.comparacao` |
| nome deste aparelho | armazenamento | chave `jarvis.hotword.aparelho`, até 40 caracteres | `AparelhoDoTesteStore` |
| tentativa marcada | tela de ativação | a medição grava com o nome atual | `MedicaoAtivacaoCard` |
| cartão de dois aparelhos | tela de ativação | nome, linhas por aparelho e comparação honesta | `WakelogAparelhosCard` |
| Teste do núcleo | Dart puro | 37 verificações de nome, agrupamento, taxa, amostra e comparação | `flutter_app/tool/wakelog_aparelhos_test.dart` |
| Teste do cartão | widget | 7 testes: vazio, nome, recusa, dois, um, amostra curta e persona | `flutter_app/test/wakelog_aparelhos_card_test.dart` |

## Bloco 168 — Fase 7: Modo discrição (2026-12-11)

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| estado do modo | núcleo | ligado/desligado estático, como a persona | `Discreicao.ativa` |
| voz muda | núcleo | `falaPermitida` e o motivo do silêncio | `Discreicao.falaPermitida` |
| efeitos e limites | núcleo | três efeitos e quatro limites, incluindo ícone e notificação | `Discreicao.efeitos`, `Discreicao.limites` |
| preferência | armazenamento | chave `jarvis.discreicao.ativa`, aplicada ao ler e ao gravar | `DiscreicaoStore` |
| fala calada | conversa | as duas rotas de fala param antes do plano | `FalaJarvis` |
| pílula cinza | pílula | `modoDiscreto` no retrato; o nativo desenha cinza sem pulso | `PilulaService.retrato` |
| interruptor | segundo plano | switch, resumo, efeitos, limites e aviso honesto | `DiscreicaoCard` |
| início do app | boot | preferência carregada antes da fala e da pílula | `main.dart` |
| Teste do núcleo | Dart puro | 35 verificações de estado, voz, resumo, efeitos e limites | `flutter_app/tool/discreicao_test.dart` |
| Teste do cartão | widget | 5 testes: desligado, ligar, desligar, pílula ausente e preferência | `flutter_app/test/discreicao_card_test.dart` |

## Bloco 169 — Fase 7: Modos táticos com telas filtradas (2026-12-11)

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| modos | núcleo | Livre, Engenharia, Estudos e Casa, com resumo e grupos | `ModoTatico` |
| grupos de ferramentas | núcleo | doze grupos; Sistema sempre liberado | `GrupoDeFerramentas` |
| mapa tela → grupo | núcleo | toda tela conhecida cai num grupo | `grupoDaTela` |
| mapa intenção → grupo | núcleo | toda intenção conhecida cai num grupo | `grupoDaIntencao` |
| recusa | núcleo | diz o modo, o grupo e como voltar ao Livre | `ModoTaticoAtivo.bloqueioDaTela` |
| catálogo filtrado | mapa da voz | telas e caminhos do modo; nota conta o que ficou fora | `mapaDaVoz`, `caminhosDaVoz` |
| porta única | abrir tela | recusa a tela bloqueada em qualquer caminho | `AbrirTela.abrir` |
| preferência | armazenamento | chave `jarvis.modo.tatico`; desconhecido vale Livre | `ModoTaticoStore` |
| cartão | mapa da voz | quatro chips, liberados, bloqueados e limite declarado | `ModoTaticoCard` |
| Teste do núcleo | Dart puro | 107 verificações de grupos, bloqueios, mapeamento e catálogo | `flutter_app/tool/modo_tatico_test.dart` |
| Teste do cartão | widget | 5 testes: livre, escolha, gravado, sistema e limite | `flutter_app/test/modo_tatico_card_test.dart` |

## Bloco 170 — Fase 7: Ponte de túnel com HMAC por comando (2026-12-11)

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| classificação do host | núcleo | rede local, túnel (100.64/10 e *.ts.net) ou recusado | `CaminhoDaPonte`, `classificacaoDoHost` |
| aceitação do túnel | núcleo | só com o interruptor ligado | `enderecoAceitoNaPonte` |
| chave da ponte | núcleo | HMAC do token com rótulo fixo; a chave não é o token | `chaveDaPonte` |
| mensagem canônica | núcleo | `jarvis/3` + id + hora + ação + tela | `mensagemAssinada` |
| assinatura | núcleo | HMAC-SHA256 hexadecimal, conferida em tempo constante | `assinarComando`, `assinaturaConfere` |
| validação do túnel | núcleo | exige assinatura e protocolo 3; na LAN o 2 continua | `validarComandoNaPonte` |
| negociação | núcleo | anuncia `jarvis/3` e o recurso `ponte` | `negociacaoDaPonte` |
| protocolo | comando remoto | `validarComando` aceita o protocolo esperado | `comando_remoto.dart` |
| servidor | pareamento | aceita o túnel com `permitirTunel` e exige assinatura nele | `PareamentoService` |
| interruptor | tela do pareamento | chave `jarvis.ponte.tunel`, com o limite do PC dito | `PonteRemotaCard` |
| Teste do núcleo | Dart puro | 49 verificações de faixa, chave, assinatura, recusas e negociação | `flutter_app/tool/ponte_remota_test.dart` |
| Teste do cartão | widget | 4 testes: desligada, ligar, desligar e limite | `flutter_app/test/ponte_remota_card_test.dart` |

## Bloco 171 — Fase 7: o PC fala a ponte assinada (2026-12-11)

Fecha o outro lado da ponte: o celular já estava pronto no bloco 170.

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| endereço do túnel | PC | 100.64.0.0/10 e `*.ts.net`; público recusado | `enderecoDeTunel` |
| aceitação | PC | LAN sempre; túnel só com `permitirTunel` | `enderecoAceitoNaPonte` |
| opção de criação | PC | `criarPareamento({ permitirTunel: true })`; desligada recusa antes da rede | `criarPareamento` |
| negociação | PC | lê `jarvis/3` e o recurso `ponte` | `lerNegociacao`, `aceitaPonte` |
| chave e assinatura | PC | mesma derivação e mesma mensagem canônica do celular | `chaveDaPonte`, `mensagemAssinada`, `assinarComando` |
| comando | PC | túnel em `jarvis/3` assinado; LAN em `jarvis/2` sem assinatura | `enviarComando` |
| Teste do PC | Node | 30 verificações: faixa, negociação, vetor fixo, comando e recusa | `platforms/desktop/ponte_teste.js` |
| Vetor no celular | Dart | 2 vetores fixos iguais aos do PC | `flutter_app/tool/ponte_remota_test.dart` |

## Bloco 172 — Esteiras honestas: versão conferida e Capacitor fora (2026-12-11)

Dois dos três defeitos que o roteiro manda corrigir antes de função nova. O terceiro (APK em aparelho) continua aberto.

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| portão de versão | CI | pubspec, VERSAO.json e package.json iguais; tag opcional | `ci/conferir_versao.py` |
| esteira de branches | CI | era Capacitor morta; agora analyze + test + contratos + APK debug | `.github/workflows/ci.yml` |
| versão no APK de teste | CI | confere antes de compilar, com o mesmo script | `.github/workflows/flutter-apk-teste.yml` |
| teste do portão | Python | 19 verificações herméticas e o projeto real | `tests/test_conferir_versao.py` |
| contrato do bloco | Python | prende as duas esteiras e a ordem «versão antes de compilar» | `tests/test_bloco_172.py` |

## Bloco 173 — O modo tático fecha as ações do aparelho (2026-12-11)

O bloco 169 filtrava telas e catálogo; este fecha ligação, mensagem, música, rota, núcleo e comandos Android.

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| portão por caminho | núcleo | ligação, mensagem, rota, música, mídia, núcleo e comandos, pelo grupo do modo | `PortaoTatico` |
| voz | serviço | consulta o portão antes de pedir ao Android; recusa sem caminho inventado | `TarefasDaVoz` |
| comandos Android | serviço | portão antes da ponte; o Android não recebe o pedido | `ExecutorComandosAndroid` |
| cartão | tela | diz que o filtro vale para a voz e as rotinas; toque direto fica fora | `ModoTaticoCard` |
| teste do portão | Dart puro | 37 verificações: modos, ações, comandos e frases | `flutter_app/tool/portao_tatico_test.dart` |
| testes de execução | widget/unit | 6 novos: recusa sem chamada e liberação no modo certo | `tarefas_execucao_test.dart`, `comandos_execucao_test.dart` |

## Bloco 174 — “Liga a luz” pergunta uma vez e memoriza (2026-12-11)

Item 4.6 do roteiro: “liga a luz” não pode virar lanterna silenciosamente.

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| pedido de luz | núcleo | ligar/desligar, ambiente e lanterna explícita; tela, painel e flash ficam fora | `interpretarLuz` |
| decisão | núcleo | escolha gravada: lanterna, lâmpada ou perguntar; explícito do celular vence | `decidirLuz` |
| Shelly local | núcleo | `http://host/relay/N?turn=on|off` e leitura de `ison` | `enderecoDaShelly`, `estadoDaShelly` |
| primeira vez | serviço | pergunta e não acende; resposta grava e executa o pendente | `LuzDaCasaService` |
| recusas | serviço | sem endereço, sem resposta, HTTP torto e estado divergente não viram sucesso | `LuzDaCasaService` |
| preferência | armazenamento | `jarvis.luz.escolha` e `jarvis.luz.host` | `LuzDaCasaStore` |
| cartão | tela do aparelho | escolha, endereço e limite (só Shelly; Hue/Tuya não) | `LuzDaCasaCard` |
| conversa | serviço | luz decidida antes da música | `TarefasDaVoz` |
| testes | Dart/unit/widget | 49 verificações + 8 de serviço + 3 de cartão | `tool/luz_da_casa_test.dart` e testes |

## Bloco 175 — O modo confiante dispensa a pergunta no toque de navegação (2026-12-12)

Item 4.7 do roteiro: a única confirmação devia ser a do app. Até aqui todo
toque pedia o “sim”, inclusive “tocar em Abrir” no WhatsApp.

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| lista de apps conhecidos | núcleo | 15 pacotes nomeados; app fora dela continua perguntando | `appsConhecidos`, `nomeDoApp` |
| decisão do toque | núcleo | executa só com modo ligado, consentimento, tela lida, app conhecido, alvo na tela e sem risco | `ModoConfiante.decidir` |
| motivo da pergunta | núcleo | diz qual condição falhou (modo, autorização, leitura, app, risco, alvo) | `motivoDaPergunta` |
| relato honesto | núcleo | só diz que valeu quando a tela mudou; sem mudança, diz que não viu o efeito | `ModoConfiante.relato` |
| execução | conversa | toca, relê a tela, compara a impressão e registra o caminho | `_executarConfiavel` |
| preferência | armazenamento | `jarvis.toque.confiante`, desligada por padrão | `ModoConfianteStore` |
| interruptor | tela de acessibilidade | switch, casos em que vale e limites (enviar, apagar, pagar, ligar) | `ModoConfianteCard` |
| testes | Dart puro | 42 verificações: lista, decisões, recusas, motivos e relato | `tool/modo_confiante_test.dart` |
| teste do cartão | widget | 4 testes: padrão, ligar, desligar e chave real | `test/modo_confiante_card_test.dart` |
| testes da conversa | widget | 2 novos: toca sem perguntar e confere; enviar ainda pergunta | `test/conversa_tela_test.dart` |

## Bloco 176 — A ligação escolhe o chip (2026-12-12)

Item 4.2 do roteiro: escolher o chip quando há dois SIMs. Até aqui “liga para a
Ana no chip 2” procurava o contato “Ana no chip 2” e discava no chip padrão.

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| leitura do chip | núcleo | “no chip 2”, “pelo segundo chip”, “sim 1”, “cartão dois”; a marca e o conector saem do texto | `lerChip` |
| recusa da faixa | núcleo | chip 3, 9, “nove” e afins recusam; “chip do wifi” não é chip | `PedidoDeChip.invalido` |
| pedido de ligação | núcleo | destino e chip juntos; resumo diz o chip | `PedidoLigacao` |
| ponte | serviço | manda `chip` só quando ele foi pedido | `AparelhoService.ligar` |
| conversa | serviço | chip inválido recusa antes do Android; chip válido chega à chamada | `TarefasDaVoz` |
| Android | nativo | `PhoneAccountHandle` do chip pedido; sem lista de chips, recusa em vez de discar no errado | `JarvisAparelho.ligar` |
| permissão | manifesto | `READ_PHONE_STATE`, pedida só quando o chip é citado | `patch_manifest.py` |
| testes | Dart puro | 48 verificações: frases, remoção do conector, faixa e guardas | `tool/chip_da_ligacao_test.dart` |
| testes da conversa | unit | 2 novos: chip 2 chega ao Android; chip 3 não disca | `test/tarefas_execucao_test.dart` |

## Bloco 177 — O app de música certo e o play quando nada toca (2026-12-13)

Item 4.4 do roteiro: escolher o app de música e retomar quando nada está
tocando. Até aqui o controle ia ao Spotify primeiro e “continua a música” sem
sessão não fazia nada.

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| lista de apps | núcleo | Spotify, YouTube Music, Deezer, Amazon Music, Samsung Music e VLC | `appsDeMusica`, `pacotesDeMusica` |
| app citado | núcleo | “no Deezer”, “yt music”, sem acento; “YouTube” sozinho não conta | `appDeMusicaCitado` |
| escolha | núcleo | pedido explícito → sessão aberta → primeiro instalado; pedido ausente recusa, não troca de app | `escolherAppDeMusica`, `EscolhaDeMusica` |
| estado da sessão | núcleo | tocando, pausa e sem sessão; mapa vazio não é estado lido | `EstadoDaMusica` |
| pedido de play | núcleo | “dá play”, “play”, “toca no Deezer”, “continua no YouTube Music” | `interpretarRetomada` |
| guarda do toque | conversa | “toca no <app>” não vira toque na tela | `TarefasDaVoz` |
| continua com pausa | conversa | lê a sessão e pede play em vez de só “continuar” | `_continuarMusica` |
| play no app certo | conversa | escolhe o app, recusa antes de abrir quando não existe e registra o caminho | `_retomar` |
| ponte | serviço | `appsMusica` e `midiaTocar` | `AparelhoService` |
| controlador | Android | sessão que está tocando vem antes do Spotify | `controladorDeMidia` |
| abrir e tocar | Android | abre o app, manda `KEYCODE_MEDIA_PLAY` e `play()` | `retomarMusica` |
| confirmação | Android | 8 s de sessão; só `ok` com o app tocando | `verificarPlay` |
| testes | Dart puro | 64 verificações: catálogo, citação, escolha, recusas, estado e frases | `tool/musica_do_aparelho_test.dart` |
| testes da conversa | unit | 5 novos: nada tocando, pausa, app citado, app ausente e sessão ativa | `test/tarefas_execucao_test.dart` |

## Bloco 178 — Encerrar a ligação por voz (2026-12-13)

Item 4.2 do roteiro: encerrar por voz. O léxico já reconhecia “desliga a
ligação”; ninguém executava o pedido.

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| leitura do pedido | núcleo | intenção vinda do léxico único; 14 formas; wifi, dados e bluetooth recusam | `interpretarEncerrarLigacao` |
| plano | núcleo | preparar → conferir chamada → abrir → verificar efeito → relatar | `PlanoDeExecucao.encerrarLigacao` |
| ponte | serviço | pede `encerrarLigacao` ao Android | `AparelhoService` |
| conversa | serviço | portão tático antes da ponte e caminho registrado | `TarefasDaVoz` |
| conferência | Android | sem chamada ativa, nada é encerrado | `JarvisAparelho.encerrarLigacao` |
| encerramento | Android | `TelecomManager.endCall()` no Android 9+ | `JarvisAparelho.encerrarLigacao` |
| confirmação | Android | 5 s de `isInCall`; só `ok` quando a chamada caiu | `verificarChamadaEncerrada` |
| permissão | manifesto | `ANSWER_PHONE_CALLS`, pedida na hora | `patch_manifest.py` |
| testes | Dart puro | 34 verificações: formas, recusas e alvos que não são chamada | `tool/encerrar_ligacao_test.dart` |
| testes da conversa | unit | 3 novos: caminho completo, sem chamada ativa e lanterna | `test/tarefas_execucao_test.dart` |

## Bloco 179 — Retry no envio assistido e relato do porquê (2026-12-15)

Item 4.3 do roteiro: o envio assistido ganha retry com 2 tentativas e relata
por que falhou.

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| tentativa com repetição | Android | até 2 tentativas na mesma conversa; só repete motivo que pode mudar | `JarvisEnvioSemToque.tentarComRetentativa` |
| motivo repetível | Android | `sem_botao`, `sem_texto_na_tela` e `recusado`; desligado, sem serviço, sem texto e interrompido não repetem | `JarvisEnvioSemToque.repetivel` |
| resposta completa | Android | devolve `motivo` e `tentativas` junto de `enviado` | `JarvisAparelho.abrirConversa` |
| segundo plano | Android | o envio com o app fechado usa a mesma retentativa e diz o número de tentativas | `JarvisMensagens.concluirEnvio` |
| leitura do motivo | núcleo | motivo do Android vira um dos 10 valores do enum; ausente é `desconhecido` | `motivoDoEnvio` |
| total de tentativas | núcleo | lê `tentativas`; zero vira 1 e o que passa de 2 é cortado em 2 | `tentativasDoEnvio` |
| explicação | núcleo | uma frase por motivo, sem ponto no fim | `explicacaoDaFalhaNoEnvio` |
| dica | núcleo | só para envio desligado e serviço sem autorização | `dicaParaResolverOEnvio` |
| relato | núcleo | “Tentei 2 vezes e não enviei…” ou “Não enviei…” com app e destino | `relatarFalhaNoEnvio` |
| conversa | serviço | usa o relato do núcleo; sem confirmação de envio devolve `ok: false` | `TarefasDaVoz._mensagem` |
| testes | Dart puro | 69 verificações: motivos, tentativas, explicações, dicas e frases | `tool/retentativa_de_envio_test.dart` |
| testes da conversa | unit | 4 novos: sem botão em 2 tentativas, envio desligado, toque recusado e recusa do Android | `test/tarefas_execucao_test.dart` |

## Bloco 180 — A rota começa a navegação, não só abre o mapa (2026-12-15)

Item 4.5 do roteiro: o link abre o app de mapa, mas o app pode parar no botão
«Iniciar»; o JARVIS toca e só confirma a navegação depois de ver o efeito.

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| toque em «Iniciar» | Android | procura o botão só no pacote do app de mapa, toca até 2 vezes e confere a tela | `JarvisInicioDeRota.iniciar` |
| marcas de navegação | Android | «Encerrar», «Cancelar rota», «Sair da navegação», «Stop» e afins; botão «Iniciar» que some confirma | `JarvisInicioDeRota.NAVEGANDO` |
| resposta completa | Android | devolve `ok`, `mensagem` e `situacao`; `ok` só com a navegação confirmada | `JarvisAbrirApp.iniciarRota` |
| fallback `geo:` | Android | abre o mapa no destino, mas devolve `sem_rota` e `ok: false` | `JarvisAbrirApp.mapaSemRota` |
| ponte | Android | `abrirComAcao` devolve `situacao` | `JarvisAparelho.abrirComAcao` |
| leitura da situação | núcleo | situação do Android vira um dos 10 valores; ausente é `desconhecida`, e `ok` falso sem situação é `appNaoAbriu` | `situacaoDoInicioDaRota` |
| confirmação | núcleo | só `iniciada` e `jaNavegando` confirmam a navegação | `rotaConfirmada` |
| explicação e dica | núcleo | uma frase por situação e dica só quando falta toque ou autorização | `explicacaoDoInicioDaRota`, `dicaParaComecarARota` |
| relato | núcleo | “Abri a rota até X no Waze, toquei em «Iniciar» e a navegação começou.” ou a frase honesta do que faltou | `relatarInicioDaRota` |
| conversa | serviço | usa o núcleo, devolve `ok` só com confirmação e registra o caminho até o ponto em que parou | `TarefasDaVoz._rota` |
| plano | núcleo | ganha a etapa “tocar em «Iniciar» se o app pedir” e confirma que a navegação começou | `PlanoDeExecucao.rota` |
| testes | Dart puro | 87 verificações: situações, confirmação, explicações, dicas e frases | `tool/inicio_da_rota_test.dart` |
| testes da conversa | unit | 8 novos: iniciado, já navegando, sem botão, recusado, sem confirmação, sem acessibilidade, recusa do Android e Android antigo | `test/tarefas_execucao_test.dart` |

## Bloco 181 — A faixa certa na busca do Spotify (2026-12-15)

Item 4.4 do roteiro: quando a sessão de mídia não confirma a faixa, o Android
abre `spotify:search:<faixa>`, toca no primeiro resultado que confere pela
acessibilidade e confere a sessão de novo.

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| toque no primeiro resultado | Android | procura na tela do Spotify um resultado que confere com a faixa e toca uma vez | `JarvisFaixaSemToque.tocar` |
| não é campo nem genérico | Android | ignora campo de busca editável e rótulos como «Músicas» e «Mostrar tudo» | `JarvisFaixaSemToque.GENERICOS` |
| segunda confirmação | Android | espera a sessão por 8 s, toca no resultado e espera mais 8 s | `JarvisAparelho.verificarFaixa` |
| resposta completa | Android | devolve `ok`, `mensagem` e `situacao`; `ok` só com a sessão confirmando | `JarvisAparelho.explicarFalhaDaFaixa` |
| leitura da situação | núcleo | situação do Android vira um dos 9 valores; Android antigo com `ok` verdadeiro continua confirmado | `situacaoDaFaixa` |
| confirmação | núcleo | só `confirmada` confirma a faixa | `faixaConfirmada` |
| explicação e dica | núcleo | uma frase por situação e dica só quando falta tocar ou autorizar | `explicacaoDaFaixa`, `dicaParaTocarAFaixa` |
| relato | núcleo | “Tocando "X" no Spotify; a sessão de mídia confirmou a faixa.” ou a frase honesta do que faltou | `relatarFaixa` |
| conversa | serviço | usa o núcleo, devolve `ok` só com confirmação e registra o ponto de parada | `TarefasDaVoz._tocarFaixa` |
| plano | núcleo | opção `tocar` na música com o toque no primeiro resultado e a confirmação da sessão | `PlanoDeExecucao.musica` |
| testes | Dart puro | 87 verificações: situações, confirmação, explicações, dicas, frases e plano | `tool/tocar_faixa_test.dart` |
| testes da conversa | unit | 7 novos: confirmada, toque sem confirmação, sem resultado, sem acessibilidade, recusado, Android antigo e recusa | `test/tarefas_execucao_test.dart` |

## Bloco 182 — Ligação negada cai no discador, avisando (2026-12-15)

Item 4.2 do roteiro: se `CALL_PHONE` for negada, a ligação cai para
`ACTION_DIAL` avisando que só abriu o discador.

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| permissão com continuação | Android | o pedido de `CALL_PHONE` guarda o que fazer com a resposta | `JarvisAparelho.Pendente` |
| discagem de verdade | Android | `ACTION_CALL` separado, com a conferência de chip de sempre | `JarvisAparelho.discar` |
| fallback `ACTION_DIAL` | Android | abre o discador com o número e devolve `ok: false` e `situacao: discador` | `JarvisAparelho.abrirDiscador` |
| discador que não abriu | Android | devolve `ok: false` e `situacao: sem_discador` | `JarvisAparelho.abrirDiscador` |
| leitura da situação | núcleo | situação do Android vira um dos 5 valores; Android antigo com `ok` verdadeiro continua discando | `situacaoDaLigacao` |
| confirmação | núcleo | só `discou` confirma a ligação | `ligacaoConfirmada` |
| explicação e dica | núcleo | uma frase por situação e dica só para tocar no discador ou autorizar | `explicacaoDaLigacao`, `dicaParaLigar` |
| relato | núcleo | “A permissão de telefone foi negada, então não liguei para X. Abri o discador; toque em ligar para completar.” ou a mensagem do Android | `relatarLigacao` |
| conversa | serviço | usa o núcleo, devolve `ok` só com discagem confirmada e registra o ponto de parada | `TarefasDaVoz._ligar` |
| testes | Dart puro | 56 verificações: situações, confirmação, explicações, dicas e frases | `tool/ligacao_pelo_discador_test.dart` |
| testes da conversa | unit | 6 novos: discador, sem discador, discou, chip com permissão negada, recusa do Android e Android antigo | `test/tarefas_execucao_test.dart` |

## Bloco 183 — Motor de voz preferido e aviso honesto do motor (2026-12-15)

Fase 3 do roteiro: trocar o motor de síntese no aparelho, sem cair no motor do
Google sem avisar (o ULTRON evita o Google por padrão).

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| Google ou não | núcleo | pacote `com.google.android.tts` ou pacote/rótulo com Google + tts/speech/voz | `motorEhGoogle` |
| leitura dos motores | núcleo | lê `motores` do status; `portugues` é verdadeiro, falso ou desconhecido | `MotorDeVoz.deMapa`, `MotorDeVoz.listaDeMapas` |
| escolha | núcleo | preferido instalado → em uso → primeiro não-Google → primeiro | `escolherMotor` |
| modo ULTRON | núcleo | `evitarGoogle` troca o Google por outro instalado; se só há Google, avisa | `escolherMotor` |
| avisos e resumo | núcleo | Google sem escolha do usuário, preferido ausente, motor sem pt-BR e nenhum motor | `avisoDoMotor`, `resumoDoMotor` |
| preferência e lista | Android | grava o pacote em `jarvis_voz/motor` e lista os serviços de TTS instalados | `JarvisMotorDeVoz` |
| troca de motor | Android | fecha o `TextToSpeech`, reabre no pacote escolhido e reinicia o idioma | `JarvisVoz.definirMotor` |
| fallback honesto | Android | preferido que não inicia volta ao padrão com `avisoMotor` | `JarvisVoz.onInit` |
| status completo | Android | `motorPreferido`, `motorEmUso`, `motorGoogle`, `temPortugues`, `avisoMotor` e `motores` | `JarvisVoz.status` |
| ponte Dart | serviço | `definirMotor(pacote)` e `motorDeVoz()` | `VozJarvis` |
| tela | tela | cartão “MOTOR DE VOZ” com resumo, aviso e opções | `TimbrePage` |
| preparador do APK | build | copia também `JarvisEntradaAudio.kt`, `JarvisInicioDeRota.kt`, `JarvisFaixaSemToque.kt` e `JarvisMotorDeVoz.kt` | `tool/prepare_android_sistema.py` |
| testes | Dart puro | 66 verificações: Google, leitura, escolha, ULTRON, avisos e resumo | `tool/motor_de_voz_test.dart` |
| testes da tela | widget | 2 novos: aviso do Google com lista e escolha de motor gravada | `test/timbre_page_test.dart` |

## Bloco 184 — O ULTRON evita o motor do Google no aparelho (2026-12-15)

Fase 3 + Fase 5 do roteiro: a persona em vigor vale também na escolha do motor
de síntese. No ULTRON, o Google é trocado por outro motor instalado; ao voltar
ao JARVIS, o motor preferido volta.

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| persona no aparelho | Android | lê `flutter.jarvis.persona.modo` das preferências do Flutter | `JarvisMotorDeVoz.persona`, `ehUltron` |
| motor padrão do sistema | Android | lê `Settings.Secure.TTS_DEFAULT_SYNTH` | `JarvisMotorDeVoz.padraoDoSistema` |
| escolha pelo modo | Android | preferido instalado → padrão do sistema; no ULTRON, Google é trocado pelo primeiro não-Google instalado | `JarvisMotorDeVoz.escolher(context)` |
| motor pedido x preferido | Android | `motorEscolhido` é o pacote pedido agora; `motorPreferido` é o gravado pelo usuário | `JarvisVoz` |
| troca de motor | Android | grava a preferência e reabre o `TextToSpeech` no pacote resultante | `JarvisVoz.definirMotor`, `reabrirMotor` |
| fallback honesto | Android | se o pacote escolhido não inicia, volta ao padrão com aviso próprio | `JarvisVoz.onInit` |
| troca de persona | Android | `aplicarPersona()` reinicia o sintetizador só se o pacote mudou | `JarvisVoz.aplicarPersona`, canal `aplicarPersona` |
| status | Android | `motorEscolhido` e `modoUltron` acrescentados | `JarvisVoz.status` |
| ponte Dart | serviço | `aplicarPersona()` chama o canal e devolve `false` fora do Android | `VozJarvis` |
| troca gravada | serviço | `gravar` reavalia o motor depois de salvar a persona | `PersonaService.gravar` |
| troca pela pílula | serviço | reavalia o motor quando a persona muda pelo topo | `PilulaService._sincronizarPersona` |
| tela de timbre | tela | no ULTRON passa `evitarGoogle`/`ultron` e mostra o aviso do modo | `TimbrePage` |
| aviso honesto no ULTRON | núcleo | Google preferido no ULTRON também avisa; fora do ULTRON continua sem aviso | `avisoDoMotor` |
| testes | Dart puro | 73 verificações: 7 novas de ULTRON | `tool/motor_de_voz_test.dart` |
| testes da tela | widget | 1 novo: ULTRON evita o Google e mostra o aviso do modo | `test/timbre_page_test.dart` |

## Bloco 185 — A voz do aparelho só fica iniciada quando precisa (2026-12-15)

Fase 3 do roteiro: com a voz externa ligada e funcionando, o `TextToSpeech` do
aparelho é desligado e só volta quando a voz local for realmente usada.

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| decisão da reserva | núcleo | externa desligada/prazo vencido → aparelho principal; microfone aberto → pronto; externa falou → pode desligar | `decidirReservaDaVoz` |
| papel e motivo | núcleo | `PapelDaVozDoAparelho.principal/reserva` e motivo em português | `DecisaoDaReserva` |
| resumo | núcleo | frase curta da reserva para a tela | `resumoDaReserva` |
| motor sob demanda | Android | o `TextToSpeech` nasce em `garantirMotor()`, usado por `falar`, `falarEmFila` e `status` | `JarvisVoz` |
| desligar o motor | Android | `liberarMotor()` fecha o sintetizador e zera `motorEmUso`/`temPortugues`/`vozEscolhida`; preferência continua | `JarvisVoz.liberarMotor` |
| canal | Android | método `liberarMotor` no canal `com.jarvis.nova/voz` | `MainActivity` |
| ponte Dart | serviço | `liberarMotor()` chama o canal e devolve `false` fora do Android | `VozJarvis` |
| aplicação na fala | serviço | depois da fala externa, consulta o núcleo e desliga o motor local | `FalaJarvis._liberarLocalSeReserva` |
| testes | Dart puro | 21 verificações: regras, ordem, motivos e resumo | `tool/voz_de_reserva_test.dart` |
| testes da fala | unit | 4 verificações novas: externa falando libera; desligada/erro não libera; fluxo libera | `test/fala_jarvis_test.dart` |

## Bloco 186 — A notificação do serviço fala a persona em vigor (2026-12-15)

Fase 5.3 do roteiro: trocar de modo troca também a notificação e os avisos do
serviço em segundo plano.

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| textos por persona | núcleo | nome do app, título ativo, escuta, pedido, “não entendi”, confirmação, ação na tela e abertura | `TextosDoServico` |
| escolha do modo | núcleo | `doModo('ultron')`; vazio/desconhecido cai no JARVIS | `TextosDoServico.doModo` |
| abertura com alvo | núcleo | “Abrindo a visão…”; alvo vazio → “Abrindo…” | `TextosDoServico.abrindo` |
| mapa para contrato | núcleo | oito chaves repetidas no Android | `TextosDoServico.paraMapa` |
| leitura da persona | Android | lê `flutter.jarvis.persona.modo` | `JarvisTextosDoModo.ehUltron` |
| frases no Android | Android | mesmas frases do núcleo; ULTRON curto e sem “por favor” | `JarvisTextosDoModo` |
| notificação fixa | Android | título `nomeApp` e texto `ouvindo` seguem o modo | `KwsForegroundService.buildNotification` |
| avisos de alta prioridade | Android | título `tituloAtivo`; corpo por persona | `KwsForegroundService.avisarAtivo` |
| preparador do APK | build | copia `JarvisTextosDoModo.kt` | `tool/prepare_android_sistema.py` |
| testes | Dart puro | 49 verificações: frases, menção cruzada, modo desconhecido, alvo vazio e chaves | `tool/textos_do_servico_test.dart` |

## Bloco 187 — A conversa e o título do app falam a persona (2026-12-15)

Fase 5.3 do roteiro: título do app, autor da resposta, aviso de geração e dica
do campo saem de `Persona.textos`.

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| textos da conversa | núcleo | título, autor, processamento e dica derivados de `Persona.textos` | `TextosDaConversa.de` |
| persona em vigor | núcleo | `atual` lê `PersonaAtiva.textos` | `TextosDaConversa.atual` |
| mapa para contrato | núcleo | quatro chaves | `TextosDaConversa.paraMapa` |
| título do app | app | `MaterialApp.title` segue a persona | `main.dart` |
| autor no compartilhamento | tela | “Você” ou `JARVIS`/`ULTRON` | `voice_conversation_page.dart` |
| aviso de geração | tela | “JARVIS está processando…” ou “ULTRON está processando…” | `voice_conversation_page.dart` |
| dica do campo | tela | “Fale ou escreva o pedido…” ou “Diga o comando.” | `voice_conversation_page.dart` |
| testes | Dart puro | 27 verificações: textos, menção cruzada, mapa e persona em vigor | `tool/textos_da_conversa_test.dart` |

## Bloco 188 — A tela inicial e o menu falam a persona (2026-12-15)

Fase 5.3 do roteiro: barra do topo, subtítulo, faixas de microfone e cabeçalho
do menu lateral saem de `Persona.textos`.

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| textos da tela inicial | núcleo | barra, subtítulo, menu, rótulo do menu e faixas de microfone | `TextosDaInicio.de` |
| persona em vigor | núcleo | `atual` lê `PersonaAtiva.textos` | `TextosDaInicio.atual` |
| mapa para contrato | núcleo | seis chaves | `TextosDaInicio.paraMapa` |
| barra do topo | tela | nome e subtítulo da persona | `home_screen.dart` |
| faixas de microfone | tela | `tituloBarra` e `avisoMudo`/`avisoAtivo` | `home_screen.dart` |
| menu lateral | tela | “COMMAND CENTER / J.A.R.V.I.S. Nova” ou “CONTROLE ULTRON / ULTRON” | `drawer.dart` |
| testes | Dart puro | 35 verificações: textos, menção cruzada, mapa e persona em vigor | `tool/textos_da_inicio_test.dart` |

## Bloco 189 — Ajustes, módulos, bloqueio e tarefas falam a persona (2026-12-15)

Fase 5.3 do roteiro: rótulos de módulos, personalidade, bloqueio, visita,
acessibilidade e tarefas saem da persona em vigor.

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| textos de telas | núcleo | módulos, personalidade, bloqueio, visita, prefixo de tarefa, envio sem toque e limite de acessibilidade | `TextosDasTelas.daPersona` |
| persona em vigor | núcleo | `atual` lê `PersonaAtiva.atual` | `TextosDasTelas.atual` |
| mapa para contrato | núcleo | oito chaves | `TextosDasTelas.paraMapa` |
| lista de módulos | tela | “Capacidades do J.A.R.V.I.S.” ou do ULTRON | `systems_view.dart` |
| personalidade | tela | “COMO O J.A.R.V.I.S. FALA” ou do ULTRON | `personalidade_page.dart` |
| bloqueio e visita | tela | `bloqueioTitulo` e `visitaTitulo` | `bloqueio_page.dart`, `modo_visita_page.dart` |
| acessibilidade | tela | envio sem toque e limite de leitura por persona | `acessibilidade_page.dart` |
| títulos de tarefa | tela | prefixo “JARVIS · ” ou “ULTRON · ” | `tarefas_page.dart` |
| testes | Dart puro | 46 verificações: textos, menção cruzada, mapa e persona em vigor | `tool/textos_das_telas_test.dart` |

## Bloco 190 — Sons do takeover por persona (2026-12-15)

Fase 5.4 do roteiro: o JARVIS ganhou os dois sons próprios, os três arquivos
foram empacotados no APK e a tela de takeover passou a tocar a troca.

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| sons próprios | assets | `sfx_jarvis_retake.wav`, `sfx_mode_switch.wav` e `sfx_jarvis_takeover.wav`, sintetizados | `assets/sons/` |
| empacotamento | build | `pubspec.yaml` inclui `assets/sons/` | `pubspec.yaml` |
| lista fechada | núcleo | três nomes conhecidos; fora da lista ou com `..` não é aceito | `SonsDaTroca.arquivoDisponivel` |
| ordem de toque | núcleo | troca de modo primeiro, som da persona depois | `SonsDaTroca.emOrdem` |
| plano de troca | núcleo | os três sons entram como disponíveis | `TrocaDePersona.entre` |
| reprodução no Flutter | serviço | canal `com.jarvis.nova/som`; fora do Android devolve 0 | `SomDaTrocaService` |
| tela de takeover | tela | toca ao abrir; para ao pular e ao fechar | `TakeoverPage` |
| reprodução no Android | Android | copia o asset do APK para o cache e toca com `MediaPlayer` em sequência | `JarvisSonsDaTroca` |
| canal | Android | `tocarTroca` e `pararTroca` | `MainActivity` |
| preparador do APK | build | copia `JarvisSonsDaTroca.kt` | `tool/prepare_android_sistema.py` |
| testes | Dart puro | 19 verificações: lista, caminho, ordem, plano vazio e indisponível | `tool/sons_da_troca_test.dart` |

## Bloco 191 — As telas restantes falam a persona (2026-12-15)

Fase 5.3 do roteiro: fim da troca de textos fixos de JARVIS nas telas restantes.

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| texto vivo | núcleo | `comPersona` troca “JARVIS”/“J.A.R.V.I.S.” pela persona em vigor | `core/texto_vivo.dart` |
| nomes protegidos | núcleo | “JARVIS Nova”, “J.A.R.V.I.S. Nova”, “JARVIS-Nova”, “JARVIS no celular” e “JARVIS do PC” ficam intactos | `comPersona` |
| telas e mensagens | Flutter | 42 arquivos, ~90 ocorrências envoltas em `comPersona(...)` | `lib/services/`, `lib/core/`, `home_screen.dart`, `nucleo_page.dart` |
| listas e frases fixas | núcleo | limites, permissões, perfis de timbre, boas-vindas da visita e textos de contatos viraram getters | `discreicao.dart`, `fundo.dart`, `gestos.dart`, `tutorial.dart`, `timbre_voz.dart`, `modo_visita.dart`, `permissao_contatos.dart` |
| fora do alcance | vários | prompts, User-Agent, conjuntos de ativação e metadados de backup/certificado continuam fixos | `personalidade.dart`, `palco_service.dart`, `hotword_por_modo.dart`, `backup*.dart` |
| testes | Dart puro | 16 verificações: JARVIS igual, ULTRON trocando, nomes protegidos, mistura e volta | `tool/texto_vivo_test.dart` |

## Bloco 192 — Tile de configurações rápidas para trocar a persona (2026-12-15)

Fase 5.5 do roteiro: o último gatilho da troca que faltava (voz, pílula e atalho já existiam).

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| dados do tile | núcleo | `TileDoModo`: id, ação `com.jarvis.nova.ACAO_TILE`, pedido `trocarModoTile`, rótulo, dica, estado ativo só no ULTRON e plano com origem `tileDeConfiguracoes` | `core/tile_modo.dart` |
| origem da troca | núcleo | `TrocaPelaIlha.origemDe` reconhece o tile sem misturar com pílula nem atalho | `core/troca_ilha.dart` |
| tile no Android | Android | `JarvisTileModo` (`TileService`) mostra a persona atual e abre o app com `ACAO_TILE`; `MainActivity` traduz para `trocarModoTile` | `JarvisTileModo.kt`, `MainActivity.kt` |
| ícone e nome | recursos | vetor 24dp `ic_tile_modo.xml` e string `tile_modo_nome` | `res/drawable/ic_tile_modo.xml`, `res/values/jarvis_sistema.xml` |
| manifesto | build | preparador copia o `.kt`, declara o serviço com `BIND_QUICK_SETTINGS_TILE` e `QS_TILE` e confere o ícone | `tool/prepare_android_sistema.py` |
| testes | Dart puro | 37 verificações: ids, origem própria, rótulos iguais aos do Kotlin, estado e plano | `tool/tile_modo_test.dart` |
| testes | Flutter | 2 testes: tile abre o takeover e grava a persona; no ULTRON volta ao JARVIS | `test/troca_ilha_service_test.dart` |

## Bloco 193 — Botões e gestos da pílula ligados ao executor (2026-12-15)

Fase 4 do roteiro: os controles da pílula do topo deixam de só chegar ao canal e passam a executar.

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| tradução dos ids | núcleo | `AcaoDaPilula` transforma botões e gestos em frase com o estado atual, microfone, pausa da escuta, troca de modo ou ignorar | `core/acoes_da_pilula.dart` |
| execução | serviço | `AcoesDaPilulaService.receber` usa `ExecutorComandosAndroid`, depois `TarefasDaVoz`, e fala o resultado com `FalaJarvis` | `services/acoes_da_pilula_service.dart` |
| estado dos botões | serviço | `ExecutorComandosAndroid.estado()` lê lanterna e volume; `AparelhoService.midiaAtual` diz se há música tocando | `comandos_android_service.dart` |
| pausar escuta | serviço | chama `jarvisKwsController.stop()` e relata sucesso ou falha | `acoes_da_pilula_service.dart` |
| ouvinte único | serviço | `AcoesDaPilulaService.ligar()` usa `IlhaService.compartilhada`; a troca de modo e as ações da pílula passam pelo mesmo ouvinte | `main.dart` |
| canal único | serviço | `IlhaService.compartilhada` impede que `PilulaService` e `TrocaPelaIlhaService` sobrescrevam o `aoAcao` um do outro | `ilha_service.dart`, `pilula_service.dart`, `troca_ilha_service.dart` |
| falar agora no Android | Android | `JarvisIlha.abrirVoz()` abre o app com `MainActivity.ACAO_VOZ` no botão e no toque duplo | `JarvisIlha.kt` |
| testes | Dart puro | 38 verificações: botões com estado, gestos, troca de modo, espaços e ignorados | `tool/acoes_da_pilula_test.dart` |
| testes | Flutter | 13 testes: execução, quedas, falha honesta, pausa, microfone, troca, ouvinte único, dono único e leitura de estado | `test/acoes_da_pilula_service_test.dart` |

## Bloco 194 — A pílula mostra o estado real do aparelho (2026-12-15)

Fase 4 do roteiro: o retrato da pílula deixa de ser de fachada e lê bateria, mídia, botões e escuta.

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| leitura das fontes | núcleo | `LeituraDaPilula.deFontes` lê bateria (0–100), carregando, sessão de mídia (`tocando`, título, artista, posição), lanterna e mudo; fonte ausente fica nula/silêncio, sem inventar | `core/leitura_da_pilula.dart` |
| retrato com os botões | núcleo | `PilulaViva.montar` aceita lanterna, música e mudo; `PilulaViva.mudou` reenvia quando o rótulo do toque muda | `core/pilula_viva.dart` |
| leitura no serviço | serviço | `PilulaService.lerRetrato()` lê `AparelhoService.status`, `AparelhoService.midiaAtual`, `ExecutorComandosAndroid.estado` e a fase do `jarvisKwsController`; falha de uma fonte só zera aquele campo | `services/pilula_service.dart` |
| testes | Dart puro | 37 verificações: bateria, faixa, posição, pausada, sem título, fontes ausentes, faixa da bateria, rótulos e `mudou` | `tool/leitura_da_pilula_test.dart` |
| testes | Flutter | 3 testes: retrato com dados reais, reenvio quando o aparelho muda e queda honesta | `test/pilula_service_test.dart` |

## Bloco 195 — A pílula respeita tela bloqueada, privacidade e app em foco (2026-12-15)

Fase 4 do roteiro: as regras de convivência da pílula recebem o ambiente real da tela.

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| ambiente da tela | núcleo | `AmbienteDaPilula`: tela bloqueada, app em foco, microfone/câmera em uso e disponibilidade; `deMapa` cai no neutro sem Android | `core/ambiente_da_pilula.dart` |
| leitura da pílula | núcleo | `LeituraDaPilula.deFontes` aceita `ambiente` e repassa os quatro campos | `core/leitura_da_pilula.dart` |
| leitura no serviço | serviço | `PilulaService.lerRetrato()` lê `lerAmbiente` em separado com queda própria e monta o retrato com tela bloqueada, app em foco e privacidade | `services/pilula_service.dart` |
| canal | serviço | `IlhaService.lerAmbiente()` chama o método `ambiente` do canal da ilha | `services/ilha_service.dart` |
| ambiente no Android | Android | `JarvisAmbiente.ler`: tela bloqueada, app em foco e microfone/câmera por `AppOpsManager.startWatchingActive` (API 30+) | `android/JarvisAmbiente.kt` |
| pacote em foco | Android | `JarvisAcessibilidade.pacoteEmFoco()` devolve o último pacote fora do app | `android/JarvisAcessibilidade.kt` |
| canal | Android | método `ambiente` no canal da ilha | `android/MainActivity.kt` |
| preparador do APK | build | copia `JarvisAmbiente.kt` | `tool/prepare_android_sistema.py` |
| testes | Dart puro | 37 verificações: `deMapa`/`paraMapa`, leitura, tela bloqueada, vídeo, app comum, privacidade e reenvio | `tool/ambiente_da_pilula_test.dart` |
| testes | Flutter | 3 testes: tela bloqueada e vídeo escondem, microfone em uso reenvia, falha do ambiente não esconde | `test/pilula_service_test.dart` |

## Bloco 196 — Tocar faixa no Deezer e no YouTube Music (2026-12-15)

Fase 1, item 4.4 do roteiro: a busca da faixa usa o app de música citado no pedido.

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| app do pedido | núcleo | `interpretarSpotify` lê o app citado e tira o nome do app da faixa; `PedidoSpotify` ganha `app`, `pacote` e `nomeDoApp` | `core/aparelho.dart` |
| apelidos públicos | núcleo | `apelidosDoAppDeMusica` expõe os apelidos do app | `core/musica_do_aparelho.dart` |
| endereços de busca | núcleo | `urisDeBuscaDaFaixa`: Spotify, Deezer (esquema + site reserva) e YouTube Music; app fora da lista fica vazio | `core/tocar_faixa.dart` |
| envio do pacote | serviço | `AparelhoService.spotify` manda o pacote; `TarefasDaVoz` relata o app pedido | `services/aparelho_service.dart`, `services/tarefas_da_voz.dart` |
| busca no Android | Android | `tocarFaixa` usa o pacote na URI, no `MEDIA_PLAY_FROM_SEARCH` e no toque pela acessibilidade; `abrirBuscaNoApp` abre o endereço do app | `android/JarvisAparelho.kt` |
| toque na busca | Android | `JarvisFaixaSemToque` cobre os três apps pelo pacote recebido | `android/JarvisFaixaSemToque.kt` |
| testes | Dart puro | verificações de Deezer, YouTube Music, sem app, “toca no Deezer” sem faixa, endereços e frase | `tool/tocar_faixa_test.dart` |
| testes | Flutter | 2 testes: faixa no Deezer e no YouTube Music com pacote, faixa limpa e relato | `test/tarefas_execucao_test.dart` |

## Bloco 197 — “Parar tudo” cancela fala, música e automação (2026-12-15)

Fase 4 do roteiro: a frase “para tudo” e o botão do painel da pílula passam a executar de verdade.

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| reconhecimento | núcleo | `pedidoDePararTudo` casa “para/parar/pare/cancela/cancelar/cancele tudo” e ignora “para a automação”, “para a música” e negação | `core/parar_tudo.dart` |
| plano | núcleo | `PlanoDoParar.de(musicaTocando:)`: fala e automação sempre; música só quando tocando | `core/parar_tudo.dart` |
| relato honesto | núcleo | `relatarPararTudo` nomeia o que parou e o que falhou; nada parado não vira sucesso | `core/parar_tudo.dart` |
| execução | serviço | `TarefasDaVoz._pararTudo`: `FalaJarvis.parar`, pausa a música se `EstadoDaMusica.tocando`, `PararAutomacao` na acessibilidade; injetores `pararFala`/`pararAutomacao` | `services/tarefas_da_voz.dart` |
| voz do app | serviço | a tela de conversa cala a própria fala no “para tudo” | `services/voice_conversation_page.dart` |
| pílula | núcleo + Android | botão “Parar tudo” envia `pararTudo`; `AcaoDaPilula` traduz para “para tudo” | `core/acoes_da_pilula.dart`, `android/JarvisIlha.kt` |
| testes | Dart puro | 34 verificações: frases, plano, relato completo/parcial/falho | `tool/parar_tudo_test.dart` |
| testes | Dart puro | 2 verificações de `pararTudo` na pílula | `tool/acoes_da_pilula_test.dart` |
| testes | Flutter | 4 testes: tudo parado, música parada, falha nomeada e “para a automação” fora | `test/tarefas_execucao_test.dart` |

## Bloco 198 — Silenciar por 15/30/60 min pela pílula (2026-12-16)

Fase 4 do roteiro: a sugestão extra “silenciar por 15/30/60 min” do painel da pílula ganha botões, frase e execução no Android.

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| opções e frase | núcleo | `opcoesDeSilencioMin = [15, 30, 60]`; `rotuloDoSilencio` (`15 min`, `1 h`); `pedidoDeSilencioTemporizado` (“silencia por N minutos”) | `core/silencio_temporizado.dart` |
| leitura do pedido | núcleo | `minutosDeSilencioDoPedido` lê minutos ou horas; negação, “silencia a música” e prazo fora de 1 min–24 h ficam de fora | `core/silencio_temporizado.dart` |
| estado | núcleo | `SilencioTemporizado` com minutos, início, fim, `estaAtivo`, `restante` e mapa | `core/silencio_temporizado.dart` |
| comando | núcleo | `ComandoVolume.duracaoMinutos` e `temporizado`; “silencia por 15 minutos” vira volume 0 com prazo; “silencia” simples vira volume 0 | `core/comandos_android.dart` |
| canal | serviço | `ExecutorComandosAndroid` envia `duracaoMinutos` ao Android só quando há prazo | `services/comandos_android_service.dart` |
| pílula | núcleo + Android | “Silenciar por 15 min · 30 min · 1 h” no painel; `AcaoDaPilula` traduz `silenciar15/30/60`; `idsDoSilencioTemporizado` | `core/acoes_da_pilula.dart`, `android/JarvisIlha.kt` |
| execução | Android | `JarvisComandos.volume` zera o volume, guarda o anterior e agenda a volta; volume novo cancela a volta pendente | `android/JarvisComandos.kt` |
| testes | Dart puro | `tool/silencio_temporizado_test.dart`; casos novos em `tool/comandos_android_test.dart` e `tool/acoes_da_pilula_test.dart` | `tool/` |
| testes | Flutter | toque em `silenciar15` vira a frase, manda `duracaoMinutos: 15` e fala o relato | `test/acoes_da_pilula_service_test.dart` |

## Bloco 199 — Próximo alarme no painel da pílula (2026-12-16)

Fase 4 do roteiro: a sugestão extra “próximo alarme” do painel da pílula ganha leitura no Android e linha própria.

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| leitura e texto | núcleo | `ProximoAlarme.deMapa` lê `disponivel`, `quandoMs` e `rotulo`; `texto` escreve `alarme 07:30 (em 2 h 10 min)`, `nenhum alarme ligado`, vazio quando o Android não informou | `core/proximo_alarme.dart` |
| distância e dia | núcleo | `distancia` (horas/minutos, “em menos de 1 min”, vazio para alarme passado); dia vira “amanhã” ou `dd/mm` | `core/proximo_alarme.dart` |
| ambiente | núcleo | `AmbienteDaPilula.proximoAlarme` entra no mapa do método `ambiente` | `core/ambiente_da_pilula.dart` |
| retrato | núcleo | `LeituraDaPilula` e `PilulaViva` levam o alarme; `RetratoDaIlha.proximoAlarme` entra no painel, no mapa e na decisão de reenviar | `core/leitura_da_pilula.dart`, `core/pilula_viva.dart`, `core/ilha.dart` |
| serviço | serviço | `PilulaService` passa o alarme lido no ambiente | `services/pilula_service.dart` |
| Android | Android | `JarvisAmbiente.lerProximoAlarme` usa `AlarmManager.nextAlarmClock` e `Settings.System.NEXT_ALARM_FORMATTED`; `JarvisIlha` ganha `textoAlarme` no painel | `android/JarvisAmbiente.kt`, `android/JarvisIlha.kt` |
| testes | Dart puro | `tool/proximo_alarme_test.dart`: leitura, roundtrip, textos, distância, painel e retrato | `tool/proximo_alarme_test.dart` |
| testes | Flutter | alarme no painel, reenvio quando muda e linha ausente sem leitura | `test/pilula_service_test.dart` |

## Bloco 200 — Lista dos 3 últimos comandos no painel da pílula (2026-12-16)

Fase 4 do roteiro: a sugestão extra “lista dos 3 últimos comandos” mostra no painel expandido os comandos mais recentes do histórico do aparelho.

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| linhas | núcleo | `linhaDoUltimoComando`: `✓ ação` ou `✗ ação`, ação decidida com o pedido como reserva, espaços colapsados e corte em 40 caracteres com `…` | `core/ultimos_comandos.dart` |
| lista | núcleo | `linhasDosUltimosComandos`: `null` vira lista vazia; lista vazia vira `sem comandos recentes`; ordena pelo horário e pega 3 | `core/ultimos_comandos.dart` |
| leitura honesta | serviço | `HistoricoVozService.recentes()` devolve `null` sem canal ou em erro de plataforma | `services/historico_voz_service.dart` |
| leitura e retrato | núcleo | `LeituraDaPilula.ultimosComandos`; `RetratoDaIlha.ultimosComandos` entra no painel, no mapa e na comparação por conteúdo | `core/leitura_da_pilula.dart`, `core/pilula_viva.dart`, `core/ilha.dart` |
| serviço | serviço | `PilulaService` lê os registros com injetor `lerUltimosComandos` e falha vira `null` | `services/pilula_service.dart` |
| Android | Android | `JarvisIlha` mostra `ultimosComandos` em `textoUltimosComandos`, uma linha por comando | `android/JarvisIlha.kt` |
| testes | Dart puro | `tool/ultimos_comandos_test.dart`: limite, marcas, corte, ordem, painel e retrato | `tool/ultimos_comandos_test.dart` |
| testes | Flutter | 3 comandos no painel e reenvio quando mudam; lista vazia sem leitura | `test/pilula_service_test.dart` |

## Bloco 201 — Trocar timbre pela pílula (2026-12-16)

Fase 4 do roteiro: a sugestão extra “trocar timbre” da pílula avança o perfil de timbre e relata o que a síntese respondeu.

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| ciclo | núcleo | `proximoTimbre` avança Grave → Natural → Ágil → Rápida → Grave; id desconhecido cai no padrão | `core/proximo_timbre.dart` |
| relato | núcleo | `relatoDoTimbre` diz “Aplicado agora” só com confirmação; falso diz que ficou gravado e vale na próxima fala; `falhaAoTrocarTimbre` usa o motivo | `core/proximo_timbre.dart` |
| pílula | núcleo | id `trocarTimbre` vira `TipoDeAcaoDaPilula.trocarTimbre` | `core/acoes_da_pilula.dart` |
| execução | serviço | `AcoesDaPilulaService._trocarTimbre`: lê o perfil atual, grava o próximo com `VozJarvis.definirTimbre` (injetores `lerTimbre`/`definirTimbre`) e fala o relato; falha não vira sucesso | `services/acoes_da_pilula_service.dart` |
| Android | Android | botão “Trocar timbre” no painel expandido envia `trocarTimbre` | `android/JarvisIlha.kt` |
| testes | Dart puro | `tool/proximo_timbre_test.dart`: ciclo completo, relatos, falha e pílula | `tool/proximo_timbre_test.dart` |
| testes | Flutter | 3 testes: troca aplicada, gravado sem aplicação e falha honesta | `test/acoes_da_pilula_service_test.dart` |

## Bloco 202 — Atalho do palco e da visão na pílula (2026-12-16)

Fase 4 do roteiro: a sugestão extra “atalho do palco/visão” ganha dois botões no painel expandido que abrem as telas existentes.

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| catálogo | núcleo | `AtalhoDaPilula`: ids `abrirPalco`/`abrirVisao`, rótulos “Palco”/“Visão”, chaves `palco`/`visao` conferidas contra `TelaJarvis.porChave` | `core/atalho_da_pilula.dart` |
| pílula | núcleo | ids dos atalhos viram `TipoDeAcaoDaPilula.abrirTela`; `AcaoDaPilula.idsDosAtalhos` | `core/acoes_da_pilula.dart` |
| execução | serviço | `AcoesDaPilulaService.receber` confirma o toque de tela sem virar comando nem fala (quem abre a página é a intenção do Android) | `services/acoes_da_pilula_service.dart` |
| Android | Android | linha “Palco” e “Visão” no painel; `abrirTelaDoJarvis` abre o app com `JarvisAbrirTela.EXTRA_TELA` | `android/JarvisIlha.kt` |
| testes | Dart puro | `tool/atalho_da_pilula_test.dart`: ids, rótulos, chaves, catálogo de telas e ação da pílula | `tool/atalho_da_pilula_test.dart` |
| testes | Flutter | os dois atalhos são reconhecidos sem comando, tarefa nem fala | `test/acoes_da_pilula_service_test.dart` |

## Bloco 203 — Uso de tokens de IA do dia na pílula (2026-12-16)

Fase 4 do roteiro: a sugestão extra “uso de dados/tokens do dia” ganha uma linha no painel da pílula com as respostas de IA e os tokens informados pelos provedores hoje.

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| contagem | núcleo | `UsoDoDia`: chave do dia local `AAAA-MM-DD`, soma chamadas e tokens, zera na virada do dia, valores negativos viram zero e mapa inválido vira vazio | `core/uso_do_dia.dart` |
| texto | núcleo | `texto()` mostra “hoje: N respostas de IA · X tokens” (milhar com ponto); sem tokens mostra “tokens não informados”; vazio não aparece | `core/uso_do_dia.dart` |
| SSE | núcleo | `SseParser` repassa `usage.prompt_tokens`/`completion_tokens` ao chamador sem transformar o bloco em texto | `core/sse.dart` |
| armazenamento | serviço | `UsoDoDiaStore` grava o JSON em `SharedPreferences` (`jarvis.uso.ia.dia`); falha de armazenamento não quebra a resposta | `services/uso_do_dia_store.dart` |
| provedor | serviço | `ProviderService` anota cada resposta: `usage` de `complete`, `usage` do fluxo via SSE e, sem `usage`, conta a chamada sem inventar tokens; pede `stream_options.include_usage` e repete sem ele quando o provedor responde 400 | `services/provider_service.dart` |
| pílula | núcleo | `RetratoDaIlha.usoDoDia` entra em `linhasDoPainel` e no mapa; `LeituraDaPilula.usoDoDia`, `PilulaService.lerUsoDoDia` e `PilulaViva.montar`; `mudou` compara `usoDoDia` | `core/ilha.dart`, `core/leitura_da_pilula.dart`, `core/pilula_viva.dart`, `services/pilula_service.dart` |
| Android | Android | `textoUsoDoDia` no painel expandido, depois dos últimos comandos e antes dos botões; some quando vazio | `android/JarvisIlha.kt` |
| testes | Dart puro | novo `tool/uso_do_dia_test.dart`: 44 verificações (chave, número, contagem, virada do dia, mapa, SSE e painel) | `tool/uso_do_dia_test.dart` |
| testes | Flutter | 4 testes novos em `test/provider_service_test.dart` (usage em `complete`, sem usage, fluxo com usage e recusa de `stream_options`), 1 em `test/pilula_service_test.dart` e novo `test/uso_do_dia_store_test.dart` (3 testes) | `test/provider_service_test.dart`, `test/pilula_service_test.dart`, `test/uso_do_dia_store_test.dart` |

## Bloco 204 — Responder a última notificação pela pílula e pela voz (2026-12-16)

Fase 4 do roteiro: a sugestão extra “responder última notificação (abre RemoteInput)” ganha o botão “Responder” no painel e a frase de voz que responde pela notificação sem abrir o app.

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| pedido | núcleo | `interpretarRespostaNotificacao`: reconhece “responde a última/notificação/mensagem/ela”, lê o app citado e separa o texto depois de “dizendo que”/“que”/“:”; sem texto devolve pedido vazio; pergunta fica de fora | `core/responder_notificacao.dart` |
| relatos | núcleo | `faltaTextoParaResponder`, `semNotificacaoParaResponder`, `falhaAoLerNotificacoes` e `relatoDaRespostaNaPilula` (nomeia o app da notificação respondível) | `core/responder_notificacao.dart` |
| voz | serviço | `TarefasDaVoz._responderNotificacao` usa o portão tático e envia `responderNotificacao` com chave vazia e pacote do app citado; devolve a resposta do Android | `services/tarefas_da_voz.dart` |
| pílula | núcleo | id `responderUltima` vira `TipoDeAcaoDaPilula.responderUltima` | `core/acoes_da_pilula.dart` |
| execução | serviço | `AcoesDaPilulaService._responderUltima` lê notificações (injetor `lerNotificacoes`), exige `notificacaoParaResponder` e fala o relato honesto | `services/acoes_da_pilula_service.dart` |
| Android | Android | botão “Responder” abre o aparelho (`EXTRA_TELA = aparelho`) e envia `responderUltima` | `android/JarvisIlha.kt` |
| testes | Dart puro | novo `tool/responder_notificacao_test.dart`: pedido, texto, app, falta de texto, relatos e ação da pílula | `tool/responder_notificacao_test.dart` |
| testes | Flutter | novo `test/responder_notificacao_test.dart`: 5 testes da voz e 3 do botão da pílula | `test/responder_notificacao_test.dart` |

## Bloco 205 — Estado de áudio falando/ouvindo na pílula (2026-12-16)

Fase 4 do roteiro: o conteúdo da pílula ganha os estados de áudio `falando` e `ouvindo` a partir da fala real e da captura do comando.

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| prioridade | núcleo | `audioDaPilula(falando:, ouvindo:, tocando:)`: falando > ouvindo > tocando > silêncio | `core/audio_da_pilula.dart` |
| leitura | núcleo | `LeituraDaPilula.deFontes` recebe `falando`/`ouvindo` e usa a regra; faixa continua lida com fala por cima | `core/leitura_da_pilula.dart` |
| fala | serviço | `FalaJarvis.falando` (contador de falas ativas) e `aoMudarFala`, verdadeiro durante `falar`/`falarEmFluxo` e zerado em `parar` | `services/fala_jarvis.dart` |
| captura | serviço | `KwsController.capturando` do acordar e status “Ouvindo…” até resultado/erro/“Processando…”, espelhado em `EstadoVoz.microfoneAberto` | `services/kws_controller.dart` |
| pílula | serviço | `PilulaService` lê fala e captura (injetores `falando`/`ouvindo`) e atualiza já quando a fala ou a captura mudam | `services/pilula_service.dart` |
| testes | Dart puro | novo `tool/audio_da_pilula_test.dart`: prioridade, leitura, retrato, mapa e reenvio | `tool/audio_da_pilula_test.dart` |
| testes | Flutter | novo `test/audio_da_pilula_test.dart`: 4 testes (fala, parar, captura KWS e retrato com música) | `test/audio_da_pilula_test.dart` |

## Bloco 206 — Eco: calar a fala quando o microfone reabre (2026-12-16)

Fase 3 do roteiro: a palavra de ativação que reabre o microfone cala a fala em andamento, para o JARVIS não se ouvir.

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| regra | núcleo | `capturaAbriu` (só fechada → aberta) e `deveCalarFalaNaCaptura` (exige fala ativa na abertura) | `core/eco_da_fala.dart` |
| captura | serviço | `KwsController._definirCaptura` guarda o estado anterior, aplica a regra com `FalaJarvis.falando` e chama `pararFala` uma vez por abertura; `dispose` zera a captura | `services/kws_controller.dart` |
| testes | Dart puro | novo `tool/eco_da_fala_test.dart`: transição e regra | `tool/eco_da_fala_test.dart` |
| testes | Flutter | novo `test/eco_da_fala_test.dart`: acordar cala o TTS, status repetido não cala de novo, sem fala não chama parar | `test/eco_da_fala_test.dart` |

## Bloco 207 — Negação e correção na conversa (2026-12-16)

Fase 2, item 5 do roteiro: “não, cancela”, “errado, era pra Ana” e “de novo” passam a ser lidos pela conversa; comandos como “cancela a música” e “toca de novo” continuam normais.

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| porta segura | núcleo | `lerCorrecaoDaConversa(texto, temPendente:)` usa `lerCorrecao` e só aceita frase curta de cancelamento, pedido puro de repetição e correção que começa pelo marcador; “era pra mim” e “isso” não viram destino | `core/correcao_na_conversa.dart` |
| ações | núcleo | `AcaoDaCorrecao`: `cancelarPendente`, `nadaParaCancelar`, `repetirResposta`, `corrigirDestino`; `frase` devolve o texto falado | `core/correcao_na_conversa.dart` |
| conversa | serviço | `_tratarCorrecao` roda depois da troca de persona e antes do apelido; com toque pendente cancela pelo `_cancelarToque`; sem pendência avisa; “de novo” repete a última resposta; corrigir destino pede o pedido de novo | `services/voice_conversation_page.dart` |
| testes | Dart puro | novo `tool/correcao_na_conversa_test.dart`: 28 verificações | `tool/correcao_na_conversa_test.dart` |
| testes | Flutter | novo `test/correcao_na_conversa_test.dart`: 3 testes | `test/correcao_na_conversa_test.dart` |


## Bloco 208 — Perda de foco de áudio pausa a fala (2026-12-17)

Fase 3 do roteiro: "AUDIOFOCUS_LOSS para pausar a própria fala quando outra coisa assume". O listener de foco só contava a perda; a fala continuava por cima de ligação, assistente ou player que tomou o som.

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| regra | núcleo | `MudancaDeFoco` + `AcaoNaMudancaDeFoco`: perda definitiva ou temporária pausa; abaixar, ganho e desconhecida não; `pausaAFalaNaMudancaDeFoco` | `core/perda_de_foco.dart` |
| aviso | Android | `JarvisFocoAudio.definirAvisoDePerda`; na perda zera `comFoco` e `pedido`, chama o aviso; `CAN_DUCK` não pausa | `android/JarvisFocoAudio.kt` |
| fala | Android | `JarvisVoz` registra o aviso no `init`; `pausarPorPerdaDeFoco` para TTS e MP3, solta o foco e avisa quem esperava o fim; `shutdown` limpa o aviso | `android/JarvisVoz.kt` |
| testes | Dart puro | novo `tool/perda_de_foco_test.dart`: perda, perda temporária, ganho, abaixar, desconhecida e coerência do atalho | `tool/perda_de_foco_test.dart` |
| testes | Flutter | novo `test/perda_de_foco_test.dart`: 3 testes da regra | `test/perda_de_foco_test.dart` |

# Bloco 168 — Fase 7: modo discrição

Data: 2026-12-11. Sem bump de versão: o CHANGELOG só ganha seção antes da publicação.

## O que faltava na Fase 7

A tabela da fase diz que o “modo discrição / camuflagem” do ULTRON já equivale
ao modo visita. Não é a mesma coisa: o modo visita esconde os dados com o PIN de
coação; a discrição é para quando o app está aberto e a pessoa quer o JARVIS
quieto e discreto, sem esconder nada.

O app já tinha as duas peças soltas: a pílula sabia ficar cinza
(`PilulaViva.montar(…, modoDiscreto: true)`, `RegrasDaIlha`) e o Android já
desenhava `discreto`. Faltava o interruptor, a preferência e alguém passar esse
valor adiante. Faltava também a parte mais óbvia: com discrição ligada, a voz
continuava falando.

## O que este bloco entrega

O resumo em uma linha: **voz muda** e pílula em cinza, sem esconder nada.

- **Núcleo** (`core/discreicao.dart`): estado estático (como `PersonaAtiva`),
  voz permitida, motivo do silêncio, resumo, três efeitos e quatro limites.
  O texto diz, sem enfeite, que o modo **não** troca ícone nem nome do app, não
  esconde a notificação do serviço, não silencia o aparelho inteiro e não
  esconde dados.
- **Armazenamento** (`services/discreicao_store.dart`): chave
  `jarvis.discreicao.ativa`, leitura que aplica no estado e gravação que também
  aplica. Valor ausente ou ilegível é desligado — o padrão é falar.
- **Fala muda** (`services/fala_jarvis.dart`): as duas rotas (`falar` e
  `falarEmFluxo`) param antes do plano, sem chamar voz local nem Fish Audio. A
  resposta fica na tela e `ultimoErro` explica o motivo.
- **Pílula cinza** (`services/pilula_service.dart`): o retrato passa a levar
  `modoDiscreto`, com o valor lido do estado. O nativo já trata `discreto` e
  desenha em `0xFF8A9AA5`, sem pulso.
- **Interruptor na tela** (`services/discreicao_card.dart`,
  `segundo_plano_page.dart`): switch com resumo, efeitos e limites. Após gravar,
  pede a atualização da pílula e só diz “cinza” quando o Android confirma;
  sem pílula ativa, avisa que o modo vale na próxima vez.
- **Início do app** (`main.dart`): a preferência é carregada antes da primeira
  fala e antes de a pílula subir, tanto na tela quanto no motor sem tela.

## Testes

- `tool/discreicao_test.dart` — 35 verificações: padrão desligado, ligar e
  desligar, voz permitida, resumo, motivo, efeitos, limites e explicações.
  Registrado em `tests/test_dart_core.py`.
- `test/discreicao_card_test.dart` — 5 testes de widget: desligado ao abrir,
  ligar grava e aplica, desligar volta ao normal, pílula indisponível avisa e
  preferência já ligada aparece.
- `test/fala_jarvis_test.dart` — 2 testes novos: discrição não fala nem chama a
  nuvem; desligar devolve a voz.
- `test/pilula_service_test.dart` — 1 teste novo: o retrato fica cinza e
  continua visível.
- `tests/test_bloco_168.py` — este contrato, em `npm run test:all`.

## Limites, ditos sem enfeite

- **Nada rodado em aparelho físico.** O código diz que a pílula fica cinza e
  que o nativo já desenha `discreto`, mas isso não foi visto numa tela de
  celular. O Android não foi compilado nesta sessão.
- **A camuflagem é parcial, de propósito.** O ícone, o nome do app e a
  notificação do serviço de escuta continuam iguais. Quem olhar a gaveta ou a
  barra de notificações ainda vê o JARVIS.
- **Não é modo visita.** Nada é escondido nem apagado; quem abrir o app vê a
  mesma conversa e a mesma memória. Para esconder dados, o caminho continua
  sendo o PIN de coação.
- **O botão “falar agora” da pílula não foi testado com discrição ligada.** A
  fala da conversa respeita o modo; caminhos nativos de fala que não passam por
  `FalaJarvis` não foram tocados neste bloco.
- **A preferência é por aparelho.** Não há sincronização entre celulares.

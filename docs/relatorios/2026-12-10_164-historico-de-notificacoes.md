# Bloco 164 — Fase 7: histórico de notificações em disco

Data: 2026-12-10. Sem bump de versão: o CHANGELOG só ganha seção na publicação.

## O que faltava na Fase 7

A tabela da fase pede o histórico/reciclagem de notificações: “o que chegou
enquanto eu dirigia”, com 7, 14 ou 30 dias e os aplicativos de banco fora. O
JARVIS só tinha a lista do momento, em memória: ao fechar o app, o que chegou
sumia. E “Limpar leitura” apagava sem deixar rastro.

## O que este bloco entrega

- **Regras no núcleo** (`core/historico_notificacoes.dart`):
  - **entrada** — a notificação lida vira `ItemHistorico`; sem app, não entra;
  - **banco fora** — app ou pacote com nome de banco (`banco`, `nubank`,
    `itau`, `bradesco`, `santander`, `caixa`, `sicredi`, `sicoob`, `picpay`,
    `mercadopago`, `paypal`) não é guardado, salvo se a pessoa ligar a regra;
  - **reciclagem** — 7, 14 ou 30 dias, contados a partir de agora; dia fora da
    lista volta a 7;
  - **duplicata** — a mesma chave do Android substitui a versão antiga;
  - **teto** — 500 itens; o mais antigo cai;
  - **consulta** — `doDia` e `doPeriodo` respondem “o que chegou hoje/entre
    datas”, e `frasesDoDia` devolve o que ler em voz alta;
  - **resumo** — “12 guardada(s) · 7 dia(s) · 3 hoje · bancos fora”.
- **Arquivo em disco** (`services/historico_notificacoes_store.dart`): JSON
  `historico-notificacoes.json` na pasta privada do app, gravação atômica
  (`.tmp` + rename), leitura que devolve vazio e regras padrão quando o arquivo
  está corrompido. Limpar apaga os itens e mantém as regras.
- **Cartão** (`services/historico_notificacoes_card.dart`): chips de 7/14/30
  dias, interruptor “Guardar notificações de banco”, resumo, os quatro itens
  mais recentes e “Limpar histórico”.
- **Gravação ao ler** (`aparelho_page.dart`): toda leitura de notificações
  grava no histórico. Se o arquivo falhar, a tela não muda e nada quebra.

## Testes

- `tool/historico_notificacoes_test.dart` — 44 verificações: entrada, banco
  (padrão, ligado, lista configurável), duplicata por chave, reciclagem nas três
  janelas, teto de 500, dia e período, JSON e resumo. Registrado em
  `tests/test_dart_core.py`.
- `test/historico_notificacoes_card_test.dart` — 6 testes de widget com arquivo
  temporário: padrão, gravação de 14 dias, interruptor de banco, itens e resumo,
  reciclagem ao trocar a janela e limpar sem perder as regras.
- `tests/test_bloco_164.py` — este contrato, em `npm run test:all`.

## Limites, ditos sem enfeite

- **Não é SQLite.** O roteiro cita SQLite; o app não tem banco nativo e instalar
  um plugin assim não se verifica sem aparelho. O arquivo é JSON, com teto de
  500 itens. Se o volume crescer, a troca por SQLite é outro bloco.
- **Só o que o app leu entra.** O histórico não escuta notificação em segundo
  plano: ele guarda o resultado de “Ler de novo”/abertura da tela. Notificação
  que chegou com o app fechado só entra quando a tela for aberta e a lista ainda
  estiver no Android.
- **Banco é reconhecido pelo nome do app ou do pacote**, não pelo conteúdo. Um
  app de banco com nome fora da lista pode entrar; um app comum com “banco” no
  nome fica fora.
- **As janelas são fixas em 7/14/30**, como o roteiro pede. Não há data
  personalizada.
- **Nada rodado em aparelho físico.** Nenhuma notificação real passou pelo
  arquivo; a gravação atômica foi exercitada só em teste com pasta temporária.

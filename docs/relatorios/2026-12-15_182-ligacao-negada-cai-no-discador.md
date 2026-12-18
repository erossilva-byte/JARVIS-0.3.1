# Bloco 182 — Ligação negada cai no discador, avisando (2026-12-15)

Item 4.2 do roteiro, última parte: “Se `CALL_PHONE` negada: cair para
`ACTION_DIAL` **avisando** que só abriu o discador (nunca fingir que ligou).”

Antes deste bloco, pedir “liga para a Ana” sem a permissão de telefone abria o
popup de permissão. Se a pessoa negasse, o JARVIS respondia só “Permissão de
telefone negada…” e nada mais acontecia — nem o discador abria. O caminho de
segundo plano (`JarvisMensagens.ligar`) já caía no discador; o da conversa
(`JarvisAparelho.ligar`) não.

## O que foi feito

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| permissão com continuação | Android | o pedido de `CALL_PHONE` guarda o que fazer com a resposta: concedida disca, negada abre o discador | `JarvisAparelho.Pendente` |
| discagem de verdade | Android | separada em `discar`, com a mesma conferência de chip e o mesmo aviso de chip não confirmado | `JarvisAparelho.discar` |
| fallback `ACTION_DIAL` | Android | abre o discador com `tel:` do número e devolve `ok: false`, `situacao: discador` e o número | `JarvisAparelho.abrirDiscador` |
| discador que não abriu | Android | devolve `ok: false` e `situacao: sem_discador` com o motivo do Android | `JarvisAparelho.abrirDiscador` |
| resposta completa | Android | `discou` marca o `ACTION_CALL` aceito; `recusada` marca erro do Android | `JarvisAparelho.discar` |
| leitura da situação | núcleo | situação do Android vira um dos 5 valores; Android antigo com `ok` verdadeiro continua discando; sem situação e `ok` falso é a recusa do Android | `situacaoDaLigacao` |
| confirmação | núcleo | só `discou` confirma a ligação; abrir o discador nunca confirma | `ligacaoConfirmada` |
| explicação e dica | núcleo | uma frase por situação e dica só para tocar no discador ou autorizar a permissão | `explicacaoDaLigacao`, `dicaParaLigar` |
| relato | núcleo | “A permissão de telefone foi negada, então não liguei para X. Abri o discador; toque em ligar para completar.” + dica, ou a mensagem do Android quando ele recusou | `relatarLigacao` |
| conversa | serviço | usa o núcleo, devolve `ok` só com discagem confirmada e registra o ponto de parada | `TarefasDaVoz._ligar` |
| testes | Dart puro | 56 verificações: situações, confirmação, explicações, dicas e frases | `tool/ligacao_pelo_discador_test.dart` |
| testes da conversa | unit | 6 novos: discador, sem discador, discou, chip com permissão negada, recusa do Android e Android antigo | `test/tarefas_execucao_test.dart` |

## Regras que ficaram

- **Conceder a permissão completa a ligação.** Se a pessoa conceder no popup, o
  Android disca na hora (`discar`), em vez de só responder “permissão
  concedida” e deixar a ligação para depois.
- **Negar não vira ligação.** O Android abre só o discador (`ACTION_DIAL`),
  devolve `ok: false` e `situacao: discador`. O JARVIS diz que não ligou, que
  abriu o discador e manda tocar em ligar.
- **O discador é o único `ACTION_DIAL`.** O fallback não usa `ACTION_CALL` em
  nenhum caminho; não há como a permissão negada virar chamada.
- **O caminho para no ponto certo.** Discador aberto sem chamada: falha em
  `verificar o efeito`. Sem discador ou recusa do Android: falha em
  `achar o alvo`, porque nada foi aberto.
- **O chip continua valendo.** “Liga no chip 2” com permissão negada cai no
  discador e a ação continua dizendo o chip pedido; com permissão concedida, a
  conferência de chip e o aviso de chip não confirmado seguem iguais.
- **Android antigo não muda.** Sem `situacao`, `ok` verdadeiro continua sendo
  discagem e `ok` falso devolve a mensagem do Android.
- **O texto da permissão continua o mesmo** para as outras permissões
  (`pedir` e `pedirVarias`): só o pedido de telefone usa a continuação.

## Limites (o que este bloco não faz)

- **Nada foi testado em aparelho.** O Kotlin não compila neste ambiente; a
  esteira de APK e um celular real é que mostram o popup, o discador abrindo e
  a chamada caindo.
- **O discador não escolhe chip.** `ACTION_DIAL` não aceita
  `EXTRA_PHONE_ACCOUNT_HANDLE`; com permissão negada e chip pedido, o discador
  abre com o número e a escolha do chip fica com a tela do discador.
- **A permissão negada é pedida de novo na próxima vez.** O JARVIS não lembra
  que a pessoa negou; cada pedido de ligação sem permissão volta a pedir, e se
  o sistema não mostrar mais o popup, cai no discador do mesmo jeito.
- **Negar de vez (“não perguntar mais”) cai no discador.** O Android responde
  negado sem popup e o resultado é o mesmo: discador aberto e aviso de que não
  ligou.
- **O segundo plano não mudou.** `JarvisMensagens.ligar` já caía no discador
  quando `CALL_PHONE` não estava concedida.
- **Só a ligação por voz mudou.** A tela de discagem e o atalho de contato não
  passam por este caminho.

## Registro obrigatório (item 11)

| # | Função | Antes | Agora | Arquivos | Teste | Evidência em aparelho |
|---|---|---|---|---|---|---|
| 182 | ligação negada cai no discador | permissão negada só dizia “negada” e nada abria | abre o discador com o número, devolve `ok: false` e avisa que só abriu o discador; permissão concedida disca na hora | `core/ligacao_pelo_discador.dart`, `services/tarefas_da_voz.dart`, `android/JarvisAparelho.kt` | `tool/ligacao_pelo_discador_test.dart`, `test/tarefas_execucao_test.dart` | não |

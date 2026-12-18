# Bloco 179 — Retry no envio assistido e relato do porquê (2026-12-15)

Item 4.3 do roteiro: “WhatsApp/Telegram/SMS: já funciona; acrescentar retry
com 2 tentativas e relato do porquê falhou.”

Antes deste bloco, o envio assistido (acessibilidade tocando em Enviar) tinha
uma única tentativa e, quando o envio não era confirmado, a resposta dizia só
“falta tocar em enviar”. Não havia segunda olhada na tela nem um motivo
estruturado: o Dart não sabia distinguir “o botão não apareceu” de “o envio
sem toque está desligado”.

## O que foi feito

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| tentativa com repetição | Android | até 2 tentativas na mesma conversa; só repete motivo que pode mudar | `JarvisEnvioSemToque.tentarComRetentativa` |
| motivo repetível | Android | `sem_botao`, `sem_texto_na_tela` e `recusado`; desligado, sem serviço, sem texto e interrompido não repetem | `JarvisEnvioSemToque.repetivel` |
| resposta completa | Android | devolve `motivo` e `tentativas` junto de `enviado` | `JarvisAparelho.abrirConversa` |
| segundo plano | Android | o caminho com o app fechado usa a mesma retentativa e diz o número de tentativas | `JarvisMensagens.concluirEnvio` |
| leitura do motivo | núcleo | o motivo do Android vira um dos 10 valores do enum; ausente é `desconhecido`, nunca inventado | `motivoDoEnvio` |
| total de tentativas | núcleo | lê `tentativas`; zero vira 1 e o que passa de 2 é cortado em 2 | `tentativasDoEnvio` |
| explicação | núcleo | uma frase por motivo, sem ponto no fim, para entrar no meio do relato | `explicacaoDaFalhaNoEnvio` |
| dica | núcleo | só para envio desligado e serviço sem autorização, que dependem de configuração | `dicaParaResolverOEnvio` |
| relato | núcleo | “Tentei 2 vezes e não enviei para X no App: …” ou “Não enviei…” | `relatarFalhaNoEnvio` |
| conversa | serviço | usa o relato do núcleo; sem confirmação de envio devolve `ok: false` e o caminho para em `tocar` | `TarefasDaVoz._mensagem` |
| testes | Dart puro | 69 verificações: motivos, tentativas, explicações, dicas e frases | `tool/retentativa_de_envio_test.dart` |
| testes da conversa | unit | 4 novos: duas tentativas sem botão, envio desligado, toque recusado e recusa do Android | `test/tarefas_execucao_test.dart` |

## Regras que ficaram

- **Duas tentativas no máximo.** O Android olha a tela de novo na mesma
  conversa aberta. A conversa no Dart não chama o Android duas vezes: quem
  repete é quem enxerga a tela.
- **Só repete o que pode mudar.** Botão que ainda não apareceu, texto que ainda
  não chegou e toque recusado podem mudar numa segunda olhada. Envio desligado,
  serviço sem autorização, pedido sem texto e envio interrompido não mudam:
  o retry não acontece e a frase diz o motivo e, quando é o caso, como resolver.
- **Falha não é sucesso no caminho.** Antes, `enviado: false` com `ok: true`
  devolvia `ok: true` na tarefa mesmo com o caminho parando em `tocar`. Agora
  `ok` exige a confirmação de envio.
- **A frase não inventa motivo.** Sem `motivo` na resposta (Android antigo ou
  detalhe ausente), a explicação é “o app abriu a conversa, mas o Android não
  confirmou o envio”.
- **Recusa do Android devolve a mensagem dele.** Quando a conversa nem abriu
  (app ausente, destinatário sem número), o relato é exatamente o que o
  Android respondeu.

## Limites (o que este bloco não faz)

- **Nada foi testado em aparelho.** O Kotlin não compila neste ambiente; a
  esteira de APK e um celular real é que mostram as duas tentativas e a frase
  certa.
- **A segunda tentativa espera de novo até 9 s** (5 s no caminho com o app
  fechado). No pior caso, a resposta demora o dobro antes de dizer que não
  enviou.
- **SMS não usa este caminho.** O SMS sai direto por `SmsManager.sendTextMessage`
  quando há permissão; não há toque assistido para repetir. Falha de SMS
  continua sendo relatada pela exceção do Android, sem retry.
- **Resposta pela notificação (RemoteInput) não tem retry.** Ela sai pelo
  Android sem toque e sem confirmação de efeito; o retry cobre o envio pela
  conversa aberta.
- **O retry não reabre a conversa.** Se o app fechar ou trocar de tela durante
  a espera, a segunda olhada não acha o texto e o relato diz isso
  (`o app não mostrou o texto na tela a tempo`).

## Registro obrigatório (item 11)

| # | Função | Antes | Agora | Arquivos | Teste | Evidência em aparelho |
|---|---|---|---|---|---|---|
| 179 | retry e relato do envio assistido | 1 tentativa e motivo genérico | 2 tentativas na mesma conversa; motivo lido e dito com o total de tentativas | `core/retentativa_de_envio.dart`, `services/tarefas_da_voz.dart`, `android/JarvisEnvioSemToque.kt`, `android/JarvisAparelho.kt`, `android/JarvisMensagens.kt` | `tool/retentativa_de_envio_test.dart`, `test/tarefas_execucao_test.dart` | não |

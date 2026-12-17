# Bloco 180 — A rota começa a navegação, não só abre o mapa (2026-12-15)

Item 4.5 do roteiro: “Rota — começar a navegação, não só abrir o mapa”.

Antes deste bloco, “me leva até o mercado” mandava o link ao Waze ou ao Maps e
o JARVIS relatava sucesso assim que o app aceitava o link. Se o app parasse na
prévia da rota esperando um toque em «Iniciar», a navegação não começava e a
resposta dizia que a rota tinha sido aberta.

## O que foi feito

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| toque em «Iniciar» | Android | procura o botão só dentro do pacote do app de mapa, toca até 2 vezes e confere a tela | `JarvisInicioDeRota.iniciar` |
| marcas de navegação | Android | «Encerrar», «Cancelar rota», «Sair da navegação», «Stop» e afins; botão «Iniciar» que some também confirma | `JarvisInicioDeRota.NAVEGANDO` |
| limites do toque | Android | só com acessibilidade autorizada; sem serviço, sem botão, recusado, sem confirmação, interrompido | `JarvisInicioDeRota.Resultado` |
| resposta completa | Android | devolve `ok`, `mensagem` e `situacao`; `ok` só é verdadeiro com a navegação confirmada | `JarvisAbrirApp.iniciarRota` |
| fallback `geo:` | Android | abre o mapa no destino, mas devolve `sem_rota` e `ok: false`: não é a navegação | `JarvisAbrirApp.mapaSemRota` |
| ponte | Android | `abrirComAcao` devolve `situacao` | `JarvisAparelho.abrirComAcao` |
| leitura da situação | núcleo | situação do Android vira um dos 10 valores do enum; ausente com `ok` vira `desconhecida`; `ok` falso sem situação vira `appNaoAbriu` | `situacaoDoInicioDaRota` |
| confirmação | núcleo | só `iniciada` e `jaNavegando` confirmam a navegação | `rotaConfirmada` |
| explicação e dica | núcleo | uma frase por situação, sem ponto no fim, e dica só quando falta toque ou autorização | `explicacaoDoInicioDaRota`, `dicaParaComecarARota` |
| relato | núcleo | “Abri a rota até X no Waze, toquei em «Iniciar» e a navegação começou.” ou a frase honesta do que faltou | `relatarInicioDaRota` |
| conversa | serviço | usa o núcleo; `ok` só com navegação confirmada e caminho para no ponto certo | `TarefasDaVoz._rota` |
| plano | núcleo | ganha a etapa “tocar em «Iniciar» se o app pedir” e confirma que a navegação começou | `PlanoDeExecucao.rota` |
| testes | Dart puro | 87 verificações: situações, confirmação, explicações, dicas e frases | `tool/inicio_da_rota_test.dart` |
| testes da conversa | unit | 8 novos: iniciado, já navegando, sem botão, recusado, sem confirmação, sem acessibilidade, recusa do Android e Android antigo | `test/tarefas_execucao_test.dart` |

## Regras que ficaram

- **O sucesso agora é a navegação começar.** Abrir o app ou aceitar o link não
  basta. `ok: true` só sai quando a tela confirma: o botão «Iniciar» sumiu ou
  apareceu a marca de navegação em andamento.
- **O toque é do Android e só no app certo.** O JARVIS só procura «Iniciar»
  dentro do pacote do mapa que ele acabou de abrir (Waze ou Google Maps), com o
  serviço de acessibilidade autorizado. Sem serviço, nada é tocado e a frase
  diz que falta autorizar.
- **Até 2 toques.** O botão pode aparecer antes de ficar habilitado; o Android
  confere a tela depois de 700 ms e repete uma vez se ela não mudou. Depois
  disso, para e relata o que viu.
- **A frase não inventa motivo.** Sem `situacao` na resposta (Android antigo)
  ou com valor desconhecido, a frase é “o Android não confirmou que a navegação
  começou”, com `ok: false`.
- **Recusa do Android devolve a mensagem dele.** Quando o app de rota nem
  abriu, a frase é exatamente o que o Android respondeu.
- **O caminho para no ponto certo.** Sem abrir o app: `achar o alvo`. Sem
  botão, sem serviço ou toque recusado: `tocar`. Toque sem confirmação:
  `verificar o efeito`.
- **O fallback `geo:0,0?q=` não finge rota.** Ele só abre o mapa no destino;
  o resultado é `sem_rota`, `ok: false`, e a frase pede o toque em «Rotas».

## Limites (o que este bloco não faz)

- **Nada foi testado em aparelho.** O Kotlin não compila neste ambiente; a
  esteira de APK e um celular real é que mostram o toque em «Iniciar» no Waze e
  no Maps.
- **Os rótulos são uma lista fixa.** O botão é reconhecido por texto ou
  descrição em português e inglês («Iniciar», «Começar», «Vamos», «Start»,
  «Go»…). Se uma versão do app usar outro texto, o resultado é `sem_botao` ou
  `sem_confirmacao` e a frase pede o toque manual — nunca afirma sucesso sem
  confirmação.
- **Waze que já navega direto depende das marcas.** Se o Waze entra em
  navegação sem botão e sem uma das marcas conhecidas na tela, o resultado é
  `sem_confirmacao` com `ok: false`. A navegação pode ter começado, mas o
  JARVIS não viu.
- **O fallback `geo:` continua sem navegação.** Sem Waze e sem Maps, o Android
  abre o mapa no destino e não há como tocar em «Rotas» e confirmar a rota
  pelos mesmos rótulos; o relato diz isso.
- **Não há confirmação falada separada.** O pedido de rota já é a autorização
  do usuário; a confirmação deste bloco é a do efeito na tela, como no modo
  confiante (item 4.7).
- **Espera de até 6 s.** Depois de abrir o link, o Android espera até 6 s pela
  tela do mapa. No pior caso, a resposta demora isso antes de dizer que não
  confirmou.
- **Rota pela tela (sem voz de rota) não mudou.** O caminho `AbrirAppComAcao`
  que abre o mapa em “abre o mapa até X” não usa `navegar` e segue como antes.

## Registro obrigatório (item 11)

| # | Função | Antes | Agora | Arquivos | Teste | Evidência em aparelho |
|---|---|---|---|---|---|---|
| 180 | início da navegação na rota | abria o app e relatava sucesso pelo link | toca em «Iniciar» se o app pedir e só confirma com a navegação vista na tela | `core/inicio_da_rota.dart`, `services/tarefas_da_voz.dart`, `core/execucao.dart`, `android/JarvisInicioDeRota.kt`, `android/JarvisAbrirApp.kt`, `android/JarvisAparelho.kt` | `tool/inicio_da_rota_test.dart`, `test/tarefas_execucao_test.dart` | não |

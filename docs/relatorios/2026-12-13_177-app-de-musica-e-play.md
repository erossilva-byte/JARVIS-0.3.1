# Bloco 177 — O app de música certo e o play quando nada toca (2026-12-13)

Item 4.4 do roteiro, segunda parte: “falta **escolher o app certo** (hoje pega
Spotify ou 'a sessão que estiver tocando') e **retomar quando nada está
tocando** (abrir o app e dar play)”.

Antes deste bloco:

- o controle de música procurava o Spotify **primeiro**; se o YouTube Music
  estava tocando, “pausa a música” ia para o Spotify;
- “continua a música” mandava `play` à sessão que existisse. Sem sessão
  nenhuma, a resposta era “nenhuma sessão do Spotify ativa” e nada acontecia;
- não havia como pedir “toca no Deezer” — a frase caía no toque na tela
  (“toca no…” era lido como tocar um botão).

## O que foi feito

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| lista de apps de música | núcleo | Spotify, YouTube Music, Deezer, Amazon Music, Samsung Music e VLC; pacote e nome conhecidos | `AppDeMusica`, `appsDeMusica` |
| app citado | núcleo | “no Deezer”, “YouTube Music”, “yt music”, sem acento; “YouTube” sozinho não conta | `appDeMusicaCitado` |
| escolha | núcleo | pedido explícito → sessão aberta → primeiro instalado da lista | `escolherAppDeMusica` |
| recusas | núcleo | app pedido que não existe não é trocado por outro; sem nenhum app conhecido, nada abre | `EscolhaDeMusica.recusa` |
| estado da sessão | núcleo | tocando, pausado, sem sessão; mapa vazio **não** é estado lido | `EstadoDaMusica` |
| pedido de play | núcleo | “dá play”, “play”, “toca no Deezer”, “continua no YouTube Music”, “abre o VLC e dá play” | `interpretarRetomada` |
| guarda do toque | conversa | “toca no <app de música>” não vira mais toque na tela | `TarefasDaVoz` |
| continua com pausa | conversa | lê a sessão; pausa ou ausência pede play em vez de só “continuar” | `_continuarMusica` |
| play no app certo | conversa | escolhe o app e chama o Android; recusa antes de abrir quando o app não existe | `_retomar` |
| ponte | serviço | `appsMusica` (filtra a lista no Android) e `midiaTocar` | `AparelhoService` |
| controlador | Android | quem **está tocando** vem primeiro; Spotify só como reserva | `controladorDeMidia` |
| abrir e tocar | Android | sessão do app → abrir a tela inicial (espera 1,5 s) → tecla `MEDIA_PLAY` e `play()` | `retomarMusica` |
| confirmação | Android | acompanha a sessão por 8 s; só responde `ok` com o app tocando | `verificarPlay` |
| testes | Dart puro | 64 verificações: catálogo, citação, escolha, recusas, estado e frases | `tool/musica_do_aparelho_test.dart` |
| testes da conversa | unit | 5 novos: nada tocando, pausa, app citado, app ausente e sessão ativa | `test/tarefas_execucao_test.dart` |

## Regras que ficaram

- **Pedido explícito manda.** “Toca no Deezer” com o Deezer instalado abre o
  Deezer. Sem ele, a resposta recusa e nada é aberto — o Jarvis não troca o app
  pedido por outro.
- **Quem toca é quem manda.** Pausar, avançar e continuar vão à sessão que está
  tocando. O Spotify deixou de ser a primeira escolha.
- **Sem estado lido, sem suposição.** Se o Android não devolveu o mapa da
  sessão, “continua a música” segue como antes, mandando `continuar` ao player.
  O Jarvis não inventa que nada toca.
- **O play não é dado como certo.** O Android manda a tecla e o `play()` da
  sessão, e só responde `ok` quando a sessão daquele app fica tocando em até
  8 s. Sem isso, a resposta diz que o app abriu mas o play não foi visto.
- **Faixa continua separada.** “Toca Bohemian Rhapsody no Spotify” continua no
  caminho da busca de faixa (`MEDIA_PLAY_FROM_SEARCH`), com a confirmação de
  título que já existia.

## Limites (o que este bloco não faz)

- **Nada foi testado em aparelho.** O Kotlin não compila neste ambiente; a
  verificação depende da esteira de APK e de um celular real.
- **O Android não confirma qual botão foi apertado.** A confirmação é a sessão
  de mídia ficar tocando; se o app abrir numa tela que pede um toque, o play
  não é confirmado e o Jarvis diz isso.
- **Só a lista de seis apps.** Um player fora da lista não é escolhido
  automaticamente; para ele continua valendo abrir o app e usar o controle da
  sessão ativa.
- **Não escolhe faixa em outro app.** A busca de faixa (`MEDIA_PLAY_FROM_SEARCH`)
  continua apontando para o Spotify; escolher a faixa dentro do Deezer ou do
  YouTube Music fica para outro bloco.
- **A leitura da sessão exige o acesso a notificações.** Sem essa autorização,
  o estado não é lido e o caminho volta a ser o antigo “continuar”.
- **A tecla de mídia pode ir para o player errado.** `dispatchMediaKeyEvent`
  vale para a sessão ativa do sistema; por isso o Jarvis só relata o que a
  sessão do app escolhido confirmou.

## Registro obrigatório (item 11)

| # | Função | Antes | Agora | Arquivos | Teste | Evidência em aparelho |
|---|---|---|---|---|---|---|
| 177 | escolher o app de música e dar play quando nada toca | Spotify primeiro; sem sessão, “continuar” falhava | sessão ativa primeiro; app citado escolhido; play confirmado pela sessão | `core/musica_do_aparelho.dart`, `services/aparelho_service.dart`, `services/tarefas_da_voz.dart`, `android/JarvisAparelho.kt` | `tool/musica_do_aparelho_test.dart`, `test/tarefas_execucao_test.dart` | não |

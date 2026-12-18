# Bloco 181 — A faixa certa na busca do Spotify (2026-12-15)

Item 4.4 do roteiro, última parte: “Manter `verificarFaixa` (8 s) e, quando
não conferir: abrir `spotify:search:<faixa>`, achar o primeiro resultado e
**tocar** (acessibilidade), conferindo depois.”

Antes deste bloco, “toca Bohemian Rhapsody” mandava `MEDIA_PLAY_FROM_SEARCH` ao
Spotify e esperava 8 s a sessão de mídia confirmar o título. Quando o Spotify
só abria a busca, o JARVIS respondia que o Android não permitia enfileirar a
faixa e não tocava em nada: o primeiro resultado ficava esperando o dedo do
usuário.

## O que foi feito

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| toque no primeiro resultado | Android | procura na tela do Spotify um resultado que confere com a faixa, toca uma vez e só devolve se o toque saiu | `JarvisFaixaSemToque.tocar` |
| confere o título | Android | igual, por palavra inteira contida no pedido (ou o contrário) ou todas as palavras longas do pedido no rótulo | `JarvisFaixaSemToque.confere` |
| não é campo nem genérico | Android | ignora campo de busca editável e rótulos como «Músicas», «Playlists», «Mostrar tudo», «Tocar» | `JarvisFaixaSemToque.GENERICOS` |
| limites do toque | Android | só com acessibilidade autorizada; sem resultado, recusado, sem serviço ou interrompido | `JarvisFaixaSemToque.Resultado` |
| segunda confirmação | Android | quando `MEDIA_PLAY_FROM_SEARCH` ou a busca não confirmou em 8 s, toca no resultado e espera mais 8 s a sessão de mídia | `JarvisAparelho.verificarFaixa` |
| espera da sessão | Android | separada para ser usada nas duas confirmações | `JarvisAparelho.esperarFaixa` |
| resposta completa | Android | devolve `ok`, `mensagem` e `situacao` (`confirmada`, `tocado`, `sem_resultado`, `recusado`, `sem_servico`, `interrompido`, `sem_confirmacao`) | `JarvisAparelho.explicarFalhaDaFaixa` |
| leitura da situação | núcleo | situação do Android vira um dos 9 valores; Android antigo com `ok` verdadeiro continua confirmado; sem situação e `ok` falso é a recusa do Android | `situacaoDaFaixa` |
| confirmação | núcleo | só `confirmada` confirma a faixa | `faixaConfirmada` |
| explicação e dica | núcleo | uma frase por situação e dica só para o que falta tocar ou autorizar | `explicacaoDaFaixa`, `dicaParaTocarAFaixa` |
| relato | núcleo | “Tocando \"X\" no Spotify; a sessão de mídia confirmou a faixa.” ou a frase honesta do que faltou, com a dica | `relatarFaixa` |
| conversa | serviço | usa o núcleo, devolve `ok` só com confirmação e registra o caminho até o ponto em que parou | `TarefasDaVoz._tocarFaixa` |
| plano | núcleo | opção `tocar` na música: etapa “tocar no primeiro resultado da busca se o app não confirmar” e “confirmar que a sessão de mídia ficou tocando a faixa” | `PlanoDeExecucao.musica` |
| testes | Dart puro | 87 verificações: situações, confirmação, explicações, dicas, frases e plano | `tool/tocar_faixa_test.dart` |
| testes da conversa | unit | 7 novos: confirmada, toque sem confirmação, sem resultado, sem acessibilidade, toque recusado, Android antigo e recusa do Android | `test/tarefas_execucao_test.dart` |

## Regras que ficaram

- **Um toque só.** O Android toca no primeiro resultado que confere e para.
  Uma segunda tentativa depois de a tela mudar poderia acertar outro controle.
- **Tocar não é tocar.** O toque no resultado é etapa do caminho
  (`tocar`), não confirmação. Só a sessão de mídia, com título e artista
  conferindo, devolve `ok: true` e situacao `confirmada`.
- **A frase não inventa motivo.** Sem `situacao` (Android antigo), `ok`
  verdadeiro continua valendo porque era assim que o Android antigo confirmava
  a faixa; `ok` falso devolve exatamente a mensagem do Android.
- **O caminho para no ponto certo.** Sem resultado, sem serviço ou toque
  recusado: `tocar`. Toque sem a sessão confirmar: `verificar o efeito`.
  Android que nem confirmou a faixa sem situação: para em `achar o alvo`.
- **O plano das outras ações de música não mudou.** Pausar, continuar, avançar,
  voltar, reiniciar e playlist continuam sem etapa de toque.
- **No Android antigo vale o caminho antigo.** Sem `podeTocar` (por exemplo,
  só a URI saiu), a verificação responde `sem_confirmacao` com a frase sobre o
  link `spotify:track:…`, como antes.

## Limites (o que este bloco não faz)

- **Nada foi testado em aparelho.** O Kotlin não compila neste ambiente; a
  esteira de APK e um celular real é que mostram o toque no primeiro resultado
  do Spotify.
- **Os rótulos dos resultados são uma leitura heurística.** O Android procura
  um texto ou descrição que confere com o título pedido e exclui campo de busca
  e rótulos genéricos conhecidos. Se o Spotify mudar a tela ou mostrar o
  artista antes do título, o resultado é `sem_resultado` ou `tocado` sem
  confirmação — nunca sucesso sem a sessão confirmar.
- **A busca é do Spotify.** O caminho de faixa continua apontando para o
  Spotify; tocar faixa no Deezer ou no YouTube Music fica para outro bloco.
- **Espera de até 22 s no pior caso.** 8 s da primeira confirmação, até 6 s
  pela tela de resultados e mais 8 s da segunda confirmação. No pior caso, a
  resposta demora isso antes de dizer o que faltou.
- **Uma vez só.** Não há segunda tentativa de toque, por decisão: depois de a
  tela mudar, um segundo toque poderia acertar outro controle.
- **O link exato continua sendo o caminho mais certo.** Para a faixa exata,
  `spotify:track:…` continua sendo entregue à sessão pela URI.
- **Ganhou só na busca automática.** O toque só acontece quando a busca foi
  aberta pelo próprio pedido (`MEDIA_PLAY_FROM_SEARCH` ou `spotify:search:`);
  com só a URI enviada, nada é tocado na tela.

## Registro obrigatório (item 11)

| # | Função | Antes | Agora | Arquivos | Teste | Evidência em aparelho |
|---|---|---|---|---|---|---|
| 181 | tocar a faixa certa na busca do Spotify | busca abria e não tocava; resposta dizia que não havia como enfileirar | toca no primeiro resultado que confere pela acessibilidade e só confirma com a sessão de mídia | `core/tocar_faixa.dart`, `services/tarefas_da_voz.dart`, `core/execucao.dart`, `android/JarvisFaixaSemToque.kt`, `android/JarvisAparelho.kt` | `tool/tocar_faixa_test.dart`, `test/tarefas_execucao_test.dart` | não |

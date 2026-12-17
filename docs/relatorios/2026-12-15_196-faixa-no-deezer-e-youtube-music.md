# Bloco 196 — Tocar faixa no Deezer e no YouTube Music (2026-12-15)

Fase 1, item 4.4 do roteiro: a busca da faixa certa deixa de apontar só para o
Spotify e passa a usar o app de música citado no pedido — Spotify, Deezer ou
YouTube Music.

O bloco 181 levou o toque na busca até o Spotify e declarou nos limites que
Deezer e YouTube Music ficavam para outro bloco. O bloco 177 já escolhia o app
para dar play sem faixa; agora a faixa também vai para o app pedido.

## O que foi feito

| Função | Onde | Estado | Arquivo |
|---|---|---|---|
| app do pedido de faixa | núcleo | `interpretarSpotify` reconhece o app de música citado (“no Deezer”, “no YouTube Music”) e tira o nome do app da faixa; sem app citado continua Spotify | `core/aparelho.dart` |
| pedido com app | núcleo | `PedidoSpotify` ganha `app`, `pacote` e `nomeDoApp`; o resumo cita o app pedido | `core/aparelho.dart` |
| apelidos públicos | núcleo | `apelidosDoAppDeMusica` expõe os apelidos para tirar o nome do app da frase | `core/musica_do_aparelho.dart` |
| endereços de busca | núcleo | `urisDeBuscaDaFaixa`: `spotify:search:`, `deezer://www.deezer.com/search/` com o site como reserva, `https://music.youtube.com/search?q=`; app fora da lista fica vazio | `core/tocar_faixa.dart` |
| envio do pacote | serviço | `AparelhoService.spotify` manda `pacote` ao Android; `TarefasDaVoz` relata com o nome do app pedido | `services/aparelho_service.dart`, `services/tarefas_da_voz.dart` |
| busca no Android | Android | `tocarFaixa` usa o pacote escolhido na URI, no `MEDIA_PLAY_FROM_SEARCH` e no toque pela acessibilidade; `abrirBuscaNoApp` abre o endereço de busca do app; as frases citam o app pedido | `android/JarvisAparelho.kt` |
| toque na busca | Android | `JarvisFaixaSemToque` já recebia o pacote; a documentação agora cobre os três apps | `android/JarvisFaixaSemToque.kt` |
| testes | Dart puro | verificações novas: Deezer, YouTube Music, sem app (Spotify), “toca no Deezer” sem faixa, endereços de busca por app, faixa vazia e frase do relato | `tool/tocar_faixa_test.dart` |
| testes | Flutter | 2 novos testes: faixa no Deezer e no YouTube Music com pacote, faixa limpa e relato do app | `test/tarefas_execucao_test.dart` |

## Verificações

- `dart run --enable-asserts tool/tocar_faixa_test.dart`: 113 verificações, 0 falhas.
- `flutter test test/tarefas_execucao_test.dart`: 56 testes OK.
- `flutter analyze --no-pub`: limpo.
- Suíte Flutter completa: 819 testes OK.
- `python3 tests/test_dart_core.py`: OK.
- Contratos 196, 181, 177, 150 e vizinhos, `test_sistema_android`, preflitos
  Android/interface e `test_ci_flutter`: OK.
- CHANGELOG intacto (`## 2.2.0`).

## Limites

- Nada foi rodado em aparelho físico: o Kotlin não compila neste ambiente e o
  toque na busca depende da acessibilidade e da tela real de cada app.
- Os endereços de busca do Deezer (`deezer://www.deezer.com/search/…` e o site
  como reserva) e do YouTube Music (`https://music.youtube.com/search?q=…`)
  seguem o formato público conhecido, mas não foram conferidos em aparelho. Se
  o app recusar o endereço, a resposta diz que não achou resultado, sem fingir
  sucesso.
- A confirmação continua sendo a sessão de mídia: toque no resultado sem a
  sessão confirmar não vira “tocando”.
- Amazon Music, Samsung Music e VLC continuam sem endereço de busca: neles só
  vale o `MEDIA_PLAY_FROM_SEARCH` com o pacote; se o app não aceitar, a resposta
  recusa.
- O link exato (`spotify:track:…`) continua sendo o caminho mais certo e só
  vale para o Spotify.
- Nada foi commitado.

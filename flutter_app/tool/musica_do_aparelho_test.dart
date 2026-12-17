/// Teste da escolha do app de música e da retomada — bloco 177.
///
/// Roda com `dart run tool/musica_do_aparelho_test.dart`; Dart puro.
library;

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/musica_do_aparelho.dart';

int falhas = 0;
int verificacoes = 0;

void exigir(bool condicao, String mensagem) {
  verificacoes++;
  if (condicao) return;
  falhas++;
  print('FALHA: $mensagem');
}

void main() {
  // ------------------------------------------------------- catálogo
  exigir(appsDeMusica.length == 6, 'seis apps de música conhecidos');
  exigir(appsDeMusica.first.pacote == 'com.spotify.music',
      'o Spotify é o primeiro da lista');
  exigir(pacotesDeMusica.contains('deezer.android.app'),
      'o Deezer entra na lista de pacotes');
  exigir(pacotesDeMusica.contains('com.google.android.apps.youtube.music'),
      'o YouTube Music entra na lista de pacotes');
  exigir(appDeMusicaPorId('vlc')?.nome == 'VLC', 'o id encontra o app');
  exigir(appDeMusicaPorPacote('deezer.android.app')?.id == 'deezer',
      'o pacote encontra o app');
  exigir(appDeMusicaPorPacote('com.outro.app') == null,
      'pacote fora da lista não vira app conhecido');
  exigir(appDeMusicaPorPacote('') == null, 'pacote vazio não vira app');
  exigir(nomeDoAppDeMusica('com.spotify.music') == 'Spotify',
      'o nome do pacote é o nome do app');
  exigir(nomeDoAppDeMusica('com.desconhecido') == 'com.desconhecido',
      'pacote sem nome conhecido volta como veio');

  // --------------------------------------------------- app citado
  exigir(appDeMusicaCitado('toca no deezer')?.id == 'deezer',
      '«no deezer» cita o Deezer');
  exigir(appDeMusicaCitado('abre o YouTube Music')?.id == 'youtube_music',
      '«YouTube Music» cita o app de música');
  exigir(appDeMusicaCitado('yt music')?.id == 'youtube_music',
      '«yt music» vale como YouTube Music');
  exigir(appDeMusicaCitado('coloca no Spotfy') == null,
      'nome errado não é corrigido pelo catálogo');
  exigir(appDeMusicaCitado('abre o YouTube') == null,
      '«YouTube» sozinho é o app de vídeo, não o de música');
  exigir(appDeMusicaCitado('toca no SPOTIFY')?.id == 'spotify',
      'a citação não depende de maiúsculas');
  exigir(appDeMusicaCitado('toca uma música') == null,
      'sem nome de app, nenhum app é citado');
  exigir(appDeMusicaCitado('') == null, 'texto vazio não cita app');

  // ----------------------------------------------------- escolha
  final padrao = escolherAppDeMusica(
      instalados: ['deezer.android.app', 'com.spotify.music']);
  exigir(padrao.escolhido, 'com apps instalados a escolha é feita');
  exigir(padrao.app!.id == 'spotify',
      'sem pedido e sem sessão, vale a ordem da lista');

  final citado = escolherAppDeMusica(
    instalados: ['com.spotify.music', 'deezer.android.app'],
    citado: appDeMusicaPorId('deezer'),
  );
  exigir(citado.app?.id == 'deezer', 'o app citado vence a ordem da lista');

  final sessao = escolherAppDeMusica(
    instalados: ['com.spotify.music', 'org.videolan.vlc'],
    tocando: 'org.videolan.vlc',
  );
  exigir(sessao.app?.id == 'vlc',
      'a sessão aberta vence o Spotify quando ninguém nomeou app');

  final naoInstalado = escolherAppDeMusica(
    instalados: ['com.spotify.music'],
    citado: appDeMusicaPorId('deezer'),
  );
  exigir(!naoInstalado.escolhido, 'app citado que não existe não é escolhido');
  exigir(naoInstalado.recusa.contains('Deezer'),
      'a recusa repete o app pedido');
  exigir(naoInstalado.recusa.contains('não abri'),
      'a recusa diz que nada foi aberto');
  exigir(naoInstalado.app == null, 'a recusa não escolhe outro app');

  final nenhum = escolherAppDeMusica(instalados: const []);
  exigir(!nenhum.escolhido, 'sem apps instalados, nada é escolhido');
  exigir(nenhum.recusa.contains('Nada foi aberto'),
      'sem apps instalados, a recusa diz que nada foi feito');
  exigir(nenhum.recusa.contains('Spotify'),
      'a recusa lista os apps que o Jarvis conhece');

  final soUm = escolherAppDeMusica(instalados: ['com.sec.android.app.music']);
  exigir(soUm.app?.id == 'samsung_music',
      'com um app só, ele é o escolhido');
  final sessaoForaDaLista = escolherAppDeMusica(
    instalados: ['deezer.android.app'],
    tocando: 'com.outro.player',
  );
  exigir(sessaoForaDaLista.app?.id == 'deezer',
      'sessão de app desconhecido não impede a escolha');

  // ------------------------------------------------ estado da sessão
  final vazio = EstadoDaMusica.deMapa(<String, Object?>{});
  exigir(vazio == null, 'mapa sem os campos da sessão não é estado lido');
  exigir(EstadoDaMusica.deMapa(null) == null, 'sem mapa, sem estado');

  final pausa = EstadoDaMusica.deMapa(<String, Object?>{
    'disponivel': true,
    'tocando': false,
    'pacote': 'com.spotify.music',
    'titulo': 'Tempo Perdido',
    'artista': 'Legião Urbana',
  });
  exigir(pausa != null, 'mapa com os campos é estado lido');
  exigir(pausa!.pausado, 'sessão com pausa é pausada');
  exigir(pausa.precisaPlay, 'sessão com pausa precisa de play');
  exigir(pausa.descricao.contains('Spotify'), 'a descrição nomeia o app');
  exigir(pausa.descricao.contains('Tempo Perdido'),
      'a descrição repete o título lido');

  final tocando = EstadoDaMusica.deMapa(<String, Object?>{
    'disponivel': true,
    'tocando': true,
    'pacote': 'deezer.android.app',
    'titulo': 'Song 2',
  });
  exigir(!tocando!.precisaPlay, 'sessão tocando não precisa de play');
  exigir(!tocando.pausado, 'sessão tocando não é pausa');
  exigir(tocando.descricao.contains('Deezer'), 'a descrição usa o nome do app');

  final semSessao = EstadoDaMusica.deMapa(<String, Object?>{
    'disponivel': false,
    'tocando': false,
  });
  exigir(semSessao!.semSessao, 'sem sessão é reconhecido');
  exigir(semSessao.precisaPlay, 'sem sessão, play é necessário');
  exigir(semSessao.descricao.contains('nenhuma sessão'),
      'sem sessão, a descrição diz isso');

  final semNome = EstadoDaMusica.deMapa(<String, Object?>{
    'disponivel': true,
    'tocando': true,
  });
  exigir(semNome!.descricao.contains('app de música'),
      'sem pacote, a descrição não inventa nome');

  // --------------------------------------------------- retomada
  final play = interpretarRetomada('dá play');
  exigir(play != null, '«dá play» é retomada');
  exigir(play!.app == null, 'sem app citado, nenhum app é imposto');
  exigir(play.resumo == 'dar play na música', 'o resumo curto sem app');

  final darPlay = interpretarRetomada('dá um play aí');
  exigir(darPlay != null, '«dá um play» também vale');
  exigir(interpretarRetomada('play') != null, '«play» sozinho vale');

  final deezer = interpretarRetomada('toca no deezer');
  exigir(deezer != null, '«toca no deezer» é retomada');
  exigir(deezer!.app?.id == 'deezer', 'o app citado chega à retomada');
  exigir(deezer.resumo.contains('Deezer'), 'o resumo nomeia o app');

  final continua = interpretarRetomada('continua no YouTube Music');
  exigir(continua?.app?.id == 'youtube_music',
      '«continua no YouTube Music» escolhe o app');
  final abreEPlay = interpretarRetomada('abre o VLC e dá play');
  exigir(abreEPlay?.app?.id == 'vlc',
      '«abre o VLC e dá play» escolhe o app');
  final musicaNoApp = interpretarRetomada('toca a música no deezer');
  exigir(musicaNoApp?.app?.id == 'deezer',
      '«toca a música no deezer» escolhe o app');

  // ------------------------------------------- o que não é retomada
  exigir(interpretarRetomada('abre o deezer') == null,
      'só abrir o app não é dar play');
  exigir(interpretarRetomada('toca Bohemian Rhapsody') == null,
      'faixa sem app não é retomada');
  exigir(interpretarRetomada('toca Bohemian Rhapsody no Spotify') != null,
      'faixa com app é reconhecida e a conversa decide pela faixa');
  exigir(interpretarRetomada('pausa a música') == null,
      'pausar não é retomada');
  exigir(interpretarRetomada('liga para a Ana') == null,
      'ligação não é retomada');
  exigir(interpretarRetomada('manda mensagem para o Murilo') == null,
      'mensagem não é retomada');
  exigir(interpretarRetomada('') == null, 'texto vazio não é retomada');
  exigir(interpretarRetomada('qual é a música?') == null,
      'pergunta não é retomada');

  print('$verificacoes verificações, $falhas falha(s).');
  if (falhas > 0) {
    throw StateError('música do aparelho: $falhas falha(s)');
  }
}

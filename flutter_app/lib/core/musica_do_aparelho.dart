/// Escolha do app de música e retomada quando nada toca — bloco 177.
///
/// O roteiro (Fase 1, item 4.4) diz que faltava “escolher o app certo (hoje
/// pega Spotify ou a sessão que estiver tocando) e retomar quando nada está
/// tocando (abrir o app e dar play)”.
///
/// Este arquivo é Dart puro: decide **qual** app de música usar e o que foi
/// pedido. A execução fica em `services/aparelho_service.dart` e no Kotlin
/// (`JarvisAparelho.retomarMusica`). Nada aqui afirma que a música começou:
/// quem confirma é a sessão de mídia do Android, no Kotlin.
library;

import 'lexico.dart';

/// App de música conhecido. A lista é fixa e auditável; o Android confirma
/// quais estão instalados antes de o Jarvis abrir qualquer um.
class AppDeMusica {
  const AppDeMusica(this.id, this.nome, this.pacote);

  final String id;
  final String nome;
  final String pacote;
}

/// Ordem de preferência: o primeiro instalado é o padrão quando a pessoa não
/// diz o nome do app e nada está tocando.
const appsDeMusica = <AppDeMusica>[
  AppDeMusica('spotify', 'Spotify', 'com.spotify.music'),
  AppDeMusica(
      'youtube_music', 'YouTube Music', 'com.google.android.apps.youtube.music'),
  AppDeMusica('deezer', 'Deezer', 'deezer.android.app'),
  AppDeMusica('amazon_music', 'Amazon Music', 'com.amazon.mp3'),
  AppDeMusica('samsung_music', 'Samsung Music', 'com.sec.android.app.music'),
  AppDeMusica('vlc', 'VLC', 'org.videolan.vlc'),
];

/// Pacotes da lista, na ordem — o que o Dart pede ao Android para conferir.
List<String> get pacotesDeMusica =>
    [for (final app in appsDeMusica) app.pacote];

AppDeMusica? appDeMusicaPorId(String id) {
  for (final app in appsDeMusica) {
    if (app.id == id) return app;
  }
  return null;
}

AppDeMusica? appDeMusicaPorPacote(String pacote) {
  final alvo = pacote.trim();
  if (alvo.isEmpty) return null;
  for (final app in appsDeMusica) {
    if (app.pacote == alvo) return app;
  }
  return null;
}

/// Nome curto do app; sem nome conhecido, devolve o próprio pacote.
String nomeDoAppDeMusica(String pacote) =>
    appDeMusicaPorPacote(pacote)?.nome ?? pacote.trim();

List<String> _apelidos(AppDeMusica app) => switch (app.id) {
      'spotify' => const ['spotify'],
      'youtube_music' => const [
          'youtube music',
          'yt music',
          'ytmusic',
          'youtube musica',
          'music do youtube',
        ],
      'deezer' => const ['deezer'],
      'amazon_music' => const ['amazon music', 'amazon musica'],
      'samsung_music' => const ['samsung music', 'samsung musica'],
      'vlc' => const ['vlc'],
      _ => [app.id],
    };

/// Apelidos do app, para quem precisa tirar o nome do meio da frase.
List<String> apelidosDoAppDeMusica(AppDeMusica app) => _apelidos(app);

/// App de música citado no texto, inclusive por apelido e sem acento.
///
/// “YouTube” sozinho não vale: o app de vídeo não é o de música.
AppDeMusica? appDeMusicaCitado(String texto) {
  final t = Lexico.limpar(texto);
  if (t.isEmpty) return null;
  for (final app in appsDeMusica) {
    for (final apelido in _apelidos(app)) {
      if (RegExp('\\b${RegExp.escape(apelido)}\\b').hasMatch(t)) return app;
    }
  }
  return null;
}

/// Resultado da escolha: o app, ou a recusa explicada.
class EscolhaDeMusica {
  const EscolhaDeMusica(this.app) : recusa = '';
  const EscolhaDeMusica.recusa(this.recusa) : app = null;

  final AppDeMusica? app;
  final String recusa;

  bool get escolhido => app != null;
}

/// Escolhe o app de música com o que existe de verdade no aparelho.
///
/// Ordem: app citado (e instalado) → app da sessão que está aberta → primeiro
/// da lista instalado. O pedido explícito nunca é trocado por outro app: se
/// ele não está instalado, a resposta recusa em vez de abrir um diferente.
EscolhaDeMusica escolherAppDeMusica({
  required List<String> instalados,
  AppDeMusica? citado,
  String tocando = '',
}) {
  final tem = instalados.toSet();
  if (citado != null) {
    if (tem.contains(citado.pacote)) return EscolhaDeMusica(citado);
    return EscolhaDeMusica.recusa(
        'O ${citado.nome} não está instalado neste aparelho, então não abri '
        'nenhum app. Diga outro app de música ou instale o ${citado.nome}.');
  }
  final daSessao = appDeMusicaPorPacote(tocando);
  if (daSessao != null && tem.contains(daSessao.pacote)) {
    return EscolhaDeMusica(daSessao);
  }
  for (final app in appsDeMusica) {
    if (tem.contains(app.pacote)) return EscolhaDeMusica(app);
  }
  return const EscolhaDeMusica.recusa(
      'Nenhum dos apps de música que eu conheço está instalado '
      '(Spotify, YouTube Music, Deezer, Amazon Music, Samsung Music, VLC). '
      'Nada foi aberto.');
}

/// O que a sessão de mídia do Android informou. Campos ausentes ficam falsos
/// ou vazios em vez de receberem valor inventado.
class EstadoDaMusica {
  const EstadoDaMusica({
    this.tocando = false,
    this.disponivel = false,
    this.pacote = '',
    this.titulo = '',
    this.artista = '',
  });

  final bool tocando;

  /// Há sessão de mídia ativa (mesmo pausada).
  final bool disponivel;
  final String pacote;
  final String titulo;
  final String artista;

  bool get semSessao => !disponivel;

  /// A sessão existe e está com pausa: é o caso de mandar play.
  bool get pausado => disponivel && !tocando;

  /// `true` quando o Jarvis precisa mandar play em vez de só “continuar”.
  bool get precisaPlay => !tocando;

  String get descricao {
    if (semSessao) return 'nenhuma sessão de mídia ativa';
    final app = pacote.isEmpty ? 'o app de música' : nomeDoAppDeMusica(pacote);
    if (titulo.isEmpty) {
      return tocando ? '$app está tocando' : '$app está com pausa';
    }
    return tocando
        ? '$app está tocando "$titulo"'
        : '$app está com pausa em "$titulo"';
  }

  /// `null` quando o Android não devolveu o mapa do estado: nesse caso o
  /// Jarvis não supõe que nada toca e só manda “continuar”, como antes.
  static EstadoDaMusica? deMapa(Object? dados) {
    if (dados is! Map) return null;
    // Mapa sem os campos da sessão não é estado lido: o Jarvis não supõe que
    // nada toca só porque a resposta veio vazia.
    if (!dados.containsKey('disponivel') && !dados.containsKey('tocando')) {
      return null;
    }
    String texto(Object? valor) => valor is String ? valor : '';
    return EstadoDaMusica(
      tocando: dados['tocando'] == true,
      disponivel: dados['disponivel'] == true,
      pacote: texto(dados['pacote']),
      titulo: texto(dados['titulo']),
      artista: texto(dados['artista']),
    );
  }
}

/// Pedido de dar play sem faixa: “dá play”, “toca no Deezer”, “continua no
/// YouTube Music”, “abre o VLC e dá play”.
class RetomadaDeMusica {
  const RetomadaDeMusica({this.app});

  /// App pedido pelo nome; nulo usa a sessão aberta ou o app padrão.
  final AppDeMusica? app;

  String get resumo =>
      app == null ? 'dar play na música' : 'dar play no ${app!.nome}';
}

/// Interpreta o pedido de play sem faixa.
///
/// Não trata faixa: “toca Bohemian no Spotify” continua no
/// `interpretarSpotify`, que monta a busca. “Abrir o Deezer” sozinho também
/// não é retomada — é abrir app.
RetomadaDeMusica? interpretarRetomada(String texto) {
  final limpo = Lexico.limpar(texto);
  if (limpo.isEmpty) return null;
  final app = appDeMusicaCitado(texto);
  final pedePlay = RegExp(r'\b(da|dar|de|dei|deixa)\s+play\b').hasMatch(limpo) ||
      RegExp(r'\bplay\b').hasMatch(limpo);
  final pedeTocar = RegExp(
          r'\b(toca|tocar|toque|coloca|colocar|poe|poem|bota|continua|continuar|retoma|retomar|despausa|despausar)\b')
      .hasMatch(limpo);
  if (pedePlay) {
    // “dá play” sozinho vale; com faixa citada, quem decide é o Spotify.
    return RetomadaDeMusica(app: app);
  }
  if (app == null || !pedeTocar) return null;
  return RetomadaDeMusica(app: app);
}

/// HUD do JARVIS — a pílula fixa por cima dos outros apps.
///
/// Dart puro (sem Flutter, sem Android): aqui ficam **quais** são os 12 botões,
/// o que cada um faz e o texto que a pílula mostra. A janela em si é do
/// `android/JarvisHud.kt`, e quem executa as ações que dependem do app é
/// `services/hud_service.dart`.
///
/// A lista é fechada de propósito: o HUD não é um menu para descobrir comandos,
/// é o punhado de coisas que a pessoa faz sem abrir o app. Doze, uma vez cada,
/// com os mesmos nomes no Kotlin — o teste `hud_paridade_test.dart` falha se as
/// duas listas divergirem.
///
/// Além dos 12 botões, a pílula mostra o estado do aparelho (bateria, próximo
/// alarme e quantas notificações estão na barra) e até [maxAtalhosDoHud]
/// atalhos escolhidos pela pessoa, de um catálogo fechado de [atalhosDoHud].
library;

/// Uma ação da pílula.
class AcaoDoHud {
  const AcaoDoHud(this.chave, this.rotulo, this.dica, {this.noAparelho = false});

  /// Identificador estável: vai no canal e no Kotlin, nunca traduzir.
  final String chave;

  /// Texto do botão.
  final String rotulo;

  /// O que ele faz, em uma frase (para a dica e o resumo falado).
  final String dica;

  /// Verdadeiro quando o próprio Android resolve, sem passar pelo Flutter.
  ///
  /// Volume, toque, início, voltar e fechar não podem depender de um motor
  /// Flutter respondendo para funcionar.
  final bool noAparelho;
}

/// As 12 ações, na ordem em que aparecem no HUD.
const acoesDoHud = <AcaoDoHud>[
  AcaoDoHud('falar', 'Falar', 'abrir o JARVIS para falar', noAparelho: true),
  AcaoDoHud('pararFala', 'Calar', 'parar a fala agora'),
  AcaoDoHud('lerTela', 'Tela', 'ler a tela e dizer o que tem'),
  AcaoDoHud('musica', 'Música', 'pausar ou retomar a música'),
  AcaoDoHud('proxima', 'Próxima', 'pular para a próxima música'),
  AcaoDoHud('anterior', 'Anterior', 'voltar para a música anterior'),
  AcaoDoHud('mudo', 'Mudo', 'silenciar o toque do aparelho', noAparelho: true),
  AcaoDoHud('volumeMais', 'Volume +', 'aumentar o volume', noAparelho: true),
  AcaoDoHud('volumeMenos', 'Volume −', 'abaixar o volume', noAparelho: true),
  AcaoDoHud('inicio', 'Início', 'ir para a tela inicial', noAparelho: true),
  AcaoDoHud('voltar', 'Voltar', 'voltar uma tela', noAparelho: true),
  AcaoDoHud('fechar', 'Fechar', 'fechar a pílula', noAparelho: true),
];

/// A ação com essa chave, ou `null`.
AcaoDoHud? acaoDoHud(String chave) {
  final limpo = chave.trim();
  for (final acao in acoesDoHud) {
    if (acao.chave == limpo) return acao;
  }
  return null;
}

/// Um atalho opcional da pílula.
///
/// O catálogo é fechado: não há campo livre para digitar um pacote nem um
/// comando. [pacote] preenchido quer dizer que o próprio Android abre o app;
/// vazio quer dizer que quem resolve é o Flutter, pelo canal do HUD.
class AtalhoDoHud {
  const AtalhoDoHud(this.chave, this.rotulo, this.dica, {this.pacote = ''});

  /// Identificador estável: vai no canal e no Kotlin, nunca traduzir.
  final String chave;

  /// Texto do botão na pílula.
  final String rotulo;

  /// O que ele faz, em uma frase (para a dica e o resumo falado).
  final String dica;

  /// Pacote do app a abrir; vazio quando a ação é do Flutter.
  final String pacote;
}

/// Quantos atalhos cabem na pílula, na ordem em que forem escolhidos.
const maxAtalhosDoHud = 4;

/// Os atalhos que a pessoa pode pôr na pílula.
///
/// Câmera, notificações e status não têm pacote: a câmera abre pelo Android e
/// os outros dois falam e mostram pelo Flutter. WhatsApp, YouTube e Spotify
/// abrem direto, sem passar pelo motor do app.
const atalhosDoHud = <AtalhoDoHud>[
  AtalhoDoHud('whatsapp', 'WhatsApp', 'abrir o WhatsApp', pacote: 'com.whatsapp'),
  AtalhoDoHud('camera', 'Câmera', 'abrir a câmera'),
  AtalhoDoHud('youtube', 'YouTube', 'abrir o YouTube',
      pacote: 'com.google.android.youtube'),
  AtalhoDoHud('spotify', 'Spotify', 'abrir o Spotify',
      pacote: 'com.spotify.music'),
  AtalhoDoHud('lerNotificacoes', 'Notif.', 'ler as notificações em voz alta'),
  AtalhoDoHud('statusAparelho', 'Status', 'falar bateria, rede e volume'),
];

/// O atalho com essa chave, ou `null`.
AtalhoDoHud? atalhoDoHud(String chave) {
  final limpo = chave.trim();
  for (final atalho in atalhosDoHud) {
    if (atalho.chave == limpo) return atalho;
  }
  return null;
}

/// Limpa uma escolha antes de valer: sem espaço, sem chave desconhecida, sem
/// repetição e no máximo [maxAtalhosDoHud].
List<String> atalhosValidos(Iterable<String> pedidos) {
  final escolhidos = <String>[];
  for (final pedido in pedidos) {
    final chave = pedido.trim();
    if (chave.isEmpty || atalhoDoHud(chave) == null) continue;
    if (escolhidos.contains(chave)) continue;
    escolhidos.add(chave);
    if (escolhidos.length == maxAtalhosDoHud) break;
  }
  return escolhidos;
}

/// A escolha como fica gravada (vírgula, na ordem).
String atalhosEmTexto(Iterable<String> chaves) => atalhosValidos(chaves).join(',');

/// Lê a escolha gravada; texto inválido vira lista vazia, nunca erro.
List<String> atalhosDeTexto(String texto) =>
    atalhosValidos(texto.split(',').map((chave) => chave.trim()));

/// O que a pílula está mostrando agora.
class EstadoDoHud {
  const EstadoDoHud({
    this.ativo = false,
    this.permissao = false,
    this.hora = '',
    this.mudo = false,
    this.faixa = '',
    this.tocando = false,
    this.bateria,
    this.carregando = false,
    this.alarme = '',
    this.naoLidas = 0,
    this.motivo = '',
  });

  final bool ativo;

  /// “Exibir sobre outros apps” autorizado.
  final bool permissao;

  /// Relógio do aparelho, `HH:mm`.
  final String hora;

  /// Toque silenciado ou vibrando.
  final bool mudo;

  /// Título da música em reprodução; vazio quando não há sessão.
  final String faixa;

  final bool tocando;

  /// Bateria em %, como o Android informou; `null` quando ele não respondeu.
  final int? bateria;

  /// Carregando na tomada ou na base.
  final bool carregando;

  /// Próximo alarme do relógio, `HH:mm`; vazio quando não há alarme.
  final String alarme;

  /// Notificações vivas na barra que o app consegue ler.
  final int naoLidas;

  /// `sem_permissao`, `falhou` ou vazio.
  final String motivo;

  static EstadoDoHud deMapa(Object? dados) {
    if (dados is! Map) return const EstadoDoHud(motivo: 'sem_resposta');
    final bateria = dados['bateria'];
    final novas = dados['naoLidas'];
    return EstadoDoHud(
      ativo: dados['ativo'] == true,
      permissao: dados['permissao'] == true,
      hora: (dados['hora'] ?? '').toString(),
      mudo: dados['mudo'] == true,
      faixa: (dados['faixa'] ?? '').toString().trim(),
      tocando: dados['tocando'] == true,
      // O Android manda -1 quando não sabe; aqui isso vira "não mostrar".
      bateria: bateria is num && bateria >= 0
          ? bateria.toInt().clamp(0, 100)
          : null,
      carregando: dados['carregando'] == true,
      alarme: (dados['alarme'] ?? '').toString().trim(),
      naoLidas: novas is num ? novas.toInt().clamp(0, 999) : 0,
      motivo: (dados['motivo'] ?? '').toString(),
    );
  }
}

/// A linha da pílula: hora, silêncio e música, sem inventar nada.
///
/// Música pausada aparece mesmo assim, com o sinal de pausa antes do título —
/// esconder o que está carregado faria a pílula parecer errada.
String hudEmLinha(EstadoDoHud estado) {
  final partes = <String>[];
  if (estado.hora.trim().isNotEmpty) partes.add(estado.hora.trim());
  final bateria = estado.bateria;
  if (bateria != null) partes.add('$bateria%${estado.carregando ? ' ⚡' : ''}');
  if (estado.alarme.trim().isNotEmpty) partes.add('⏰ ${estado.alarme.trim()}');
  if (estado.naoLidas > 0) {
    partes.add(estado.naoLidas == 1 ? '1 nova' : '${estado.naoLidas} novas');
  }
  if (estado.mudo) partes.add('mudo');
  final faixa = estado.faixa.trim();
  if (faixa.isNotEmpty) {
    partes.add(estado.tocando ? faixa : '⏸ $faixa');
  } else if (partes.isEmpty || partes.length == 1) {
    partes.add('sem música');
  }
  return partes.join(' · ');
}

/// O rótulo do botão de música muda com o que está tocando.
String rotuloDaMusica({required bool tocando}) => tocando ? 'Pausar' : 'Tocar';

/// Confere o contrato sozinho: lista vazia significa que está tudo no lugar.
List<String> problemasDoHud() {
  final problemas = <String>[];
  if (acoesDoHud.length != 12) {
    problemas.add('o HUD precisa ter exatamente 12 ações, tem ${acoesDoHud.length}');
  }
  final chaves = <String>{};
  for (final acao in acoesDoHud) {
    if (!RegExp(r'^[a-zA-Z]+$').hasMatch(acao.chave)) {
      problemas.add('a chave "${acao.chave}" precisa ser só letras');
    }
    if (!chaves.add(acao.chave)) {
      problemas.add('a chave "${acao.chave}" está repetida');
    }
    if (acao.rotulo.trim().isEmpty || acao.dica.trim().isEmpty) {
      problemas.add('a ação "${acao.chave}" está sem rótulo ou sem dica');
    }
  }
  if (acoesDoHud.where((a) => a.noAparelho).length < 5) {
    problemas.add('volume, toque, início, voltar e fechar precisam ser do aparelho');
  }
  if (acaoDoHud('inicio') == null || acaoDoHud('fechar') == null) {
    problemas.add('o HUD precisa de início e de fechar');
  }
  final chavesDosAtalhos = <String>{};
  for (final atalho in atalhosDoHud) {
    if (!RegExp(r'^[a-zA-Z]+$').hasMatch(atalho.chave)) {
      problemas.add('a chave do atalho "${atalho.chave}" precisa ser só letras');
    }
    if (!chavesDosAtalhos.add(atalho.chave)) {
      problemas.add('a chave do atalho "${atalho.chave}" está repetida');
    }
    // A mesma chave nos dois catálogos confundiria o canal do HUD.
    if (acaoDoHud(atalho.chave) != null) {
      problemas.add('o atalho "${atalho.chave}" usa a chave de uma ação');
    }
    if (atalho.rotulo.trim().isEmpty || atalho.dica.trim().isEmpty) {
      problemas.add('o atalho "${atalho.chave}" está sem rótulo ou sem dica');
    }
  }
  if (maxAtalhosDoHud < 1 || maxAtalhosDoHud > atalhosDoHud.length) {
    problemas.add('o limite de atalhos não cabe no catálogo');
  }
  if (atalhosValidos(['voar']).isNotEmpty) {
    problemas.add('atalho fora do catálogo não pode valer');
  }
  if (atalhosDeTexto('whatsapp, whatsapp').length != 1) {
    problemas.add('a escolha gravada precisa perder a repetição');
  }
  final vazio = hudEmLinha(const EstadoDoHud());
  if (!vazio.contains('sem música')) {
    problemas.add('a pílula vazia precisa dizer que não há música');
  }
  if (!hudEmLinha(const EstadoDoHud(mudo: true, hora: '14:32'))
      .contains('14:32 · mudo')) {
    problemas.add('a pílula precisa juntar hora e silêncio');
  }
  if (!hudEmLinha(const EstadoDoHud(hora: '14:32', bateria: 78))
      .contains('14:32 · 78%')) {
    problemas.add('a pílula precisa mostrar a bateria');
  }
  if (!hudEmLinha(const EstadoDoHud(alarme: '06:30')).contains('⏰ 06:30')) {
    problemas.add('a pílula precisa mostrar o próximo alarme');
  }
  if (!hudEmLinha(const EstadoDoHud(naoLidas: 3)).contains('3 novas')) {
    problemas.add('a pílula precisa mostrar as notificações na barra');
  }
  return problemas;
}

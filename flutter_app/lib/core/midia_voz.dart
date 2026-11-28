/// Controle de mídia por voz: o que está tocando, playlist e fila.
///
/// O que já existia (pausar, continuar, próxima, anterior, reiniciar, tocar)
/// continua em `interpretarSpotify`. Aqui ficam os três pedidos que a voz
/// fazia e o app não sabia responder:
///
/// * “o que está tocando?” — lê a sessão de mídia do aparelho;
/// * “toca a playlist X” — manda o Spotify buscar a playlist pelo nome;
/// * “enfileira X” — o Android não expõe fila para apps de fora, então a
///   resposta é dita com clareza, sem fingir que enfileirou.
library;

enum TipoDeMidia {
  /// Ler título e artista da sessão ativa.
  estado,

  /// Tocar uma playlist pelo nome.
  playlist,

  /// Pedido para enfileirar sem trocar a música atual.
  enfileirar,
}

class PedidoDeMidia {
  const PedidoDeMidia(this.tipo, {this.alvo = ''});

  final TipoDeMidia tipo;

  /// Nome da playlist ou da música, quando o pedido tem alvo.
  final String alvo;

  String get resumo => switch (tipo) {
        TipoDeMidia.estado => 'ver o que está tocando',
        TipoDeMidia.playlist => 'tocar a playlist "$alvo"',
        TipoDeMidia.enfileirar => 'enfileirar "$alvo"',
      };
}

const _dePara = 'áàâãäéèêëíìîïóòôõöúùûüç';
const _para = 'aaaaaeeeeiiiiooooouuuuc';

String _simples(String texto) {
  final saida = StringBuffer();
  for (final rune in texto.toLowerCase().runes) {
    final caractere = String.fromCharCode(rune);
    final indice = _dePara.indexOf(caractere);
    saida.write(indice < 0 ? caractere : _para[indice]);
  }
  return saida.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

final _perguntaEstado = RegExp(
    r'\b(o que|que|qual)\b.*\b(tocando|toca agora|ta tocando|esta tocando|'
    r'musica (e|eh) (essa|esta)|musica esta tocando)\b');

final _pedeFila = RegExp(
    r'\b(enfileira(r)?|adiciona(r)? (na|a) fila|poe (na|a) fila|'
    r'poe na fila|coloca (na|a) fila|bota (na|a) fila|'
    r'proxima da fila|fila de reproducao)\b');

final _pedePlaylist = RegExp(r'\bplaylist\b');

final _cortePlaylist =
    RegExp(r'\bplaylist\b\s*(?:do|da|de|chamada)?\s*');

/// Interpreta os pedidos de mídia que não eram atendidos; `null` no resto.
PedidoDeMidia? interpretarMidia(String texto) {
  final limpo = _simples(texto);
  if (limpo.isEmpty) return null;
  if (_perguntaEstado.hasMatch(limpo)) {
    return const PedidoDeMidia(TipoDeMidia.estado);
  }
  final fila = RegExp(r'\bna fila\b|\benfileira').hasMatch(limpo);
  if (fila || _pedeFila.hasMatch(limpo)) {
    final alvo = _alvoDepois(texto, RegExp(r'\b(fila|enfileira(r)?)\b'));
    return PedidoDeMidia(TipoDeMidia.enfileirar, alvo: alvo);
  }
  if (_pedePlaylist.hasMatch(limpo)) {
    final alvo = _alvoDepois(texto, _cortePlaylist);
    if (alvo.isEmpty) return null;
    return PedidoDeMidia(TipoDeMidia.playlist, alvo: alvo);
  }
  return null;
}

/// Texto depois do marcador, sem preposição solta nem pontuação.
String _alvoDepois(String texto, RegExp marcador) {
  final corte = marcador.firstMatch(_semAcentoEmCima(texto));
  final resto = corte == null ? '' : texto.substring(
      corte.end > texto.length ? texto.length : corte.end);
  var alvo = resto.trim().replaceAll(RegExp(r'^[^\wÀ-ÿ]+'), '');
  alvo = alvo.replaceFirst(
      RegExp(r'^(a|o|as|os|de|do|da|para|pra|pro)\s+', caseSensitive: false), '');
  return alvo.replaceAll(RegExp(r'[\s.!?,;]+$'), '').trim();
}

String _semAcentoEmCima(String texto) {
  final saida = StringBuffer();
  for (final rune in texto.toLowerCase().runes) {
    final caractere = String.fromCharCode(rune);
    final indice = _dePara.indexOf(caractere);
    saida.write(indice < 0 ? caractere : _para[indice]);
  }
  return saida.toString();
}

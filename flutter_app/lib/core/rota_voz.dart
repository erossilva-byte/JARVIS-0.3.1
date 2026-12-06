/// Rota por voz, com o app certo.
///
/// O caminho antigo mandava tudo para o Google Maps (`google.navigation:`).
/// Quem usa Waze falava “rota para o trabalho” e via o Maps abrir. Aqui o
/// pedido vira app + destino + link — o Waze tem link próprio
/// (`waze://?q=`) e o Maps aceita o dele. Endereço, CEP e nome de lugar
/// passam como texto: quem resolve o ponto é o app de mapa, sem geocodificar
/// na nuvem.
library;

/// App que vai traçar a rota.
enum AppDeRota {
  waze('waze', 'Waze'),
  maps('maps', 'Google Maps');

  const AppDeRota(this.chave, this.rotulo);

  final String chave;
  final String rotulo;
}

class RotaPedida {
  const RotaPedida({
    required this.app,
    required this.destino,
  });

  final AppDeRota app;
  final String destino;

  String get resumo => 'traçar rota até $destino no ${app.rotulo}';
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

/// Verbos que pedem rota, do mais específico para o mais solto.
final _pedidoDeRota = RegExp(
    r'\b(traca(r)? (uma )?rota|rota (para|ate|pra|pro)|'
    r'me leva|leva me|me lev(a)? ate|me manda (pro|pra|para)|'
    r'como chego|como vou|qual (o )?caminho|'
    r'abre (o )?(mapa|waze)|trajeto (para|ate)|'
    r'ir (para|ate|pra|pro)|vai (para|ate|pra|pro)|'
    r'navega(r)? (para|ate|pra|pro)|caminho (para|ate|pra|pro))\b');

/// Tira o verbo do pedido e deixa só o destino.
final _corteDoVerbo = RegExp(
    r'^(.*?)\b(traca(r)? (uma )?rota|rota|me leva|leva me|me lev(a)? ate|'
    r'me manda|abre (o )?(mapa|waze)|como chego|como vou|qual (o )?caminho|'
    r'trajeto|ir|vai|navega(r)?|caminho)\b\s*(para|ate|pra|pro|a|em|ao|na|no)?\s*');

/// “rota até o centro” → “centro”; CEP de 8 dígitos ganha o hífen.
String normalizarDestino(String bruto) {
  var texto = bruto.trim();
  texto = texto.replaceAll(RegExp(r'^[^\wÀ-ÿ]+'), '');
  texto = texto.replaceAll(RegExp(r'[\s.!?,;]+$'), '');
  texto = texto.replaceFirst(
      RegExp(r'^(para|pra|pro|ate|até|ao|a|em|na|no|o|os|as|a)\s+',
          caseSensitive: false),
      '');
  texto = texto.replaceAll(RegExp(r'\s+'), ' ').trim();
  // "no Waze", "pelo Maps" e "no mapa" são o app, não parte do endereço.
  texto = texto.replaceAll(
      RegExp(
          r'\s*\b(no|pelo|pela|usando|com o)\s+(waze|google maps|maps|mapa|gps)\b',
          caseSensitive: false),
      '');
  texto = texto.trim();
  final cep = RegExp(r'^(\d{5})-?(\d{3})$').firstMatch(texto);
  if (cep != null) return '${cep.group(1)}-${cep.group(2)}';
  return texto;
}

/// Destino dito depois do verbo, ou `null` quando o pedido é de rota mas não
/// diz para onde.
String? destinoDaRota(String texto) {
  final limpo = _simples(texto);
  if (!_pedidoDeRota.hasMatch(limpo)) return null;
  final original = texto.trim();
  final corte = _corteDoVerbo.firstMatch(_semAcentoEmCima(original));
  final resto = corte == null ? '' : original.substring(
      corte.end > original.length ? original.length : corte.end);
  final destino = normalizarDestino(resto);
  return destino.isEmpty ? null : destino;
}

/// Mesmo comprimento do original, só para localizar o corte sem acento.
String _semAcentoEmCima(String texto) {
  final saida = StringBuffer();
  for (final rune in texto.toLowerCase().runes) {
    final caractere = String.fromCharCode(rune);
    final indice = _dePara.indexOf(caractere);
    saida.write(indice < 0 ? caractere : _para[indice]);
  }
  return saida.toString();
}

/// Waze dito na frase escolhe o Waze; senão, Google Maps.
AppDeRota appPedido(String texto) =>
    _simples(texto).contains('waze') ? AppDeRota.waze : AppDeRota.maps;

/// Palavras de música, tela e aparelho que não são destino de rota
/// (“vai para a próxima música” não é rota para a próxima música).
final _naoEhRota = RegExp(
    r'\b(musica|spotify|faixa|playlist|album|proxima|anterior|volume|'
    r'tela|lanterna|alarme|despertador)\b');

/// Interpreta o pedido de rota inteiro; `null` quando não é rota.
RotaPedida? interpretarRota(String texto) {
  if (_naoEhRota.hasMatch(_simples(texto))) return null;
  final destino = destinoDaRota(texto);
  if (destino == null) return null;
  return RotaPedida(app: appPedido(texto), destino: destino);
}

/// Link que o app de mapa entende. Nada é geocodificado aqui.
String uriDaRota(RotaPedida rota) {
  final alvo = Uri.encodeComponent(rota.destino);
  return switch (rota.app) {
    AppDeRota.waze => 'waze://?q=$alvo&navigate=yes',
    AppDeRota.maps => 'google.navigation:q=$alvo',
  };
}

/// Link alternativo quando o app pedido não está instalado.
String uriAlternativa(RotaPedida rota) =>
    'google.navigation:q=${Uri.encodeComponent(rota.destino)}';

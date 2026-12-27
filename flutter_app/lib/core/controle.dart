/// Controle PC — Dart puro (helpers; IO injetado).
library;

const int portaControleControle = 47601;
const String protocoloControle = 'jarvis/2';
const int janelaMsControle = 60000;
const int nonceMsControle = 300000;
const int intervaloMinimoMsControle = 1000;
const int maxPorMinutoControle = 20;
const int confirmacaoMsControle = 30000;
const int tamanhoMaximoControle = 4096;

const Map<String, List<String>> acoesDoPcControle = <String, List<String>>{
  'midia': <String>['tocar', 'pausar', 'proxima', 'anterior'],
  'volume': <String>['aumentar', 'diminuir', 'mudo'],
  'abrir_programa': <String>['navegador', 'explorador', 'calculadora'],
  'bloquear_tela': <String>[],
  'dormir': <String>[],
  'desligar': <String>[],
};

const List<String> acoesPerigosasControle = <String>['dormir', 'desligar'];

bool enderecoLocalControle(Object? host) {
  var h = (host ?? '').toString().trim().toLowerCase().replaceAll(RegExp(r'[\[\]]'), '');
  if (h.isEmpty) return false;
  if (h == 'localhost' || h == '::1') return true;
  if (h.startsWith('::ffff:')) return enderecoLocalControle(h.substring(7));
  final ipv4 = RegExp(r'^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$').firstMatch(h);
  if (ipv4 != null) {
    final p = <int>[for (var i = 1; i <= 4; i++) int.parse(ipv4.group(i)!)];
    if (p.any((n) => n > 255)) return false;
    if (p[0] == 127 || p[0] == 10) return true;
    if (p[0] == 192 && p[1] == 168) return true;
    if (p[0] == 172 && p[1] >= 16 && p[1] <= 31) return true;
    if (p[0] == 169 && p[1] == 254) return true;
    return false;
  }
  if (h.contains(':')) return RegExp(r'^(fe8|fe9|fea|feb|fc|fd)').hasMatch(h);
  return false;
}

class PedidoControle {
  final String id;
  final int emitidoEm;
  final String acao;
  final String argumento;
  PedidoControle({required this.id, required this.emitidoEm, required this.acao, required this.argumento});
}

PedidoControle conferirPedidoControle(Object? pedido) {
  final dados = (pedido is Map) ? pedido : <String, Object?>{};
  if ((dados['protocolo'] ?? '').toString() != protocoloControle) {
    throw Exception('O celular falou um protocolo que este PC não conhece.');
  }
  final id = (dados['id'] ?? '').toString().trim().toLowerCase();
  if (!RegExp(r'^[0-9a-f]{32,64}$').hasMatch(id)) {
    throw Exception('O pedido veio sem identificador válido.');
  }
  final emitidoEm = DateTime.tryParse((dados['emitidoEm'] ?? '').toString())?.millisecondsSinceEpoch;
  // JS uses Date.parse which handles ISO and ms. Support ms number too.
  int emitido;
  if (emitidoEm != null) {
    emitido = emitidoEm;
  } else {
    final n = int.tryParse((dados['emitidoEm'] ?? '').toString());
    if (n == null) throw Exception('O pedido veio sem hora de emissão.');
    emitido = n;
  }
  if (!emitido.isFinite) throw Exception('O pedido veio sem hora de emissão.');
  final acao = (dados['acao'] ?? '').toString().trim();
  final permitidos = acoesDoPcControle[acao];
  if (permitidos == null) {
    throw Exception('Ação desconhecida: “$acao”. Este PC só aceita: ${acoesDoPcControle.keys.join(', ')}.');
  }
  final argumentos = (dados['argumentos'] is Map) ? (dados['argumentos'] as Map) : <String, Object?>{};
  var argumento = '';
  if (permitidos.isEmpty) {
    if (argumentos.isNotEmpty) {
      throw Exception('A ação “$acao” não leva argumento.');
    }
  } else {
    argumento = (argumentos['argumento'] ?? '').toString().trim();
    if (!permitidos.contains(argumento)) {
      throw Exception('Para “$acao” este PC aceita: ${permitidos.join(', ')}.');
    }
  }
  return PedidoControle(id: id, emitidoEm: emitido, acao: acao, argumento: argumento);
}

bool perigosaControle(String acao) => acoesPerigosasControle.contains(acao);

// aliases
final enderecoLocal = enderecoLocalControle;
final conferirPedido = conferirPedidoControle;
final perigosa = perigosaControle;
final ACOES_DO_PC = acoesDoPcControle;
final ACOES_PERIGOSAS = acoesPerigosasControle;
final PORTA_CONTROLE = portaControleControle;
final PROTOCOLO = protocoloControle;
final JANELA_MS = janelaMsControle;
final NONCE_MS = nonceMsControle;
final INTERVALO_MINIMO_MS = intervaloMinimoMsControle;
final MAX_POR_MINUTO = maxPorMinutoControle;
final CONFIRMACAO_MS = confirmacaoMsControle;
final TAMANHO_MAXIMO = tamanhoMaximoControle;

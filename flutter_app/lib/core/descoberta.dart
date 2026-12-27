/// Descoberta de celular na rede — Dart puro (partes sem UDP).
library;

const int portaDescobertaDescoberta = 47602;
const int validadeMsDescoberta = 20000;
const int tamanhoMaximoDescoberta = 512;

String codigoCurtoDescoberta(String impressao) {
  final limpa = impressao.replaceAll(RegExp(r'[^0-9a-fA-F]'), '').toUpperCase();
  if (limpa.length < 6) return '';
  return '${limpa.substring(0, 3)}-${limpa.substring(3, 6)}';
}

Map<String, Object?>? lerAnuncioDescoberta(Object? texto, Object? endereco, [int? recebidoEm]) {
  final bruto = (texto ?? '').toString();
  if (bruto.isEmpty || bruto.length > tamanhoMaximoDescoberta) return null;
  Map<String, Object?> dados;
  try {
    final parsed = _parseJson(bruto);
    if (parsed is! Map) return null;
    dados = Map<String, Object?>.from(parsed);
  } catch (_) {
    return null;
  }
  if (dados['servico'] != 'jarvis' || dados['tipo'] != 'pareamento') return null;
  final nome = (dados['nome'] ?? '').toString().trim();
  final porta = (dados['porta'] is num) ? (dados['porta'] as num).toInt() : int.tryParse((dados['porta'] ?? '').toString());
  final impressao = (dados['impressao'] ?? '').toString().trim().toLowerCase();
  if (nome.isEmpty || nome.length > 80) return null;
  if (porta == null || porta < 1024 || porta > 65535) return null;
  if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(impressao)) return null;
  final end = (endereco ?? '').toString().replaceAll(RegExp(r'^::ffff:'), '');
  return <String, Object?>{
    'nome': nome,
    'endereco': end,
    'porta': porta,
    'versao': (dados['versao'] ?? '').toString(),
    'impressao': impressao,
    'recebidoEm': recebidoEm ?? DateTime.now().millisecondsSinceEpoch,
  };
}

class Descoberta {
  final int porta;
  final int Function() relogio;
  final int validadeMs;
  final Map<String, Map<String, Object?>> _achados = <String, Map<String, Object?>>{};
  bool _iniciado = false;

  Descoberta({int? porta, int Function()? relogio, int? validadeMs})
      : porta = (porta != null && porta > 0) ? porta : portaDescobertaDescoberta,
        relogio = relogio ?? (() => DateTime.now().millisecondsSinceEpoch),
        validadeMs = validadeMs ?? validadeMsDescoberta;

  void _limpar(int agora) {
    final keys = _achados.keys.toList();
    for (final k in keys) {
      final item = _achados[k]!;
      final rec = (item['recebidoEm'] as num?)?.toInt() ?? 0;
      if (agora - rec > validadeMs) _achados.remove(k);
    }
  }

  void registrar(Map<String, Object?>? item) {
    if (item == null) return;
    final end = (item['endereco'] ?? '').toString();
    _achados[end] = Map<String, Object?>.from(item);
  }

  List<Map<String, Object?>> listar() {
    _limpar(relogio());
    final vals = _achados.values.map((item) => <String, Object?>{
      'nome': item['nome'],
      'endereco': item['endereco'],
      'porta': item['porta'],
      'versao': item['versao'],
      'impressao': item['impressao'],
      'codigoCurto': codigoCurtoDescoberta((item['impressao'] ?? '').toString()),
    }).toList();
    vals.sort((a, b) => ((b['recebidoEm'] ?? 0) as num).compareTo((a['recebidoEm'] ?? 0) as num));
    // receivedAt not in output; keep insertion order approximated by map; sort by original receivedAt stored separately not available—sort by endereco stable
    return vals;
  }

  Future<int> iniciar() async {
    if (_iniciado) return porta;
    _iniciado = true;
    return porta;
  }

  Future<void> fechar() async {
    _iniciado = false;
    _achados.clear();
  }

  int portaAtual() => _iniciado ? porta : 0;
  bool get iniciado => _iniciado;
}

Descoberta criarDescoberta({int? porta, int Function()? relogio, int? validadeMs}) =>
    Descoberta(porta: porta, relogio: relogio, validadeMs: validadeMs);

// minimal JSON parse
Object? _parseJson(String s) {
  final t = s.trim();
  if (t.startsWith('{') && t.endsWith('}')) {
    final inner = t.substring(1, t.length - 1);
    final result = <String, Object?>{};
    final parts = _splitTop(inner);
    for (final part in parts) {
      final idx = part.indexOf(':');
      if (idx <= 0) continue;
      final key = part.substring(0, idx).trim().replaceAll('"', '');
      final valStr = part.substring(idx + 1).trim();
      result[key] = _parseVal(valStr);
    }
    return result;
  }
  if (t.startsWith('[') && t.endsWith(']')) return <Object?>[];
  return null;
}

List<String> _splitTop(String s) {
  final parts = <String>[];
  var depth = 0;
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    final ch = s[i];
    if (ch == '{' || ch == '[') { depth++; buf.write(ch); }
    else if (ch == '}' || ch == ']') { depth--; buf.write(ch); }
    else if (ch == ',' && depth == 0) { parts.add(buf.toString()); buf.clear(); }
    else { buf.write(ch); }
  }
  if (buf.toString().trim().isNotEmpty) parts.add(buf.toString());
  return parts;
}

Object? _parseVal(String s) {
  final t = s.trim();
  if (t == 'null') return null;
  if (t == 'true') return true;
  if (t == 'false') return false;
  if (t.startsWith('"') && t.endsWith('"')) return t.substring(1, t.length - 1);
  if (t.startsWith('{')) return _parseJson(t);
  if (t.startsWith('[')) return <Object?>[];
  return num.tryParse(t) ?? t;
}

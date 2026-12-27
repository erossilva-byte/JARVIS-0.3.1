/// Desfazer (pilha persistente) — Dart puro.
library;

const String chaveDesfazer = 'jv_desfazer';
const int maximoDesfazer = 12;
const int tamanhoArgsDesfazer = 2000;

final RegExp _sensivelDesfazer = RegExp(
    r'(senha|passcode|token|chave\s*(?:api|de\s*api)?|cart[aã]o|cpf|cnpj|conta\s*banc|ag[eê]ncia|pix|biometria)',
    caseSensitive: false);

typedef _LerFnD = String Function(String k);
typedef _GravarFnD = bool Function(String k, String v);

class _AdaptadorDesfazer {
  final _LerFnD ler;
  final _GravarFnD gravar;
  _AdaptadorDesfazer(this.ler, this.gravar);
}

_AdaptadorDesfazer _adaptarDesfazer(Object? base) {
  // base com ler/gravar
  if (base is Map && base['ler'] is Function && base['gravar'] is Function) {
    return _AdaptadorDesfazer(base['ler'] as _LerFnD, base['gravar'] as _GravarFnD);
  }
  try {
    final getItem = (base as dynamic).getItem;
    final setItem = (base as dynamic).setItem;
    if (getItem is Function && setItem is Function) {
      return _AdaptadorDesfazer(
        (k) { try { return (getItem(k) ?? '').toString(); } catch (_) { return ''; } },
        (k, v) { try { setItem(k, v); return true; } catch (_) { return false; } },
      );
    }
  } catch (_) {}
  try {
    final get = (base as dynamic).get;
    final set = (base as dynamic).set;
    if (get is Function && set is Function) {
      return _AdaptadorDesfazer(
        (k) { try { return (get(k, '') ?? '').toString(); } catch (_) { return ''; } },
        (k, v) { try { set(k, v); return true; } catch (_) { return false; } },
      );
    }
  } catch (_) {}
  final mem = <String, String>{};
  return _AdaptadorDesfazer(
    (k) => mem[k] ?? '',
    (k, v) { mem[k] = v; return true; },
  );
}

Object? _cloneDesfazer(Object? x) {
  try {
    return _jsonDecodeD(_jsonEncodeD(x));
  } catch (_) {
    return null;
  }
}

class Desfazer {
  final _AdaptadorDesfazer _arm;
  final int maximo;
  final int Function() _relogio;
  final Map<String, Function> _reversores = <String, Function>{};
  List<Map<String, Object?>> _pilha;

  Desfazer({Object? armazenamento, int? maximo, int Function()? agora})
      : _arm = _adaptarDesfazer(armazenamento),
        maximo = (maximo == null) ? maximoDesfazer : (maximo < 1 ? 1 : (maximo > 30 ? 30 : maximo)),
        _relogio = agora ?? (() => DateTime.now().millisecondsSinceEpoch),
        _pilha = <Map<String, Object?>>[] {
    _pilha = _carregarDesfazer(_arm, this.maximo);
  }

  static List<Map<String, Object?>> _carregarDesfazer(_AdaptadorDesfazer arm, int maximo) {
    try {
      final bruto = arm.ler(chaveDesfazer);
      if (bruto.isEmpty) return <Map<String, Object?>>[];
      final lista = _jsonDecodeD(bruto);
      if (lista is! List) return <Map<String, Object?>>[];
      final out = <Map<String, Object?>>[];
      for (final x in lista) {
        if (x is Map && x['acao'] is String && (x['acao'] as String).isNotEmpty) {
          out.add(Map<String, Object?>.from(x));
        }
      }
      if (out.length > maximo) return out.sublist(out.length - maximo);
      return out;
    } catch (_) {
      return <Map<String, Object?>>[];
    }
  }

  void _gravar() {
    if (_pilha.length > maximo) _pilha = _pilha.sublist(_pilha.length - maximo);
    try {
      _arm.gravar(chaveDesfazer, _jsonEncodeD(_pilha));
    } catch (_) {}
  }

  bool definirReversor(String acao, Function fn) {
    if (acao.isEmpty) return false;
    _reversores[acao] = fn;
    return true;
  }

  Map<String, Object?> registrar(Map<String, Object?>? entrada) {
    final e = entrada ?? <String, Object?>{};
    final acao = e['acao'];
    if (acao is! String || acao.isEmpty) return <String, Object?>{'ok': false, 'erro': 'Ação inválida.'};
    if (_reversores[acao] == null) return <String, Object?>{'ok': false, 'erro': 'Ação não reversível.'};
    Map<String, Object?> args = <String, Object?>{};
    final a = e['args'];
    if (a is Map && a is! List) args = Map<String, Object?>.from(a);
    String texto;
    try {
      texto = _jsonEncodeD(args);
    } catch (_) {
      return <String, Object?>{'ok': false, 'erro': 'Argumentos inválidos.'};
    }
    if (texto.length > tamanhoArgsDesfazer) return <String, Object?>{'ok': false, 'erro': 'Argumentos grandes demais para desfazer.'};
    if (_sensivelDesfazer.hasMatch(texto)) return <String, Object?>{'ok': false, 'erro': 'Ação com dado sensível não entra na pilha.'};
    final item = <String, Object?>{
      'id': 'd${_relogio().toRadixString(36)}_${_randD()}',
      'acao': acao,
      'args': _cloneDesfazer(args) ?? <String, Object?>{},
      'descricao': (e['descricao']?.toString() ?? acao).toString().length > 120
          ? (e['descricao']?.toString() ?? acao).toString().substring(0, 120)
          : (e['descricao']?.toString() ?? acao).toString(),
      'em': _relogio(),
    };
    _pilha.add(item);
    _gravar();
    return <String, Object?>{'ok': true, 'item': _cloneDesfazer(item)};
  }

  Map<String, Object?>? podeDesfazer() {
    if (_pilha.isEmpty) return null;
    final topo = _pilha.last;
    return <String, Object?>{
      'id': topo['id'],
      'acao': topo['acao'],
      'descricao': topo['descricao'],
      'em': topo['em'],
    };
  }

  List<Map<String, Object?>> listar() {
    final out = <Map<String, Object?>>[];
    for (final x in _pilha) {
      out.add(Map<String, Object?>.from(x));
    }
    final c = _cloneDesfazer(out);
    return c is List ? List<Map<String, Object?>>.from(c.map((e) => Map<String, Object?>.from(e as Map))) : out;
  }

  int tamanho() => _pilha.length;

  Future<Map<String, Object?>> desfazer() async {
    if (_pilha.isEmpty) return <String, Object?>{'ok': false, 'motivo': 'vazia', 'erro': 'Não há nada para desfazer.'};
    final topo = _pilha.last;
    final acao = topo['acao'] as String;
    final rev = _reversores[acao];
    if (rev == null) return <String, Object?>{'ok': false, 'motivo': 'sem-reversor', 'erro': 'Não sei desfazer esta ação.', 'acao': acao};
    try {
      final r = await Future.value(rev(_cloneDesfazer(topo['args']) ?? <String, Object?>{}, _cloneDesfazer(topo)));
      bool falhou = false;
      if (r == false) falhou = true;
      if (r is Map && r['ok'] == false) falhou = true;
      if (falhou) {
        String erro = 'Não foi possível desfazer.';
        if (r is Map) {
          final e = r['erro'] ?? r['info'];
          if (e != null) erro = e.toString();
        }
        return <String, Object?>{'ok': false, 'motivo': 'falhou', 'erro': erro, 'acao': acao};
      }
      _pilha.removeLast();
      _gravar();
      String info = 'Desfeito: ${topo['descricao']}';
      if (r is Map) {
        final i = r['info'] ?? r['fala'];
        if (i != null) info = i.toString();
      }
      return <String, Object?>{'ok': true, 'acao': acao, 'descricao': topo['descricao'], 'info': info};
    } catch (e) {
      return <String, Object?>{'ok': false, 'motivo': 'erro', 'erro': e.toString(), 'acao': acao};
    }
  }

  void limpar() {
    _pilha = <Map<String, Object?>>[];
    _gravar();
  }
}

String _randD() => (DateTime.now().microsecondsSinceEpoch % 100000).toRadixString(36);

Desfazer criarDesfazer({Object? armazenamento, int? maximo, int Function()? agora}) {
  return Desfazer(armazenamento: armazenamento, maximo: maximo, agora: agora);
}

// JSON helpers
String _jsonEncodeD(Object? v) {
  if (v == null) return 'null';
  if (v is bool) return v ? 'true' : 'false';
  if (v is num) return v.toString();
  if (v is String) return '"${v.replaceAll(r'\', r'\\').replaceAll('"', r'\"')}"';
  if (v is List) return '[${v.map(_jsonEncodeD).join(',')}]';
  if (v is Map) {
    final keys = v.keys.map((e) => e.toString()).toList()..sort();
    return '{${keys.map((k) => '"$k":${_jsonEncodeD(v[k])}').join(',')}}';
  }
  return '"${v.toString()}"';
}

Object? _jsonDecodeD(String s) {
  try {
    final t = s.trim();
    if (t.startsWith('[') && t.endsWith(']')) {
      if (t == '[]') return <Object?>[];
      // parse array of objects/strings/numbers
      return _parseArrayD(t);
    }
    if (t.startsWith('{') && t.endsWith('}')) {
      return _parseObjectD(t);
    }
  } catch (_) {}
  return null;
}

Object? _parseObjectD(String t) {
  final inner = t.substring(1, t.length - 1).trim();
  if (inner.isEmpty) return <String, Object?>{};
  final result = <String, Object?>{};
  final parts = _splitTopD(inner);
  for (final part in parts) {
    final idx = part.indexOf(':');
    if (idx <= 0) continue;
    final key = part.substring(0, idx).trim().replaceAll('"', '');
    final valStr = part.substring(idx + 1).trim();
    result[key] = _parseValueD(valStr);
  }
  return result;
}

List<Object?> _parseArrayD(String t) {
  final inner = t.substring(1, t.length - 1).trim();
  if (inner.isEmpty) return <Object?>[];
  final parts = _splitTopD(inner);
  return parts.map(_parseValueD).toList();
}

List<String> _splitTopD(String s) {
  final parts = <String>[];
  var depth = 0;
  var buf = StringBuffer();
  var inStr = false;
  for (var i = 0; i < s.length; i++) {
    final ch = s[i];
    if (ch == '"' && (i == 0 || s[i - 1] != r'\')) {
      inStr = !inStr;
      buf.write(ch);
    } else if (inStr) {
      buf.write(ch);
    } else if (ch == '{' || ch == '[') {
      depth++;
      buf.write(ch);
    } else if (ch == '}' || ch == ']') {
      depth--;
      buf.write(ch);
    } else if (ch == ',' && depth == 0) {
      parts.add(buf.toString());
      buf = StringBuffer();
    } else {
      buf.write(ch);
    }
  }
  if (buf.toString().trim().isNotEmpty) parts.add(buf.toString());
  return parts;
}

Object? _parseValueD(String s) {
  final t = s.trim();
  if (t == 'null') return null;
  if (t == 'true') return true;
  if (t == 'false') return false;
  if (t.startsWith('"') && t.endsWith('"')) {
    var v = t.substring(1, t.length - 1);
    v = v.replaceAll(r'\"', '"').replaceAll(r'\\', r'\');
    return v;
  }
  if (t.startsWith('{')) return _parseObjectD(t);
  if (t.startsWith('[')) return _parseArrayD(t);
  final n = num.tryParse(t);
  if (n != null) return n;
  return t;
}

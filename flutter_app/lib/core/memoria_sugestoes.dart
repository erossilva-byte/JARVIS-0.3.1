/// Sugestões de memória — Dart puro.
library;

const String chaveMemoriaSugestoes = 'jv_memoria_sugestoes';
const int maximoMemoriaSugestoes = 5;
const int maxRecusadasMemoriaSugestoes = 30;
const int textoMaxMemoriaSugestoes = 220;

final RegExp _sensivelMemoriaSugestoes = RegExp(
    r'(senha|passcode|token|chave\s*(?:api|de\s*api)?|cart[aã]o|cpf|cnpj|conta\s*banc|ag[eê]ncia|pix|biometria|cripto)',
    caseSensitive: false);

final List<RegExp> _padroesMemoriaSugestoes = <RegExp>[
  RegExp(r'^(?:eu\s+)?(gosto\s+(?:muito\s+)?de\s+.{3,160})$', caseSensitive: false),
  RegExp(r'^(?:eu\s+)?(n[aã]o\s+gosto\s+de\s+.{3,160})$', caseSensitive: false),
  RegExp(r'^(?:eu\s+)?(prefiro\s+.{3,160})$', caseSensitive: false),
  RegExp(r'^(?:eu\s+)?(moro\s+em\s+.{2,120})$', caseSensitive: false),
  RegExp(r'^(?:eu\s+)?(trabalho\s+(?:com|em|como)\s+.{2,140})$', caseSensitive: false),
  RegExp(r'^(?:meu|minha)\s+(nome|apelido|anivers[aá]rio|cidade|profiss[aã]o|time|cor favorita|comida favorita|m[uú]sica favorita)\s+(?:e|é|:)\s*(.{2,120})$', caseSensitive: false),
  RegExp(r'^(?:eu\s+)?(estudo\s+.{2,120})$', caseSensitive: false),
  RegExp(r'^(?:eu\s+)?(tenho\s+(?:um|uma)\s+(?:filho|filha|cachorro|gato|carro|moto|casa|apartamento|empresa|projeto)\b.{0,100})$', caseSensitive: false),
];

String _limparMemoriaSugestoes(Object? txt) {
  var s = (txt ?? '').toString();
  s = s.replaceAll(RegExp(r'[<>]'), ' ');
  s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
  s = s.replaceAll(RegExp(r'[.!?;:]+$'), '');
  if (s.length > textoMaxMemoriaSugestoes) s = s.substring(0, textoMaxMemoriaSugestoes);
  return s;
}

String _normalizarMemoriaSugestoes(Object? txt) {
  var s = (txt ?? '').toString();
  // NFD
  const acentos = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
  const sem = 'aaaaaeeeeiiiiooooouuuucn';
  final buf = StringBuffer();
  for (final ch in s.split('')) {
    final i = acentos.indexOf(ch);
    buf.write(i >= 0 ? sem[i] : ch);
  }
  s = buf.toString().toLowerCase();
  s = s.replaceAll(RegExp(r'[^a-z0-9 ]+'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  return s;
}

// ignore: unused_element
Map<String, String> _adaptarMemoriaSugestoes(Object? base) {
  // retorna chaves ler/gravar via closure; mas para simplicidade usamos Map de funções
  return <String, String>{};
}

// Adaptador funcional
typedef _LerFn = String Function(String k);
typedef _GravarFn = bool Function(String k, String v);

class _AdaptadorMemoriaSugestoes {
  final _LerFn ler;
  final _GravarFn gravar;
  _AdaptadorMemoriaSugestoes(this.ler, this.gravar);
}

_AdaptadorMemoriaSugestoes _adaptarMs(Object? base) {
  if (base is Map && base['ler'] is Function && base['gravar'] is Function) {
    return _AdaptadorMemoriaSugestoes(base['ler'] as _LerFn, base['gravar'] as _GravarFn);
  }
  // base com getItem/setItem
  try {
    final getItem = (base as dynamic).getItem;
    final setItem = (base as dynamic).setItem;
    if (getItem is Function && setItem is Function) {
      return _AdaptadorMemoriaSugestoes(
        (k) { try { return (getItem(k) ?? '').toString(); } catch (_) { return ''; } },
        (k, v) { try { setItem(k, v); return true; } catch (_) { return false; } },
      );
    }
  } catch (_) {}
  try {
    final get = (base as dynamic).get;
    final set = (base as dynamic).set;
    if (get is Function && set is Function) {
      return _AdaptadorMemoriaSugestoes(
        (k) { try { return (get(k, '') ?? '').toString(); } catch (_) { return ''; } },
        (k, v) { try { set(k, v); return true; } catch (_) { return false; } },
      );
    }
  } catch (_) {}
  final mem = <String, String>{};
  return _AdaptadorMemoriaSugestoes(
    (k) => mem[k] ?? '',
    (k, v) { mem[k] = v; return true; },
  );
}

List<String> extrairMemoriaSugestoes(Object? texto) {
  if ((texto ?? '').toString().contains('?')) return <String>[];
  var t = _limparMemoriaSugestoes(texto);
  t = t.replaceFirst(RegExp(r'^(?:jarvis|jarves|jervis|jarbis|jarvi)\b[\s,]*', caseSensitive: false), '').trim();
  if (t.length < 6) return <String>[];
  if (_sensivelMemoriaSugestoes.hasMatch(t)) return <String>[];
  for (final re in _padroesMemoriaSugestoes) {
    final m = re.firstMatch(t);
    if (m == null) continue;
    String fato;
    if (m.groupCount >= 2 && m.group(1) != null && m.group(2) != null) {
      fato = '${m.group(1)} é ${m.group(2)}';
    } else {
      fato = m.group(1) ?? '';
    }
    fato = _limparMemoriaSugestoes(fato);
    if (fato.length < 4 || _sensivelMemoriaSugestoes.hasMatch(fato)) return <String>[];
    return <String>[fato];
  }
  return <String>[];
}

class _EstadoMs {
  List<Map<String, Object?>> pendentes;
  List<String> recusadas;
  _EstadoMs(this.pendentes, this.recusadas);
}

class SugestoesMemoria {
  final _AdaptadorMemoriaSugestoes _arm;
  final int maximo;
  final int Function() _relogio;
  List<Map<String, Object?>> pendentes;
  List<String> recusadas;

  SugestoesMemoria({Object? armazenamento, int? maximo, int Function()? agora}) :
      _arm = _adaptarMs(armazenamento),
      maximo = (maximo == null) ? maximoMemoriaSugestoes : (maximo < 1 ? 1 : (maximo > 20 ? 20 : maximo)),
      _relogio = agora ?? (() => DateTime.now().millisecondsSinceEpoch),
      pendentes = <Map<String, Object?>>[],
      recusadas = <String>[] {
    final e = _carregarMs(_arm);
    pendentes = e.pendentes;
    recusadas = e.recusadas;
  }

  static _EstadoMs _carregarMs(_AdaptadorMemoriaSugestoes arm) {
    try {
      final bruto = arm.ler(chaveMemoriaSugestoes);
      if (bruto.isEmpty) return _EstadoMs(<Map<String, Object?>>[], <String>[]);
      final j = _jsonDecodeMs(bruto);
      if (j is List) return _EstadoMs(List<Map<String, Object?>>.from(j.map((e) => Map<String, Object?>.from(e as Map))), <String>[]);
      if (j is Map) {
        final p = j['pendentes'];
        final r = j['recusadas'];
        return _EstadoMs(
          p is List ? List<Map<String, Object?>>.from(p.map((e) => Map<String, Object?>.from(e as Map))) : <Map<String, Object?>>[],
          r is List ? List<String>.from(r.map((e) => e.toString())) : <String>[],
        );
      }
    } catch (_) {}
    return _EstadoMs(<Map<String, Object?>>[], <String>[]);
  }

  void _gravar() {
    pendentes = pendentes.length > maximo ? pendentes.sublist(pendentes.length - maximo) : pendentes;
    if (recusadas.length > maxRecusadasMemoriaSugestoes) {
      recusadas = recusadas.sublist(recusadas.length - maxRecusadasMemoriaSugestoes);
    }
    try {
      _arm.gravar(chaveMemoriaSugestoes, _jsonEncodeMs(<String, Object?>{'pendentes': pendentes, 'recusadas': recusadas}));
    } catch (_) {}
  }

  Map<String, Object?> sugerir(Object? texto) {
    final fatos = extrairMemoriaSugestoes(texto);
    final adicionadas = <Map<String, Object?>>[];
    for (final fato in fatos) {
      final chave = _normalizarMemoriaSugestoes(fato);
      if (chave.isEmpty) continue;
      if (pendentes.any((s) => _normalizarMemoriaSugestoes(s['texto']) == chave)) continue;
      if (recusadas.contains(chave)) continue;
      final item = <String, Object?>{
        'id': 'sg${_relogio().toRadixString(36)}_${_randMs()}',
        'texto': fato,
        'origem': 'conversa',
        'em': _relogio(),
      };
      pendentes.add(item);
      adicionadas.add(Map<String, Object?>.from(item));
    }
    if (adicionadas.isNotEmpty) _gravar();
    return <String, Object?>{'ok': true, 'adicionadas': adicionadas};
  }

  List<Map<String, Object?>> listar() => pendentes.map((e) => Map<String, Object?>.from(e)).toList();

  Map<String, Object?>? obter(Object? id) {
    for (final s in pendentes) {
      if (s['id'] == id) return Map<String, Object?>.from(s);
    }
    return null;
  }

  Map<String, Object?> aceitar(Object? id) {
    final i = pendentes.indexWhere((s) => s['id'] == id);
    if (i < 0) return <String, Object?>{'ok': false, 'erro': 'Sugestão não encontrada.'};
    final item = pendentes.removeAt(i);
    _gravar();
    return <String, Object?>{'ok': true, 'item': Map<String, Object?>.from(item)};
  }

  Map<String, Object?> recusar(Object? id) {
    final i = pendentes.indexWhere((s) => s['id'] == id);
    if (i < 0) return <String, Object?>{'ok': false, 'erro': 'Sugestão não encontrada.'};
    final item = pendentes.removeAt(i);
    final chave = _normalizarMemoriaSugestoes(item['texto']);
    if (chave.isNotEmpty && !recusadas.contains(chave)) recusadas.add(chave);
    _gravar();
    return <String, Object?>{'ok': true, 'item': Map<String, Object?>.from(item)};
  }

  void limpar() {
    pendentes = <Map<String, Object?>>[];
    recusadas = <String>[];
    _gravar();
  }

  int tamanho() => pendentes.length;
}

String _randMs() => (DateTime.now().microsecondsSinceEpoch % 100000).toRadixString(36);

// JSON helpers mínimos
String _jsonEncodeMs(Object? v) {
  if (v == null) return 'null';
  if (v is bool) return v ? 'true' : 'false';
  if (v is num) return v.toString();
  if (v is String) return '"${v.replaceAll(r'\', r'\\').replaceAll('"', r'\"')}"';
  if (v is List) return '[${v.map(_jsonEncodeMs).join(',')}]';
  if (v is Map) {
    final keys = v.keys.map((e) => e.toString()).toList()..sort();
    return '{${keys.map((k) => '"$k":${_jsonEncodeMs(v[k])}').join(',')}}';
  }
  return '"${v.toString()}"';
}

Object? _jsonDecodeMs(String s) {
  try {
    final t = s.trim();
    if (t.startsWith('[') && t.endsWith(']')) {
      return <Object?>[];
    }
    if (t.startsWith('{') && t.endsWith('}')) {
      final inner = t.substring(1, t.length - 1);
      final result = <String, Object?>{};
      final parts = _splitTopMs(inner);
      for (final part in parts) {
        final idx = part.indexOf(':');
        if (idx <= 0) continue;
        final key = part.substring(0, idx).trim().replaceAll('"', '');
        final valStr = part.substring(idx + 1).trim();
        result[key] = _parseMs(valStr);
      }
      return result;
    }
  } catch (_) {}
  return null;
}

List<String> _splitTopMs(String s) {
  final parts = <String>[];
  var depth = 0;
  var buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    final ch = s[i];
    if (ch == '{' || ch == '[') { depth++; buf.write(ch); }
    else if (ch == '}' || ch == ']') { depth--; buf.write(ch); }
    else if (ch == ',' && depth == 0) { parts.add(buf.toString()); buf = StringBuffer(); }
    else { buf.write(ch); }
  }
  if (buf.toString().trim().isNotEmpty) parts.add(buf.toString());
  return parts;
}

Object? _parseMs(String s) {
  final t = s.trim();
  if (t == 'null') return null;
  if (t == 'true') return true;
  if (t == 'false') return false;
  if (t.startsWith('"') && t.endsWith('"')) return t.substring(1, t.length - 1);
  if (t.startsWith('[')) return <Object?>[];
  if (t.startsWith('{')) return <String, Object?>{};
  final n = num.tryParse(t);
  if (n != null) return n;
  return t;
}

// Factory
SugestoesMemoria criarSugestoesMemoria({Object? armazenamento, int? maximo, int Function()? agora}) {
  return SugestoesMemoria(armazenamento: armazenamento, maximo: maximo, agora: agora);
}

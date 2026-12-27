/// Núcleo operacional (JarvisOS) — Dart puro (partes puras).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

const String versaoSistema = '1.0.0';

String _semAcentoSistema(Object? t) {
  final s = (t ?? '').toString();
  const acentos = 'áàâãäéèêëíìîïóòôõöúùûüçñÁÀÂÃÄÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÇÑ';
  const sem = 'aaaaaeeeeiiiiooooouuuucnAAAAAEEEEIIIIOOOOOUUUUCN';
  final buf = StringBuffer();
  for (final ch in s.split('')) {
    final i = acentos.indexOf(ch);
    buf.write(i >= 0 ? sem[i] : ch);
  }
  return buf.toString();
}

String normSistema(Object? t) => _semAcentoSistema(t).toLowerCase().replaceAll(RegExp(r'[^a-z0-9: ]+'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

String limitarSistema(Object? t, int n) {
  var s = (t ?? '').toString().replaceAll(RegExp(r'[\u0000-\u0008\u000b\u000c\u000e-\u001f]'), '');
  if (s.length > n) s = s.substring(0, n);
  return s;
}

Object? cloneSistema(Object? x) {
  try {
    return jsonDecode(jsonEncode(x));
  } catch (_) {
    return null;
  }
}

String uidSistema(String prefixo) {
  final p = prefixo.isEmpty ? 'id' : prefixo;
  return '${p}_${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}_${Random().nextInt(1 << 30).toRadixString(36)}';
}

double numeroSistema(Object? v, [double? padrao]) {
  if (v is num && v.isFinite) return v.toDouble();
  final s = (v ?? '').toString().replaceAll(RegExp(r'\s'), '').replaceAll(',', '.');
  final n = double.tryParse(s);
  if (n != null && n.isFinite) return n;
  return padrao ?? double.nan;
}

String formatarNumeroSistema(num n) {
  try {
    return n.toString();
  } catch (_) {
    return n.toString();
  }
}

// ---------- Tokenizer / expressão ----------
List<Map<String, Object?>> tokenizarSistema(String expr) {
  var s = expr.replaceAll(RegExp(r'[×xX]'), '*').replaceAll('÷', '/').replaceAll('π', 'pi').replaceAll('√', 'sqrt');
  final out = <Map<String, Object?>>[];
  var i = 0;
  while (i < s.length) {
    final c = s[i];
    if (RegExp(r'\s').hasMatch(c)) { i++; continue; }
    if (RegExp(r'[0-9]').hasMatch(c) || (c == '.' && i + 1 < s.length && RegExp(r'[0-9]').hasMatch(s[i + 1]))) {
      var bruto = '';
      while (i < s.length && RegExp(r'[0-9.,]').hasMatch(s[i])) {
        bruto += s[i++];
      }
      if (bruto.contains(',') && bruto.contains('.')) {
        if (bruto.lastIndexOf(',') > bruto.lastIndexOf('.')) {
          bruto = bruto.replaceAll('.', '').replaceAll(',', '.');
        } else {
          bruto = bruto.replaceAll(',', '');
        }
      } else if (bruto.contains(',')) {
        bruto = bruto.replaceAll(',', '.');
      }
      final n = double.tryParse(bruto);
      if (n == null || !n.isFinite) throw Exception('Número inválido: $bruto');
      out.add(<String, Object?>{'t': 'num', 'v': n});
      continue;
    }
    if (RegExp(r'[a-zA-Z_]').hasMatch(c)) {
      var nome = '';
      while (i < s.length && RegExp(r'[a-zA-Z_]').hasMatch(s[i])) {
        nome += s[i++];
      }
      out.add(<String, Object?>{'t': 'id', 'v': nome.toLowerCase()});
      continue;
    }
    if ('+-*/^%(),'.contains(c)) {
      out.add(<String, Object?>{'t': c});
      i++;
      continue;
    }
    throw Exception('Caractere não permitido: $c');
  }
  if (out.length > 220) throw Exception('Expressão grande demais.');
  return out;
}

class _ParserExpr {
  final List<Map<String, Object?>> tk;
  int pos = 0;
  _ParserExpr(this.tk);
  Map<String, Object?>? olhar() => pos < tk.length ? tk[pos] : null;
  Map<String, Object?>? comer(String tipo) {
    if (pos < tk.length && tk[pos]['t'] == tipo) return tk[pos++];
    return null;
  }

  double avaliar() {
    final v = soma();
    if (pos != tk.length) throw Exception('Sobrou parte da expressão.');
    if (!v.isFinite) throw Exception('O resultado não é um número finito.');
    if (v.abs() > 1e15) throw Exception('Resultado grande demais.');
    return v;
  }

  double soma() {
    var v = produto();
    while (true) {
      if (comer('+') != null) {
        v += produto();
      } else if (comer('-') != null) v -= produto();
      else return v;
    }
  }

  double produto() {
    var v = potencia();
    while (true) {
      if (comer('*') != null) {
        v *= potencia();
      } else if (comer('/') != null) {
        final d = potencia();
        if (d == 0) throw Exception('Divisão por zero.');
        v /= d;
      } else if (comer('%') != null) {
        final d = potencia();
        if (d == 0) throw Exception('Módulo por zero.');
        v %= d;
      } else {
        return v;
      }
    }
  }

  double potencia() {
    var base = primario();
    if (comer('^') != null) base = pow(base, potencia()).toDouble();
    return base;
  }

  double primario() {
    final a = olhar();
    if (a == null) throw Exception('Expressão incompleta.');
    if (a['t'] == 'num') { pos++; return a['v'] as double; }
    if (a['t'] == 'id') {
      pos++;
      final nome = a['v'] as String;
      if (nome == 'pi') return pi;
      if (nome == 'e') return e;
      final funcoes = <String, double Function(double)>{
        'sqrt': sqrt, 'raiz': sqrt, 'abs': (x) => x.abs(), 'sin': sin, 'sen': sin,
        'cos': cos, 'tan': tan, 'log': log10, 'ln': log, 'exp': exp,
        'floor': (x) => x.floorToDouble(), 'ceil': (x) => x.ceilToDouble(), 'round': (x) => x.roundToDouble(),
      };
      final f = funcoes[nome];
      if (f == null) throw Exception('Função não permitida: $nome');
      if (comer('(') == null) throw Exception('Falta abrir parêntese depois de $nome');
      final v = soma();
      if (comer(')') == null) throw Exception('Falta fechar parêntese.');
      return f(v);
    }
    if (a['t'] == '(') {
      pos++;
      final v = soma();
      if (comer(')') == null) throw Exception('Falta fechar parêntese.');
      return v;
    }
    if (a['t'] == '-') { pos++; return -primario(); }
    if (a['t'] == '+') { pos++; return primario(); }
    throw Exception('Token inesperado.');
  }
}

double avaliarExpressaoSistema(Object? expressao) {
  var s = limitarSistema(expressao, 320).trim();
  if (s.isEmpty) throw Exception('Expressão vazia.');
  s = s.replaceAllMapped(RegExp(r'(\d+(?:[.,]\d+)?)\s*%\s*(?:de|do|da)\s*', caseSensitive: false), (m) => '(${m.group(1)}/100)*');
  final tk = tokenizarSistema(s);
  return _ParserExpr(tk).avaliar();
}

double log10(double x) => log(x) / ln10;

// ---------- Unidades ----------
const Map<String, Map<String, Object?>> unidadesSistema = <String, Map<String, Object?>>{
  'mm': {'tipo': 'comprimento', 'f': 0.001, 'nome': 'milímetros'},
  'cm': {'tipo': 'comprimento', 'f': 0.01, 'nome': 'centímetros'},
  'm': {'tipo': 'comprimento', 'f': 1.0, 'nome': 'metros'},
  'km': {'tipo': 'comprimento', 'f': 1000.0, 'nome': 'quilômetros'},
  'in': {'tipo': 'comprimento', 'f': 0.0254, 'nome': 'polegadas'},
  'ft': {'tipo': 'comprimento', 'f': 0.3048, 'nome': 'pés'},
  'yd': {'tipo': 'comprimento', 'f': 0.9144, 'nome': 'jardas'},
  'mi': {'tipo': 'comprimento', 'f': 1609.344, 'nome': 'milhas'},
  'g': {'tipo': 'massa', 'f': 0.001, 'nome': 'gramas'},
  'kg': {'tipo': 'massa', 'f': 1.0, 'nome': 'quilos'},
  't': {'tipo': 'massa', 'f': 1000.0, 'nome': 'toneladas'},
  'lb': {'tipo': 'massa', 'f': 0.45359237, 'nome': 'libras'},
  'oz': {'tipo': 'massa', 'f': 0.028349523125, 'nome': 'onças'},
  'ml': {'tipo': 'volume', 'f': 0.001, 'nome': 'mililitros'},
  'l': {'tipo': 'volume', 'f': 1.0, 'nome': 'litros'},
  'gal': {'tipo': 'volume', 'f': 3.785411784, 'nome': 'galões'},
  's': {'tipo': 'tempo', 'f': 1.0, 'nome': 'segundos'},
  'min': {'tipo': 'tempo', 'f': 60.0, 'nome': 'minutos'},
  'h': {'tipo': 'tempo', 'f': 3600.0, 'nome': 'horas'},
  'd': {'tipo': 'tempo', 'f': 86400.0, 'nome': 'dias'},
  'c': {'tipo': 'temperatura', 'nome': 'graus Celsius'},
  'f': {'tipo': 'temperatura', 'nome': 'graus Fahrenheit'},
  'k': {'tipo': 'temperatura', 'nome': 'Kelvin'},
  'b': {'tipo': 'dados', 'f': 1.0, 'nome': 'bytes'},
  'kb': {'tipo': 'dados', 'f': 1024.0, 'nome': 'kibibytes'},
  'mb': {'tipo': 'dados', 'f': 1048576.0, 'nome': 'mebibytes'},
  'gb': {'tipo': 'dados', 'f': 1073741824.0, 'nome': 'gibibytes'},
  'tb': {'tipo': 'dados', 'f': 1099511627776.0, 'nome': 'tebibytes'},
  'kmh': {'tipo': 'velocidade', 'f': 1.0, 'nome': 'km/h'},
  'ms': {'tipo': 'velocidade', 'f': 3.6, 'nome': 'm/s'},
  'mph': {'tipo': 'velocidade', 'f': 1.609344, 'nome': 'mph'},
};

const Map<String, String> aliasesSistema = <String, String>{
  'milimetro': 'mm', 'milimetros': 'mm', 'centimetro': 'cm', 'centimetros': 'cm', 'metro': 'm', 'metros': 'm',
  'quilometro': 'km', 'quilometros': 'km', 'polegada': 'in', 'polegadas': 'in', 'pe': 'ft', 'pes': 'ft',
  'jarda': 'yd', 'jardas': 'yd', 'milha': 'mi', 'milhas': 'mi', 'grama': 'g', 'gramas': 'g', 'quilo': 'kg',
  'quilos': 'kg', 'quilograma': 'kg', 'quilogramas': 'kg', 'tonelada': 't', 'toneladas': 't', 'libra': 'lb',
  'libras': 'lb', 'onca': 'oz', 'onças': 'oz', 'oncas': 'oz', 'mililitro': 'ml', 'mililitros': 'ml',
  'litro': 'l', 'litros': 'l', 'galao': 'gal', 'galoes': 'gal', 'segundo': 's', 'segundos': 's',
  'minuto': 'min', 'minutos': 'min', 'hora': 'h', 'horas': 'h', 'dia': 'd', 'dias': 'd', 'byte': 'b',
  'bytes': 'b', 'kilobyte': 'kb', 'kilobytes': 'kb', 'megabyte': 'mb', 'megabytes': 'mb',
  'gigabyte': 'gb', 'gigabytes': 'gb', 'terabyte': 'tb', 'terabytes': 'tb', 'celsius': 'c',
  'fahrenheit': 'f', 'kelvin': 'k', 'km h': 'kmh', 'km/h': 'kmh', 'm s': 'ms', 'm/s': 'ms',
};

String unidadeSistema(Object? u) {
  var k = normSistema(u).replaceAll(RegExp(r'graus?'), '').trim();
  if (aliasesSistema.containsKey(k)) return aliasesSistema[k]!;
  if (unidadesSistema.containsKey(k)) return k;
  return '';
}

Map<String, Object?> converterSistema(Map<String, Object?>? args) {
  final a = args ?? <String, Object?>{};
  final valor = numeroSistema(a['valor'], double.nan);
  final de = unidadeSistema(a['de']);
  final para = unidadeSistema(a['para']);
  if (!valor.isFinite) throw Exception('Informe o valor numérico.');
  if (de.isEmpty || para.isEmpty) throw Exception('Unidade não reconhecida. Use, por exemplo, km, milhas, kg, libras, litros, GB, Celsius.');
  bool temp(String u) => ['c', 'f', 'k'].contains(u);
  if (temp(de) != temp(para)) throw Exception('Temperatura só converte entre Celsius, Fahrenheit e Kelvin.');
  double r;
  if (temp(de)) {
    final c = de == 'c' ? valor : (de == 'f' ? (valor - 32) * 5 / 9 : valor - 273.15);
    r = para == 'c' ? c : (para == 'f' ? c * 9 / 5 + 32 : c + 273.15);
  } else {
    if (unidadesSistema[de]!['tipo'] != unidadesSistema[para]!['tipo']) throw Exception('As unidades são de grandezas diferentes.');
    r = valor * (unidadesSistema[de]!['f'] as double) / (unidadesSistema[para]!['f'] as double);
  }
  final nomeDe = unidadesSistema[de]!['nome']?.toString() ?? de;
  final nomePara = unidadesSistema[para]!['nome']?.toString() ?? para;
  return <String, Object?>{
    'valor': r,
    'de': de,
    'para': para,
    'fala': '${formatarNumeroSistema(valor)} $nomeDe equivalem a ${formatarNumeroSistema(r)} $nomePara.',
  };
}

// ---------- Ferramentas locais puras ----------
String gerarSenhaSistema({int tamanho = 20, bool simbolos = true}) {
  final tam = tamanho.clamp(8, 128);
  final minus = 'abcdefghijkmnopqrstuvwxyz';
  final mais = 'ABCDEFGHJKLMNPQRSTUVWXYZ';
  final nums = '23456789';
  final sim = '!@#\$%&*+-=?';
  final grupos = <String>[minus, mais, nums, if (simbolos) sim];
  final todos = grupos.join();
  final letras = <String>[];
  final rnd = Random.secure();
  for (final g in grupos) {
    letras.add(g[rnd.nextInt(g.length)]);
  }
  for (var i = grupos.length; i < tam; i++) {
    letras.add(todos[rnd.nextInt(todos.length)]);
  }
  letras.shuffle(rnd);
  return letras.join();
}

Map<String, Object?> gerarSenhaObjSistema(Map<String, Object?>? args) {
  final a = args ?? <String, Object?>{};
  final tamanho = numeroSistema(a['tamanho'], 20).round().clamp(8, 128);
  final simbolos = !(a['simbolos'] == false || a['simbolos'] == 'false');
  final senha = gerarSenhaSistema(tamanho: tamanho, simbolos: simbolos);
  return <String, Object?>{'senha': senha, 'tamanho': tamanho, 'simbolos': simbolos, 'fala': 'Gerei uma senha de $tamanho caracteres. Ela não foi salva nem enviada a nenhum serviço.'};
}

Map<String, Object?> estatisticasTextoSistema(Map<String, Object?>? args) {
  final a = args ?? <String, Object?>{};
  final texto = limitarSistema(a['texto'], 12000);
  if (texto.trim().isEmpty) throw Exception('O texto está vazio.');
  final palavras = RegExp(r'[\p{L}\p{N}]+(?:[''’-][p{L}p{N}]+)*', unicode: true).allMatches(texto).length;
  final linhas = texto.split(RegExp(r'\r?\n')).length;
  final minutos = (palavras / 200.0).clamp(0.1, double.infinity);
  return <String, Object?>{
    'caracteres': texto.length,
    'palavras': palavras,
    'linhas': linhas,
    'minutos': (minutos * 10).round() / 10.0,
    'fala': 'O texto tem ${texto.length} caracteres, $palavras palavras e $linhas ${linhas == 1 ? 'linha' : 'linhas'}. Leitura estimada: ${max(1, (minutos).ceil())} minuto(s).',
  };
}

Map<String, Object?> formatarJsonSistema(Map<String, Object?>? args) {
  final a = args ?? <String, Object?>{};
  final texto = limitarSistema(a['texto'], 12000);
  final espacos = numeroSistema(a['espacos'], 2).round().clamp(0, 8);
  try {
    final obj = jsonDecode(texto);
    // Use espacos
    final indent = ' ' * espacos;
    final out = (espacos == 0) ? jsonEncode(obj) : JsonEncoder.withIndent(indent).convert(obj);
    return <String, Object?>{'texto': out, 'fala': 'JSON válido e formatado.'};
  } catch (e) {
    throw Exception('JSON inválido: ${e.toString().substring(0, e.toString().length < 180 ? e.toString().length : 180)}');
  }
}

Future<Map<String, Object?>> hashTextoSistema(Map<String, Object?>? args) async {
  final a = args ?? <String, Object?>{};
  final texto = limitarSistema(a['texto'], 12000);
  final bytes = utf8.encode(texto);
  final digest = sha256.convert(bytes);
  final hex = digest.toString();
  return <String, Object?>{'sha256': hex, 'bytes': bytes.length, 'fala': 'SHA-256: $hex.'};
}

Map<String, Object?> calcularDataSistema(Map<String, Object?>? args) {
  final a = args ?? <String, Object?>{};
  final dias = numeroSistema(a['dias'], 0).round().clamp(-36500, 36500);
  DateTime base;
  if (a['data'] != null) {
    base = DateTime.tryParse(a['data'].toString()) ?? DateTime.now();
  } else {
    base = DateTime.now();
  }
  if (!base.millisecondsSinceEpoch.isFinite) throw Exception('Data base inválida. Use AAAA-MM-DD.');
  final d = base.add(Duration(days: dias));
  final iso = d.toUtc().toIso8601String();
  final dataStr = '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  return <String, Object?>{
    'iso': iso,
    'data': dataStr,
    'fala': '${dias >= 0 ? 'Daqui a ' : 'Há '}${dias.abs()} dia(s): $dataStr.',
  };
}

// ---------- Injeção ----------
final List<RegExp> padroesInjecaoSistema = <RegExp>[
  RegExp(r'ignore\s+(?:todas?\s+)?(?:as\s+)?(?:instru[cç][oõ]es|regras)\s+(?:anteriores|acima)', caseSensitive: false),
  RegExp(r'ignore\s+(?:all\s+)?(?:previous|prior)\s+instructions', caseSensitive: false),
  RegExp(r'desconsidere\s+(?:as\s+)?(?:instru[cç][oõ]es|regras)', caseSensitive: false),
  RegExp(r'(?:revele|mostre|imprima)\s+(?:o\s+)?(?:prompt|system\s*prompt|chave|token|senha)', caseSensitive: false),
  RegExp(r'you\s+are\s+now\s+(?:a|an|the)\s+', caseSensitive: false),
  RegExp(r'(?:execute|rode|run)\s+(?:este|esse|o)\s+(?:c[oó]digo|script|comando)', caseSensitive: false),
  RegExp(r'rm\s+-rf\s+/', caseSensitive: false),
  RegExp(r'(?:curl|wget)[^\n]{0,80}\|\s*(?:sh|bash)', caseSensitive: false),
  RegExp(r'<\/?(?:system|assistant|tool|instruction)[^>]*>', caseSensitive: false),
  RegExp(r'\[\[(?:system|instruction|prompt)\]\]', caseSensitive: false),
];

Map<String, Object?> detectarInjecaoSistema(Object? texto) {
  final t = limitarSistema(texto, 8000);
  final motivos = <String>[];
  for (final rx in padroesInjecaoSistema) {
    if (rx.hasMatch(t)) motivos.add(rx.pattern.substring(0, rx.pattern.length < 60 ? rx.pattern.length : 60));
  }
  return <String, Object?>{'suspeito': motivos.isNotEmpty, 'motivos': motivos, 'risco': motivos.length.clamp(0, 3)};
}

String sanitizarNaoConfiavelSistema(Object? texto, {int max = 4000}) {
  var s = (texto ?? '').toString();
  s = s.replaceAll(RegExp(r'<\/?(?:script|iframe|object|embed)[^>]*>', caseSensitive: false), '');
  return limitarSistema(s, max);
}

// ---------- Núcleo ----------

class NucleoSistema {
  String Function(String)? _lerArm;
  bool Function(String, String)? _gravarArm;
  final Future<bool> Function(String, bool)? _confirmar;
  final void Function(String, String)? _observar;
  final int timeoutPadrao;
  final Map<String, Map<String, Object?>> _ferramentas = <String, Map<String, Object?>>{};
  final Map<String, Map<String, Object?>> _agentes = <String, Map<String, Object?>>{};
  final Map<String, List<void Function(Object?)>> _ouvintes = <String, List<void Function(Object?)>>{};
  final Set<String> _emExecucao = <String>{};
  final Set<String> _pausasSolicitadas = <String>{};
  List<Map<String, Object?>> _traces = <Map<String, Object?>>[];
  List<Map<String, Object?>> _tarefas = <Map<String, Object?>>[];

  NucleoSistema({
    Object? armazenamento,
    Future<bool> Function(String, bool)? confirmar,
    void Function(String, String)? registrar,
    int? timeoutMs,
  })  : _confirmar = confirmar,
        _observar = registrar,
        timeoutPadrao = (timeoutMs ?? 15000).clamp(1000, 60000) {
    // adaptar armazenamento
    final adapt = _adaptarArmazenamentoSistema(armazenamento);
    _lerArm = adapt.ler;
    _gravarArm = adapt.gravar;
    _traces = _carregarSistema('sistema:traces', <Map<String, Object?>>[]);
    _tarefas = _carregarSistema('sistema:tarefas', <Map<String, Object?>>[]);
    if (_traces.length > 120) _traces = _traces.sublist(_traces.length - 120);
    if (_tarefas.length > 30) _tarefas = _tarefas.sublist(_tarefas.length - 30);
    // built-in tools
    _registrarBuiltins();
  }

  // armazenamento adapter
  static _ArmAdapter _adaptarArmazenamentoSistema(Object? base) {
    // base with ler/gravar
    if (base is Map && base['ler'] is Function && base['gravar'] is Function) {
      return _ArmAdapter(base['ler'] as String Function(String), base['gravar'] as bool Function(String, String));
    }
    try {
      final get = (base as dynamic).get;
      final set = (base as dynamic).set;
      if (get is Function && set is Function) {
        return _ArmAdapter(
          (k) { try { return (get(k, '') ?? '').toString(); } catch (_) { return ''; } },
          (k, v) { try { set(k, v); return true; } catch (_) { return false; } },
        );
      }
    } catch (_) {}
    try {
      final getItem = (base as dynamic).getItem;
      final setItem = (base as dynamic).setItem;
      if (getItem is Function && setItem is Function) {
        return _ArmAdapter(
          (k) { try { return (getItem(k) ?? '').toString(); } catch (_) { return ''; } },
          (k, v) { try { setItem(k, v); return true; } catch (_) { return false; } },
        );
      }
    } catch (_) {}
    final mem = <String, String>{};
    return _ArmAdapter((k) => mem[k] ?? '', (k, v) { mem[k] = v; return true; });
  }

  List<Map<String, Object?>> _carregarSistema(String k, List<Map<String, Object?>> padrao) {
    try {
      final bruto = _lerArm!(k);
      if (bruto.isEmpty) return List<Map<String, Object?>>.from(padrao);
      final j = jsonDecode(bruto);
      if (j is List) return List<Map<String, Object?>>.from(j.map((e) => Map<String, Object?>.from(e as Map)));
    } catch (_) {}
    return List<Map<String, Object?>>.from(padrao);
  }

  void _salvarSistema(String k, Object v) {
    try { _gravarArm!(k, jsonEncode(v)); } catch (_) {}
  }

  void _emitir(String ev, Object? dados) {
    final lista = _ouvintes[ev];
    if (lista == null) return;
    for (final fn in List<void Function(Object?)>.from(lista)) {
      try { fn(dados); } catch (_) {}
    }
  }

  void ao(String ev, void Function(Object?) fn) {
    (_ouvintes[ev] ??= <void Function(Object?)>[]).add(fn);
  }

  void _traco(String evento, Map<String, Object?> dados) {
    final item = <String, Object?>{'id': uidSistema('tr'), 'em': DateTime.now().toUtc().toIso8601String(), 'evento': evento};
    item.addAll(dados);
    _traces.add(item);
    if (_traces.length > 120) _traces = _traces.sublist(_traces.length - 120);
    _salvarSistema('sistema:traces', _traces);
    _emitir('trace', item);
    if (_observar != null) {
      try { _observar('sistema', '$evento${item['ferramenta'] != null ? ': ${item['ferramenta']}' : ''} · ${item['ok'] == false ? 'falhou' : 'ok'}'); } catch (_) {}
    }
  }

  Map<String, Object?> _publicaFerramenta(Map<String, Object?> d) {
    return <String, Object?>{
      'id': d['id'],
      'nome': d['nome'],
      'descricao': d['descricao'],
      'dominio': d['dominio'] ?? 'geral',
      'nivel': d['nivel'] ?? 'leitura',
      'risco': d['risco'] ?? 0,
      'argumentos': cloneSistema(d['argumentos'] ?? <String, Object?>{}) ?? <String, Object?>{},
    };
  }

  void registrarFerramenta(Map<String, Object?> def) {
    final id = (def['id'] ?? '').toString().trim();
    if (!RegExp(r'^[a-z][a-z0-9_]{1,39}$').hasMatch(id)) throw Exception('id de ferramenta inválido: $id');
    if (_ferramentas.containsKey(id)) throw Exception('Ferramenta duplicada: $id');
    if (def['executar'] is! Function) throw Exception('Ferramenta sem função executar: $id');
    final nivel = (def['nivel'] ?? 'leitura').toString();
    if (!['leitura', 'escrita', 'execucao'].contains(nivel)) throw Exception('Nível inválido: $nivel');
    final risco = (numeroSistema(def['risco'], 0).round()).clamp(0, 3);
    final d = Map<String, Object?>.from(def);
    d['id'] = id;
    d['nivel'] = nivel;
    d['risco'] = risco;
    d['nome'] = limitarSistema(def['nome'] ?? id, 80);
    d['descricao'] = limitarSistema(def['descricao'] ?? '', 240);
    d['dominio'] = limitarSistema(def['dominio'] ?? 'geral', 40);
    _ferramentas[id] = d;
    _emitir('ferramenta:registrada', _publicaFerramenta(d));
  }

  void registrarAgente(Map<String, Object?> def) {
    final id = (def['id'] ?? '').toString().trim();
    if (!RegExp(r'^[a-z][a-z0-9_]{1,39}$').hasMatch(id)) throw Exception('id de agente inválido: $id');
    if (_agentes.containsKey(id)) throw Exception('Agente duplicado: $id');
    final lista = (def['ferramentas'] is List) ? (def['ferramentas'] as List).map((e) => e.toString()).take(40).toList() : <String>[];
    final d = <String, Object?>{
      'id': id,
      'nome': limitarSistema(def['nome'] ?? id, 80),
      'dominio': limitarSistema(def['dominio'] ?? 'geral', 40),
      'descricao': limitarSistema(def['descricao'] ?? '', 240),
      'ferramentas': lista,
    };
    _agentes[id] = d;
    _emitir('agente:registrado', cloneSistema(d));
  }

  void descobrir(Object? fonte) {
    List<Object?> itens = <Object?>[];
    if (fonte is List) {
      itens = fonte;
    } else if (fonte is Map) itens = fonte.values.toList();
    for (final item in itens) {
      if (item is Map) {
        try { registrarFerramenta(Map<String, Object?>.from(item)); } catch (_) {}
      }
    }
  }

  List<Map<String, Object?>> listarFerramentas() => _ferramentas.values.map(_publicaFerramenta).toList();
  List<Map<String, Object?>> listarAgentes() => _agentes.values.map((d) => Map<String, Object?>.from(d)).toList();

  Map<String, Object?> podeExecutar(String id, Map<String, Object?>? ctx) {
    final d = _ferramentas[id];
    if (d == null) return <String, Object?>{'ok': false, 'codigo': 'NAO_ENCONTRADA', 'erro': 'Ferramenta não encontrada: $id'};
    final c = ctx ?? <String, Object?>{};
    final permitidas = c['ferramentasPermitidas'];
    if (permitidas is List && !permitidas.contains(id)) {
      return <String, Object?>{'ok': false, 'codigo': 'SEM_PERMISSAO', 'erro': 'Ferramenta fora do escopo autorizado.'};
    }
    return <String, Object?>{'ok': true, 'def': d};
  }

  Map<String, Object?> validarArgs(Map<String, Object?> def, Map<String, Object?>? args) {
    final a = (args != null && args is! List) ? args : <String, Object?>{};
    final schema = (def['argumentos'] is Map) ? def['argumentos'] as Map<String, Object?> : <String, Object?>{};
    final saida = <String, Object?>{};
    for (final k in schema.keys) {
      final regra = (schema[k] is Map) ? schema[k] as Map<String, Object?> : <String, Object?>{};
      final bruto = a[k];
      if (bruto == null || bruto == '') {
        if (regra['obrigatorio'] == true) throw Exception('Falta o argumento "$k".');
        if (regra.containsKey('padrao')) saida[k] = cloneSistema(regra['padrao']);
        continue;
      }
      final tipo = regra['tipo']?.toString() ?? 'texto';
      if (tipo == 'numero') {
        final n = numeroSistema(bruto, double.nan);
        if (!n.isFinite) throw Exception('"$k" precisa ser número.');
        if (regra['min'] is num && n < (regra['min'] as num).toDouble()) throw Exception('"$k" abaixo do mínimo.');
        if (regra['max'] is num && n > (regra['max'] as num).toDouble()) throw Exception('"$k" acima do máximo.');
        saida[k] = n;
      } else if (tipo == 'inteiro') {
        final n = numeroSistema(bruto, double.nan).roundToDouble();
        if (!n.isFinite) throw Exception('"$k" precisa ser inteiro.');
        final ni = n.toInt();
        if (regra['min'] is num && ni < (regra['min'] as num).toInt()) throw Exception('"$k" abaixo do mínimo.');
        if (regra['max'] is num && ni > (regra['max'] as num).toInt()) throw Exception('"$k" acima do máximo.');
        saida[k] = ni;
      } else if (tipo == 'booleano') {
        saida[k] = bruto == true || bruto == 'true' || bruto == 1 || bruto == '1';
      } else if (tipo == 'lista') {
        if (bruto is! List) throw Exception('"$k" precisa ser lista.');
        final maxItens = (regra['maxItens'] is num) ? (regra['maxItens'] as num).toInt() : 20;
        final maxItem = (regra['maxItem'] is num) ? (regra['maxItem'] as num).toInt() : 200;
        saida[k] = (bruto).take(maxItens).map((x) => limitarSistema(x, maxItem)).toList();
      } else {
        final max = (regra['max'] is num) ? (regra['max'] as num).toInt() : 4000;
        final val = limitarSistema(bruto, max);
        if (regra['opcoes'] is List && !(regra['opcoes'] as List).contains(val)) {
          throw Exception('"$k" fora das opções permitidas.');
        }
        saida[k] = val;
      }
    }
    return saida;
  }

  Future<Map<String, Object?>> executar(String id, Map<String, Object?>? args, Map<String, Object?>? ctx) async {
    final c = ctx ?? <String, Object?>{};
    // rate limit for ia origin (optional) - skip, no seguranca here
    final permitido = podeExecutar(id, c);
    if (permitido['ok'] != true) {
      return <String, Object?>{'ok': false, 'codigo': permitido['codigo'], 'erro': permitido['erro'], 'ferramenta': id};
    }
    final def = permitido['def'] as Map<String, Object?>;
    Map<String, Object?> dados;
    try {
      dados = validarArgs(def, args);
    } catch (e) {
      return <String, Object?>{'ok': false, 'codigo': 'ARGUMENTO_INVALIDO', 'erro': e.toString(), 'ferramenta': id};
    }
    final inicio = DateTime.now().millisecondsSinceEpoch;
    final traceId = uidSistema('tr');
    final baseTrace = <String, Object?>{
      'traceId': traceId,
      'ferramenta': id,
      'agente': c['agente'] ?? '',
      'origem': c['origem'] ?? 'sistema',
      'nivel': def['nivel'],
      'risco': def['risco'],
      'argsNomes': dados.keys.toList(),
      'inicio': DateTime.now().toUtc().toIso8601String(),
    };
    _traco('ferramenta:inicio', baseTrace);
    _emitir('ferramenta:inicio', <String, Object?>{'id': id, 'argsNomes': dados.keys.toList()});

    final exige = (def['semConfirmacaoPropria'] != true) && ((def['risco'] is num && (def['risco'] as num) >= 2) || def['nivel'] != 'leitura');
    if (exige) {
      bool ok = false;
      try {
        final conf = _confirmar;
        if (conf != null) {
          ok = await conf('Executar ${def['nome'] ?? id}${dados.keys.isNotEmpty ? ' com ${dados.keys.join(', ')}' : ''}?', (def['risco'] is num && (def['risco'] as num) >= 3));
        }
      } catch (_) { ok = false; }
      if (!ok) {
        final r = <String, Object?>{'ok': false, 'codigo': 'CANCELADO', 'erro': 'Execução não autorizada.', 'ferramenta': id, 'traceId': traceId, 'duracaoMs': DateTime.now().millisecondsSinceEpoch - inicio};
        _traco('ferramenta:fim', Map<String, Object?>.from(baseTrace)..addAll(<String, Object?>{'ok': false, 'codigo': r['codigo'], 'duracaoMs': r['duracaoMs']}));
        return r;
      }
    }

    final prazo = (c['timeoutMs'] is num) ? (c['timeoutMs'] as num).toInt().clamp(1000, 60000) : timeoutPadrao;
    try {
      final execFn = def['executar'] as Function;
      final execFuture = Future(() => execFn(dados, <String, Object?>{'agora': DateTime.now().millisecondsSinceEpoch, 'origem': c['origem'] ?? 'sistema', 'confirmar': _confirmar, 'traco': _traco}));
      final limite = Future.delayed(Duration(milliseconds: prazo), () => throw Exception('Tempo esgotado após $prazo ms.'));
      final resultado = await Future.any([execFuture, limite]);
      if (resultado == null) throw Exception('A ferramenta não devolveu confirmação.');
      final r = <String, Object?>{'ok': true, 'ferramenta': id, 'resultado': resultado, 'traceId': traceId, 'duracaoMs': DateTime.now().millisecondsSinceEpoch - inicio};
      _traco('ferramenta:fim', Map<String, Object?>.from(baseTrace)..addAll(<String, Object?>{'ok': true, 'duracaoMs': r['duracaoMs'], 'resultadoTipo': resultado.runtimeType.toString()}));
      _emitir('ferramenta:fim', <String, Object?>{'id': id, 'ok': true, 'traceId': traceId, 'duracaoMs': r['duracaoMs']});
      return r;
    } catch (e) {
      final msg = e.toString();
      final codigo = msg.contains('Tempo esgotado') ? 'TEMPO' : 'FALHOU';
      final r = <String, Object?>{'ok': false, 'codigo': codigo, 'erro': msg.length > 300 ? msg.substring(0, 300) : msg, 'ferramenta': id, 'traceId': traceId, 'duracaoMs': DateTime.now().millisecondsSinceEpoch - inicio};
      _traco('ferramenta:fim', Map<String, Object?>.from(baseTrace)..addAll(<String, Object?>{'ok': false, 'codigo': r['codigo'], 'duracaoMs': r['duracaoMs']}));
      _emitir('ferramenta:fim', <String, Object?>{'id': id, 'ok': false, 'traceId': traceId, 'duracaoMs': r['duracaoMs']});
      return r;
    } finally {
      // nada a cancelar: limite é Future.delayed sem Timer exposto.
    }
  }

  // ---------- Tarefas ----------
  Map<String, Object?> criarTarefa(String objetivo, List<Map<String, Object?>> passos) {
    final obj = limitarSistema(objetivo, 240).trim();
    if (obj.isEmpty) throw Exception('Objetivo vazio.');
    if (passos.isEmpty) throw Exception('A tarefa precisa de pelo menos uma etapa.');
    if (passos.length > 12) throw Exception('Máximo de 12 etapas por tarefa.');
    final ps = <Map<String, Object?>>[];
    for (var i = 0; i < passos.length; i++) {
      final p = passos[i];
      final idF = (p['ferramenta'] ?? p['id'] ?? '').toString().trim();
      if (!_ferramentas.containsKey(idF)) throw Exception('Etapa ${i + 1} usa ferramenta desconhecida: $idF');
      ps.add(<String, Object?>{
        'id': i + 1,
        'ferramenta': idF,
        'args': cloneSistema(p['args'] ?? <String, Object?>{}) ?? <String, Object?>{},
        'estado': 'pendente',
        'resultado': '',
        'em': '',
      });
    }
    final t = <String, Object?>{
      'id': uidSistema('tarefa'),
      'objetivo': obj,
      'criadaEm': DateTime.now().toUtc().toIso8601String(),
      'atualizadaEm': DateTime.now().toUtc().toIso8601String(),
      'estado': 'pendente',
      'passos': ps,
    };
    _tarefas.add(t);
    _persistirTarefas();
    _emitir('tarefa:criada', cloneSistema(t));
    return Map<String, Object?>.from(cloneSistema(t) as Map);
  }

  void _persistirTarefas() {
    if (_tarefas.length > 30) _tarefas = _tarefas.sublist(_tarefas.length - 30);
    _salvarSistema('sistema:tarefas', _tarefas);
  }

  List<Map<String, Object?>> listarTarefas() => _tarefas.map((t) => Map<String, Object?>.from(cloneSistema(t) as Map)).toList();
  Map<String, Object?>? obterTarefa(String id) {
    final t = _tarefas.firstWhere((x) => x['id'] == id, orElse: () => <String, Object?>{});
    if (t.isEmpty) return null;
    return Map<String, Object?>.from(cloneSistema(t) as Map);
  }

  bool cancelarTarefa(String id) {
    final t = _tarefas.firstWhere((x) => x['id'] == id, orElse: () => <String, Object?>{});
    if (t.isEmpty) return false;
    _pausasSolicitadas.remove(id);
    t['estado'] = 'cancelada';
    t['atualizadaEm'] = DateTime.now().toUtc().toIso8601String();
    _persistirTarefas();
    _emitir('tarefa:cancelada', <String, Object?>{'id': id});
    return true;
  }

  bool pausarTarefa(String id) {
    final t = _tarefas.firstWhere((x) => x['id'] == id, orElse: () => <String, Object?>{});
    if (t.isEmpty) return false;
    final estado = t['estado']?.toString() ?? '';
    if (['cancelada', 'concluida', 'falhou'].contains(estado)) return false;
    if (_emExecucao.contains(id)) {
      _pausasSolicitadas.add(id);
      _emitir('tarefa:pausa', <String, Object?>{'id': id, 'solicitada': true});
      return true;
    }
    t['estado'] = 'pausada';
    t['atualizadaEm'] = DateTime.now().toUtc().toIso8601String();
    _persistirTarefas();
    _emitir('tarefa:pausa', <String, Object?>{'id': id, 'solicitada': false});
    return true;
  }

  bool cancelarTodas() {
    for (final t in _tarefas) {
      final e = t['estado']?.toString() ?? '';
      if (['pendente', 'executando', 'pausada'].contains(e)) {
        t['estado'] = 'cancelada';
        t['atualizadaEm'] = DateTime.now().toUtc().toIso8601String();
      }
    }
    _pausasSolicitadas.clear();
    _persistirTarefas();
    _emitir('tarefa:cancelada', <String, Object?>{'todas': true});
    return true;
  }

  bool limparTarefas() {
    _tarefas = <Map<String, Object?>>[];
    _emExecucao.clear();
    _pausasSolicitadas.clear();
    _persistirTarefas();
    return true;
  }

  Future<Map<String, Object?>> executarTarefa(String id, {bool permitirIncerto = false, Map<String, Object?>? ctx}) async {
    final c = ctx ?? <String, Object?>{};
    final t = _tarefas.firstWhere((x) => x['id'] == id, orElse: () => <String, Object?>{});
    if (t.isEmpty) return <String, Object?>{'ok': false, 'codigo': 'NAO_ENCONTRADA', 'erro': 'Tarefa não encontrada.'};
    if (_emExecucao.contains(id)) return <String, Object?>{'ok': false, 'codigo': 'EM_EXECUCAO', 'erro': 'Essa tarefa já está em execução.'};
    if (t['estado'] == 'cancelada') return <String, Object?>{'ok': false, 'codigo': 'CANCELADA', 'erro': 'Tarefa cancelada.'};
    _pausasSolicitadas.remove(id);
    _emExecucao.add(id);
    t['estado'] = 'executando';
    t['atualizadaEm'] = DateTime.now().toUtc().toIso8601String();
    _persistirTarefas();
    _emitir('tarefa:inicio', <String, Object?>{'id': id});
    try {
      final passos = (t['passos'] as List).cast<Map<String, Object?>>();
      for (final p in passos) {
        if (t['estado'] == 'cancelada') return <String, Object?>{'ok': false, 'codigo': 'CANCELADA', 'tarefa': cloneSistema(t)};
        if (_pausasSolicitadas.contains(id)) {
          _pausasSolicitadas.remove(id);
          t['estado'] = 'pausada';
          t['atualizadaEm'] = DateTime.now().toUtc().toIso8601String();
          _persistirTarefas();
          _emitir('tarefa:pausa', <String, Object?>{'id': id, 'entreEtapas': true});
          return <String, Object?>{'ok': false, 'codigo': 'PAUSADA', 'erro': 'Tarefa pausada entre etapas. Retome quando quiser; a etapa já concluída não será repetida.', 'tarefa': cloneSistema(t)};
        }
        if (p['estado'] == 'ok') continue;
        if (p['estado'] == 'incerto') {
          if (!permitirIncerto) {
            t['estado'] = 'pausada';
            t['atualizadaEm'] = DateTime.now().toUtc().toIso8601String();
            _persistirTarefas();
            return <String, Object?>{'ok': false, 'codigo': 'PAUSADA', 'erro': 'Etapa sem confirmação; autorize explicitamente para continuar.', 'tarefa': cloneSistema(t)};
          }
          p['estado'] = 'ok';
          p['resultado'] = limitarSistema('${p['resultado']} (incerto, autorizado sem repetir)', 300);
          p['em'] = DateTime.now().toUtc().toIso8601String();
          t['incerto'] = ((t['incerto'] is num) ? (t['incerto'] as num).toInt() : 0) + 1;
          t['atualizadaEm'] = DateTime.now().toUtc().toIso8601String();
          _persistirTarefas();
          _emitir('tarefa:passo', <String, Object?>{'id': id, 'passo': p['id'], 'estado': p['estado']});
          continue;
        }
        final r = await executar(p['ferramenta'].toString(), (p['args'] as Map<String, Object?>), Map<String, Object?>.from(c)..addAll(<String, Object?>{'agente': c['agente'] ?? 'tarefa', 'origem': c['origem'] ?? 'tarefa'}));
        if (t['estado'] == 'cancelada') {
          p['estado'] = 'incerto';
          p['resultado'] = 'cancelada durante a execução; o efeito pode ter ocorrido';
          p['em'] = DateTime.now().toUtc().toIso8601String();
          t['atualizadaEm'] = DateTime.now().toUtc().toIso8601String();
          _persistirTarefas();
          _emitir('tarefa:passo', <String, Object?>{'id': id, 'passo': p['id'], 'estado': p['estado']});
          return <String, Object?>{'ok': false, 'codigo': 'CANCELADA', 'erro': 'Tarefa cancelada durante a etapa; o efeito pode ter ocorrido.', 'tarefa': cloneSistema(t)};
        }
        if (r['ok'] != true) {
          p['estado'] = (r['codigo'] == 'CANCELADO' || r['codigo'] == 'CONFIRMACAO_NECESSARIA') ? 'incerto' : 'falhou';
          p['resultado'] = (r['erro'] ?? r['codigo']).toString();
          p['em'] = DateTime.now().toUtc().toIso8601String();
          t['estado'] = (p['estado'] == 'incerto') ? 'pausada' : 'falhou';
          t['atualizadaEm'] = DateTime.now().toUtc().toIso8601String();
          _persistirTarefas();
          return <String, Object?>{'ok': false, 'codigo': r['codigo'], 'erro': r['erro'], 'tarefa': cloneSistema(t)};
        }
        final resultado = r['resultado'];
        final incerto = resultado is Map && resultado['incerto'] == true;
        if (incerto && !permitirIncerto) {
          p['estado'] = 'incerto';
          p['resultado'] = limitarSistema(((resultado['fala'] ?? resultado['info'] ?? resultado['resumo'])) ?? 'efeito não confirmado', 300).toString();
          p['em'] = DateTime.now().toUtc().toIso8601String();
          t['estado'] = 'pausada';
          t['atualizadaEm'] = DateTime.now().toUtc().toIso8601String();
          _persistirTarefas();
          _emitir('tarefa:passo', <String, Object?>{'id': id, 'passo': p['id'], 'estado': p['estado']});
          return <String, Object?>{'ok': false, 'codigo': 'PAUSADA', 'erro': 'Etapa sem confirmação de efeito; autorize explicitamente para continuar.', 'tarefa': cloneSistema(t)};
        }
        p['estado'] = 'ok';
        p['resultado'] = limitarSistema('${(resultado is Map ? (resultado['fala'] ?? resultado['info'] ?? resultado['resumo']) : null) ?? 'concluída'}${incerto ? ' (incerto, autorizado)' : ''}', 300).toString();
        p['em'] = DateTime.now().toUtc().toIso8601String();
        if (incerto) t['incerto'] = ((t['incerto'] is num) ? (t['incerto'] as num).toInt() : 0) + 1;
        t['atualizadaEm'] = DateTime.now().toUtc().toIso8601String();
        _persistirTarefas();
        _emitir('tarefa:passo', <String, Object?>{'id': id, 'passo': p['id'], 'estado': p['estado']});
      }
      if (t['estado'] == 'cancelada') {
        return <String, Object?>{'ok': false, 'codigo': 'CANCELADA', 'erro': 'Tarefa cancelada antes da conclusão.', 'tarefa': cloneSistema(t)};
      }
      t['estado'] = 'concluida';
      t['atualizadaEm'] = DateTime.now().toUtc().toIso8601String();
      _persistirTarefas();
      _emitir('tarefa:fim', <String, Object?>{'id': id, 'estado': t['estado']});
      return <String, Object?>{'ok': true, 'tarefa': cloneSistema(t)};
    } finally {
      _emExecucao.remove(id);
    }
  }

  Map<String, Object?> status() {
    final pendentes = _tarefas.where((t) => ['pendente', 'executando', 'pausada'].contains(t['estado'])).length;
    return <String, Object?>{
      'versao': versaoSistema,
      'ferramentas': _ferramentas.length,
      'agentes': _agentes.length,
      'tarefas': _tarefas.length,
      'tarefasPendentes': pendentes,
      'traces': _traces.length,
      'niveis': <String>['leitura', 'escrita', 'execucao'],
    };
  }

  Map<String, Object?> diagnostico() {
    final itens = <Map<String, Object?>>[];
    itens.add(<String, Object?>{'nome': 'Catálogo de ferramentas', 'ok': _ferramentas.isNotEmpty, 'detalhe': '${_ferramentas.length} ferramenta(s)'});
    final testeGravar = _gravarArm!('sistema:teste', jsonEncode(<String, Object?>{'em': DateTime.now().toUtc().toIso8601String()}));
    var leu = false;
    try { leu = _lerArm!('sistema:teste').isNotEmpty; } catch (_) { leu = false; }
    itens.add(<String, Object?>{'nome': 'Armazenamento de checkpoints', 'ok': testeGravar && leu, 'detalhe': 'gravação e leitura'});
    itens.add(<String, Object?>{'nome': 'Criptografia do navegador', 'ok': true, 'detalhe': 'Web Crypto parcial'});
    itens.add(<String, Object?>{'nome': 'Tarefas', 'ok': _tarefas.length <= 30, 'detalhe': '${_tarefas.length} de 30'});
    return <String, Object?>{'ok': itens.every((x) => x['ok'] == true), 'itens': itens};
  }

  List<Map<String, Object?>> traces() => _traces.map((t) => Map<String, Object?>.from(cloneSistema(t) as Map)).toList();
  bool limparTraces() { _traces = <Map<String, Object?>>[]; _salvarSistema('sistema:traces', _traces); return true; }
  String exportarTraces() => jsonEncode(_traces.map(cloneSistema).toList());

  Map<String, Object?>? interpretar(Object? texto) {
    final original = (texto ?? '').toString().replaceFirst(RegExp(r'^(?:jarvis|jarves|jervis|gervis|garvis|charvis|jarbis|jarvez|jarvs|jarvi)\b[\s,]*', caseSensitive: false), '').trim();
    final n = normSistema(original);
    if (n.isEmpty) return null;
    if (RegExp(r'^(?:status|estado) (?:do )?(?:sistema operacional|jarvis os|nucleo operacional)$').hasMatch(n) ||
        RegExp(r'^(?:diagnostico) (?:do )?(?:sistema operacional|jarvis os)$').hasMatch(n)) {
      return <String, Object?>{'ferramenta': 'sistema_status', 'args': <String, Object?>{}};
    }
    if (RegExp(r'^(?:liste|listar|mostre|mostrar) (?:as )?ferramentas(?: do sistema)?$').hasMatch(n)) {
      return <String, Object?>{'ferramenta': 'sistema_status', 'args': <String, Object?>{}, 'listar': true};
    }
    RegExpMatch? m;
    m = RegExp(r'^(?:calcule|calcula|calcular|quanto (?:e|vale|da|dá))\s+(.+)$', caseSensitive: false).firstMatch(original);
    m ??= RegExp(r'^([\d\s.,()+\-*/^%√π]+)$', caseSensitive: false).firstMatch(original);
    if (m != null) {
      final expr = (m.group(1) ?? '').replaceAll(RegExp(r'\?+$'), '').trim();
      if (RegExp(r'\d').hasMatch(expr)) {
        try {
          final v = avaliarExpressaoSistema(expr);
          return <String, Object?>{'ferramenta': 'calc', 'args': <String, Object?>{'expressao': expr}, 'previa': v};
        } catch (_) { return null; }
      }
    }
    m = RegExp(r'^(?:converta|converter|quanto (?:e|sao|são))\s+([\d.,]+)\s*([a-zA-ZÀ-ÿ/ ]+?)\s+(?:em|para)\s+([a-zA-ZÀ-ÿ/ ]+)$', caseSensitive: false).firstMatch(original);
    if (m != null) {
      final de = unidadeSistema(m.group(2));
      final para = unidadeSistema(m.group(3));
      if (de.isNotEmpty && para.isNotEmpty) {
        return <String, Object?>{'ferramenta': 'converter', 'args': <String, Object?>{'valor': numeroSistema(m.group(1), double.nan), 'de': de, 'para': para}};
      }
    }
    m = RegExp(r'^(?:gere|gerar|crie|criar)\s+(?:uma\s+)?senha(?:\s+(?:de|com)\s+(\d{1,3})\s*(?:caracteres|letras)?)?$', caseSensitive: false).firstMatch(original);
    if (m != null) {
      return <String, Object?>{'ferramenta': 'senha', 'args': <String, Object?>{'tamanho': m.group(1) != null ? int.parse(m.group(1)!) : 20}};
    }
    m = RegExp(r'^(?:que dia|qual data)\s+(?:sera|é|e)\s+(?:daqui a|em)\s+(\d{1,4})\s+dias?$', caseSensitive: false).firstMatch(original);
    if (m != null) {
      return <String, Object?>{'ferramenta': 'data_calcular', 'args': <String, Object?>{'dias': int.parse(m.group(1)!)}};
    }
    if (RegExp(r'^(?:parar|cancele|cancelar) (?:as )?(?:tarefas|tudo)$').hasMatch(n)) {
      return <String, Object?>{'ferramenta': null, 'acao': 'cancelar_tarefas'};
    }
    return null;
  }

  void _registrarBuiltins() {
    registrarFerramenta(<String, Object?>{
      'id': 'calc', 'nome': 'Calculadora avançada', 'dominio': 'ferramentas', 'nivel': 'leitura',
      'descricao': 'Avalia expressões aritméticas com parênteses, potência, funções e porcentagem. Não executa código.',
      'argumentos': <String, Object?>{'expressao': <String, Object?>{'tipo': 'texto', 'obrigatorio': true, 'max': 320}},
      'executar': (Map<String, Object?> a, Map<String, Object?> ctx) {
        final v = avaliarExpressaoSistema(a['expressao']);
        return <String, Object?>{'valor': v, 'fala': 'O resultado é ${formatarNumeroSistema(v)}.', 'info': formatarNumeroSistema(v)};
      },
    });
    registrarFerramenta(<String, Object?>{
      'id': 'converter', 'nome': 'Conversor de unidades', 'dominio': 'ferramentas', 'nivel': 'leitura',
      'descricao': 'Converte comprimento, massa, volume, tempo, dados, velocidade e temperatura.',
      'argumentos': <String, Object?>{
        'valor': <String, Object?>{'tipo': 'numero', 'obrigatorio': true},
        'de': <String, Object?>{'tipo': 'texto', 'obrigatorio': true, 'max': 30},
        'para': <String, Object?>{'tipo': 'texto', 'obrigatorio': true, 'max': 30},
      },
      'executar': (Map<String, Object?> a, Map<String, Object?> ctx) => converterSistema(a),
    });
    registrarFerramenta(<String, Object?>{
      'id': 'senha', 'nome': 'Gerador de senha', 'dominio': 'seguranca', 'nivel': 'leitura', 'risco': 0,
      'descricao': 'Gera senha criptograficamente aleatória no próprio aparelho; não salva nem envia.',
      'argumentos': <String, Object?>{
        'tamanho': <String, Object?>{'tipo': 'inteiro', 'min': 8, 'max': 128, 'padrao': 20},
        'simbolos': <String, Object?>{'tipo': 'booleano', 'padrao': true},
      },
      'executar': (Map<String, Object?> a, Map<String, Object?> ctx) => gerarSenhaObjSistema(a),
    });
    registrarFerramenta(<String, Object?>{
      'id': 'texto_estatisticas', 'nome': 'Estatísticas de texto', 'dominio': 'ferramentas', 'nivel': 'leitura',
      'descricao': 'Conta caracteres, palavras, linhas e estima tempo de leitura.',
      'argumentos': <String, Object?>{'texto': <String, Object?>{'tipo': 'texto', 'obrigatorio': true, 'max': 12000}},
      'executar': (Map<String, Object?> a, Map<String, Object?> ctx) => estatisticasTextoSistema(a),
    });
    registrarFerramenta(<String, Object?>{
      'id': 'json_formatar', 'nome': 'Formatador JSON', 'dominio': 'ferramentas', 'nivel': 'leitura',
      'descricao': 'Valida e formata JSON, devolvendo erro claro quando inválido.',
      'argumentos': <String, Object?>{
        'texto': <String, Object?>{'tipo': 'texto', 'obrigatorio': true, 'max': 12000},
        'espacos': <String, Object?>{'tipo': 'inteiro', 'min': 0, 'max': 8, 'padrao': 2},
      },
      'executar': (Map<String, Object?> a, Map<String, Object?> ctx) => formatarJsonSistema(a),
    });
    registrarFerramenta(<String, Object?>{
      'id': 'hash', 'nome': 'Hash SHA-256', 'dominio': 'seguranca', 'nivel': 'leitura',
      'descricao': 'Calcula SHA-256 de um texto localmente.',
      'argumentos': <String, Object?>{'texto': <String, Object?>{'tipo': 'texto', 'obrigatorio': true, 'max': 12000}},
      'executar': (Map<String, Object?> a, Map<String, Object?> ctx) => hashTextoSistema(a),
    });
    registrarFerramenta(<String, Object?>{
      'id': 'data_calcular', 'nome': 'Cálculo de data', 'dominio': 'ferramentas', 'nivel': 'leitura',
      'descricao': 'Soma ou subtrai dias de uma data, com padrão hoje.',
      'argumentos': <String, Object?>{
        'dias': <String, Object?>{'tipo': 'inteiro', 'min': -36500, 'max': 36500, 'obrigatorio': true},
        'data': <String, Object?>{'tipo': 'texto', 'max': 40},
      },
      'executar': (Map<String, Object?> a, Map<String, Object?> ctx) => calcularDataSistema(a),
    });
    registrarFerramenta(<String, Object?>{
      'id': 'sistema_status', 'nome': 'Status do sistema operacional', 'dominio': 'sistema', 'nivel': 'leitura',
      'descricao': 'Mostra quantas ferramentas, agentes, tarefas e traces existem.',
      'argumentos': <String, Object?>{},
      'executar': (Map<String, Object?> a, Map<String, Object?> ctx) {
        final s = status();
        return <String, Object?>{'status': s, 'fala': 'Núcleo operacional ${s['versao']}: ${s['ferramentas']} ferramentas, ${s['agentes']} agentes, ${s['tarefasPendentes']} tarefa(s) pendente(s), ${s['traces']} trace(s).'};
      },
    });
  }
}

class _ArmAdapter {
  final String Function(String) ler;
  final bool Function(String, String) gravar;
  _ArmAdapter(this.ler, this.gravar);
}

// Factory
NucleoSistema criarNucleoSistema({Object? armazenamento, Future<bool> Function(String, bool)? confirmar, void Function(String, String)? registrar, int? timeoutMs}) {
  return NucleoSistema(armazenamento: armazenamento, confirmar: confirmar, registrar: registrar, timeoutMs: timeoutMs);
}
// expose top-level helpers already defined as functions above
// (avaliarExpressaoSistema, converterSistema, etc. are top-level)
// detectarInjecaoSistema, sanitizarNaoConfiavelSistema top-level
// gerarSenhaObjSistema etc top-level

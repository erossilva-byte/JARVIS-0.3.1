/// Utilidades — Dart puro.
library;

import 'dart:math' as math;

double? numeroUtilidades(Object? v) {
  if (v is num) return v.toDouble();
  final s = (v ?? '').toString().trim().replaceAll(RegExp(r'\s'), '');
  if (s.isEmpty) return double.nan;
  var t = s;
  // remove thousands dots before 3 digits
  t = t.replaceAll(RegExp(r'\.(?=\d{3}\b)'), '');
  t = t.replaceAll(',', '.');
  final n = double.tryParse(t);
  if (n == null || !n.isFinite) return double.nan;
  return n;
}

String formatarUtilidades(num? n, [int? casas]) {
  if (n == null || !n.isFinite) return '—';
  final c = casas ?? 2;
  final arred = (n * math.pow(10, c)).round() / math.pow(10, c);
  // Brazilian-ish formatting: use toString with fixed
  return arred.toStringAsFixed(c).replaceAll('.', ',');
}

// Calculator
const Map<String, String> _funcoesUtilidades = <String, String>{
  'raiz': 'sqrt', 'sqrt': 'sqrt', 'abs': 'abs', 'log': 'log10', 'log10': 'log10',
  'ln': 'ln', 'exp': 'exp', 'sen': 'sin', 'sin': 'sin', 'cos': 'cos', 'tan': 'tan',
  'asen': 'asin', 'acos': 'acos', 'atan': 'atan', 'piso': 'floor', 'floor': 'floor',
  'teto': 'ceil', 'ceil': 'ceil', 'arred': 'round', 'round': 'round', 'pot': 'pow',
};

double _aplicarFuncaoUtilidades(String nome, double a) {
  switch (nome) {
    case 'sqrt': return math.sqrt(a);
    case 'abs': return a.abs();
    case 'log10': return math.log(a) / math.ln10;
    case 'ln': return math.log(a);
    case 'exp': return math.exp(a);
    case 'sin': return math.sin(a);
    case 'cos': return math.cos(a);
    case 'tan': return math.tan(a);
    case 'asin': return math.asin(a);
    case 'acos': return math.acos(a);
    case 'atan': return math.atan(a);
    case 'floor': return a.floorToDouble();
    case 'ceil': return a.ceilToDouble();
    case 'round': return a.roundToDouble();
    default: return double.nan;
  }
}

List<Map<String, Object?>>? _tokenizarUtilidades(String expr) {
  final s = expr.toLowerCase().replaceAll(',', '.').replaceAll('×', '*').replaceAll('÷', '/').replaceAll('−', '-').replaceAll('^', '^');
  final tokens = <Map<String, Object?>>[];
  var i = 0;
  while (i < s.length) {
    final c = s[i];
    if (RegExp(r'\s').hasMatch(c)) { i++; continue; }
    if (RegExp(r'[0-9.]').hasMatch(c)) {
      var j = i;
      while (j < s.length && RegExp(r'[0-9.]').hasMatch(s[j])) {
        j++;
      }
      final bruto = s.substring(i, j);
      if (bruto.split('.').length - 1 > 1) return null;
      final n = double.tryParse(bruto);
      if (n == null) return null;
      tokens.add(<String, Object?>{'t': 'num', 'v': n});
      i = j;
      continue;
    }
    if (RegExp(r'[a-z]').hasMatch(c)) {
      var j = i;
      while (j < s.length && RegExp(r'[a-z0-9_]').hasMatch(s[j])) {
        j++;
      }
      tokens.add(<String, Object?>{'t': 'id', 'v': s.substring(i, j)});
      i = j;
      continue;
    }
    if ('+-*/%^!(),'.contains(c)) {
      tokens.add(<String, Object?>{'t': c});
      i++;
      continue;
    }
    return null;
  }
  return tokens;
}

double? avaliarUtilidades(Object? expr) {
  final tokens = _tokenizarUtilidades((expr ?? '').toString());
  if (tokens == null || tokens.isEmpty) return null;
  var pos = 0;
  bool ver(String t) {
    if (pos < tokens.length && tokens[pos]['t'] == t) { pos++; return true; }
    return false;
  }

  late double Function() expressao;
  late double Function() termo;
  late double Function() unario;
  late double Function() potencia;
  late double Function() posfixo;
  late double Function() primario;

  expressao = () {
    var v = termo();
    while (pos < tokens.length && (tokens[pos]['t'] == '+' || tokens[pos]['t'] == '-')) {
      final op = tokens[pos]['t'] as String;
      pos++;
      final r = termo();
      v = op == '+' ? v + r : v - r;
    }
    return v;
  };

  termo = () {
    var v = unario();
    while (pos < tokens.length && ['*', '/', '%'].contains(tokens[pos]['t'])) {
      final op = tokens[pos]['t'] as String;
      pos++;
      final r = unario();
      if ((op == '/' || op == '%') && r == 0) return double.nan;
      v = op == '*' ? v * r : op == '/' ? v / r : v % r;
    }
    return v;
  };

  unario = () {
    if (ver('-')) return -unario();
    if (ver('+')) return unario();
    return potencia();
  };

  potencia = () {
    final base = posfixo();
    if (ver('^')) return math.pow(base, unario()).toDouble();
    return base;
  };

  posfixo = () {
    var v = primario();
    while (ver('!')) {
      if (v != v.truncateToDouble() || v < 0 || v > 170) return double.nan;
      var r = 1.0;
      for (var k = 2; k <= v; k++) {
        r *= k;
      }
      v = r;
    }
    return v;
  };

  primario = () {
    if (ver('(')) {
      final v = expressao();
      if (!ver(')')) return double.nan;
      return v;
    }
    if (pos >= tokens.length) return double.nan;
    final tk = tokens[pos];
    if (tk['t'] == 'num') {
      pos++;
      return (tk['v'] as num).toDouble();
    }
    if (tk['t'] == 'id') {
      pos++;
      final nome = tk['v'] as String;
      const constantes = <String, double>{'pi': math.pi, 'e': math.e, 'tau': math.pi * 2};
      if (constantes.containsKey(nome)) return constantes[nome]!;
      if (_funcoesUtilidades.containsKey(nome)) {
        if (!ver('(')) return double.nan;
        final a = expressao();
        if (!ver(')')) return double.nan;
        final fn = _funcoesUtilidades[nome]!;
        if (fn == 'pow') return double.nan;
        return _aplicarFuncaoUtilidades(fn, a);
      }
      return double.nan;
    }
    return double.nan;
  };

  final r = expressao();
  if (pos != tokens.length) return null;
  if (!r.isFinite) return null;
  return (r * 1e10).round() / 1e10;
}

// Math
int? fatorialUtilidades(Object? n) {
  final nn = numeroUtilidades(n);
  if (nn == null || !nn.isFinite) return null;
  var x = nn.floor();
  if (x < 0 || x > 170) return null;
  var r = 1;
  for (var k = 2; k <= x; k++) {
    r *= k;
  }
  return r;
}

int? fibonacciUtilidades(Object? n) {
  final nn = numeroUtilidades(n);
  if (nn == null || !nn.isFinite) return null;
  var x = nn.floor();
  if (x < 0 || x > 78) return null;
  var a = 0, b = 1;
  for (var k = 0; k < x; k++) { final t = a + b; a = b; b = t; }
  return a;
}

List<int>? fatorarUtilidades(Object? n) {
  final nn = numeroUtilidades(n);
  if (nn == null || !nn.isFinite) return null;
  var x = nn.abs().floor();
  if (x < 2 || x > 1e12) return null;
  final fatores = <int>[];
  var resto = x;
  for (var p = 2; p * p <= resto; p++) {
    while (resto % p == 0) { fatores.add(p); resto ~/= p; }
  }
  if (resto > 1) fatores.add(resto);
  return fatores;
}

List<int>? primosUtilidades(Object? limite) {
  final nn = numeroUtilidades(limite);
  if (nn == null || !nn.isFinite) return null;
  final lim = nn.floor();
  if (lim < 2 || lim > 100000) return null;
  final crivo = List<bool>.filled(lim + 1, true);
  crivo[0] = crivo[1] = false;
  for (var p = 2; p * p <= lim; p++) {
    if (crivo[p]) {
      for (var m = p * p; m <= lim; m += p) {
        crivo[m] = false;
      }
    }
  }
  return [for (var i = 0; i <= lim; i++) if (crivo[i]) i];
}

int? mdcUtilidades(Object? a, Object? b) {
  final na = numeroUtilidades(a);
  final nb = numeroUtilidades(b);
  if (na == null || nb == null || !na.isFinite || !nb.isFinite) return null;
  var x = na.abs().floor();
  var y = nb.abs().floor();
  while (y != 0) { final t = y; y = x % y; x = t; }
  return x;
}

num? mmcUtilidades(Object? a, Object? b) {
  final d = mdcUtilidades(a, b);
  if (d == null || d == 0) return null;
  final na = numeroUtilidades(a)!.abs();
  final nb = numeroUtilidades(b)!.abs();
  return na * nb / d;
}

Map<String, Object?>? equacao2Utilidades(Object? a, Object? b, Object? c) {
  final na = numeroUtilidades(a);
  final nb = numeroUtilidades(b);
  final nc = numeroUtilidades(c);
  if (na == null || nb == null || nc == null || !na.isFinite || !nb.isFinite || !nc.isFinite) return null;
  if (na == 0) {
    if (nb == 0) return <String, Object?>{'tipo': 'sem-equacao', 'raizes': <double>[]};
    return <String, Object?>{'tipo': 'linear', 'raizes': <double>[-nc / nb], 'delta': null};
  }
  final delta = nb * nb - 4 * na * nc;
  if (delta < 0) {
    final re = -nb / (2 * na);
    final im = math.sqrt(-delta) / (2 * na);
    return <String, Object?>{
      'tipo': 'complexas',
      'delta': delta,
      'raizes': <double>[],
      'complexas': <String>['${formatarUtilidades(re, 2)} + ${formatarUtilidades(im, 2)}i', '${formatarUtilidades(re, 2)} - ${formatarUtilidades(im, 2)}i'],
    };
  }
  final r1 = (-nb + math.sqrt(delta)) / (2 * na);
  final r2 = (-nb - math.sqrt(delta)) / (2 * na);
  return <String, Object?>{
    'tipo': delta == 0 ? 'unica' : 'duas',
    'delta': delta,
    'raizes': delta == 0 ? <double>[r1] : <double>[r1, r2],
  };
}

Map<String, Object?>? estatisticaUtilidades(Object? lista) {
  List<double> vs;
  if (lista is List) {
    vs = lista.map(numeroUtilidades).whereType<double>().where((x) => x.isFinite).toList();
  } else {
    vs = (lista ?? '').toString().split(RegExp(r'[;,\s]+')).map(numeroUtilidades).whereType<double>().where((x) => x.isFinite).toList();
  }
  if (vs.isEmpty) return null;
  final soma = vs.reduce((a, b) => a + b);
  final media = soma / vs.length;
  final ord = List<double>.from(vs)..sort();
  final meio = (ord.length / 2).floor();
  final mediana = ord.length.isOdd ? ord[meio] : (ord[meio - 1] + ord[meio]) / 2;
  final variancia = vs.map((b) => (b - media) * (b - media)).reduce((a, b) => a + b) / vs.length;
  return <String, Object?>{
    'n': vs.length,
    'soma': soma,
    'media': media,
    'mediana': mediana,
    'min': ord.first,
    'max': ord.last,
    'desvio': math.sqrt(variancia),
  };
}

Map<String, Object?>? porcentagemUtilidades(Object? parte, Object? total) {
  final p = numeroUtilidades(parte);
  final t = numeroUtilidades(total);
  if (p == null || t == null || !p.isFinite || !t.isFinite || t == 0) return null;
  return <String, Object?>{'valor': p * t / 100, 'proporcao': p / t};
}

double? regraDeTresUtilidades(Object? a, Object? b, Object? c) {
  final na = numeroUtilidades(a);
  final nb = numeroUtilidades(b);
  final nc = numeroUtilidades(c);
  if (na == null || nb == null || nc == null || !na.isFinite || !nb.isFinite || !nc.isFinite || na == 0) return null;
  return nb * nc / na;
}

// Matriz
class MatrizUtilidades {
  static List<List<num>>? somar(Object? A, Object? B) {
    if (A is! List || B is! List) return null;
    final la = A.length, lb = B.length;
    if (la != lb) return null;
    for (var i = 0; i < la; i++) {
      if (A[i] is! List || B[i] is! List) return null;
      if ((A[i] as List).length != (B[i] as List).length) return null;
    }
    return List.generate(la, (i) => List.generate((A[i] as List).length, (j) => numeroUtilidades((A[i] as List)[j])! + numeroUtilidades((B[i] as List)[j])!));
  }

  static List<List<num>>? multiplicar(Object? A, Object? B) {
    if (A is! List || B is! List) return null;
    if (A.isEmpty || B.isEmpty) return null;
    if (A[0] is! List || (A[0] as List).isEmpty) return null;
    final colsA = (A[0] as List).length;
    if (B.length != colsA) return null;
    for (final row in A) {
      if (row is! List || row.length != colsA) return null;
    }
    for (final row in B) {
      if (row is! List) return null;
    }
    final colsB = (B[0] as List).length;
    return List.generate(A.length, (i) {
      return List.generate(colsB, (j) {
        var s = 0.0;
        for (var k = 0; k < colsA; k++) {
          s += numeroUtilidades((A[i] as List)[k])! * numeroUtilidades((B[k] as List)[j])!;
        }
        return s;
      });
    });
  }

  static num? determinante(Object? M) {
    if (M is! List) return null;
    final n = M.length;
    if (n == 0) return null;
    for (final row in M) {
      if (row is! List || row.length != n) return null;
    }
    if (n == 1) return numeroUtilidades((M[0] as List)[0]);
    if (n == 2) {
      final m = M.map((l) => (l as List).map(numeroUtilidades).toList()).toList();
      return m[0][0]! * m[1][1]! - m[0][1]! * m[1][0]!;
    }
    if (n == 3) {
      final m = M.map((l) => (l as List).map(numeroUtilidades).toList()).toList();
      return m[0][0]! * (m[1][1]! * m[2][2]! - m[1][2]! * m[2][1]!) -
          m[0][1]! * (m[1][0]! * m[2][2]! - m[1][2]! * m[2][0]!) +
          m[0][2]! * (m[1][0]! * m[2][1]! - m[1][1]! * m[2][0]!);
    }
    return null;
  }

  static List<List<int>> identidade(int n) {
    return List.generate(n, (i) => List.generate(n, (j) => i == j ? 1 : 0));
  }
}

// Bases
String? baseUtilidades(Object? valor, Object? de, Object? para) {
  const mapa = <String, int>{'bin': 2, 'oct': 8, 'dec': 10, 'hex': 16};
  final d = mapa[(de ?? '').toString().toLowerCase()];
  final p = mapa[(para ?? '').toString().toLowerCase()];
  if (d == null || p == null) return null;
  var s = (valor ?? '').toString().trim().replaceFirst(RegExp(r'^0[bxo]', caseSensitive: false), '').replaceAll(RegExp(r'\s'), '');
  if (s.isEmpty || !RegExp(r'^[0-9a-f]+$', caseSensitive: false).hasMatch(s)) return null;
  final n = int.tryParse(s, radix: d);
  if (n == null) return null;
  return n.toRadixString(p).toUpperCase();
}

// Conversão
Map<String, Object?>? converterUtilidades(Object? valor, Object? de, Object? para) {
  final v = numeroUtilidades(valor);
  if (v == null || !v.isFinite) return null;
  String a = _canonicoUtilidades(de);
  String b = _canonicoUtilidades(para);
  final tempRe = RegExp(r'^(c|f|k|celsius|fahrenheit|kelvin)$');
  if (tempRe.hasMatch(a) && tempRe.hasMatch(b)) {
    String norm(String x) => x[0] == 'c' ? 'c' : x[0] == 'f' ? 'f' : 'k';
    a = norm(a); b = norm(b);
    double c = a == 'c' ? v : a == 'f' ? (v - 32) * 5 / 9 : v - 273.15;
    final r = b == 'c' ? c : b == 'f' ? c * 9 / 5 + 32 : c + 273.15;
    return <String, Object?>{'valor': r, 'categoria': 'temperatura', 'de': a, 'para': b};
  }
  const categorias = <String, Map<String, Object?>>{
    'comprimento': {'base': 'm', 'unidades': {'mm': 0.001, 'cm': 0.01, 'm': 1, 'km': 1000, 'pol': 0.0254, 'pe': 0.3048, 'jarda': 0.9144, 'milha': 1609.344, 'milhanautica': 1852}},
    'massa': {'base': 'g', 'unidades': {'mg': 0.001, 'g': 1, 'kg': 1000, 't': 1e6, 'libra': 453.59237, 'onca': 28.349523125}},
    'volume': {'base': 'l', 'unidades': {'ml': 0.001, 'l': 1, 'm3': 1000, 'xicara': 0.24, 'colher': 0.015, 'galao': 3.785411784}},
    'velocidade': {'base': 'm/s', 'unidades': {'m/s': 1, 'km/h': 1 / 3.6, 'mph': 0.44704, 'no': 0.514444}},
    'tempo': {'base': 's', 'unidades': {'s': 1, 'seg': 1, 'min': 60, 'h': 3600, 'hora': 3600, 'dia': 86400, 'semana': 604800}},
    'dados': {'base': 'b', 'unidades': {'b': 1, 'kb': 1024, 'mb': 1048576, 'gb': 1073741824, 'tb': 1099511627776}},
    'area': {'base': 'm2', 'unidades': {'cm2': 1e-4, 'm2': 1, 'km2': 1e6, 'hectare': 1e4, 'alqueire': 24200}},
  };
  for (final def in categorias.values) {
    final units = def['unidades'] as Map<String, num>;
    if (units[a] != null && units[b] != null) {
      return <String, Object?>{'valor': v * units[a]! / units[b]!, 'categoria': categorias.keys.firstWhere((k) => categorias[k] == def), 'de': a, 'para': b};
    }
  }
  return null;
}

String _canonicoUtilidades(Object? u) {
  var k = (u ?? '').toString().toLowerCase().trim().replaceAll('°', '').replaceAll(RegExp(r'\s+'), ' ');
  k = k.replaceAll('²', '2');
  const alias = <String, String>{
    'milimetro': 'mm', 'centimetros': 'cm', 'centimetro': 'cm', 'metro': 'm', 'metros': 'm', 'quilometro': 'km', 'quilometros': 'km',
    'polegada': 'pol', 'polegadas': 'pol', 'pes': 'pe', 'jardas': 'jarda', 'milhas': 'milha', 'milhas nauticas': 'milhanautica',
    'grama': 'g', 'gramas': 'g', 'quilo': 'kg', 'quilos': 'kg', 'quilograma': 'kg', 'quilogramas': 'kg', 'tonelada': 't', 'toneladas': 't',
    'libras': 'libra', 'oncas': 'onca', 'litro': 'l', 'litros': 'l', 'mililitro': 'ml', 'mililitros': 'ml', 'xicaras': 'xicara',
    'colheres': 'colher', 'galoes': 'galao', 'hora': 'h', 'horas': 'h', 'minutos': 'min', 'segundos': 's',
    'dias': 'dia', 'semanas': 'semana', 'quilometrosporhora': 'km/h', 'metrosporsegundo': 'm/s', 'nos': 'no',
    'megabyte': 'mb', 'gigabytes': 'gb', 'metrosquadrados': 'm2', 'hectares': 'hectare',
  };
  if (alias.containsKey(k)) return alias[k]!;
  return k.replaceAll(RegExp(r'\s+'), '');
}

// Saúde
Map<String, Object?>? imcUtilidades(Object? pesoKg, Object? altura) {
  final p = numeroUtilidades(pesoKg);
  final hRaw = numeroUtilidades(altura);
  if (p == null || hRaw == null || !p.isFinite || !hRaw.isFinite || p <= 0 || hRaw <= 0) return null;
  var h = hRaw;
  if (h > 3) h = h / 100;
  final valor = p / (h * h);
  String classe;
  if (valor < 18.5) {
    classe = 'abaixo do peso';
  } else if (valor < 25) classe = 'peso normal';
  else if (valor < 30) classe = 'sobrepeso';
  else if (valor < 35) classe = 'obesidade grau I';
  else if (valor < 40) classe = 'obesidade grau II';
  else classe = 'obesidade grau III';
  return <String, Object?>{'valor': valor, 'classe': classe, 'pesoIdeal': <String, Object?>{'min': 18.5 * h * h, 'max': 24.9 * h * h}};
}

Map<String, Object?>? taxaMetabolicaUtilidades(Object? sexo, Object? pesoKg, Object? alturaCm, Object? idade) {
  final p = numeroUtilidades(pesoKg);
  final a = numeroUtilidades(alturaCm);
  final i = numeroUtilidades(idade);
  if (p == null || a == null || i == null || !p.isFinite || !a.isFinite || !i.isFinite || p <= 0 || a <= 0 || i <= 0) return null;
  final fem = (sexo ?? '').toString().toLowerCase().startsWith('f');
  final bmr = 10 * p + 6.25 * a - 5 * i + (fem ? -161 : 5);
  return <String, Object?>{
    'bmr': bmr,
    'fatores': <String, num>{'sedentario': 1.2, 'leve': 1.375, 'moderado': 1.55, 'intenso': 1.725, 'atleta': 1.9},
    'aguaMl': (p * 35).round(),
  };
}

Map<String, Object?>? caloriasUtilidades(Object? bmr, Object? fator) {
  final b = numeroUtilidades(bmr);
  final f = numeroUtilidades(fator);
  if (b == null || f == null || !b.isFinite || !f.isFinite || f <= 0) return null;
  return <String, Object?>{'manutencao': b * f, 'perder': b * f - 500, 'ganhar': b * f + 300};
}

// Finanças
Map<String, Object?>? jurosSimplesUtilidades(Object? capital, Object? taxaPercentual, Object? periodos) {
  final c = numeroUtilidades(capital);
  final t = numeroUtilidades(taxaPercentual);
  final n = numeroUtilidades(periodos);
  if (c == null || t == null || n == null || !c.isFinite || !t.isFinite || !n.isFinite) return null;
  final juros = c * (t / 100) * n;
  return <String, Object?>{'juros': juros, 'montante': c + juros};
}

Map<String, Object?>? jurosCompostosUtilidades(Object? capital, Object? taxaPercentual, Object? periodos) {
  final c = numeroUtilidades(capital);
  final t = numeroUtilidades(taxaPercentual);
  final n = numeroUtilidades(periodos);
  if (c == null || t == null || n == null || !c.isFinite || !t.isFinite || !n.isFinite) return null;
  final montante = c * math.pow(1 + t / 100, n);
  return <String, Object?>{'montante': montante, 'juros': montante - c};
}

Map<String, Object?>? parcelaPriceUtilidades(Object? capital, Object? taxaPercentual, Object? parcelas) {
  final c = numeroUtilidades(capital);
  final t = numeroUtilidades(taxaPercentual);
  final nRaw = numeroUtilidades(parcelas);
  if (c == null || t == null || nRaw == null || !c.isFinite || !t.isFinite || !nRaw.isFinite || c <= 0) return null;
  final tt = t / 100;
  final n = nRaw.floor();
  if (n <= 0) return null;
  final parcela = tt == 0 ? c / n : c * tt / (1 - math.pow(1 + tt, -n));
  return <String, Object?>{'parcela': parcela, 'total': parcela * n, 'juros': parcela * n - c};
}

Map<String, Object?>? roiUtilidades(Object? ganho, Object? custo) {
  final g = numeroUtilidades(ganho);
  final c = numeroUtilidades(custo);
  if (g == null || c == null || !g.isFinite || !c.isFinite || c == 0) return null;
  return <String, Object?>{'percentual': (g - c) / c * 100, 'lucro': g - c};
}

Map<String, Object?>? moedaUtilidades(Object? valor, Object? de, Object? para, Object? taxas) {
  final v = numeroUtilidades(valor);
  final a = (de ?? '').toString().toUpperCase();
  final b = (para ?? '').toString().toUpperCase();
  if (v == null || !v.isFinite || taxas is! Map) return null;
  final ta = taxas[a];
  final tb = taxas[b];
  if (ta == null || tb == null) return null;
  final nta = (ta is num) ? ta.toDouble() : double.tryParse('$ta');
  final ntb = (tb is num) ? tb.toDouble() : double.tryParse('$tb');
  if (nta == null || ntb == null) return null;
  return <String, Object?>{'valor': v * nta / ntb, 'taxa': nta / ntb, 'de': a, 'para': b};
}

// Aleatoriedade
final math.Random _rngUtilidades = math.Random();

int _inteiroUtilidades(int max) {
  if (max <= 0) return 0;
  return _rngUtilidades.nextInt(max);
}

int? numeroAleatorioUtilidades(Object? min, Object? max) {
  final a = numeroUtilidades(min);
  final b = numeroUtilidades(max);
  if (a == null || b == null || !a.isFinite || !b.isFinite) return null;
  var lo = a.ceil();
  var hi = b.floor();
  if (lo > hi) { final t = lo; lo = hi; hi = t; }
  return lo + _inteiroUtilidades(hi - lo + 1);
}

List<Object?> embaralharUtilidades(Object? lista) {
  List<Object?> a;
  if (lista is List) {
    a = List<Object?>.from(lista);
  } else {
    a = (lista ?? '').toString().split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
  }
  for (var i = a.length - 1; i > 0; i--) {
    final j = _inteiroUtilidades(i + 1);
    final t = a[i]; a[i] = a[j]; a[j] = t;
  }
  return a;
}

String? senhaUtilidades(Object? tamanho, [Object? opcoes]) {
  final n = (numeroUtilidades(tamanho)?.floor() ?? 16).clamp(4, 128);
  final o = (opcoes is Map) ? Map<String, Object?>.from(opcoes) : <String, Object?>{};
  final maiusculas = o['maiusculas'] != false;
  final minusculas = o['minusculas'] != false;
  final numeros = o['numeros'] != false;
  final simbolos = o['simbolos'] != false;
  final grupos = <String>[];
  if (minusculas) grupos.add('abcdefghijkmnopqrstuvwxyz');
  if (maiusculas) grupos.add('ABCDEFGHJKLMNPQRSTUVWXYZ');
  if (numeros) grupos.add('23456789');
  if (simbolos) grupos.add('!@#\$%&*?+-=_');
  if (grupos.isEmpty) return null;
  final todos = grupos.join('');
  final chars = <String>[for (final g in grupos) g[_inteiroUtilidades(g.length)]];
  while (chars.length < n) {
    chars.add(todos[_inteiroUtilidades(todos.length)]);
  }
  final embaralhado = embaralharUtilidades(chars);
  return embaralhado.join('');
}

Map<String, Object?> forcaSenhaUtilidades(Object? senha) {
  final s = (senha ?? '').toString();
  var pontos = 0;
  if (s.length >= 8) pontos++;
  if (s.length >= 12) pontos++;
  if (s.length >= 16) pontos++;
  if (RegExp(r'[a-z]').hasMatch(s) && RegExp(r'[A-Z]').hasMatch(s)) pontos++;
  if (RegExp(r'\d').hasMatch(s)) pontos++;
  if (RegExp(r'[^\w\s]').hasMatch(s)) pontos++;
  final nivel = pontos <= 2 ? 'fraca' : pontos <= 4 ? 'média' : 'forte';
  return <String, Object?>{'pontos': pontos, 'nivel': nivel};
}

// Interpretar
String _limparUtilidades(String t) { const de='áàâãäéèêëíìîïóòôõöúùûüçñÁÀÂÃÄÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÇÑ'; const para='aaaaaeeeeiiiiooooouuuucnAAAAAEEEEIIIIOOOOOUUUUCN'; final b=StringBuffer(); for(final ch in t.split('')){ final i=de.indexOf(ch); b.write(i>=0?para[i]:ch);} return b.toString().toLowerCase(); }

Map<String, Object?>? interpretarUtilidades(Object? texto) {
  var t = _limparUtilidades((texto ?? '').toString()).replaceAll(RegExp(r'\s+'), ' ').trim();
  if (t.isEmpty) return null;

  RegExpMatch? m;
  m = RegExp(r'^(?:quanto (?:e|sao|da|fica)|calcule|calcula|resultado de|quanto seria)\s+(.+)$').firstMatch(t);
  if (m != null) {
    final r = avaliarUtilidades(m.group(1));
    if (r != null) return <String, Object?>{'tipo': 'calculo', 'valor': r, 'texto': 'Deu ${formatarUtilidades(r, 6)}.'};
    final p = RegExp(r'([\d.,]+)\s*%\s*(?:de|do|da)\s*([\d.,]+)').firstMatch(m.group(1)!);
    if (p != null) {
      final conta = porcentagemUtilidades(p.group(1), p.group(2));
      if (conta != null) return <String, Object?>{'tipo': 'porcentagem', 'valor': conta['valor'], 'texto': '${formatarUtilidades(numeroUtilidades(p.group(1))!, 2)}% de ${formatarUtilidades(numeroUtilidades(p.group(2))!, 2)} é ${formatarUtilidades(conta['valor'] as num, 2)}.'};
    }
  }
  m = RegExp(r'([\d.,]+)\s*%\s*(?:de|do|da)\s*([\d.,]+)').firstMatch(t);
  if (m != null && RegExp(r'%.*(de|do|da)').hasMatch(t)) {
    final conta = porcentagemUtilidades(m.group(1), m.group(2));
    if (conta != null) return <String, Object?>{'tipo': 'porcentagem', 'valor': conta['valor'], 'texto': '${formatarUtilidades(numeroUtilidades(m.group(1))!, 2)}% de ${formatarUtilidades(numeroUtilidades(m.group(2))!, 2)} é ${formatarUtilidades(conta['valor'] as num, 2)}.'};
  }
  m = RegExp(r'(?:converter?|transformar?|quanto (?:e|sao))\s+([\d.,]+)\s*(?:°\s*)?([a-z/² ]+?)\s+(?:para|em|pra)\s+(?:°\s*)?([a-z/² ]+?)\s*$').firstMatch(t);
  if (m != null) {
    final r = converterUtilidades(m.group(1), m.group(2), m.group(3));
    if (r != null) return <String, Object?>{'tipo': 'conversao', 'valor': r['valor'], 'texto': '${formatarUtilidades(numeroUtilidades(m.group(1))!, 4)} ${r['de'] as String} = ${formatarUtilidades(r['valor'] as num, 4)} ${r['para'] as String}.'};
    return <String, Object?>{'tipo': 'conversao-invalida', 'texto': 'Não conheço essa conversão de ${m.group(2)!.trim()} para ${m.group(3)!.trim()}.'};
  }
  m = RegExp(r'^imc\s+([\d.,]+)\s*(?:kg)?\s*(?:com|e|,)?\s*([\d.,]+)\s*(m|cm)?$').firstMatch(t);
  if (m != null) {
    final r = imcUtilidades(m.group(1), m.group(2));
    if (r != null) return <String, Object?>{'tipo': 'imc', 'valor': r['valor'], 'texto': 'Seu IMC é ${formatarUtilidades(r['valor'] as num, 1)} (${r['classe'] as String}). Faixa saudável para essa altura: ${formatarUtilidades((r['pesoIdeal'] as Map)['min'] as num, 1)} a ${formatarUtilidades((r['pesoIdeal'] as Map)['max'] as num, 1)} kg.'};
  }
  m = RegExp(r'juros compostos (?:de )?([\d.,]+)\s*(?:reais|r\$)?\s*(?:a|com)\s*([\d.,]+)\s*%\s*(?:ao|por|no)?\s*(?:mes|mês|meses)?\s*(?:por|durante|em)?\s*(\d+)').firstMatch(t);
  if (m != null) {
    final r = jurosCompostosUtilidades(m.group(1), m.group(2), m.group(3));
    if (r != null) return <String, Object?>{'tipo': 'juros', 'valor': r['montante'], 'texto': 'Montante: R\$ ${formatarUtilidades(r['montante'] as num, 2)} (juros de R\$ ${formatarUtilidades(r['juros'] as num, 2)}).'};
  }
  m = RegExp(r'senha (?:de |com )?(\d+)(?:\s*(?:caracteres|digitos|dígitos))?').firstMatch(t);
  if (m != null) {
    final s = senhaUtilidades(m.group(1));
    if (s != null) return <String, Object?>{'tipo': 'senha', 'valor': s, 'texto': 'Senha gerada: $s'};
  }
  m = RegExp(r'(?:numero|número) aleatorio(?: entre (\d+) e (\d+))?').firstMatch(t);
  if (m != null) {
    final n = numeroAleatorioUtilidades(m.group(1) ?? '1', m.group(2) ?? '100');
    return <String, Object?>{'tipo': 'aleatorio', 'valor': n, 'texto': 'Número sorteado: ${n?.toString() ?? ''}.'};
  }
  m = RegExp(r'(?:fatorial de|fatorial do) (\d+)').firstMatch(t);
  if (m != null) {
    final r = fatorialUtilidades(m.group(1));
    if (r != null) return <String, Object?>{'tipo': 'fatorial', 'valor': r, 'texto': '${m.group(1) ?? ''}! = ${formatarUtilidades(r, 0)}.'};
  }
  m = RegExp(r'^(?:raiz quadrada de|raiz de) ([\d.,]+)').firstMatch(t);
  if (m != null) {
    final v = numeroUtilidades(m.group(1))!;
    if (v >= 0) return <String, Object?>{'tipo': 'raiz', 'valor': math.sqrt(v), 'texto': 'A raiz quadrada de ${formatarUtilidades(v, 2)} é ${formatarUtilidades(math.sqrt(v), 4)}.'};
  }
  return null;
}

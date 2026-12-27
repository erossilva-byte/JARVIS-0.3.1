/// Camada de transcrição (fala) — Dart puro.
library;

const String versaoFala = '1.1.0';
const double limiarBaixoFala = 0.45;
const double limiarMedioFala = 0.68;

final List<List<Object?>> _termosFala = <List<Object?>>[
  [RegExp(r'\bj\s*\.?\s*a\s*\.?\s*r\s*\.?\s*v\s*\.?\s*i\s*\.?\s*s\b', caseSensitive: false), 'Jarvis'],
  [RegExp(r'\bjarvis\b', caseSensitive: false), 'Jarvis'],
  [RegExp(r'\bwi[\s-]?fi\b', caseSensitive: false), 'Wi-Fi'],
  [RegExp(r'\bbluetooth\b', caseSensitive: false), 'Bluetooth'],
  [RegExp(r'\bwhats\s*app\b', caseSensitive: false), 'WhatsApp'],
  [RegExp(r'\byou\s*tube\b', caseSensitive: false), 'YouTube'],
  [RegExp(r'\bspotify\b', caseSensitive: false), 'Spotify'],
  [RegExp(r'\bobsidian\b', caseSensitive: false), 'Obsidian'],
  [RegExp(r'\bchat\s*gpt\b', caseSensitive: false), 'ChatGPT'],
  [RegExp(r'\bgroq\b', caseSensitive: false), 'Groq'],
  [RegExp(r'\bcerebras\b', caseSensitive: false), 'Cerebras'],
  [RegExp(r'\bgemini\b', caseSensitive: false), 'Gemini'],
  [RegExp(r'\bmistral\b', caseSensitive: false), 'Mistral'],
];

final RegExp _verbosAcaoFala = RegExp(
    r'^(?:abre|abrir|abra|fecha|fechar|feche|liga|ligar|ligue|chama|chamar|chame|manda|mandar|mande|envia|enviar|envie|toca|tocar|toque|coloca|colocar|coloque|define|definir|defina|aumenta|aumentar|aumente|diminui|diminuir|diminua|para|parar|pare|desliga|desligar|desligue|agenda|agendar|agende|alarme|lembra|lembrar|lembre|cria|criar|crie|apaga|apagar|apague|pesquisa|pesquisar|pesquise|calcula|calcular|calcule|traduz|traduzir|traduza|responde|responder|responda)\b');

String textoLimpoFala(Object? v) {
  var s = (v ?? '').toString();
  s = s.replaceAll(RegExp(r'[\u0000-\u0008\u000b\u000c\u000e-\u001f\u007f]'), ' ');
  s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
  return s;
}

String semAcentoFala(Object? v) {
  final s = textoLimpoFala(v);
  const acentos = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
  const sem = 'aaaaaeeeeiiiiooooouuuucn';
  final buf = StringBuffer();
  for (final ch in s.toLowerCase().split('')) {
    final i = acentos.indexOf(ch);
    buf.write(i >= 0 ? sem[i] : ch);
  }
  return buf.toString();
}

String capitalizarFala(Object? v) {
  final s = textoLimpoFala(v);
  if (s.isEmpty) return s;
  return s[0].toUpperCase() + s.substring(1);
}

String limparFala(Object? texto) {
  var s = textoLimpoFala(texto);
  if (s.isEmpty) return '';
  s = s.replaceFirst(RegExp(r'^(?:ahn?|ah|eh|hum+|hã+|hmm+)\s+', caseSensitive: false), '');
  s = s.replaceFirst(RegExp(r'\s+(?:ahn?|ah|eh|hum+|hã+|hmm+)$', caseSensitive: false), '');
  s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
  return s;
}

String pontuarFala(Object? texto) {
  var s = limparFala(texto);
  if (s.isEmpty) return '';
  s = capitalizarFala(s);
  if (RegExp(r'[.!?…]$').hasMatch(s)) return s;
  final n = semAcentoFala(s);
  final pergunta = RegExp(r'^(?:quem|qual|quais|quando|onde|como|por que|porque|quanto|quantos|quantas|que horas|que dia|voce|você|pode|poderia|tem|ha|há)\b').hasMatch(n);
  if (RegExp(r'[,;:]$').hasMatch(s)) s = s.substring(0, s.length - 1);
  return s + (pergunta ? '?' : '.');
}

String termosFala(Object? texto) {
  var s = textoLimpoFala(texto);
  for (final par in _termosFala) {
    final re = par[0] as RegExp;
    final repl = par[1] as String;
    s = s.replaceAll(re, repl);
  }
  return s;
}

bool comandoFala(Object? texto) {
  final n = semAcentoFala(texto).replaceFirst(RegExp(r'^jarvis[\s,;:.-]*'), '').trim();
  return _verbosAcaoFala.hasMatch(n);
}

double? numeroFala(Object? v) {
  final n = double.tryParse(v?.toString() ?? '');
  if (n == null || !n.isFinite || n <= 0) return null;
  return n.clamp(0.0, 1.0);
}

List<Map<String, Object?>> normalizarAlternativasFala(Object? lista) {
  if (lista is! List) return <Map<String, Object?>>[];
  final vistos = <String>{};
  final out = <Map<String, Object?>>[];
  for (final a in lista.take(5)) {
    Map<String, Object?> item;
    if (a is String) {
      item = <String, Object?>{'texto': textoLimpoFala(a), 'confianca': null};
    } else if (a is Map) {
      item = <String, Object?>{
        'texto': textoLimpoFala(a['texto']),
        'confianca': numeroFala(a['confianca']),
      };
    } else {
      continue;
    }
    final chave = semAcentoFala(item['texto']);
    if (chave.isEmpty || vistos.contains(chave)) continue;
    vistos.add(chave);
    out.add(item);
  }
  return out;
}

double? concordanciaFala(List<Map<String, Object?>> alternativas) {
  if (alternativas.length < 2) return null;
  final base = semAcentoFala(alternativas[0]['texto']).split(' ').where((p) => p.isNotEmpty).toList();
  if (base.isEmpty) return null;
  var iguais = 0;
  for (var i = 0; i < base.length; i++) {
    final palavra = base[i];
    final ocorrencias = alternativas.skip(1).where((a) {
      final p = semAcentoFala(a['texto']).split(' ').where((x) => x.isNotEmpty).toList();
      return i < p.length && p[i] == palavra;
    }).length;
    if (ocorrencias > 0) iguais++;
  }
  return iguais / base.length;
}

Map<String, Object?> avaliarFala(Object? resultado, [Map<String, Object?>? opcoes]) {
  final r = (resultado is Map) ? resultado : <String, Object?>{};
  final o = opcoes ?? <String, Object?>{};
  final bruto = textoLimpoFala(r['texto']);
  final alternativas = normalizarAlternativasFala(r['alternativas']);
  var conf = numeroFala(r['confianca']);
  if (conf == null && alternativas.isNotEmpty && alternativas[0]['confianca'] is num) {
    conf = alternativas[0]['confianca'] as double?;
  }
  final acordo = concordanciaFala(alternativas);
  final limpo = limparFala(termosFala(bruto));
  final finalTxt = pontuarFala(limpo);
  final acao = comandoFala(limpo);
  var limiar = (o['limiarBaixo'] is num) ? (o['limiarBaixo'] as num).toDouble() : limiarBaixoFala;
  limiar = limiar.clamp(0.0, 1.0);
  final baixa = conf != null && conf < limiar;
  final repetir = (o['exigirConfianca'] != false) && baixa && acao;
  final motivos = <String>[];
  if (bruto.isEmpty) motivos.add('O motor não devolveu texto.');
  if (baixa) motivos.add('Confiança baixa (${(conf * 100).round()}%).');
  if (acordo != null && acordo < 0.5 && alternativas.length > 1) motivos.add('As hipóteses do motor divergem.');
  return <String, Object?>{
    'versao': versaoFala,
    'texto': finalTxt,
    'bruto': bruto,
    'corrigido': finalTxt != bruto,
    'confianca': conf,
    'confiancaPct': conf == null ? null : (conf * 100).round(),
    'concordancia': acordo == null ? null : double.parse(acordo.toStringAsFixed(3)),
    'alternativas': alternativas,
    'comando': acao,
    'nivel': conf == null ? 'nao-informada' : (conf >= limiarMedioFala ? 'alta' : (conf >= limiar ? 'media' : 'baixa')),
    'precisaRepetir': repetir,
    'motivos': motivos,
    'motor': (r['motor'] ?? '').toString(),
    'latenciaMs': (r['latenciaMs'] is num && (r['latenciaMs'] as num) >= 0) ? (r['latenciaMs'] as num).round() : null,
  };
}

List<String> tokensFala(Object? v) {
  return semAcentoFala(v).replaceAll(RegExp(r'[^a-z0-9\s]'), ' ').split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
}

int levenshteinFala(List<String> a, List<String> b) {
  final x = a;
  final y = b;
  var prev = List<int>.generate(y.length + 1, (j) => j);
  var cur = List<int>.filled(y.length + 1, 0);
  for (var i = 1; i <= x.length; i++) {
    cur[0] = i;
    for (var j = 1; j <= y.length; j++) {
      cur[j] = [prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (x[i - 1] == y[j - 1] ? 0 : 1)].reduce((a, b) => a < b ? a : b);
    }
    final t = prev;
    prev = cur;
    cur = t;
  }
  return prev[y.length];
}

double? werFala(Object? esperado, Object? reconhecido) {
  final e = tokensFala(esperado);
  final r = tokensFala(reconhecido);
  if (e.isEmpty) return null;
  return double.parse((levenshteinFala(e, r) / e.length).toStringAsFixed(4));
}

double? acertoFala(Object? esperado, Object? reconhecido) {
  final w = werFala(esperado, reconhecido);
  if (w == null) return null;
  return double.parse((1 - w).clamp(0.0, 1.0).toStringAsFixed(4));
}

Map<String, Object?> metricasFala(Object? historico) {
  final lista = (historico is List) ? historico : <Object?>[];
  final ultimos = lista.length > 50 ? lista.sublist(lista.length - 50) : List<Object?>.from(lista);
  final lat = ultimos.map((x) => x is Map ? x['latenciaMs'] : null).whereType<num>().where((n) => n.isFinite && n >= 0).map((n) => n.toDouble()).toList();
  final acertos = ultimos.map((x) {
    if (x is! Map) return null;
    return acertoFala(x['esperado'], x['reconhecido']);
  }).whereType<double>().toList();
  final audios = ultimos.map((x) => x is Map ? x['audioMs'] : null).whereType<num>().where((n) => n.isFinite && n >= 0).map((n) => n.toDouble()).toList();
  final bytes = ultimos.map((x) => x is Map ? x['bytes'] : null).whereType<num>().where((n) => n.isFinite && n > 0).map((n) => n.toDouble()).toList();
  double? media(List<double> a) {
    if (a.isEmpty) return null;
    final s = a.reduce((x, y) => x + y);
    return double.parse((s / a.length).toStringAsFixed(1));
  }

  double? ultimoAcerto;
  double? ultimoErro;
  if (ultimos.isNotEmpty && ultimos.last is Map) {
    final last = ultimos.last as Map;
    ultimoAcerto = acertoFala(last['esperado'], last['reconhecido']);
    ultimoErro = werFala(last['esperado'], last['reconhecido']);
  }
  return <String, Object?>{
    'testes': ultimos.length,
    'latenciaMediaMs': media(lat),
    'audioMedioMs': media(audios),
    'bytesMedios': media(bytes),
    'acertoMedio': media(acertos),
    'ultimoAcerto': ultimoAcerto,
    'ultimoErro': ultimoErro,
  };
}

/// Escuta de voz — nível, VAD e barge-in — Dart puro.
library;

import 'dart:math' as math;

const double dbMinEscutaVoz = -100.0;
const List<String> modosVozEscutaVoz = <String>['wake', 'command', 'guard', 'deaf'];

Map<String, Object?> nivelEscutaVoz(List<double> amostras) {
  if (amostras.isEmpty) return <String, Object?>{'db': dbMinEscutaVoz, 'pico': 0.0};
  var soma = 0.0;
  var pico = 0.0;
  for (final v in amostras) {
    soma += v * v;
    final a = v.abs();
    if (a > pico) pico = a;
  }
  final rms = math.sqrt(soma / amostras.length);
  var db = 20 * (math.log(rms > 0 ? rms : 1e-10) / math.ln10);
  if (db < dbMinEscutaVoz) db = dbMinEscutaVoz;
  if (db > 0) db = 0;
  return <String, Object?>{'db': (db * 10).round() / 10.0, 'pico': (pico * 1000).round() / 1000.0};
}

String classificarEscutaVoz(double db, double pico) {
  if (pico >= 0.99) return 'saturado';
  if (!db.isFinite || db <= -70) return 'mudo';
  if (db <= -45) return 'baixo';
  if (db <= -3) return 'bom';
  return 'saturado';
}

double _limitarEscutaVoz(Object? v, double min, double max) {
  final n = (v is num) ? v.toDouble() : double.tryParse('$v');
  if (n == null || !n.isFinite) return min;
  if (n < min) return min;
  if (n > max) return max;
  return n;
}

class DetectorEscutaVoz {
  double sensibilidade = 0;
  double margemDb = 0;
  int falaMinMs = 0;
  int hangoverMs = 0;
  double pisoDb = 0;
  String estadoAtual = 'silencio';
  int acimaMs = 0;
  int abaixoMs = 0;
  int desdeFalaMs = 0;

  DetectorEscutaVoz({Object? opcoes}) {
    final o = (opcoes is Map) ? opcoes : <String, Object?>{};
    sensibilidade = _limitarEscutaVoz(o['sensibilidade'], 0, 1);
    margemDb = 15 - 9 * sensibilidade;
    falaMinMs = (o['falaMinMs'] is num) ? (o['falaMinMs'] as num).toInt() : 120;
    hangoverMs = (o['hangoverMs'] is num) ? (o['hangoverMs'] as num).toInt() : 500;
    pisoDb = (o['ruidoInicialDb'] is num) ? (o['ruidoInicialDb'] as num).toDouble() : -60.0;
    if (!pisoDb.isFinite) pisoDb = -60.0;
  }

  Map<String, Object?> processar(List<double> amostras, int taxa) {
    final taxaSegura = taxa > 0 ? taxa : 48000;
    final total = amostras.length;
    final duracaoMs = total > 0 ? (total / taxaSegura * 1000).round() : 0;
    final n = nivelEscutaVoz(amostras);
    final db = (n['db'] as num).toDouble();
    final pico = (n['pico'] as num).toDouble();
    final limiarDb = (pisoDb + margemDb) > -72 ? (pisoDb + margemDb) : -72.0;
    final acimaDoLimiar = db > limiarDb;
    final anterior = estadoAtual;

    if (estadoAtual == 'silencio') {
      if (!acimaDoLimiar) pisoDb = pisoDb * 0.97 + db * 0.03;
      acimaMs = acimaDoLimiar ? acimaMs + duracaoMs : 0;
      if (acimaMs >= falaMinMs) {
        estadoAtual = 'fala';
        desdeFalaMs = acimaMs;
        abaixoMs = 0;
      }
    } else {
      if (acimaDoLimiar) {
        abaixoMs = 0;
        desdeFalaMs += duracaoMs;
      } else {
        abaixoMs += duracaoMs;
      }
      if (abaixoMs >= hangoverMs) {
        estadoAtual = 'silencio';
        acimaMs = 0;
        desdeFalaMs = 0;
      }
    }

    return <String, Object?>{
      'db': db,
      'pico': pico,
      'limiar': (limiarDb * 10).round() / 10.0,
      'ruidoDb': (pisoDb * 10).round() / 10.0,
      'fala': estadoAtual == 'fala',
      'estado': estadoAtual,
      'desdeFalaMs': desdeFalaMs,
      'inicio': anterior == 'silencio' && estadoAtual == 'fala',
      'fim': anterior == 'fala' && estadoAtual == 'silencio',
      'classe': classificarEscutaVoz(db, pico),
    };
  }

  Map<String, Object?> estado() => <String, Object?>{
    'estado': estadoAtual,
    'desdeFalaMs': desdeFalaMs,
    'ruidoDb': (pisoDb * 10).round() / 10.0,
    'sensibilidade': sensibilidade,
    'margemDb': (margemDb * 10).round() / 10.0,
    'falaMinMs': falaMinMs,
    'hangoverMs': hangoverMs,
  };
}

DetectorEscutaVoz criarDetectorEscutaVoz({Object? opcoes}) => DetectorEscutaVoz(opcoes: opcoes);

bool deveInterromperEscutaVoz(String estado, int desdeFalaMs, {int minimoMs = 300}) {
  return estado == 'fala' && desdeFalaMs >= (minimoMs > 0 ? minimoMs : 300);
}

String normalizarTextoEscutaVoz(String t) {
  var s = t.toLowerCase();
  // NFD
  const de = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
  const para = 'aaaaaeeeeiiiiooooouuuucn';
  final buf = StringBuffer();
  for (final ch in s.split('')) {
    final i = de.indexOf(ch);
    buf.write(i >= 0 ? para[i] : ch);
  }
  return buf.toString();
}

bool isEchoEscutaVoz(String texto, String ultimaFala) {
  final a = normalizarTextoEscutaVoz(texto).trim();
  final b = normalizarTextoEscutaVoz(ultimaFala).trim();
  if (a.isEmpty || b.isEmpty) return false;
  if (a == b) return true;
  if (a.length >= 6 && (b.contains(a) || a.contains(b))) return true;
  return false;
}

const List<String> wakeVariantesPadraoEscutaVoz = <String>['jarvis', 'travis', 'jervis', 'jarvys', 'java'];

bool wakeWordDetectadoEscutaVoz(String texto, [List<String>? variantes]) {
  final lista = (variantes != null && variantes.isNotEmpty) ? variantes : wakeVariantesPadraoEscutaVoz;
  final norm = normalizarTextoEscutaVoz(texto);
  if (norm.isEmpty) return false;
  return lista.any((w) {
    final v = normalizarTextoEscutaVoz(w);
    return v.isNotEmpty && norm.contains(v);
  });
}

Map<String, Object?> resumirEscutaVoz(List<Map<String, Object?>> leituras) {
  var duracaoMs = 0.0;
  var falaMs = 0.0;
  double? menorDb;
  var maiorPico = 0.0;
  final contagem = <String, int>{};
  for (final x in leituras) {
    final ms = (x['ms'] is num) ? (x['ms'] as num).toDouble() : 0.0;
    duracaoMs += ms;
    if (x['fala'] == true) falaMs += ms;
    final db = (x['db'] is num) ? (x['db'] as num).toDouble() : double.nan;
    if (db.isFinite && (menorDb == null || db < menorDb)) menorDb = db;
    final pico = (x['pico'] is num) ? (x['pico'] as num).toDouble() : 0.0;
    if (pico > maiorPico) maiorPico = pico;
    final classe = (x['classe'] ?? '').toString();
    if (classe.isNotEmpty) contagem[classe] = (contagem[classe] ?? 0) + 1;
  }
  var dominante = 'mudo';
  var melhor = -1;
  contagem.forEach((k, v) {
    if (v > melhor) { melhor = v; dominante = k; }
  });
  return <String, Object?>{
    'duracaoMs': duracaoMs.round(),
    'falaMs': falaMs.round(),
    'silencioMs': (duracaoMs - falaMs).round(),
    'ruidoDb': menorDb == null ? dbMinEscutaVoz : (menorDb * 10).round() / 10.0,
    'pico': (maiorPico * 1000).round() / 1000.0,
    'classificacao': dominante,
    'saturado': maiorPico >= 0.99,
  };
}

Map<String, Object?> gravarAteSilencioEscutaVoz(List<double> amostras, {Map<String, Object?>? opcoes}) {
  final o = opcoes ?? <String, Object?>{};
  final sr = (o['sampleRate'] is num) ? (o['sampleRate'] as num).toInt() : 16000;
  final janelaMs = (o['janelaMs'] is num) ? (o['janelaMs'] as num).toInt() : 30;
  final janela = (sr * janelaMs / 1000).round().clamp(1, 1 << 30);
  final silencioSeg = ((o['silenceSeconds'] is num) ? (o['silenceSeconds'] as num).toDouble() : 1.5) * 1000;
  final inicioMax = ((o['startupSilenceSeconds'] is num) ? (o['startupSilenceSeconds'] as num).toDouble() : 5.0) * 1000;
  final maxMs = ((o['maxSeconds'] is num) ? (o['maxSeconds'] as num).toDouble() : 30.0) * 1000;
  final limiar = (o['silenceThreshold'] is num) ? (o['silenceThreshold'] as num).toDouble() : 0.01;

  final x = amostras;
  final totalMs = (x.length / sr) * 1000;
  final limite = totalMs < maxMs ? totalMs : maxMs;

  final janelas = <Map<String, Object?>>[];
  for (var i = 0; i + janela <= x.length; i += janela) {
    var soma = 0.0;
    for (var k = 0; k < janela; k++) { final v = x[i + k]; soma += v * v; }
    janelas.add(<String, Object?>{'ini': i, 'ms': (i / sr) * 1000, 'rms': math.sqrt(soma / janela)});
  }

  var inicio = -1;
  var fim = -1;
  var silencioAcum = 0.0;
  var falou = false;
  var abortou = true;
  var msAcumulado = 0.0;
  for (final jl in janelas) {
    final ms = (jl['ms'] as num).toDouble();
    if (ms > limite) break;
    final rms = (jl['rms'] as num).toDouble();
    if (rms >= limiar) {
      if (inicio < 0) inicio = jl['ini'] as int;
      fim = (jl['ini'] as int) + janela;
      silencioAcum = 0;
      falou = true;
      abortou = false;
    } else {
      if (falou) {
        silencioAcum += janelaMs;
        if (silencioAcum >= silencioSeg) break;
        fim = (jl['ini'] as int) + janela;
      } else {
        msAcumulado += janelaMs;
        if (msAcumulado >= inicioMax) { abortou = true; break; }
      }
    }
  }
  if (!falou) {
    return <String, Object?>{'inicio': -1, 'fim': -1, 'duracaoMs': 0, 'abortou': true, 'amostras': <double>[]};
  }
  if (fim < 0) fim = inicio;
  return <String, Object?>{
    'inicio': inicio,
    'fim': fim,
    'duracaoMs': (((fim - inicio) / sr) * 1000).round(),
    'abortou': abortou,
    'amostras': List<double>.from(x.sublist(inicio, fim)),
  };
}

// Palma
// ignore: unused_element
double _nivelDbEscutaVoz(List<double> amostras) {
  final n = nivelEscutaVoz(amostras);
  return (n['db'] as num).toDouble();
}

class DetectorPalmaEscutaVoz {
  double limiarPico = 0;
  double subidaDb = 0;
  int quedaMs = 0;
  int silencioAntesMs = 0;
  int refratarioMs = 0;
  double pisoDb = 0;
  String estado = 'repouso';
  int repousoMs = 0;
  double picoDb = -100;
  double pico = 0;
  int tPico = 0;
  int t = 0;
  int ultimaPalma = -1000000;

  DetectorPalmaEscutaVoz({Object? opcoes}) {
    final o = (opcoes is Map) ? opcoes : <String, Object?>{};
    limiarPico = (o['limiarPico'] is num) ? (o['limiarPico'] as num).toDouble() : 0.35;
    subidaDb = (o['subidaDb'] is num) ? (o['subidaDb'] as num).toDouble() : 18.0;
    quedaMs = (o['quedaMs'] is num) ? (o['quedaMs'] as num).toInt() : 140;
    silencioAntesMs = (o['silencioAntesMs'] is num) ? (o['silencioAntesMs'] as num).toInt() : 60;
    refratarioMs = (o['refratarioMs'] is num) ? (o['refratarioMs'] as num).toInt() : 700;
    pisoDb = (o['ruidoInicialDb'] is num) ? (o['ruidoInicialDb'] as num).toDouble() : -60.0;
  }

  Map<String, Object?> processar(List<double> amostras, int taxa) {
    final taxaSegura = taxa > 0 ? taxa : 48000;
    final n = nivelEscutaVoz(amostras);
    final db = (n['db'] as num).toDouble();
    final picoV = (n['pico'] as num).toDouble();
    final durMs = amostras.isNotEmpty ? (amostras.length / taxaSegura * 1000).round() : 0;
    t += durMs;
    var evento = false;
    if (estado == 'repouso') {
      final forte = picoV >= limiarPico && (db - pisoDb) >= subidaDb;
      if (forte) {
        if (repousoMs >= silencioAntesMs) {
          estado = 'pico';
          picoDb = db;
          pico = picoV;
          tPico = t;
        }
        repousoMs = 0;
      } else {
        repousoMs += durMs;
        if (db < pisoDb + 10) pisoDb = pisoDb * 0.95 + db * 0.05;
      }
    } else {
      final desde = t - tPico;
      if (desde > quedaMs) {
        estado = 'repouso';
        repousoMs = 0;
      } else if (db < picoDb - 6) {
        if (t - ultimaPalma >= refratarioMs) { evento = true; ultimaPalma = t; }
        estado = 'repouso';
        repousoMs = 0;
      }
    }
    return <String, Object?>{
      'palma': evento,
      'pico': evento ? pico : picoV,
      'db': db,
      'ruidoDb': (pisoDb * 10).round() / 10.0,
      'emMs': t,
    };
  }

  Map<String, Object?> estadoAtual() => <String, Object?>{
    'estado': estado,
    'ruidoDb': (pisoDb * 10).round() / 10.0,
    'emMs': t,
  };
}

DetectorPalmaEscutaVoz criarDetectorPalmaEscutaVoz({Object? opcoes}) => DetectorPalmaEscutaVoz(opcoes: opcoes);

Map<String, Object?> detectarPalmaEscutaVoz(List<double> amostras, {Map<String, Object?>? opcoes}) {
  final o = opcoes ?? <String, Object?>{};
  final taxa = (o['sampleRate'] is num) ? (o['sampleRate'] as num).toInt() : 16000;
  final janelaMs = (o['janelaMs'] is num) ? (o['janelaMs'] as num).toInt() : 20;
  final janela = (taxa * janelaMs / 1000).round().clamp(1, 1 << 30);
  final det = criarDetectorPalmaEscutaVoz(opcoes: o);
  for (var i = 0; i + janela <= amostras.length; i += janela) {
    final r = det.processar(amostras.sublist(i, i + janela), taxa);
    if (r['palma'] == true) {
      return <String, Object?>{'palma': true, 'pico': r['pico'], 'db': r['db'], 'posicaoMs': (i / taxa * 1000).round()};
    }
  }
  return <String, Object?>{'palma': false, 'pico': 0, 'db': dbMinEscutaVoz, 'posicaoMs': -1};
}

bool modoValidoEscutaVoz(String modo) => modosVozEscutaVoz.contains(modo);

String nomeModoEscutaVoz(String modo) {
  switch (modo) {
    case 'wake': return 'ativacao';
    case 'command': return 'comando';
    case 'guard': return 'guarda';
    case 'deaf': return 'surdo';
    default: return 'desconhecido';
  }
}

// Junção de fala
const Map<String, Object> padraoJuncaoEscutaVoz = <String, Object>{
  'continueMs': 1600,
  'maxHoldMs': 6000,
  'maxPartes': 4,
  'maxCaracteres': 600,
};

final RegExp continuesEscutaVoz = RegExp(r'\b(?:e|ou|mas|porem|porque|pois|que|se|quando|enquanto|como|entao|depois|antes|ate|para|pra|pro|por|pelo|pela|pelos|pelas|com|sem|sobre|entre|de|do|da|dos|das|em|no|na|nos|nas|num|numa|a|o|as|os|um|uma|uns|umas|meu|minha|meus|minhas|seu|sua|seus|suas|teu|tua|nosso|nossa|este|esta|esse|essa|aquele|aquela|isso|isto|ao|aos|nem|tambem|so|apenas|mais|menos|muito|pouco|tipo|la|aqui|ali|onde|qual|quais|quem|cujo|cuja|tal|quanto|quanta)$', caseSensitive: false);
final RegExp trailsEscutaVoz = RegExp(r'[,;:–—-…]$');
final RegExp overrideEscutaVoz = RegExp(r'\b(?:parar|pare|para|pausar|pausa|cancelar|cancela|chega|silencio|cala|quieto|quieta|espera|aguarda|desfazer|desfaz|obrigado|obrigada|valeu|tchau|sair|fecha|fechar|hora|horas|data|volume|lanterna|notificacoes|tarefas|diagnostico|ajuda|sim|nao|ok|confirmar|confirma|pode|bora|vamos|tudo bem)\b', caseSensitive: false);

String normalizarTextoEscutaVoz2(String t) => normalizarTextoEscutaVoz(t);

bool precisaContinuarEscutaVoz(String texto) {
  final original = texto.trim();
  if (original.isEmpty) return false;
  if (RegExp(r'[.!?]$').hasMatch(original)) return false;
  if (trailsEscutaVoz.hasMatch(original)) return true;
  final norm = normalizarTextoEscutaVoz(original);
  final words = norm.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return false;
  if (continuesEscutaVoz.hasMatch(words.last)) return true;
  if (words.length <= 2 && !overrideEscutaVoz.hasMatch(norm)) return true;
  return false;
}

int holdForEscutaVoz(String texto, {Map<String, Object>? opcoes}) {
  final o = opcoes ?? <String, Object>{};
  var continueMs = (o['continueMs'] is num) ? (o['continueMs'] as num).toInt() : padraoJuncaoEscutaVoz['continueMs'] as int;
  return precisaContinuarEscutaVoz(texto) ? continueMs : 0;
}

String juntarFalaEscutaVoz(Object? partes) {
  final lista = (partes is List) ? partes : <Object?>[partes];
  final saida = <String>[];
  for (final p in lista) {
    final t = (p ?? '').toString().replaceAll(RegExp(r'\s+'), ' ').trim();
    if (t.isNotEmpty) saida.add(t);
  }
  return saida.join(' ').replaceAll(RegExp(r'\s+'), ' ').trim();
}

class JuncaoFalaEscutaVoz {
  int continueMs = 0;
  int maxPartes = 0;
  int maxCaracteres = 0;
  int maxTotalMs = 0;
  final List<String> _partes = <String>[];
  int? _inicio;
  bool _continua = false;
  String _motivo = 'vazio';

  JuncaoFalaEscutaVoz({Map<String, Object>? opcoes}) {
    final o = Map<String, Object>.from(padraoJuncaoEscutaVoz)..addAll(opcoes ?? const <String, Object>{});
    continueMs = (o['continueMs'] is num) ? (o['continueMs'] as num).toInt() : 1600;
    maxPartes = (o['maxPartes'] is num) ? (o['maxPartes'] as num).toInt() : 4;
    maxCaracteres = (o['maxCaracteres'] is num) ? (o['maxCaracteres'] as num).toInt() : 600;
    final maxHold = (o['maxHoldMs'] is num) ? (o['maxHoldMs'] as num).toInt() : 6000;
    maxTotalMs = maxHold > 500 ? maxHold : 500;
  }

  Map<String, Object?> _snapshot() {
    final texto = juntarFalaEscutaVoz(_partes);
    final pendente = _continua && texto.isNotEmpty;
    return <String, Object?>{'texto': texto, 'pendente': pendente, 'holdFor': pendente ? continueMs : 0, 'partes': _partes.length, 'motivo': _motivo};
  }

  Map<String, Object?> adicionar(Object? texto, {Object? agora}) {
    final limpo = (texto ?? '').toString().replaceAll(RegExp(r'\s+'), ' ').trim();
    if (limpo.isEmpty) return _snapshot();
    var t = (agora is num) ? agora.toInt() : int.tryParse('$agora');
    if (t == null || !t.isFinite) t = DateTime.now().millisecondsSinceEpoch;
    _inicio ??= t;
    _partes.add(limpo);
    final junto = juntarFalaEscutaVoz(_partes);
    if (_partes.length >= maxPartes || junto.length >= maxCaracteres || t - _inicio! >= maxTotalMs) {
      _motivo = 'limite'; _continua = false;
    } else if (precisaContinuarEscutaVoz(junto)) {
      _motivo = 'continua'; _continua = true;
    } else {
      _motivo = 'completa'; _continua = false;
    }
    return _snapshot();
  }

  String texto() => juntarFalaEscutaVoz(_partes);
  bool pendente() => _snapshot()['pendente'] == true;
  int holdFor() => _snapshot()['holdFor'] as int;
  List<String> partes() => List<String>.from(_partes);
  void limpar() { _partes.clear(); _inicio = null; _continua = false; _motivo = 'vazio'; }
}

JuncaoFalaEscutaVoz criarJuncaoFalaEscutaVoz({Map<String, Object>? opcoes}) => JuncaoFalaEscutaVoz(opcoes: opcoes);

/// Motor de voz (locutor) em Dart puro.
///
/// Port do `voz_motor.js`: recebe amostras PCM mono e devolve um vetor de
/// características. O áudio bruto nunca é guardado. Sem Flutter, sem rede.
library;

import 'dart:math' as math;

const int srAlvoVoz = 16000;
const int janelaVoz = 400; // 25 ms
const int saltoVoz = 160; // 10 ms
const int nfftVoz = 512;
const int melBandasVoz = 24;
const int dimEspectralVoz = melBandasVoz * 2;
const int dimProsodiaVoz = 8;
const int dimFormantesVoz = 3;
const int dimVoz = dimEspectralVoz + dimProsodiaVoz + dimFormantesVoz;
const int versaoVozMotor = 2;

List<double> _reamostrar(List<double> samples, int sr) {
  if ((sr - srAlvoVoz).abs() < 1) return List<double>.from(samples);
  final razao = sr / srAlvoVoz;
  final n = math.max(1, (samples.length / razao).floor());
  final out = List<double>.filled(n, 0.0);
  for (var i = 0; i < n; i++) {
    final pos = i * razao;
    final i0 = pos.floor();
    final frac = pos - i0;
    final a = (i0 < samples.length) ? samples[i0] : 0.0;
    final b = (i0 + 1 < samples.length) ? samples[i0 + 1] : a;
    out[i] = a + (b - a) * frac;
  }
  return out;
}

void _fft(List<double> re, List<double> im) {
  final n = re.length;
  // bit-reversal
  var j = 0;
  for (var i = 1; i < n; i++) {
    var bit = n >> 1;
    for (; (j & bit) != 0; bit >>= 1) {
      j ^= bit;
    }
    j ^= bit;
    if (i < j) {
      final tr = re[i];
      re[i] = re[j];
      re[j] = tr;
      final ti = im[i];
      im[i] = im[j];
      im[j] = ti;
    }
  }
  for (var len = 2; len <= n; len <<= 1) {
    final ang = -2 * math.pi / len;
    final wr = math.cos(ang);
    final wi = math.sin(ang);
    for (var i = 0; i < n; i += len) {
      var cr = 1.0;
      var ci = 0.0;
      for (var k = 0; k < len ~/ 2; k++) {
        final ur = re[i + k];
        final ui = im[i + k];
        final vr = re[i + k + len ~/ 2] * cr - im[i + k + len ~/ 2] * ci;
        final vi = re[i + k + len ~/ 2] * ci + im[i + k + len ~/ 2] * cr;
        re[i + k] = ur + vr;
        im[i + k] = ui + vi;
        re[i + k + len ~/ 2] = ur - vr;
        im[i + k + len ~/ 2] = ui - vi;
        final ncr = cr * wr - ci * wi;
        ci = cr * wi + ci * wr;
        cr = ncr;
      }
    }
  }
}

double _percentil(List<double> lista, double p) {
  if (lista.isEmpty) return 0.0;
  final ordenado = List<double>.from(lista)..sort();
  final idx = (p * (ordenado.length - 1)).floor().clamp(0, ordenado.length - 1);
  return ordenado[idx];
}

double _energiaQuadro(List<double> x, int ini) {
  var soma = 0.0;
  for (var i = 0; i < janelaVoz; i++) {
    final v = (ini + i < x.length) ? x[ini + i] : 0.0;
    soma += v * v;
  }
  return math.sqrt(soma / janelaVoz);
}

/// Análise de uma captura de áudio. Devolve mapa com 'v' (vetor), 'qualidade',
/// 'metricas'. Lança [ArgumentError] se áudio vazio.
Map<String, dynamic> analisarVoz(List<double> samples, int sampleRate) {
  if (samples.isEmpty) throw ArgumentError('Áudio vazio.');
  final sr = sampleRate > 0 ? sampleRate : srAlvoVoz;
  final x = _reamostrar(samples, sr);
  // Remove DC e pré-ênfase.
  var media = 0.0;
  for (final v in x) { media += v; }
  media /= x.length;
  final y = List<double>.filled(x.length, 0.0);
  for (var i = 0; i < x.length; i++) {
    y[i] = (x[i] - media) - 0.97 * ((i > 0 ? x[i - 1] : 0.0) - media);
  }

  final quadros = <Map<String, dynamic>>[];
  for (var i = 0; i + janelaVoz <= y.length; i += saltoVoz) {
    final rms = _energiaQuadro(y, i);
    var cruz = 0;
    for (var j = 1; j < janelaVoz; j++) {
      final a = y[i + j] >= 0;
      final b = y[i + j - 1] >= 0;
      if (a != b) cruz++;
    }
    quadros.add({'ini': i, 'rms': rms, 'zcr': cruz / (janelaVoz - 1)});
  }
  if (quadros.isEmpty) throw ArgumentError('Áudio curto demais para analisar.');

  final rmsLista = quadros.map((q) => q['rms'] as double).toList();
  final piso = math.max(0.0008, _percentil(rmsLista, 0.05));
  final pico = math.max(piso * 1.02, _percentil(rmsLista, 0.95));
  final limiar = math.max(0.0015, piso + (pico - piso) * 0.15);
  final ativos = List<bool>.filled(quadros.length, false);
  var silencio = 0;
  for (var i = 0; i < quadros.length; i++) {
    final voz = (quadros[i]['rms'] as double) >= limiar;
    ativos[i] = voz;
    if (!voz) silencio++;
  }
  // Histerese: preenche buracos de até 3 quadros.
  for (var i = 1; i < ativos.length - 1; i++) {
    if (!ativos[i] && ativos[i - 1] && ativos[i + 1]) ativos[i] = true;
  }
  final segmentos = <List<int>>[];
  var inicio = -1;
  var falaQuadros = 0;
  for (var i = 0; i <= ativos.length; i++) {
    if (i < ativos.length && ativos[i]) {
      if (inicio < 0) inicio = i;
      falaQuadros++;
    } else if (inicio >= 0) {
      if (i - inicio >= 8) segmentos.add([inicio, i - 1]);
      inicio = -1;
    }
  }
  final falaSeg = falaQuadros * saltoVoz / srAlvoVoz;
  var clipping = 0;
  for (final s in samples) {
    if (s.abs() >= 0.995) clipping++;
  }
  final snrDb = piso > 1e-9 ? 20 * math.log(pico / piso) / math.ln10 : 60.0;

  // Características espectrais apenas nos quadros de fala.
  final logMels = <List<double>>[];
  final pitches = <double>[];
  final centros = <double>[];
  final planicidades = <double>[];
  final zcrs = <double>[];
  final bandas = [0.0, 0.0, 0.0];
  var totalBanda = 0.0;
  var qualForcada = false;
  // Passthrough para clipes curtos (< 0,8 s de fala): não julgar, deixar passar.
  final passthroughCurto = falaSeg > 0 && falaSeg < 0.8;
  final espectroMedio = List<double>.filled(nfftVoz ~/ 2 + 1, 0.0);

  // Se nenhum quadro passou do limiar, usa os mais energéticos (qualidade reprovada).
  if (!ativos.any((a) => a)) {
    final ordem = List<Map<String, dynamic>>.from(quadros)
      ..sort((a, b) => (b['rms'] as double).compareTo(a['rms'] as double));
    final quantos = math.max(8, (quadros.length * 0.25).round());
    for (var i = 0; i < quantos && i < ordem.length; i++) {
      final idx = quadros.indexOf(ordem[i]);
      if (idx >= 0) ativos[idx] = true;
    }
    qualForcada = true;
  }

  final janela = List<double>.filled(nfftVoz, 0.0);
  for (var i = 0; i < nfftVoz; i++) {
    janela[i] = 0.54 - 0.46 * math.cos(2 * math.pi * i / (nfftVoz - 1));
  }

  // Filtros mel (triangulares).
  final filtros = _melFiltros();

  for (var idx = 0; idx < quadros.length; idx++) {
    if (!ativos[idx]) continue;
    final q = quadros[idx];
    final re = List<double>.filled(nfftVoz, 0.0);
    final im = List<double>.filled(nfftVoz, 0.0);
    for (var k = 0; k < janelaVoz; k++) {
      re[k] = (y[(q['ini'] as int) + k]) * janela[k];
    }
    _fft(re, im);
    final pot = List<double>.filled(nfftVoz ~/ 2 + 1, 0.0);
    var soma = 0.0;
    var centro = 0.0;
    var logSoma = 0.0;
    for (var k = 0; k <= nfftVoz ~/ 2; k++) {
      pot[k] = re[k] * re[k] + im[k] * im[k] + 1e-12;
      soma += pot[k];
      final hz = k * srAlvoVoz / nfftVoz;
      centro += hz * pot[k];
      logSoma += math.log(pot[k]);
    }
    final planicidade = math.exp(logSoma / (nfftVoz ~/ 2 + 1)) / (soma / (nfftVoz ~/ 2 + 1));
    for (var bi = 0; bi <= nfftVoz ~/ 2; bi++) {
      espectroMedio[bi] += pot[bi];
    }
    final melEnergias = <double>[];
    for (final pesos in filtros) {
      var e = 0.0;
      for (var kk = 0; kk <= nfftVoz ~/ 2; kk++) {
        e += pesos[kk] * pot[kk];
      }
      melEnergias.add(math.log(e + 1e-10));
    }
    final mediaMel = melEnergias.reduce((a, b) => a + b) / melEnergias.length;
    logMels.add(melEnergias.map((v) => v - mediaMel).toList());
    centros.add(centro / soma);
    planicidades.add(planicidade);
    zcrs.add(q['zcr'] as double);
    for (var k = 0; k <= nfftVoz ~/ 2; k++) {
      final hz2 = k * srAlvoVoz / nfftVoz;
      if (hz2 < 500) {
        bandas[0] += pot[k];
      } else if (hz2 < 2000) {
        bandas[1] += pot[k];
      } else {
        bandas[2] += pot[k];
      }
    }
    totalBanda += soma;
    // pitch por HPS
    final tom = _pitchHps(pot, srAlvoVoz);
    if (tom > 0) pitches.add(tom.toDouble());
  }


  // Formantes: picos do espectro médio suavizado.
  final suave = List<double>.filled(espectroMedio.length, 0.0);
  for (var si = 0; si < espectroMedio.length; si++) {
    var somaS = 0.0;
    var contS = 0;
    for (var dj = -5; dj <= 5; dj++) {
      final idx = si + dj;
      if (idx >= 0 && idx < espectroMedio.length) {
        somaS += espectroMedio[idx];
        contS++;
      }
    }
    suave[si] = somaS / math.max(1, contS);
  }
  final picos = <Map<String, double>>[];
  for (var pi = 8; pi < suave.length - 1; pi++) {
    final hzP = pi * srAlvoVoz / nfftVoz;
    if (hzP < 300 || hzP > 3500) continue;
    if (suave[pi] > suave[pi - 1] && suave[pi] >= suave[pi + 1]) {
      picos.add({'hz': hzP, 'v': suave[pi]});
    }
  }
  picos.sort((a, b) => (b['v']!).compareTo(a['v']!));
  final formantes = picos.take(3).map((p) => p['hz']!).toList()..sort();
  while (formantes.length < 3) {
    formantes.add(formantes.isNotEmpty ? formantes.last : 500.0);
  }
  final formNorm = formantes.map((f) => f / 4000.0).toList();

  // Médias por banda mel.
  final mediaBandas = List<double>.filled(melBandasVoz, 0.0);
  for (var b = 0; b < melBandasVoz; b++) {
    var somaB = 0.0;
    for (final linha in logMels) {
      somaB += linha[b];
    }
    mediaBandas[b] = somaB / logMels.length;
  }
  final desvioBandas = List<double>.filled(melBandasVoz, 0.0);
  for (var b = 0; b < melBandasVoz; b++) {
    var acc = 0.0;
    for (final linha in logMels) {
      final d = linha[b] - mediaBandas[b];
      acc += d * d;
    }
    desvioBandas[b] = math.sqrt(acc / logMels.length);
  }
  final pitchMedia = pitches.isNotEmpty ? pitches.reduce((a, b) => a + b) / pitches.length : 0.0;
  final pitchDesvio = pitches.length > 1
      ? math.sqrt(pitches.map((c) => (c - pitchMedia) * (c - pitchMedia)).reduce((a, b) => a + b) / (pitches.length - 1))
      : 0.0;
  final centroMedia = centros.isNotEmpty ? centros.reduce((a, b) => a + b) / centros.length : 0.0;
  final planicidadeMedia = planicidades.isNotEmpty ? planicidades.reduce((a, b) => a + b) / planicidades.length : 0.0;
  final zcrMedia = zcrs.isNotEmpty ? zcrs.reduce((a, b) => a + b) / zcrs.length : 0.0;
  final duracoes = segmentos.map((s) => (s[1] - s[0] + 1) * saltoVoz / srAlvoVoz).toList();
  final segmentoMedio = duracoes.isNotEmpty ? duracoes.reduce((a, b) => a + b) / duracoes.length : 0.0;
  final bandasNorm = bandas.map((v) => v / (totalBanda + 1e-12)).toList();

  final espectral = [...mediaBandas, ...desvioBandas];
  double l2norm(List<double> v) => math.sqrt(v.fold(0.0, (a, c) => a + c * c));
  List<double> l2(List<double> vetor) {
    final n = l2norm(vetor);
    final denom = n == 0 ? 1.0 : n;
    return vetor.map((v) => v / denom).toList();
  }

  final prosodia = [
    pitchMedia / 300.0,
    pitchDesvio / 60.0,
    math.min(1.0, falaSeg / 6.0),
    math.min(1.0, segmentos.length / 6.0),
    math.min(1.0, segmentoMedio / 2.0),
    zcrMedia,
    math.min(1.0, centroMedia / 4000.0),
    math.min(1.0, planicidadeMedia * 20.0),
  ];

  final emb = l2(espectral).map((v) => v * 0.78).toList() +
      l2(prosodia).map((v) => v * 0.40).toList() +
      formNorm;

  final qualidade = <String, dynamic>{
    'ok': passthroughCurto ||
        (!qualForcada &&
            falaSeg >= 1.2 &&
            falaQuadros >= 40 &&
            (clipping / math.max(1, samples.length)) < 0.02 &&
            snrDb >= 6),
    'falaSeg': double.parse(falaSeg.toStringAsFixed(2)),
    'snrDb': double.parse(snrDb.toStringAsFixed(1)),
    'clipping': double.parse((100 * clipping / math.max(1, samples.length)).toStringAsFixed(2)),
    'pausaRatio': double.parse((silencio / quadros.length).toStringAsFixed(2)),
    'problemas': <String>[],
    'passthrough': passthroughCurto,
  };
  final problemas = qualidade['problemas'] as List<String>;
  if (!passthroughCurto && falaSeg < 1.2) problemas.add('Fale por pelo menos 1,5 s (captei ${falaSeg.toStringAsFixed(1)} s).');
  if (clipping / math.max(1, samples.length) >= 0.02) problemas.add('Áudio saturado: afaste-se um pouco do microfone.');
  if (snrDb < 12) problemas.add('Ruído alto em relação à voz (SNR ${snrDb.toStringAsFixed(0)} dB). Aproxime-se ou reduza o ruído.');
  if (falaQuadros < 40) problemas.add('Poucos quadros de fala; grave uma frase mais longa.');

  return {
    'v': emb.map((v) => double.parse(v.toStringAsFixed(6))).toList(),
    'dim': emb.length,
    'versao': versaoVozMotor,
    'qualidade': qualidade,
    'metricas': {
      'formantes': formantes.map((f) => double.parse(f.toStringAsFixed(0))).toList(),
      'pitchHz': double.parse(pitchMedia.toStringAsFixed(1)),
      'pitchDesvio': double.parse(pitchDesvio.toStringAsFixed(1)),
      'falaSeg': double.parse(falaSeg.toStringAsFixed(2)),
      'segmentos': segmentos.length,
      'centroHz': double.parse(centroMedia.toStringAsFixed(0)),
      'planicidade': double.parse(planicidadeMedia.toStringAsFixed(3)),
      'bandas': bandasNorm.map((v) => double.parse(v.toStringAsFixed(3))).toList(),
      'snrDb': double.parse(snrDb.toStringAsFixed(1)),
      'pausaRatio': double.parse((silencio / quadros.length).toStringAsFixed(2)),
    },
  };
}

List<List<double>> _melFiltros() {
  final maxMel = _mel(srAlvoVoz / 2 - 100);
  final minMel = _mel(70.0);
  final pontos = <double>[];
  for (var i = 0; i <= melBandasVoz + 1; i++) {
    pontos.add(_melInv(minMel + (maxMel - minMel) * i / (melBandasVoz + 1)));
  }
  final filtros = <List<double>>[];
  for (var b = 0; b < melBandasVoz; b++) {
    final ini = pontos[b];
    final centro = pontos[b + 1];
    final fim = pontos[b + 2];
    final pesos = <double>[];
    for (var k = 0; k <= nfftVoz ~/ 2; k++) {
      final hz = k * srAlvoVoz / nfftVoz;
      double w;
      if (hz < ini || hz > fim) {
        w = 0.0;
      } else if (hz <= centro) {
        w = (hz - ini) / (centro - ini + 1e-9);
      } else {
        w = (fim - hz) / (fim - centro + 1e-9);
      }
      pesos.add(math.max(0.0, w));
    }
    filtros.add(pesos);
  }
  return filtros;
}

double _mel(double f) => 2595 * (math.log(1 + f / 700) / math.ln10);
double _melInv(double m) => 700 * (math.pow(10, m / 2595) - 1);

int _pitchHps(List<double> pot, int sr) {
  final binHz = sr / nfftVoz;
  var melhor = -1e9;
  final notas = List<double>.filled(351, 0.0);
  for (var f = 70; f <= 350; f++) {
    var score = 0.0;
    var usados = 0;
    for (var h = 1; h <= 6; h++) {
      final bin = (h * f / binHz).round();
      if (bin >= pot.length - 1) break;
      score += math.log(pot[bin] + 1e-9);
      usados++;
    }
    if (usados < 3) continue;
    notas[f] = score / usados;
    if (notas[f] > melhor) melhor = notas[f];
  }
  for (var f = 70; f <= 260; f++) {
    if (notas[f] >= melhor - 1.2) return f;
  }
  for (var f = 70; f <= 350; f++) {
    if (notas[f] == melhor) return f;
  }
  return 0;
}

double cossenoVoz(List<double> a, List<double> b) {
  if (a.length != b.length || a.isEmpty) return 0.0;
  var dot = 0.0;
  var na = 0.0;
  var nb = 0.0;
  for (var i = 0; i < a.length; i++) {
    final x = a[i];
    final y = b[i];
    dot += x * y;
    na += x * x;
    nb += y * y;
  }
  if (na == 0 || nb == 0) return 0.0;
  return (dot / math.sqrt(na * nb)).clamp(-1.0, 1.0);
}

double similaridadeVoz(dynamic perfilA, dynamic perfilB) {
  final a = _vetorDe(perfilA);
  final b = _vetorDe(perfilB);
  if (a.length != b.length || a.length < 59) {
    return (0.5 + 0.5 * cossenoVoz(a, b)).clamp(0.0, 1.0);
  }
  final espectral = (0.5 + 0.5 * cossenoVoz(a.sublist(0, 48), b.sublist(0, 48))).clamp(0.0, 1.0);
  double gauss(double dif, double escala) => math.exp(-math.pow(dif / escala, 2));
  final f0a = a[48] * 300;
  final f0b = b[48] * 300;
  final f0 = (f0a > 20 && f0b > 20) ? gauss(math.log(f0a / f0b), 0.22) : 0.5;
  final cent = gauss((a[54] - b[54]) * 4000, 900);
  final zcr = gauss(a[53] - b[53], 0.08);
  var form = 0.0;
  for (var k = 0; k < 3; k++) {
    form += gauss((a[56 + k] - b[56 + k]) * 4000, 220);
  }
  form /= 3;
  return (0.32 * espectral + 0.28 * form + 0.18 * f0 + 0.11 * cent + 0.11 * zcr).clamp(0.0, 1.0);
}

List<double> _paraDouble(dynamic lista) {
  if (lista is! List) return <double>[];
  final saida = <double>[];
  for (final x in lista) {
    if (x is num) saida.add(x.toDouble());
  }
  return saida;
}

List<double> _vetorDe(dynamic p) {
  if (p is List) return _paraDouble(p);
  if (p is Map) return _paraDouble(p['v']);
  return <double>[];
}

/// Um perfil pode guardar várias vozes em `vozes`/`vetores` além do vetor médio em `v`.
List<List<double>> _vetoresDe(dynamic p) {
  if (p == null) return const [];
  if (p is List && p.isNotEmpty && p.first is num) return [_paraDouble(p)];
  if (p is Map) {
    final saida = <List<double>>[];
    for (final campo in const ['vozes', 'vetores']) {
      final lista = p[campo];
      if (lista is List) {
        for (final item in lista) {
          final v = item is Map ? _vetorDe(item) : _paraDouble(item);
          if (v.isNotEmpty) saida.add(v);
        }
      }
    }
    if (saida.isNotEmpty) return saida;
  }
  final v = _vetorDe(p);
  return v.isEmpty ? const [] : [v];
}

/// Escolhe a voz mais parecida do perfil: mudança de tom ou microfone não derruba a pessoa.
double _similaridadePerfil(dynamic perfil, dynamic amostra) {
  final vetores = _vetoresDe(perfil);
  if (vetores.isEmpty) return 0.0;
  var melhor = -1.0;
  for (final v in vetores) {
    final s = similaridadeVoz(v, amostra);
    if (s > melhor) melhor = s;
  }
  return melhor < 0 ? 0.0 : melhor;
}

Map<String, dynamic> compararVoz(dynamic perfil, dynamic amostra, {double limiar = 0.72, double? margem}) {
  final m = margem ?? 0.05;
  final sim = similaridadeVoz(perfil, amostra);
  final q = (amostra is Map) ? amostra['qualidade'] : null;
  final problemas = <String>[];
  if (q is Map && q['ok'] != true) {
    problemas.addAll((q['problemas'] as List?)?.cast<String>() ?? ['Amostra com qualidade insuficiente.']);
    return {'estado': 'inconclusivo', 'similaridade': sim, 'confianca': 0.0, 'motivos': problemas};
  }
  if (sim >= math.min(0.97, limiar + m)) {
    return {'estado': 'compativel', 'similaridade': sim, 'confianca': math.min(1.0, sim), 'motivos': <String>[]};
  }
  if (sim <= math.max(0.02, limiar - m)) {
    problemas.add('Similaridade abaixo do limiar (${(limiar * 100).round()}%).');
    return {'estado': 'diferente', 'similaridade': sim, 'confianca': math.min(1.0, 1 - sim), 'motivos': problemas};
  }
  problemas.add('Similaridade próxima do limiar; há risco de erro.');
  return {'estado': 'inconclusivo', 'similaridade': sim, 'confianca': 0.0, 'motivos': problemas};
}

Map<String, dynamic> identificarVoz(List<dynamic> perfis, dynamic amostra, {double limiar = 0.72, double? margem}) {
  final mg = margem ?? 0.06;
  final lista = perfis.where((p) => _vetoresDe(p).isNotEmpty).toList();
  if (lista.isEmpty) {
    return {'estado': 'sem-perfil', 'similaridade': 0.0, 'motivos': ['Nenhum perfil vocal cadastrado.']};
  }
  if (amostra is Map && amostra['qualidade'] is Map && (amostra['qualidade'] as Map)['ok'] != true) {
    return {'estado': 'inconclusivo', 'similaridade': 0.0, 'motivos': (amostra['qualidade'] as Map)['problemas'] ?? <String>[]};
  }
  final scores = lista.map((p) {
    final nome = (p is Map && p['nome'] != null) ? p['nome'].toString() : (p is Map ? p['id'].toString() : p.toString());
    final id = (p is Map) ? p['id'] : null;
    return <String, dynamic>{'id': id, 'nome': nome, 'sim': _similaridadePerfil(p, amostra)};
  }).toList()
    ..sort((a, b) => (b['sim'] as double).compareTo(a['sim'] as double));
  final melhor = scores.first;
  final segundo = scores.length > 1 ? scores[1] : null;
  if ((melhor['sim'] as double) < limiar) {
    return {
      'estado': 'diferente',
      'id': null,
      'nome': null,
      'similaridade': double.parse((melhor['sim'] as double).toStringAsFixed(3)),
      'margem': segundo != null ? double.parse(((melhor['sim'] as double) - (segundo['sim'] as double)).toStringAsFixed(3)) : null,
      'candidatos': scores,
      'motivos': ['Nenhum perfil passou do limiar.'],
    };
  }
  if (segundo != null && (melhor['sim'] as double) - (segundo['sim'] as double) < mg) {
    final diff = (melhor['sim'] as double) - (segundo['sim'] as double);
    return {
      'estado': 'inconclusivo',
      'id': null,
      'nome': null,
      'similaridade': double.parse((melhor['sim'] as double).toStringAsFixed(3)),
      'margem': double.parse(diff.toStringAsFixed(3)),
      'candidatos': scores,
      // Quem ficou perto do primeiro: a tela mostra os nomes em vez de escolher um.
      'ambiguos': scores.where((c) => (melhor['sim'] as double) - (c['sim'] as double) < mg).take(4).toList(),
      'motivos': ['Dois perfis ficaram próximos; não vou adivinhar.'],
    };
  }
  return {
    'estado': 'compativel',
    'id': melhor['id'],
    'nome': melhor['nome'],
    'similaridade': double.parse((melhor['sim'] as double).toStringAsFixed(3)),
    'margem': segundo != null ? double.parse(((melhor['sim'] as double) - (segundo['sim'] as double)).toStringAsFixed(3)) : null,
    'candidatos': scores,
    'motivos': <String>[],
  };
}

/// Diagnóstico para o cadastro: a voz nova já pertence a alguém cadastrado?
/// Ajuda a evitar a mesma voz em duas pessoas e a confusão na identificação.
Map<String, dynamic> diagnosticarCadastroVoz(List<dynamic> perfis, dynamic amostra,
    {double limiar = 0.72, double? margem}) {
  final mg = margem ?? 0.06;
  final lista = perfis.where((p) => _vetoresDe(p).isNotEmpty).toList();
  if (amostra is Map && amostra['qualidade'] is Map && (amostra['qualidade'] as Map)['ok'] != true) {
    return {
      'estado': 'inconclusivo',
      'conflitos': <Map<String, dynamic>>[],
      'sugestao': 'repetir',
      'motivos': (amostra['qualidade'] as Map)['problemas'] ?? <String>['Amostra com qualidade insuficiente.'],
    };
  }
  if (lista.isEmpty) {
    return {'estado': 'livre', 'conflitos': <Map<String, dynamic>>[], 'sugestao': 'novo', 'motivos': <String>[]};
  }
  final scores = lista.map((p) {
    final nome = (p is Map && p['nome'] != null) ? p['nome'].toString() : (p is Map ? p['id'].toString() : p.toString());
    final id = (p is Map) ? p['id'] : null;
    return <String, dynamic>{'id': id, 'nome': nome, 'sim': _similaridadePerfil(p, amostra)};
  }).toList()
    ..sort((a, b) => (b['sim'] as double).compareTo(a['sim'] as double));
  Map<String, dynamic> resumo(Map<String, dynamic> c) => {
        'id': c['id'],
        'nome': c['nome'],
        'similaridade': double.parse((c['sim'] as double).toStringAsFixed(3)),
      };
  final acima = scores.where((c) => (c['sim'] as double) >= limiar).toList();
  if (acima.isNotEmpty) {
    final ambiguo = acima.length > 1 && ((acima[0]['sim'] as double) - (acima[1]['sim'] as double)) < mg;
    final conflitos = acima.take(4).map(resumo).toList();
    final nomes = conflitos.map((c) => c['nome']).join(', ');
    return {
      'estado': ambiguo ? 'ambiguo' : 'compativel',
      'conflitos': conflitos,
      'sugestao': ambiguo ? 'revisar' : 'atualizar',
      'motivos': [
        ambiguo
            ? 'Esta voz ficou próxima de mais de um perfil ($nomes); não grave sem conferir.'
            : 'Esta voz já está cadastrada para $nomes. Se for a mesma pessoa, use o perfil dela.'
      ],
    };
  }
  final perto = scores.where((c) {
    final s = c['sim'] as double;
    return s < limiar && s >= (limiar - 0.10).clamp(0.0, 1.0);
  }).toList();
  if (perto.isNotEmpty) {
    final conflitos = perto.take(4).map(resumo).toList();
    return {
      'estado': 'parecido',
      'conflitos': conflitos,
      'sugestao': 'confirmar',
      'motivos': ['Similaridade próxima de ${conflitos.first['nome']}; confirme antes de salvar.'],
    };
  }
  return {'estado': 'diferente', 'conflitos': <Map<String, dynamic>>[], 'sugestao': 'novo', 'motivos': <String>[]};
}

Map<String, dynamic> pistaReplayVoz(Map<String, dynamic> analise) {
  final m = analise['metricas'];
  final q = analise['qualidade'];
  if (m is! Map || q is! Map) return {'suspeita': false, 'motivo': ''};
  final pausa = q['pausaRatio'] ?? m['pausaRatio'];
  final suspeita = (q['snrDb'] is num && (q['snrDb'] as num) > 38) &&
      (m['pitchDesvio'] is num && (m['pitchDesvio'] as num) < 1.5) &&
      (pausa is num && pausa < 0.08);
  return {
    'suspeita': suspeita,
    'motivo': suspeita ? 'Sinal muito limpo e pitch quase sem variação: pode ser reprodução, mas isso não é prova.' : '',
  };
}

/// Número mínimo de amostras para considerar um cadastro de voz válido.
const int minAmostrasEnrolamentoVoz = 3;
const int minAmostrasEnrolamento = minAmostrasEnrolamentoVoz;

/// Mescla várias análises do mesmo locutor em um único perfil médio, ponderando
/// pela qualidade da captura (SNR e duração). Permite cadastro incremental.
Map<String, dynamic>? mesclarAmostrasVoz(List<dynamic> analises) {
  final lista = analises.where((a) {
    if (a is! Map) return false;
    final v = a['v'];
    return v is List && v.length == dimVoz;
  }).toList();
  if (lista.isEmpty) return null;
  final pesos = lista.map((a) {
    final q = (a is Map && a['qualidade'] is Map) ? a['qualidade'] as Map : <String, dynamic>{};
    final snr = (q['snrDb'] is num) ? (q['snrDb'] as num).toDouble() : 0.0;
    final fala = (q['falaSeg'] is num) ? (q['falaSeg'] as num).toDouble() : 0.0;
    return math.max(0.25, math.min(3.0, 1 + snr / 30 + fala / 4));
  }).toList();
  final somaPeso = pesos.fold<double>(0.0, (a, b) => a + b);
  final denom = somaPeso == 0 ? 1.0 : somaPeso;
  final media = List<double>.filled(dimVoz, 0.0);
  for (var idx = 0; idx < lista.length; idx++) {
    final v = (lista[idx] as Map)['v'] as List;
    for (var i = 0; i < dimVoz; i++) {
      media[i] += ((v[i] as num).toDouble()) * pesos[idx] / denom;
    }
  }
  final melhorQualidade = lista.reduce((a, b) {
    final qa = (a is Map && a['qualidade'] is Map) ? a['qualidade'] as Map : <String, dynamic>{};
    final qb = (b is Map && b['qualidade'] is Map) ? b['qualidade'] as Map : <String, dynamic>{};
    final sa = (qa['snrDb'] is num) ? (qa['snrDb'] as num).toDouble() : 0.0;
    final sb = (qb['snrDb'] is num) ? (qb['snrDb'] as num).toDouble() : 0.0;
    return sa >= sb ? a : b;
  });
  return {
    'v': media.map((x) => double.parse(x.toStringAsFixed(6))).toList(),
    'dim': dimVoz,
    'versao': versaoVozMotor,
    'amostras': lista.length,
    'qualidade': (melhorQualidade is Map && melhorQualidade['qualidade'] is Map)
        ? melhorQualidade['qualidade']
        : <String, dynamic>{},
    'metricas': {'mescladoDe': lista.length},
  };
}

Map<String, dynamic>? mesclarAmostras(List<dynamic> analises) =>
    mesclarAmostrasVoz(analises);

bool enrolamentoValidoVoz(List<dynamic> analises) {
  if (analises.length < minAmostrasEnrolamentoVoz) return false;
  return analises.every((a) {
    if (a is! Map) return false;
    final q = a['qualidade'];
    return q is Map && q['ok'] == true;
  });
}

bool enrolamentoValido(List<dynamic> analises) => enrolamentoValidoVoz(analises);

// ---------------------------------------------------------------------------
// Motor neural de locutor — paridade com `voz_motor.js` (criarMotorNeural).
// A decisão é pura; o ONNX entra por `extrair(amostra)`, injetado de fora.
// ---------------------------------------------------------------------------

const double neuralLimiarVoz = 0.3;
const double neuralMinSegundosVoz = 0.8;
const String neuralModeloVoz = 'voxceleb_resnet34_LM.onnx';
const double neuralMargemVoz = 0.06;

/// Erro de embedding ou de modelo neural. `codigo` segue o contrato do JS:
/// `embedding`, `indisponivel`, `sem-modelo` ou `onnx-ausente`.
class ErroEmbeddingNeural implements Exception {
  ErroEmbeddingNeural(this.mensagem, [this.codigo = 'embedding']);

  final String mensagem;
  final String codigo;

  @override
  String toString() => mensagem;
}

List<double> _validarEmbeddingNeural(dynamic vetor, String rotulo) {
  if (vetor is! List || vetor.isEmpty) {
    throw ErroEmbeddingNeural('$rotulo vazio ou inválido.');
  }
  final saida = <double>[];
  var norma = 0.0;
  for (final item in vetor) {
    final n = (item is num && item.toDouble().isFinite) ? item.toDouble() : null;
    if (n == null) throw ErroEmbeddingNeural('$rotulo tem valor inválido.');
    saida.add(n);
    norma += n * n;
  }
  if (!(norma > 0)) throw ErroEmbeddingNeural('$rotulo é todo zero.');
  return saida;
}

/// Cosseno entre dois embeddings neurais; lança [ErroEmbeddingNeural] se inválidos.
double cossenoNeural(dynamic a, dynamic b) {
  final va = _validarEmbeddingNeural(a, 'Embedding do perfil');
  final vb = _validarEmbeddingNeural(b, 'Embedding da amostra');
  if (va.length != vb.length) {
    throw ErroEmbeddingNeural('Embeddings com dimensões diferentes.');
  }
  return cossenoVoz(va, vb);
}

/// Média de N embeddings do mesmo locutor (enroll = média dos clipes).
List<double> mediaEmbeddings(List<dynamic> lista) {
  if (lista.isEmpty) throw ErroEmbeddingNeural('Lista de embeddings vazia.');
  final vetores = <List<double>>[];
  for (var i = 0; i < lista.length; i++) {
    vetores.add(_validarEmbeddingNeural(lista[i], 'Embedding $i'));
  }
  final dim = vetores.first.length;
  for (final v in vetores) {
    if (v.length != dim) {
      throw ErroEmbeddingNeural('Embeddings com dimensões diferentes.');
    }
  }
  final media = List<double>.filled(dim, 0.0);
  for (final v in vetores) {
    for (var i = 0; i < dim; i++) {
      media[i] += v[i] / vetores.length;
    }
  }
  return media.map((x) => double.parse(x.toStringAsFixed(6))).toList();
}

List<double> _listaEmbeddingBruta(dynamic v) {
  if (v is! List) return const [];
  final out = <double>[];
  for (final x in v) {
    out.add(x is num ? x.toDouble() : double.nan);
  }
  return out;
}

List<List<double>> _vetoresNeurais(dynamic perfil) {
  if (perfil == null) return const [];
  final lista = <List<double>>[];
  if (perfil is List) {
    if (perfil.isEmpty) return const [];
    if (perfil.first is num) return [_paraDouble(perfil)];
    for (final item in perfil) {
      final v = (item is Map && item['v'] != null) ? item['v'] : item;
      final d = _listaEmbeddingBruta(v);
      if (d.isNotEmpty) lista.add(d);
    }
    return lista;
  }
  if (perfil is! Map) return const [];
  for (final v in _vetoresDe(perfil)) {
    lista.add(v);
  }
  for (final campo in const ['embedding', 'embeddings', 'neural']) {
    final valor = perfil[campo];
    if (valor == null) continue;
    if (valor is List && valor.isNotEmpty && valor.first is num) {
      final d = _listaEmbeddingBruta(valor);
      if (d.isNotEmpty) lista.add(d);
      continue;
    }
    if (valor is List) {
      for (final item in valor) {
        final v = (item is Map && item['v'] != null) ? item['v'] : item;
        final d = _listaEmbeddingBruta(v);
        if (d.isNotEmpty) lista.add(d);
      }
    } else if (valor is Map && valor['v'] != null) {
      final d = _listaEmbeddingBruta(valor['v']);
      if (d.isNotEmpty) lista.add(d);
    }
  }
  return lista;
}

double? _numeroNeural(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v);
  return null;
}

double? _duracaoDaAmostraNeural(dynamic amostra, Map? opcoes) {
  final o = opcoes ?? const {};
  if (o['duracaoSeg'] != null) {
    final d = _numeroNeural(o['duracaoSeg']);
    return (d != null && d.isFinite && d >= 0) ? d : null;
  }
  if (amostra is List) {
    final sr = _numeroNeural(o['sampleRate']) ?? srAlvoVoz.toDouble();
    return sr > 0 ? amostra.length / sr : null;
  }
  if (amostra is! Map) return null;
  dynamic valor = amostra['duracaoSeg'];
  if (valor == null && amostra['qualidade'] is Map) {
    final q = amostra['qualidade'] as Map;
    if (q['passthrough'] == true) return 0;
    valor = q['falaSeg'];
  }
  valor ??= amostra['falaSeg'];
  valor ??= amostra['segundos'];
  final n = _numeroNeural(valor);
  return (n != null && n.isFinite && n >= 0) ? n : null;
}

double _arredondarNeural(double x, [int casas = 3]) =>
    double.parse(x.toStringAsFixed(casas));

/// Motor neural de locutor: compara/identifica por embeddings e cai no motor
/// atual quando o ONNX falta. Espelha `criarMotorNeural` do JS.
class MotorNeural {
  MotorNeural._(
    this._extrair,
    this.motorAtual,
    this.limiarPadrao,
    this.minSegPadrao,
    this.margemPadrao,
    this.modelo,
    this._desligado,
  );

  final dynamic Function(dynamic)? _extrair;
  final dynamic motorAtual;
  final double limiarPadrao;
  final double minSegPadrao;
  final double margemPadrao;
  final String modelo;
  final bool _desligado;

  bool neuralDisponivel() => !_desligado && _extrair != null;

  /// Mesmo nome do contrato JS (`motor.disponivel()`).
  bool disponivel() => neuralDisponivel();

  double get limiar => limiarPadrao;
  double get minSegundos => minSegPadrao;
  double get margem => margemPadrao;

  String motorAtivo() {
    if (neuralDisponivel()) return 'neural';
    if (motorAtual != null) {
      try { if (motorAtual.comparar != null) return 'atual'; } catch (_) {}
      try { if (motorAtual.identificar != null) return 'atual'; } catch (_) {}
    }
    return 'nenhum';
  }

  double _resolverLimiar(dynamic valor) {
    if (valor == null) return limiarPadrao;
    final n = _numeroNeural(valor);
    return (n != null && n.isFinite && n >= 0 && n <= 1) ? n : limiarPadrao;
  }

  double _resolverMinSeg(dynamic valor) {
    if (valor == null) return minSegPadrao;
    final n = _numeroNeural(valor);
    return (n != null && n.isFinite && n >= 0) ? n : minSegPadrao;
  }

  double _resolverMargem(dynamic valor) {
    if (valor == null) return margemPadrao;
    final n = _numeroNeural(valor);
    return (n != null && n.isFinite && n >= 0) ? n : margemPadrao;
  }

  String _mensagemErro(dynamic e) {
    final s = (e is ErroEmbeddingNeural) ? e.mensagem : (e?.toString() ?? 'erro desconhecido');
    return s.length > 160 ? s.substring(0, 160) : s;
  }

  bool _ehIndisponivel(dynamic e) {
    if (e is! ErroEmbeddingNeural) return false;
    return const ['indisponivel', 'sem-modelo', 'onnx-ausente'].contains(e.codigo);
  }

  Map<String, dynamic> _semJulgamento(double duracao, double limiar,
      [Map<String, dynamic>? extra]) {
    final minTxt = minSegPadrao.toStringAsFixed(1).replaceAll('.', ',');
    final r = <String, dynamic>{
      'estado': 'sem-julgamento',
      'passou': true,
      'julgado': false,
      'decisao': 'passar',
      'motor': 'curto',
      'similaridade': null,
      'confianca': 0,
      'duracaoSeg': _arredondarNeural(duracao),
      'limiar': limiar,
      'motivos': <String>[
        'Clipe com menos de $minTxt s: passa sem julgamento, como comando curto de confirmação.',
      ],
    };
    if (extra != null) r.addAll(extra);
    return r;
  }

  Map<String, dynamic> _inconclusivo(List<String> motivos,
      [Map<String, dynamic>? extra]) {
    final r = <String, dynamic>{
      'estado': 'inconclusivo',
      'julgado': true,
      'motor': 'neural',
      'fallback': false,
      'similaridade': 0,
      'confianca': 0,
      'motivos': motivos,
    };
    if (extra != null) r.addAll(extra);
    return r;
  }

  Map<String, dynamic> _fallback(
      String metodo, List<dynamic> args, Map? chamada, String motivo) {
    final extraId = metodo == 'identificar'
        ? <String, dynamic>{'id': null, 'nome': null}
        : <String, dynamic>{};
    bool existeMetodo() {
      if (motorAtual == null) return false;
      try {
        final f = metodo == 'identificar' ? motorAtual.identificar : motorAtual.comparar;
        return f != null;
      } catch (_) {
        return false;
      }
    }

    if (!existeMetodo()) {
      return _inconclusivo([
        '$motivo O motor atual também não está disponível; não vou adivinhar.',
      ], {
        'motor': 'nenhum',
        'fallback': false,
        'fallbackMotivo': motivo,
        ...extraId,
      });
    }
    final opcoesFallback = (chamada != null && chamada['fallback'] is Map)
        ? Map<String, dynamic>.from(chamada['fallback'] as Map)
        : <String, dynamic>{};
    try {
      dynamic r;
      if (metodo == 'identificar') {
        r = motorAtual.identificar(args[0], args[1], opcoesFallback);
      } else {
        r = motorAtual.comparar(args[0], args[1], opcoesFallback);
      }
      if (r is! Map) {
        return _inconclusivo([
          '$motivo O motor atual não retornou decisão.',
        ], {
          'motor': 'atual',
          'fallback': true,
          'fallbackMotivo': motivo,
          ...extraId,
        });
      }
      return <String, dynamic>{
        ...Map<String, dynamic>.from(r),
        'motor': 'atual',
        'fallback': true,
        'fallbackMotivo': motivo,
        'julgado': true,
        'limiarNeural': limiarPadrao,
      };
    } catch (e) {
      return _inconclusivo([
        '$motivo O motor atual falhou: ${_mensagemErro(e)}.',
      ], {
        'motor': 'atual',
        'fallback': true,
        'fallbackMotivo': motivo,
        ...extraId,
      });
    }
  }

  List<double> _extrairAmostra(dynamic amostra) {
    final emb = _extrair!(amostra);
    if (emb == null) {
      throw ErroEmbeddingNeural(
        'O modelo neural não retornou embedding (modelo ausente ou áudio sem fala).',
        'indisponivel',
      );
    }
    return _validarEmbeddingNeural(emb, 'Embedding da amostra');
  }

  Map<String, dynamic> comparar(dynamic perfil, dynamic amostra,
      [Map<String, dynamic>? opcoesChamada]) {
    final c = opcoesChamada ?? const <String, dynamic>{};
    final limiar = _resolverLimiar(c['limiar']);
    final minSeg = _resolverMinSeg(c['minSegundos']);
    final duracao = _duracaoDaAmostraNeural(amostra, c);
    if (duracao != null && duracao < minSeg) {
      return _semJulgamento(duracao, limiar);
    }
    if (!neuralDisponivel()) {
      return _fallback('comparar', [perfil, amostra], c,
          'Modelo neural (ONNX) ausente: usei o motor atual.');
    }
    List<double> emb;
    try {
      emb = _extrairAmostra(amostra);
    } catch (e) {
      if (_ehIndisponivel(e)) {
        return _fallback('comparar', [perfil, amostra], c,
            'Modelo neural indisponível: usei o motor atual.');
      }
      return _inconclusivo([
        'O motor neural não conseguiu analisar a amostra: ${_mensagemErro(e)}.',
      ]);
    }
    final vetores = _vetoresNeurais(perfil);
    if (vetores.isEmpty) {
      return _inconclusivo(<String>['Perfil sem embedding neural cadastrado.']);
    }
    var melhor = -2.0;
    var validos = 0;
    var ultimoErro = '';
    for (final v in vetores) {
      try {
        final s = cossenoNeural(v, emb);
        validos++;
        if (s > melhor) melhor = s;
      } catch (e) {
        ultimoErro = _mensagemErro(e);
      }
    }
    if (validos == 0) {
      return _inconclusivo(<String>[
        'Nenhum embedding do perfil pôde ser comparado: $ultimoErro.',
      ]);
    }
    final sim = melhor.clamp(-1.0, 1.0).toDouble();
    final arredondado = _arredondarNeural(sim);
    if (sim >= limiar) {
      return <String, dynamic>{
        'estado': 'compativel',
        'julgado': true,
        'motor': 'neural',
        'fallback': false,
        'similaridade': arredondado,
        'confianca': sim.clamp(0.0, 1.0).toDouble(),
        'limiar': limiar,
        'limiarNeural': limiarPadrao,
        'motivos': <String>[],
      };
    }
    return <String, dynamic>{
      'estado': 'diferente',
      'julgado': true,
      'motor': 'neural',
      'fallback': false,
      'similaridade': arredondado,
      'confianca': (1 - sim).clamp(0.0, 1.0).toDouble(),
      'limiar': limiar,
      'limiarNeural': limiarPadrao,
      'motivos': <String>[
        'Similaridade abaixo do limiar neural (${(limiar * 100).round()}%).',
      ],
    };
  }

  Map<String, dynamic> identificar(List<dynamic> perfis, dynamic amostra,
      [Map<String, dynamic>? opcoesChamada]) {
    final c = opcoesChamada ?? const <String, dynamic>{};
    final limiar = _resolverLimiar(c['limiar']);
    final minSeg = _resolverMinSeg(c['minSegundos']);
    final margem = _resolverMargem(c['margem']);
    final duracao = _duracaoDaAmostraNeural(amostra, c);
    if (duracao != null && duracao < minSeg) {
      return _semJulgamento(duracao, limiar, {'id': null, 'nome': null});
    }
    if (!neuralDisponivel()) {
      return _fallback('identificar', [perfis, amostra], c,
          'Modelo neural (ONNX) ausente: usei o motor atual.');
    }
    List<double> emb;
    try {
      emb = _extrairAmostra(amostra);
    } catch (e) {
      if (_ehIndisponivel(e)) {
        return _fallback('identificar', [perfis, amostra], c,
            'Modelo neural indisponível: usei o motor atual.');
      }
      return _inconclusivo([
        'O motor neural não conseguiu analisar a amostra: ${_mensagemErro(e)}.',
      ], {'id': null, 'nome': null});
    }
    final lista = perfis
        .where((p) => p != null && _vetoresNeurais(p).isNotEmpty)
        .toList();
    if (lista.isEmpty) {
      return <String, dynamic>{
        'estado': 'sem-perfil',
        'julgado': true,
        'motor': 'neural',
        'fallback': false,
        'id': null,
        'nome': null,
        'similaridade': 0,
        'motivos': <String>['Nenhum perfil com embedding neural cadastrado.'],
      };
    }
    final scores = <Map<String, dynamic>>[];
    for (var idx = 0; idx < lista.length; idx++) {
      final p = lista[idx];
      var melhor = -2.0;
      var validos = 0;
      for (final v in _vetoresNeurais(p)) {
        try {
          final s = cossenoNeural(v, emb);
          validos++;
          if (s > melhor) melhor = s;
        } catch (_) {
          // vetor inválido fica fora
        }
      }
      if (validos > 0) {
        final id = p is Map ? p['id'] : p;
        final nome = p is Map ? (p['nome'] ?? p['id']) : p;
        scores.add({'id': id, 'nome': nome, 'sim': melhor, '_ordem': idx});
      }
    }
    if (scores.isEmpty) {
      return _inconclusivo(<String>[
        'Nenhum embedding de perfil pôde ser comparado.',
      ], {'id': null, 'nome': null});
    }
    scores.sort((a, b) {
      final d = (b['sim'] as double).compareTo(a['sim'] as double);
      if (d != 0) return d;
      return (a['_ordem'] as int).compareTo(b['_ordem'] as int);
    });
    final primeiro = scores[0];
    final segundo = scores.length > 1 ? scores[1] : null;
    Map<String, dynamic> resumo(Map<String, dynamic> c2) => {
          'id': c2['id'],
          'nome': c2['nome'],
          'sim': _arredondarNeural(c2['sim'] as double),
        };
    final candidatos = scores.map(resumo).toList();
    final simPrimeiro = primeiro['sim'] as double;
    if (simPrimeiro < limiar) {
      return <String, dynamic>{
        'estado': 'diferente',
        'julgado': true,
        'motor': 'neural',
        'fallback': false,
        'id': null,
        'nome': null,
        'similaridade': _arredondarNeural(simPrimeiro),
        'margem': segundo != null
            ? _arredondarNeural(simPrimeiro - (segundo['sim'] as double))
            : null,
        'candidatos': candidatos,
        'limiar': limiar,
        'limiarNeural': limiarPadrao,
        'motivos': <String>[
          'Nenhum perfil passou do limiar neural (${(limiar * 100).round()}%).',
        ],
      };
    }
    if (segundo != null && simPrimeiro - (segundo['sim'] as double) < margem) {
      final diff = simPrimeiro - (segundo['sim'] as double);
      return <String, dynamic>{
        'estado': 'inconclusivo',
        'julgado': true,
        'motor': 'neural',
        'fallback': false,
        'id': null,
        'nome': null,
        'similaridade': _arredondarNeural(simPrimeiro),
        'margem': _arredondarNeural(diff),
        'candidatos': candidatos,
        'ambiguos': scores
            .where((c2) => simPrimeiro - (c2['sim'] as double) < margem)
            .take(4)
            .map(resumo)
            .toList(),
        'limiar': limiar,
        'limiarNeural': limiarPadrao,
        'motivos': <String>[
          'Dois perfis ficaram próximos no motor neural; não vou adivinhar.',
        ],
      };
    }
    return <String, dynamic>{
      'estado': 'compativel',
      'julgado': true,
      'motor': 'neural',
      'fallback': false,
      'id': primeiro['id'],
      'nome': primeiro['nome'],
      'similaridade': _arredondarNeural(simPrimeiro),
      'margem': segundo != null
          ? _arredondarNeural(simPrimeiro - (segundo['sim'] as double))
          : null,
      'candidatos': candidatos,
      'limiar': limiar,
      'limiarNeural': limiarPadrao,
      'motivos': <String>[],
    };
  }
}

/// Cria o motor neural. `extrair` recebe a amostra e devolve o embedding
/// (ou `null` quando o modelo está ausente). `motorAtual` é opcional e precisa
/// ter `comparar`/`identificar`; recebe as mesmas opções de fallback do JS.
MotorNeural criarMotorNeural({
  dynamic Function(dynamic)? extrair,
  dynamic motorAtual,
  dynamic limiar,
  dynamic minSegundos,
  dynamic margem,
  dynamic modelo,
  dynamic disponivel,
  dynamic onnx,
}) {
  var limiarPadrao = _numeroNeural(limiar) ?? double.nan;
  if (!limiarPadrao.isFinite || limiarPadrao < 0 || limiarPadrao > 1) {
    limiarPadrao = neuralLimiarVoz;
  }
  var minSegPadrao = _numeroNeural(minSegundos) ?? double.nan;
  if (!minSegPadrao.isFinite || minSegPadrao < 0) {
    minSegPadrao = neuralMinSegundosVoz;
  }
  var margemPadrao = margem == null ? neuralMargemVoz : (_numeroNeural(margem) ?? double.nan);
  if (!margemPadrao.isFinite || margemPadrao < 0) {
    margemPadrao = neuralMargemVoz;
  }
  final modeloFinal = (modelo is String && modelo.trim().isNotEmpty)
      ? modelo.trim()
      : neuralModeloVoz;
  final desligado = disponivel == false || onnx == false || modelo == false;
  return MotorNeural._(
    extrair,
    motorAtual,
    limiarPadrao,
    minSegPadrao,
    margemPadrao,
    modeloFinal,
    desligado,
  );
}

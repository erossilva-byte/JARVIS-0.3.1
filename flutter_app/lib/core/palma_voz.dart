/// Detector de palma em Dart puro — paridade com `criarDetectorPalma` e
/// `detectarPalma` de `escuta_voz.js`.
///
/// Não é só volume: exige silêncio antes, subida quase instantânea até o pico e
/// queda rápida, com tempo refratário para uma palma não disparar duas vezes.
/// Puro: recebe blocos de amostras; sem microfone, sem Flutter.
library;

import 'dart:math' as math;

const double dbMinimoPalma = -100.0;

double _jsRound(double x) => (x + 0.5).floorToDouble();

/// Nível RMS em dBFS e pico absoluto de um bloco de amostras.
({double db, double pico}) nivelAudioPalma(List<double> amostras) {
  if (amostras.isEmpty) return (db: dbMinimoPalma, pico: 0.0);
  var soma = 0.0;
  var pico = 0.0;
  for (final v in amostras) {
    soma += v * v;
    final a = v.abs();
    if (a > pico) pico = a;
  }
  final rms = math.sqrt(soma / amostras.length);
  var db = 20 * math.log(rms > 0 ? rms : 1e-10) / math.ln10;
  if (db < dbMinimoPalma) db = dbMinimoPalma;
  if (db > 0) db = 0;
  return (
    db: _jsRound(db * 10) / 10,
    pico: _jsRound(pico * 1000) / 1000,
  );
}

/// Detector incremental de palma. Alimente com blocos de amostras.
class DetectorPalma {
  DetectorPalma({
    double? limiarPico,
    double? subidaDb,
    double? quedaMs,
    double? silencioAntesMs,
    double? refratarioMs,
    double? ruidoInicialDb,
  })  : limiarPico = (limiarPico != null && limiarPico.isFinite) ? limiarPico : 0.35,
        subidaDb = (subidaDb != null && subidaDb.isFinite) ? subidaDb : 18,
        quedaMs = math.max(20, (quedaMs != null && quedaMs != 0) ? quedaMs : 140),
        silencioAntesMs =
            math.max(20, (silencioAntesMs != null && silencioAntesMs != 0) ? silencioAntesMs : 60),
        refratarioMs =
            math.max(0, (refratarioMs != null && refratarioMs != 0) ? refratarioMs : 700),
        _pisoDb = (ruidoInicialDb != null && ruidoInicialDb.isFinite) ? ruidoInicialDb : -60;

  final double limiarPico;
  final double subidaDb;
  final double quedaMs;
  final double silencioAntesMs;
  final double refratarioMs;

  double _pisoDb;
  String _estado = 'repouso'; // repouso | pico
  double _repousoMs = 0;
  double _picoDb = -100;
  double _pico = 0;
  double _tPico = 0;
  double _t = 0;
  double _ultimaPalma = double.negativeInfinity;

  /// Processa um bloco. Devolve `palma`, `pico`, `db`, `ruidoDb` e `emMs`.
  Map<String, dynamic> processar(List<double> amostras, [double? taxa]) {
    final taxaSegura = (taxa != null && taxa > 0) ? taxa : 48000.0;
    final n = nivelAudioPalma(amostras);
    final durMs = (amostras.isEmpty ? 0 : amostras.length) / taxaSegura * 1000;
    _t += durMs;
    var evento = false;
    if (_estado == 'repouso') {
      final forte = n.pico >= limiarPico && (n.db - _pisoDb) >= subidaDb;
      if (forte) {
        if (_repousoMs >= silencioAntesMs) {
          _estado = 'pico';
          _picoDb = n.db;
          _pico = n.pico;
          _tPico = _t;
        }
        _repousoMs = 0;
      } else {
        _repousoMs += durMs;
        if (n.db < _pisoDb + 10) _pisoDb = _pisoDb * 0.95 + n.db * 0.05;
      }
    } else {
      final desde = _t - _tPico;
      if (desde > quedaMs) {
        _estado = 'repouso';
        _repousoMs = 0;
      } else if (n.db < _picoDb - 6) {
        if (_t - _ultimaPalma >= refratarioMs) {
          evento = true;
          _ultimaPalma = _t;
        }
        _estado = 'repouso';
        _repousoMs = 0;
      }
    }
    return <String, dynamic>{
      'palma': evento,
      'pico': evento ? _pico : n.pico,
      'db': n.db,
      'ruidoDb': _jsRound(_pisoDb * 10) / 10,
      'emMs': _jsRound(_t).toInt(),
    };
  }

  /// Estado atual: `estado` (`repouso` ou `pico`), `ruidoDb` e `emMs`.
  Map<String, dynamic> estado() => <String, dynamic>{
        'estado': _estado,
        'ruidoDb': _jsRound(_pisoDb * 10) / 10,
        'emMs': _jsRound(_t).toInt(),
      };
}

/// Analisa um trecho inteiro e diz se houve palma (primeiro evento).
Map<String, dynamic> detectarPalma(
  List<double> amostras, {
  double? sampleRate,
  double? janelaMs,
  double? limiarPico,
  double? subidaDb,
  double? quedaMs,
  double? silencioAntesMs,
  double? refratarioMs,
  double? ruidoInicialDb,
}) {
  final taxa = (sampleRate != null && sampleRate > 0) ? sampleRate : 16000.0;
  final janela = math.max(
      1,
      _jsRound(
              taxa * ((janelaMs != null && janelaMs > 0) ? janelaMs : 20) / 1000)
          .toInt());
  final det = DetectorPalma(
    limiarPico: limiarPico,
    subidaDb: subidaDb,
    quedaMs: quedaMs,
    silencioAntesMs: silencioAntesMs,
    refratarioMs: refratarioMs,
    ruidoInicialDb: ruidoInicialDb,
  );
  for (var i = 0; i + janela <= amostras.length; i += janela) {
    final r = det.processar(amostras.sublist(i, i + janela), taxa);
    if (r['palma'] == true) {
      return <String, dynamic>{
        'palma': true,
        'pico': r['pico'],
        'db': r['db'],
        'posicaoMs': _jsRound(i / taxa * 1000).toInt(),
      };
    }
  }
  return <String, dynamic>{
    'palma': false,
    'pico': 0,
    'db': dbMinimoPalma,
    'posicaoMs': -1,
  };
}

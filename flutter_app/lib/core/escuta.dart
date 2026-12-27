/// Captura de fala com pré-roll e fim de fala — Dart puro.
library;

import 'dart:math' as math;

const Map<String, Object> padraoEscuta = <String, Object>{
  'preRollMs': 600,
  'minFalaMs': 1200,
  'silencioMs': 1200,
  'pausaJuncaoMs': 0,
  'semFalaMs': 5000,
  'maxMs': 15000,
  'minRms': 0.004,
  'ratio': 2.2,
  'confirmacaoMs': 160,
};

const Map<String, Object> detectorPadraoEscuta = <String, Object>{
  'calibracaoMs': 400,
  'minRms': 0.006,
  'ratio': 2.2,
  'sensibilidade': 1.0,
  'confirmacaoMs': 180,
  'minFalaMs': 200,
  'silencioMs': 1000,
  'pausaJuncaoMs': 0,
  'semFalaMs': 5000,
  'maxMs': 15000,
};

class Escuta {
  final Map<String, Object> opcoes;
  final int Function() relogio;
  Escuta({Map<String, Object>? opcoes, int Function()? relogio})
      : opcoes = Map<String, Object>.from(padraoEscuta)..addAll(opcoes ?? const <String, Object>{}),
        relogio = relogio ?? (() => DateTime.now().millisecondsSinceEpoch) {
    _pausaFinalMs = _maxInt(opcoes?['silencioMs'] ?? padraoEscuta['silencioMs'], opcoes?['pausaJuncaoMs'] ?? padraoEscuta['pausaJuncaoMs']);
  }

  late int _pausaFinalMs;
  int _sr = 0;
  final List<List<double>> _preRoll = <List<double>>[];
  int _preRollAmostras = 0;
  int _total = 0;
  final List<List<double>> _saida = <List<double>>[];
  int _saidaAmostras = 0;
  double _piso = 0;
  int _pisoAmostras = 0;
  double _falaMs = 0;
  // ignore: unused_field
  double _ultimaFalaMs = 0;
  double _silencioRunMs = 0;
  double _falaRunMs = 0;
  int _inicioMs = 0;
  double _quadroMs = 0;
  double _pico = 0;
  String _estado = 'aguardando';
  String _motivo = '';
  bool _iniciada = false;

  int _maxInt(Object? a, Object? b) {
    final va = (a is num) ? a.toInt() : int.tryParse('$a') ?? 0;
    final vb = (b is num) ? b.toInt() : int.tryParse('$b') ?? 0;
    return va > vb ? va : vb;
  }

  double _rms(List<double> chunk) {
    if (chunk.isEmpty) return 0;
    var soma = 0.0;
    for (final v in chunk) { soma += v * v; }
    return math.sqrt(soma / chunk.length);
  }

  void _guardarPreRoll(List<double> chunk) {
    _preRoll.add(List<double>.from(chunk));
    _preRollAmostras += chunk.length;
    final limite = (_sr * (opcoes['preRollMs'] as int) / 1000).round();
    while (_preRollAmostras > limite && _preRoll.length > 1) {
      _preRollAmostras -= _preRoll[0].length;
      _preRoll.removeAt(0);
    }
  }

  void _anexar(List<double> chunk) {
    _saida.add(List<double>.from(chunk));
    _saidaAmostras += chunk.length;
  }

  List<double> _juncao(List<List<double>> lista, int n) {
    final out = List<double>.filled(n, 0.0);
    var off = 0;
    for (final a in lista) {
      for (var i = 0; i < a.length; i++) {
        out[off + i] = a[i];
      }
      off += a.length;
    }
    return out;
  }

  Map<String, Object?> _resultado() {
    return <String, Object?>{
      'estado': _estado,
      'motivo': _motivo,
      'sampleRate': _sr,
      'amostras': _juncao(_saida, _saidaAmostras),
      'falaMs': _falaMs.round(),
      'totalMs': (_total * 1000 / (_sr > 0 ? _sr : 1)).round(),
      'pico': double.parse(_pico.toStringAsFixed(4)),
      'piso': double.parse(_piso.toStringAsFixed(4)),
      'inicioMs': (_inicioMs * 1000 / (_sr > 0 ? _sr : 1)).round(),
    };
  }

  void resetar() {
    _sr = 0; _preRoll.clear(); _preRollAmostras = 0; _total = 0;
    _saida.clear(); _saidaAmostras = 0; _piso = 0; _pisoAmostras = 0;
    _falaMs = 0; _ultimaFalaMs = 0; _silencioRunMs = 0; _falaRunMs = 0;
    _inicioMs = 0; _quadroMs = 0; _pico = 0;
    _estado = 'aguardando'; _motivo = ''; _iniciada = false;
  }

  Map<String, Object?> processar(List<double> chunk, int sampleRate) {
    if (_estado == 'fim') return _resultado();
    final x = List<double>.from(chunk);
    if (x.isEmpty) return _resultado();
    if (_sr == 0) {
      _sr = sampleRate > 0 ? sampleRate : 16000;
      _quadroMs = 1000 * x.length / _sr;
      resetar();
      _sr = sampleRate > 0 ? sampleRate : 16000;
      _quadroMs = 1000 * x.length / _sr;
    }
    _total += x.length;
    final rms = _rms(x);
    if (rms > _pico) _pico = rms;

    if (_pisoAmostras < _sr * 0.4) {
      _piso = _piso > 0 ? (_piso < rms ? _piso : rms) : rms;
      _pisoAmostras += x.length;
    }
    final limiar = (_opcoesInt('minRms') > 0 ? _opcoesInt('minRms') : 0.004).toDouble();
    final limiarFinal = limiar > (_piso * (_opcoesDouble('ratio'))) ? limiar : _piso * (_opcoesDouble('ratio'));

    if (_estado == 'aguardando') {
      _guardarPreRoll(x);
      _falaRunMs = rms >= limiarFinal ? _falaRunMs + _quadroMs : 0;
      if (_falaRunMs == 0 && _pisoAmostras >= _sr * 0.4) {
        _piso = 0.97 * _piso + 0.03 * (rms < _piso * 3 + 0.002 ? rms : _piso * 3 + 0.002);
      }
      if (_falaRunMs >= _opcoesInt('confirmacaoMs')) {
        _iniciada = true;
        _estado = 'fala';
        _inicioMs = (_total - _preRollAmostras).clamp(0, _total);
        _anexar(_juncao(_preRoll, _preRollAmostras));
        _falaMs = _preRollAmostras * 1000 / _sr;
        _ultimaFalaMs = _falaMs;
        _silencioRunMs = 0;
      }
      if (!_iniciada && _total * 1000 / _sr >= _opcoesInt('semFalaMs')) {
        _estado = 'fim'; _motivo = 'sem-fala';
        return _resultado();
      }
      return _resultado();
    }

    _anexar(x);
    if (rms >= limiarFinal) {
      _falaMs += _quadroMs;
      _ultimaFalaMs = _falaMs;
      _silencioRunMs = 0;
    } else {
      _silencioRunMs += _quadroMs;
    }
    if (_total * 1000 / _sr >= _opcoesInt('maxMs')) {
      _estado = 'fim'; _motivo = 'maximo';
      return _resultado();
    }
    if (_falaMs >= _opcoesInt('minFalaMs') && _silencioRunMs >= _pausaFinalMs) {
      _estado = 'fim'; _motivo = 'silencio';
      return _resultado();
    }
    return _resultado();
  }

  Map<String, Object?> resultado() => _resultado();

  String estado() => _estado;

  void reiniciar() => resetar();

  int _opcoesInt(String k) {
    final v = opcoes[k];
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse('$v') ?? 0;
  }

  double _opcoesDouble(String k) {
    final v = opcoes[k];
    if (v is double) return v;
    if (v is num) return v.toDouble();
    return double.tryParse('$v') ?? 0;
  }
}

Escuta criarEscuta({Map<String, Object>? opcoes, int Function()? relogio}) =>
    Escuta(opcoes: opcoes, relogio: relogio);

// Detector RMS

class DetectorRmsEscuta {
  final Map<String, Object> opcoes;
  DetectorRmsEscuta({Map<String, Object>? opcoes})
      : opcoes = Map<String, Object>.from(detectorPadraoEscuta)..addAll(opcoes ?? const <String, Object>{}) {
    _pausaFinalMs = _maxInt(opcoes?['silencioMs'] ?? detectorPadraoEscuta['silencioMs'], opcoes?['pausaJuncaoMs'] ?? detectorPadraoEscuta['pausaJuncaoMs']);
  }
  late int _pausaFinalMs;

  int _maxInt(Object? a, Object? b) {
    final va = (a is num) ? a.toInt() : int.tryParse('$a') ?? 0;
    final vb = (b is num) ? b.toInt() : int.tryParse('$b') ?? 0;
    return va > vb ? va : vb;
  }

  int? _inicio;
  int? _ultimo;
  bool _calibrando = true;
  int _calN = 0;
  double _piso = 0;
  double _falaRunMs = 0;
  double _falaMs = 0;
  double _silencioRunMs = 0;
  bool _ouviu = false;
  bool _fim = false;
  String _motivo = '';

  double get _sens => (opcoes['sensibilidade'] as num?)?.toDouble().clamp(0.5, 2.5) ?? 1.0;

  Map<String, Object?> status() {
    final limiar = (_maxDouble(opcoes['minRms'], 0.006) > _piso * (_opcoesDouble('ratio')) ? _maxDouble(opcoes['minRms'], 0.006) : _piso * (_opcoesDouble('ratio'))) / _sens;
    return <String, Object?>{
      'ouviu': _ouviu,
      'fim': _fim,
      'motivo': _motivo,
      'piso': double.parse(_piso.toStringAsFixed(6)),
      'limiar': double.parse(limiar.toStringAsFixed(6)),
      'falaMs': _falaMs.round(),
      'silencioMs': _silencioRunMs.round(),
      'ruidoDb': _piso > 1e-8 ? (20 * (math.log(_piso) / math.ln10)).toStringAsFixed(1) : null,
    };
  }

  double _maxDouble(Object? a, double def) {
    if (a is num) return a.toDouble();
    return double.tryParse('$a') ?? def;
  }

  double _opcoesDouble(String k) {
    final v = opcoes[k];
    if (v is double) return v;
    if (v is num) return v.toDouble();
    return double.tryParse('$v') ?? 0;
  }

  void reiniciar() {
    _inicio = null; _ultimo = null; _calibrando = true; _calN = 0; _piso = 0;
    _falaRunMs = 0; _falaMs = 0; _silencioRunMs = 0; _ouviu = false; _fim = false; _motivo = '';
  }

  Map<String, Object?> processar(Object? rms, Object? agora) {
    if (_fim) return status();
    final r = (rms is num) ? rms.toDouble() : double.tryParse('$rms') ?? 0.0;
    final rmsv = r < 0 ? 0.0 : r;
    var nAgora = (agora is num) ? agora.toInt() : int.tryParse('$agora');
    if (nAgora == null || !nAgora.isFinite) nAgora = DateTime.now().millisecondsSinceEpoch;
    if (_inicio == null) { _inicio = nAgora; _ultimo = nAgora; }
    final dt = (nAgora - _ultimo!).clamp(0, 250);
    _ultimo = nAgora;

    if (_calibrando) {
      _calN++;
      _piso = _piso > 0 ? (_piso < rmsv ? _piso : rmsv) : rmsv;
      if (nAgora - _inicio! >= _opcoesInt('calibracaoMs') || _calN >= 12) {
        _calibrando = false;
        _piso = _piso < (_opcoesDouble('minRms') * 0.5) ? _opcoesDouble('minRms') * 0.5 : _piso;
      }
      return status();
    }

    final limiar = (_opcoesDouble('minRms') > _piso * _opcoesDouble('ratio') ? _opcoesDouble('minRms') : _piso * _opcoesDouble('ratio')) / _sens;
    if (!_ouviu && rmsv < limiar) {
      _piso = 0.98 * _piso + 0.02 * (rmsv < (_piso * 3).abs() ? rmsv : (_piso * 3).abs());
    }

    if (!_ouviu) {
      if (rmsv >= limiar) {
        _falaRunMs += dt;
      } else {
        _falaRunMs = 0;
      }
      if (_falaRunMs >= _opcoesInt('confirmacaoMs')) {
        _ouviu = true;
        _falaMs = _falaRunMs > _opcoesInt('confirmacaoMs') ? _falaRunMs : _opcoesInt('confirmacaoMs').toDouble();
        _silencioRunMs = 0;
      } else if (nAgora - _inicio! >= _opcoesInt('semFalaMs')) {
        _fim = true; _motivo = 'sem-fala';
        return status();
      }
      return status();
    }

    if (rmsv >= limiar) {
      _falaMs += dt;
      _silencioRunMs = 0;
    } else {
      _silencioRunMs += dt;
    }
    if (nAgora - _inicio! >= _opcoesInt('maxMs')) { _fim = true; _motivo = 'maximo'; return status(); }
    if (_falaMs >= _opcoesInt('minFalaMs') && _silencioRunMs >= _pausaFinalMs) { _fim = true; _motivo = 'silencio'; return status(); }
    return status();
  }

  int _opcoesInt(String k) {
    final v = opcoes[k];
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse('$v') ?? 0;
  }
}

DetectorRmsEscuta criarDetectorRmsEscuta({Map<String, Object>? opcoes}) => DetectorRmsEscuta(opcoes: opcoes);

double rmsEscuta(List<double> chunk) {
  if (chunk.isEmpty) return 0;
  var soma = 0.0;
  for (final v in chunk) {
    soma += v * v;
  }
  return math.sqrt(soma / chunk.length);
}


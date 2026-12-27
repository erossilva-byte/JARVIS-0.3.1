/// Reciclagem da engine KWS — Dart puro.
///
/// Espelho do `reciclagem_kws.js` da raiz: decide quando a engine de palavra
/// de ativação deve ser reiniciada com base no tempo decorrido desde a última
/// reciclagem. Quem abre/fecha a engine fica com a camada de plataforma.
library;

const intervaloPadraoReciclagemKwsMs = 8 * 60 * 1000;
const intervaloMinReciclagemKwsMs = 60 * 1000;
const intervaloMaxReciclagemKwsMs = 60 * 60 * 1000;

int? _tempoDeReciclagem(Object? valor) {
  if (valor == null) return null;
  if (valor is DateTime) {
    final ms = valor.millisecondsSinceEpoch;
    return ms >= 0 ? ms : null;
  }
  if (valor is num) {
    if (!valor.isFinite || valor < 0) return null;
    return valor.round();
  }
  if (valor is String && valor.trim().isNotEmpty) {
    final ms = int.tryParse(valor.trim());
    if (ms != null) return ms < 0 ? null : ms;
    final dt = DateTime.tryParse(valor.trim());
    return dt?.millisecondsSinceEpoch;
  }
  return null;
}

int _normalizarIntervaloReciclagem(Object? valor) {
  if (valor == null) return intervaloPadraoReciclagemKwsMs;
  final n = (valor is num) ? valor.toDouble() : double.tryParse(valor.toString());
  if (n == null || !n.isFinite) return intervaloPadraoReciclagemKwsMs;
  var r = n.round();
  if (r < intervaloMinReciclagemKwsMs) r = intervaloMinReciclagemKwsMs;
  if (r > intervaloMaxReciclagemKwsMs) r = intervaloMaxReciclagemKwsMs;
  return r;
}

class ResultadoReciclagemKws {
  const ResultadoReciclagemKws({
    required this.ok,
    required this.codigo,
    required this.erro,
    required this.reciclar,
    required this.motivo,
    required this.intervaloMs,
    this.agora,
    this.ultimaReciclagem,
    this.proximaEm,
    this.restanteMs,
  });

  final bool ok;
  final String codigo;
  final String erro;
  final bool reciclar;
  final String motivo;
  final int intervaloMs;
  final DateTime? agora;
  final DateTime? ultimaReciclagem;
  final DateTime? proximaEm;
  final int? restanteMs;
}

ResultadoReciclagemKws decidirReciclagemKws(
  Object? agora, {
  Object? ultimaReciclagem,
  Object? intervaloMs,
  bool habilitado = true,
}) {
  try {
    final agoraMs = _tempoDeReciclagem(agora ?? DateTime.now().millisecondsSinceEpoch);
    if (agoraMs == null) {
      throw Exception('agora inválido.');
    }
    final agoraDt = DateTime.fromMillisecondsSinceEpoch(agoraMs);
    final intervalo = _normalizarIntervaloReciclagem(intervaloMs);
    DateTime? ultima;
    if (ultimaReciclagem != null) {
      final ms = _tempoDeReciclagem(ultimaReciclagem);
      if (ms == null) throw Exception('ultimaReciclagem inválida.');
      ultima = DateTime.fromMillisecondsSinceEpoch(ms);
    }

    if (!habilitado) {
      return ResultadoReciclagemKws(
        ok: true,
        codigo: '',
        erro: '',
        reciclar: false,
        motivo: 'desabilitado',
        intervaloMs: intervalo,
        agora: agoraDt,
        ultimaReciclagem: ultima,
        proximaEm: ultima?.add(Duration(milliseconds: intervalo)),
        restanteMs: ultima == null
            ? null
            : (ultima.millisecondsSinceEpoch + intervalo - agoraMs).clamp(0, intervalo),
      );
    }
    if (ultima == null) {
      return ResultadoReciclagemKws(
        ok: true,
        codigo: '',
        erro: '',
        reciclar: false,
        motivo: 'primeira-execucao',
        intervaloMs: intervalo,
        agora: agoraDt,
        ultimaReciclagem: null,
        proximaEm: agoraDt.add(Duration(milliseconds: intervalo)),
        restanteMs: intervalo,
      );
    }
    if (agoraMs < ultima.millisecondsSinceEpoch) {
      return ResultadoReciclagemKws(
        ok: true,
        codigo: '',
        erro: '',
        reciclar: false,
        motivo: 'relogio-anomalo',
        intervaloMs: intervalo,
        agora: agoraDt,
        ultimaReciclagem: ultima,
        proximaEm: agoraDt.add(Duration(milliseconds: intervalo)),
        restanteMs: intervalo,
      );
    }
    final decorrido = agoraMs - ultima.millisecondsSinceEpoch;
    if (decorrido >= intervalo) {
      return ResultadoReciclagemKws(
        ok: true,
        codigo: '',
        erro: '',
        reciclar: true,
        motivo: 'intervalo-vencido',
        intervaloMs: intervalo,
        agora: agoraDt,
        ultimaReciclagem: ultima,
        proximaEm: agoraDt,
        restanteMs: 0,
      );
    }
    final restante = intervalo - decorrido;
    return ResultadoReciclagemKws(
      ok: true,
      codigo: '',
      erro: '',
      reciclar: false,
      motivo: 'aguardando',
      intervaloMs: intervalo,
      agora: agoraDt,
      ultimaReciclagem: ultima,
      proximaEm: ultima.add(Duration(milliseconds: intervalo)),
      restanteMs: restante,
    );
  } catch (e) {
    return ResultadoReciclagemKws(
      ok: false,
      codigo: 'reciclagem',
      erro: e.toString(),
      reciclar: false,
      motivo: '',
      intervaloMs: intervaloPadraoReciclagemKwsMs,
      agora: null,
      ultimaReciclagem: null,
      proximaEm: null,
      restanteMs: null,
    );
  }
}

int? tempoAteReciclagemKws(Object? agora, {Object? ultimaReciclagem, Object? intervaloMs}) {
  final r = decidirReciclagemKws(agora, ultimaReciclagem: ultimaReciclagem, intervaloMs: intervaloMs);
  return r.ok ? r.restanteMs : null;
}

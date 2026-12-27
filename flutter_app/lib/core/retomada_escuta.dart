/// Retomada automática da escuta — Dart puro.
library;

const maxTentativasRetomadaEscuta = 5;
const atrasosMsRetomadaEscuta = <int>[2000, 5000, 10000, 20000, 30000];

bool motivoValidoRetomadaEscuta(Object? m) {
  return m is String && m.trim().isNotEmpty;
}

bool deveRetomarRetomadaEscuta(Map<String, Object?>? estado) {
  final e = estado ?? <String, Object?>{};
  if (e['ocupado'] == true) return false;
  if (e['wakeAtivo'] == true) return false;
  if (e['wakeLigado'] != true) return false;
  if (e['paradaAtiva'] == true) return false;
  return true;
}

int proximaTentativaRetomadaEscuta(Object? tentativa, Object? motivo) {
  var t = 0;
  if (tentativa is num) {
    t = tentativa.toInt();
  } else {
    final p = int.tryParse(tentativa?.toString() ?? '');
    if (p != null) t = p;
  }
  if (!t.isFinite || t < 0) t = 0;
  final idx = t < atrasosMsRetomadaEscuta.length ? t : atrasosMsRetomadaEscuta.length - 1;
  return atrasosMsRetomadaEscuta[idx];
}

bool podeTentarMaisRetomadaEscuta(Object? tentativa) {
  var t = 0;
  if (tentativa is num) {
    t = tentativa.toInt();
  } else {
    final p = int.tryParse(tentativa?.toString() ?? '');
    if (p != null) t = p;
  }
  if (!t.isFinite || t < 0) t = 0;
  return t < maxTentativasRetomadaEscuta;
}

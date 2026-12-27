/// Resultado provado na automação — Dart puro.
///
/// Dado um esperado (texto/estado) e um observado (texto/estado), decide se o
/// resultado foi provado. Sem Flutter, sem rede, sem aparelho.
library;

String normalizarResultadoProvado(Object? v) {
  final s = (v == null ? '' : v.toString()).trim().toLowerCase();
  // remove acentos
  const acentos = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
  const sem = 'aaaaaeeeeiiiiooooouuuucn';
  final buf = StringBuffer();
  for (final ch in s.split('')) {
    final i = acentos.indexOf(ch);
    if (i >= 0) {
      buf.write(sem[i]);
    } else {
      buf.write(ch);
    }
  }
  return buf.toString();
}

String extrairTextoResultadoProvado(Object? v) {
  if (v == null) return '';
  if (v is String) return v;
  if (v is Map) {
    final m = v;
    if (m['texto'] != null) return m['texto'].toString();
    if (m['estado'] != null) return m['estado'].toString();
    if (m['valor'] != null) return m['valor'].toString();
  }
  return v.toString();
}

Map<String, dynamic> verificarResultadoProvado(
  Object? esperado,
  Object? observado, {
  String modo = 'contem',
}) {
  final eTxt = normalizarResultadoProvado(extrairTextoResultadoProvado(esperado));
  final oTxt = normalizarResultadoProvado(extrairTextoResultadoProvado(observado));
  final eEstado = (esperado is Map) ? esperado['estado'] : null;
  final oEstado = (observado is Map) ? observado['estado'] : null;

  final m = modo.toLowerCase();
  bool provado = false;
  String motivo = '';

  if (m == 'nao-vazio') {
    provado = oTxt.isNotEmpty;
    motivo = provado ? 'observacao-nao-vazia' : 'sem-observacao';
  } else if (m == 'igual') {
    provado = eTxt.isNotEmpty && eTxt == oTxt;
    motivo = provado ? 'igual' : (oTxt.isEmpty ? 'sem-observacao' : 'diferente');
  } else if (m == 'estado') {
    provado = eEstado != null && eEstado == oEstado;
    motivo = provado ? 'estado-igual' : 'estado-diferente';
  } else {
    if (oTxt.isEmpty) {
      provado = false;
      motivo = 'sem-observacao';
    } else if (eTxt.isEmpty) {
      provado = oTxt.isNotEmpty;
      motivo = provado ? 'observacao-nao-vazia' : 'sem-observacao';
    } else {
      provado = oTxt.contains(eTxt);
      motivo = provado ? 'contem' : 'nao-contem';
    }
  }

  return <String, dynamic>{
    'ok': true,
    'provado': provado,
    'motivo': motivo,
    'esperado': extrairTextoResultadoProvado(esperado),
    'observado': extrairTextoResultadoProvado(observado),
  };
}

const modosResultadoProvado = <String>['contem', 'igual', 'nao-vazio', 'estado'];
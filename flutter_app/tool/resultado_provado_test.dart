// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/resultado_provado.dart';

void main() {
  assert(normalizarResultadoProvado('Café') == 'cafe');
  assert(normalizarResultadoProvado('  ABC  ') == 'abc');
  assert(extrairTextoResultadoProvado('oi') == 'oi');
  assert(extrairTextoResultadoProvado({'texto': 'X'}) == 'X');
  assert(extrairTextoResultadoProvado({'estado': 'ok'}) == 'ok');
  assert(extrairTextoResultadoProvado(null) == '');

  var r = verificarResultadoProvado('senha', 'a senha é 123');
  assert(r['provado'] == true && r['motivo'] == 'contem');

  r = verificarResultadoProvado('senha', 'nada aqui');
  assert(r['provado'] == false && r['motivo'] == 'nao-contem');

  r = verificarResultadoProvado('x', '');
  assert(r['provado'] == false && r['motivo'] == 'sem-observacao');

  r = verificarResultadoProvado('abc', 'ABC', modo: 'igual');
  assert(r['provado'] == true && r['motivo'] == 'igual');

  r = verificarResultadoProvado('abc', 'abd', modo: 'igual');
  assert(r['provado'] == false && r['motivo'] == 'diferente');

  r = verificarResultadoProvado(null, 'qualquer', modo: 'nao-vazio');
  assert(r['provado'] == true);

  r = verificarResultadoProvado({'estado': 'ok'}, {'estado': 'ok'}, modo: 'estado');
  assert(r['provado'] == true);

  r = verificarResultadoProvado({'estado': 'ok'}, {'estado': 'falhou'}, modo: 'estado');
  assert(r['provado'] == false);

  r = verificarResultadoProvado('café', 'O CAFE foi servido');
  assert(r['provado'] == true);

  print('ok resultado_provado');
}
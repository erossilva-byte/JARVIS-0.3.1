// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/eletrica.dart';

void main() {
  final d = dimensionarEletrica({'cv': 10, 'tensaoPotencia': 380}, opcoes: {'comprimento': 30});
  assert(d['ok'] == true);
  assert(d['contatorA'] != null);
  final c = conferirDimensionamentoEletrica({'spec': {'cv': 10, 'tensaoPotencia': 380}, 'dimensionamento': {'contatorA': 1, 'caboMm2': 0}});
  assert(c['ok'] == false);
  final q = consultarEletrica('contator');
  assert(q['ok'] == true);
  final e = enderecarClpEletrica({'a': '%I0.0', 'b': '%Q0.1'});
  assert(e['ok'] == true);
  final r = registrarReferenciaEletrica({'titulo': 't', 'texto': 'x'});
  assert(r['ok'] == true);
  assert(buscarReferenciasEletrica('t')['total'] == 1);
  assert(apagarReferenciaEletrica('t')['ok'] == true);
  print('ok eletrica');
}

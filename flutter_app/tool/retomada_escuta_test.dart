// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/retomada_escuta.dart';

void main() {
  assert(maxTentativasRetomadaEscuta == 5);
  assert(atrasosMsRetomadaEscuta.length == 5);
  assert(deveRetomarRetomadaEscuta(<String, Object?>{'wakeLigado': true}) == true);
  assert(deveRetomarRetomadaEscuta(<String, Object?>{'wakeLigado': true, 'ocupado': true}) == false);
  assert(proximaTentativaRetomadaEscuta(0, 'x') == 2000);
  assert(podeTentarMaisRetomadaEscuta(4) == true);
  assert(podeTentarMaisRetomadaEscuta(5) == false);
  assert(motivoValidoRetomadaEscuta('abc') == true);
  assert(motivoValidoRetomadaEscuta('') == false);
  print('ok retomada_escuta');
}

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/cultura.dart';

void main() {
  assert(receitasCultura().contains('Omelete de queijo'));
  final r = receitaCultura('omelete');
  assert(r != null && r.nome == 'Omelete de queijo');
  assert(bebidasCultura().length == 5);
  final f = frutaCultura('banana');
  assert(f != null && f.kcal == 89);
  assert(treinoCultura('iniciante').isNotEmpty);
  assert(piadaCultura(0).isNotEmpty);
  assert(curiosidadeCultura(0).isNotEmpty);
  final s = sugestaoCultura('filme');
  assert(s is List);
  final bus = buscarCultura('banana');
  assert(bus.isNotEmpty);
  print('ok cultura');
}

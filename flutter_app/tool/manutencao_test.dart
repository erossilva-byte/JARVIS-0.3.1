// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/manutencao.dart';

void main() {
  final a = descreverManutencao(null, 1000);
  assert(a.contains('ainda não rodou'));
  final b = descreverManutencao(<String, Object?>{'ultimaManutencao': 900, 'manutencaoAgendada': true}, 1000);
  assert(b.contains('Última verificação'));
  assert(b.contains('agendada'));
  print('ok manutencao');
}

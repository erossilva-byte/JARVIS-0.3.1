// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/perfil_energia.dart';

void main() {
  assert(normalizarPerfilEnergia('horario') == 'horario');
  assert(normalizarPerfilEnergia('foo') == 'sempre');
  assert(normalizarLimiteEnergia(10) == 10);
  assert(normalizarLimiteEnergia(99) == 15);
  assert(minutosDeHoraEnergia('07:30') == 450);
  assert(minutosDeHoraEnergia('bad') == null);
  assert(horaDeMinutosEnergia(450) == '07:30');
  final r = montarPedidoEnergia({'perfil': 'horario', 'inicio': '07:00', 'fim': '23:00'});
  assert(r['ok'] == true);
  final r2 = montarPedidoEnergia({'perfil': 'horario', 'inicio': '07:00', 'fim': '07:00'});
  assert(r2['ok'] == false);
  final r3 = montarPedidoEnergia({'perfil': 'sempre', 'limite': '10'});
  assert(r3['ok'] == true);
  print('ok perfil_energia');
}

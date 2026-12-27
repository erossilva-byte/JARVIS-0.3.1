// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/fala.dart';

void main() {
  assert(limparFala('  ah  oi  ') == 'oi');
  assert(pontuarFala('que horas são') == 'Que horas são?');
  assert(termosFala('jarvis') == 'Jarvis');
  assert(comandoFala('abrir visão') == true);
  final a = avaliarFala(<String, Object?>{'texto': 'oi', 'confianca': 0.9}, null);
  assert(a['texto'] != null);
  final w = werFala('oi jarvis', 'oi jarvis');
  assert(w == 0.0);
  final m = metricasFala(<Object?>[
    <String, Object?>{'esperado': 'oi', 'reconhecido': 'oi', 'latenciaMs': 100},
  ]);
  assert(m['testes'] == 1);
  print('ok fala');
}

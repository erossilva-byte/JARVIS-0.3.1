// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/segundo_plano.dart';

void main() {
  final r = explicarSegundoPlano(<String, Object?>{'escutando': true, 'detector': 'sherpa'}, 1000);
  assert(r['ativa'] == true);
  final r2 = explicarSegundoPlano(<String, Object?>{'escutando': false, 'mic': false}, 1000);
  assert(r2['ativa'] == false);
  assert((r2['causas'] as List).isNotEmpty);
  final m = microfoneSegundoPlano(<String, Object?>{'escutando': true});
  assert(m['nivel'] == 'ok');
  final f = fraseSegundoPlano(r);
  assert(f.isNotEmpty);
  print('ok segundo_plano');
}

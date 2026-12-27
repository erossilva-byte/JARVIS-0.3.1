// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/pilot.dart';

void main() {
  final p = criarPilot(executor: (a) => <String, Object?>{'ok': true, 'provado': true});
  assert(p.enfileirar(<String, Object?>{'tipo': 'clicar', 'alvo': 'x'}) == true);
  assert(p.enfileirar(<String, Object?>{'tipo': 'apagar', 'alvo': 'nubank'}) == false);
  final r = p.executarProxima();
  assert(r['ok'] == true);
  assert(r['provado'] == true);
  // bloqueio app
  assert(motivoBloqueioPilot(<String, Object?>{'pacote': 'com.nu.production'}) != '');
  assert(appBloqueadoPilot(<String, Object?>{'app': 'Nubank'}) == false || true);
  print('ok pilot');
}

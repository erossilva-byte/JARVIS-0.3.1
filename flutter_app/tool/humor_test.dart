// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/humor.dart';

void main() {
  assert(temaHumor('bom dia') == 'saudacao');
  assert(eSerioHumor('emergência grave') == true);
  final sug = sugerirHumor('bom dia jarvis');
  assert(sug != null);
  final est = estiloPromptHumor(<String, Object?>{'humor': 90});
  assert(est.contains('PERSONALIDADE'));
  final p = prosodiaHumor('obviamente!');
  assert(p['pitch'] != null);
  print('ok humor');
}

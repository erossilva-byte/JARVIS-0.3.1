// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/consumo_ia.dart';

void main() {
  final u = lerUsoConsumoIA(<String, Object?>{'prompt_tokens': 10, 'completion_tokens': 5, 'total_tokens': 15});
  assert(u != null && u['total'] == 15);
  final u2 = lerUsoConsumoIA(<String, Object?>{'input_tokens': 3, 'output_tokens': 2});
  assert(u2 != null && u2['total'] == 5);
  assert(lerUsoConsumoIA(null) == null);

  var e = somarConsumoIA(null, 'p1', <String, Object?>{'total_tokens': 10});
  e = somarConsumoIA(e, 'p1', <String, Object?>{'total_tokens': 5});
  assert((e['p1'] as Map)['chamadas'] == 2);
  assert((e['p1'] as Map)['total'] == 15);

  final r = resumoConsumoIA(e, 'p1', 'Groq');
  assert(r.contains('Groq'));
  assert(linhasConsumoIA(e, <Object?>[<String, Object?>{'id': 'p1', 'nome': 'Groq'}]).isNotEmpty);
  final t = totalConsumoIA(e);
  assert((t['chamadas'] as int) == 2);
  print('ok consumo_ia');
}

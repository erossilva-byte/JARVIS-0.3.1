// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/rodizio_chaves.dart';

void main() {
  final pool = criarPoolRodizioChaves(<Object?>['k1', 'k2'], cooldownMs: 1000, maxErros: 2);
  assert(pool.total == 2);
  final p1 = pool.proxima();
  assert(p1 == 'k1' || p1 == 'k2');
  assert(pool.reportarSucesso(p1!) == true);
  pool.reportarErro('k1', '429');
  pool.reportarErro('k1', '429');
  // após maxErros, k1 em cooldown
  final st = pool.status();
  assert(st.length == 2);
  pool.resetar();
  print('ok rodizio_chaves');
}

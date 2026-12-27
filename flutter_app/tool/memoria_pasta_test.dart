// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/memoria_pasta.dart';

void main() {
  assert(normalizarCaminhoMemoriaPasta('a\\b/c.md') == 'a/b/c.md');
  final r = resolverMemoriaPasta('/root', 'nota.md');
  assert(r['ok'] == true);
  final r2 = resolverMemoriaPasta('/root', '../x.md');
  assert(r2['ok'] == false);
  final r3 = resolverMemoriaPasta('/root', '/abs.md');
  assert(r3['ok'] == false);
  final r4 = resolverMemoriaPasta(null, 'nota.md');
  assert(r4['ok'] == false);
  print('ok memoria_pasta');
}

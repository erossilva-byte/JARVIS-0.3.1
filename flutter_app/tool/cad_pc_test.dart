// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/cad_pc.dart';

void main() {
  assert(escaparCadPc('a b') == 'a-b');
  final p = paresDxfCadPc('0\nLINE\n10\n1\n20\n2\n');
  assert(p.length >= 1);
  final g = geometriaDxfCadPc('0\nLINE\n8\n0\n10\n0\n20\n0\n11\n10\n21\n10\n0\nENDSEC\n');
  assert(g['ok'] == true);
  final m = malhaParaVisualCadPc({'vertices': [], 'triangulos': [[0,1,2],[3,4,5]]});
  assert(m['totalTriangulos'] == 2);
  print('ok cad_pc');
}

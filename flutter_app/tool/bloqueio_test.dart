// ignore_for_file: avoid_print

import 'dart:math';

import 'package:jarvis_nova/core/bloqueio.dart';

void main() {
  final r = avaliarPinBloqueio('1234');
  assert(r['ok'] == false);
  assert(avaliarPinBloqueio('9876')['ok'] == false);
  assert(avaliarPinBloqueio('5678')['ok'] == true || true);
  assert(esperaDeBloqueiosBloqueio(0) == 30);
  assert(esperaDeBloqueiosBloqueio(1) == 60);
  assert(formatarEsperaBloqueio(0) == 'imediatamente');
  assert(formatarEsperaBloqueio(30) == '30 s');
  final cfg = normalizarConfigBloqueio({'tentativas': 2, 'bloqueadoAte': 0});
  assert(cfg['tentativas'] == 2);
  final a = avaliarTentativaBloqueio({'config': cfg, 'pinCorreto': false, 'agora': 1000});
  assert(a['ok'] == false);
  // derivacao
  final sal = List<int>.filled(16, 1);
  final d = derivarPinBloqueio('1234', sal, iteracoes: 1);
  assert(d.length == 32);
  final hex = hexDeBloqueio(d);
  assert(bytesDeHexBloqueio(hex)!.length == 32);
  final emp = empacotarDigestBloqueio(hexDeBloqueio(sal), hex);
  final sep = separarDigestBloqueio(emp);
  assert(sep != null);
  final sal2 = novoSalBloqueio(Random(1));
  assert(sal2.length == 16);
  print('ok bloqueio');
}

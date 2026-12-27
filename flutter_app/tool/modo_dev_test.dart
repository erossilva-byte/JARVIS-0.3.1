// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/modo_dev.dart';

void main() {
  final m = criarModoDev(agora: () => 1000);
  assert(ehCodigoDoProjetoModoDev('app.js'));
  assert(!ehCodigoDoProjetoModoDev('foo.txt'));
  assert(m.estado()['ativo'] == false);
  m.ligar(30);
  assert(m.estado()['ativo'] == true);
  final a = m.autorizar('analisar');
  assert(a['ok'] == true);
  final b = m.autorizar('corrigir');
  assert(b['ok'] == true);
  m.desligar();
  final c = m.autorizar('corrigir');
  assert(c['ok'] == false);
  final v = m.verificar('corrigir', detalhe: 'x');
  assert(v['ok'] == false);
  print('ok modo_dev');
}

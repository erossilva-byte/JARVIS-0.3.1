// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/desfazer.dart';

void main() async {
  final d = criarDesfazer(armazenamento: null, maximo: 5, agora: () => 1000);
  d.definirReversor('x', (args, item) => <String, Object?>{'ok': true});
  final r = d.registrar(<String, Object?>{'acao': 'x', 'descricao': 'teste', 'args': <String, Object?>{}});
  assert(r['ok'] == true);
  assert(d.podeDesfazer() != null);
  final u = await d.desfazer();
  assert(u['ok'] == true);
  assert(d.tamanho() == 0);
  print('ok desfazer');
}

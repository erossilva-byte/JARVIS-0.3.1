// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/avaliacao.dart';

void main() {
  final a = criarAvaliacaoAvaliacao();
  assert(mascararAvaliacao('sk-abc123456789') == '••••');
  final r = a.registrar({'comando': 'oi', 'sucesso': true, 'latenciaMs': 100});
  assert(r['ok'] == true);
  assert(a.resumo()['total'] == 1);
  assert(a.resumo()['acertos'] == 1);
  assert(a.textoResumo().contains('Avaliação'));
  final exp = a.exportar();
  assert(exp.length == 1);
  final imp = a.importar(exp);
  assert(imp['ok'] == true);
  assert(a.limpar()['removidos'] == 2);
  assert(a.resumo()['total'] == 0);
  print('ok avaliacao');
}

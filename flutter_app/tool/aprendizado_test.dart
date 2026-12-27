// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/aprendizado.dart';

void main() {
  configurarAprendizado(relogio: () => 1000);
  // classificar
  final c = classificarAprendizado('prefiro respostas curtas');
  assert(c != null && c['tipo'] == 'preferencia');
  assert(classificarAprendizado('senha: 123')!['bloqueado'] == true);
  assert(classificarAprendizado('esqueça tudo')!['limpar'] == true);
  assert(classificarAprendizado('nada') == null);
  // observar
  final o = observarAprendizado('prefiro respostas curtas');
  assert(o['ok'] == true);
  assert(listarAprendizado().isNotEmpty);
  // contexto
  assert(contextoAprendizado().contains('preferencia'));
  // resumo
  assert(resumoAprendizado()['total'] == 1);
  // feedback
  final f = feedbackAprendizado('boa resposta', 'positivo');
  assert(f['ok'] == true);
  // remover
  final id = (o['item'] as Map)['id'];
  assert(removerAprendizado(id.toString())['ok'] == true);
  // desfazer
  observarAprendizado('lembre que x');
  assert(desfazerAprendizado()['ok'] == true);
  // limparTudo
  observarAprendizado('prefiro y');
  assert(limparTudoAprendizado()['ok'] == true);
  assert(listarAprendizado().isEmpty);
  // exportar/importar
  observarAprendizado('prefiro z');
  final exp = exportarAprendizado();
  limparTudoAprendizado();
  final imp = importarAprendizado(exp);
  assert(imp['ok'] == true);
  print('ok aprendizado');
}

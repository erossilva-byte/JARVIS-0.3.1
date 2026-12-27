// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/core.dart';

void main() {
  final c = criarCoreCore();
  final sel = c.selecionar('pesquisar noticias');
  assert((sel['agente'] as Map)['id'] == 'pesquisa');
  final cp = c.criarProjeto('MeuProj', 'obj');
  assert(cp['ok'] == true);
  final pa = c.projetoAtual();
  assert(pa != null && pa['nome'] == 'MeuProj');
  final t = c.adicionarTarefaProjeto(null, 't1');
  assert(t['ok'] == true);
  final v = c.verificarResultado('x', {'ok': true, 'info': 'feito'});
  assert(v['status'] == 'confirmado');
  final s = c.status();
  assert(s['projetos'] == 1);
  final exp = c.exportar();
  final imp = c.importar(exp);
  assert(imp['ok'] == true);
  print('ok core');
}

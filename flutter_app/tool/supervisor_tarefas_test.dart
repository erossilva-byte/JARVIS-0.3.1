// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/supervisor_tarefas.dart';

void main() {
  final sup = criarSupervisorTarefas();
  assert(sup.tarefas.isEmpty);

  adicionarTarefaSupervisor(sup, {'id': 't1', 'passos': ['a', 'b', 'c']});
  assert(sup.tarefas.length == 1);

  var r = pausarTarefaSupervisor(sup, 't1');
  assert(r['ok'] == true);
  assert(checkpointSupervisor(sup, 't1')!['estado'] == 'pausada');

  r = retomarTarefaSupervisor(sup, 't1');
  assert(r['ok'] == true && r['aPartirDe'] == 0);

  r = marcarPassoSupervisor(sup, 't1', 0);
  assert(r['ok'] == true && r['checkpoint'] == 0);
  r = marcarPassoSupervisor(sup, 't1', 2);
  assert(r['checkpoint'] == 2);

  final cp = checkpointSupervisor(sup, 't1')!;
  assert(cp['estado'] == 'concluida' && cp['checkpoint'] == 2 && cp['proximoPasso'] == 3);

  final sup2 = criarSupervisorTarefas();
  adicionarTarefaSupervisor(sup2, {'id': 'a', 'passos': ['x']});
  adicionarTarefaSupervisor(sup2, {'id': 'b', 'passos': ['y']});
  marcarPassoSupervisor(sup2, 'a', 0);
  assert(pendentesSupervisor(sup2).length == 1);

  r = cancelarTarefaSupervisor(sup2, 'b');
  assert(r['ok'] == true);
  assert(checkpointSupervisor(sup2, 'b')!['estado'] == 'cancelada');

  final res = resumoSupervisor(sup2);
  assert(res['total'] == 2 && res['concluidas'] == 1 && res['canceladas'] == 1);

  r = marcarPassoSupervisor(sup2, 'a', 5);
  assert(r['ok'] == false && r['motivo'] == 'indice-invalido');

  r = pausarTarefaSupervisor(sup2, 'zzz');
  assert(r['ok'] == false && r['motivo'] == 'nao-encontrada');

  print('ok supervisor_tarefas');
}
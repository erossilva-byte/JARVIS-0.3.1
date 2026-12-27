/// Supervisor de tarefas com checkpoint — Dart puro.
///
/// Mantém uma lista de tarefas, cada uma com passos e um índice de checkpoint
/// (último passo concluído). Permite pausar, retomar do checkpoint, marcar
/// passo concluído, listar pendentes e resumir. Sem Flutter, sem rede.
library;

const estadosSupervisorTarefas = <String>[
  'pendente',
  'em_execucao',
  'pausada',
  'concluida',
  'cancelada',
  'falhou',
];

class TarefaSupervisor {
  TarefaSupervisor({
    required this.id,
    this.estado = 'pendente',
    List<String>? passos,
    this.checkpoint = -1,
  }) : passos = passos ?? <String>[];

  String id;
  String estado;
  List<String> passos;
  int checkpoint;
}

class SupervisorTarefas {
  final List<TarefaSupervisor> tarefas = <TarefaSupervisor>[];
  final List<String> ordem = <String>[];
}

SupervisorTarefas criarSupervisorTarefas() => SupervisorTarefas();

TarefaSupervisor? _acharSupervisor(SupervisorTarefas sup, String id) {
  for (final t in sup.tarefas) {
    if (t.id == id) return t;
  }
  return null;
}

SupervisorTarefas adicionarTarefaSupervisor(
  SupervisorTarefas sup,
  Map<String, dynamic> tarefa,
) {
  final id = (tarefa['id'] as String?) ?? 't${sup.tarefas.length + 1}';
  final passos = (tarefa['passos'] is List)
      ? (tarefa['passos'] as List).map((e) => e.toString()).toList()
      : <String>[];
  final estado = (tarefa['estado'] as String?) ?? 'pendente';
  final checkpoint = (tarefa['checkpoint'] is int) ? tarefa['checkpoint'] as int : -1;

  final existente = _acharSupervisor(sup, id);
  if (existente != null) {
    existente.estado = estado;
    existente.passos = passos;
    existente.checkpoint = checkpoint;
  } else {
    sup.tarefas.add(TarefaSupervisor(
      id: id,
      estado: estado,
      passos: passos,
      checkpoint: checkpoint,
    ));
    sup.ordem.add(id);
  }
  return sup;
}

Map<String, dynamic> pausarTarefaSupervisor(SupervisorTarefas sup, String id) {
  final t = _acharSupervisor(sup, id);
  if (t == null) return <String, dynamic>{'ok': false, 'motivo': 'nao-encontrada'};
  if (t.estado == 'concluida' || t.estado == 'cancelada') {
    return <String, dynamic>{'ok': false, 'motivo': 'estado-final'};
  }
  t.estado = 'pausada';
  return <String, dynamic>{'ok': true, 'tarefa': t};
}

Map<String, dynamic> retomarTarefaSupervisor(SupervisorTarefas sup, String id) {
  final t = _acharSupervisor(sup, id);
  if (t == null) return <String, dynamic>{'ok': false, 'motivo': 'nao-encontrada'};
  if (t.estado == 'concluida' || t.estado == 'cancelada') {
    return <String, dynamic>{'ok': false, 'motivo': 'estado-final'};
  }
  t.estado = 'em_execucao';
  return <String, dynamic>{
    'ok': true,
    'tarefa': t,
    'aPartirDe': t.checkpoint + 1,
  };
}

Map<String, dynamic> marcarPassoSupervisor(
  SupervisorTarefas sup,
  String id,
  int indice,
) {
  final t = _acharSupervisor(sup, id);
  if (t == null) return <String, dynamic>{'ok': false, 'motivo': 'nao-encontrada'};
  if (indice < 0 || indice >= t.passos.length) {
    return <String, dynamic>{'ok': false, 'motivo': 'indice-invalido'};
  }
  if (indice > t.checkpoint) t.checkpoint = indice;
  if (t.checkpoint >= t.passos.length - 1) {
    t.estado = 'concluida';
  }
  return <String, dynamic>{'ok': true, 'tarefa': t, 'checkpoint': t.checkpoint};
}

Map<String, dynamic>? checkpointSupervisor(SupervisorTarefas sup, String id) {
  final t = _acharSupervisor(sup, id);
  if (t == null) return null;
  return <String, dynamic>{
    'tarefaId': t.id,
    'estado': t.estado,
    'checkpoint': t.checkpoint,
    'total': t.passos.length,
    'proximoPasso': t.checkpoint + 1,
  };
}

List<TarefaSupervisor> pendentesSupervisor(SupervisorTarefas sup) {
  return sup.tarefas
      .where((t) => t.estado != 'concluida' && t.estado != 'cancelada')
      .toList();
}

Map<String, dynamic> cancelarTarefaSupervisor(SupervisorTarefas sup, String id) {
  final t = _acharSupervisor(sup, id);
  if (t == null) return <String, dynamic>{'ok': false, 'motivo': 'nao-encontrada'};
  t.estado = 'cancelada';
  return <String, dynamic>{'ok': true, 'tarefa': t};
}

Map<String, dynamic> resumoSupervisor(SupervisorTarefas sup) {
  final ts = sup.tarefas;
  int cont(String e) => ts.where((t) => t.estado == e).length;
  return <String, dynamic>{
    'total': ts.length,
    'pendentes': cont('pendente'),
    'em_execucao': cont('em_execucao'),
    'pausadas': cont('pausada'),
    'concluidas': cont('concluida'),
    'canceladas': cont('cancelada'),
    'falhadas': cont('falhou'),
  };
}
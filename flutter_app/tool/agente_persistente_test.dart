// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/agente_persistente.dart';

void main() {
  // Estados e rótulos.
  assert(EstadoPlano.values.length == 5);
  assert(EstadoPlano.pendente.rotulo == 'Pendente');
  assert(EstadoPlano.emAndamento.rotulo == 'Em andamento');
  assert(EstadoPlano.aguardandoResposta.rotulo == 'Aguardando resposta');
  assert(EstadoPlano.concluido.rotulo == 'Concluída');
  assert(EstadoPlano.bloqueado.rotulo == 'Bloqueada');
  assert(EstadoPlano.concluido.terminado);
  assert(EstadoPlano.pendente.ativo);

  final agora = DateTime(2026, 12, 21, 10, 0);
  final passos = <PassoPlano>[
    const PassoPlano(id: 'p1', titulo: 'Classificar'),
    const PassoPlano(id: 'p2', titulo: 'Responder'),
  ];
  final plano = criarPlano(
    id: 'plano-1',
    titulo: 'Estudo em duas etapas',
    passos: passos,
    agora: agora,
  );
  assert(plano.estado == EstadoPlano.pendente);
  assert(plano.total == 2);
  assert(plano.proximoPasso?.id == 'p1');
  assert(validarPlano(plano) == null);

  final iniciado = iniciarPlano(plano, agora: agora);
  assert(iniciado.estado == EstadoPlano.emAndamento);

  final marcado = marcarPasso(iniciado, 'p1', EstadoPlano.concluido, agora: agora);
  assert(marcado.concluidos == 1);

  final concluido = marcarPasso(marcado, 'p2', EstadoPlano.concluido, agora: agora);
  assert(concluido.estado == EstadoPlano.concluido);
  assert(concluido.deveNotificar);

  // Bloqueio e retentativa.
  final plano2 = criarPlano(
    id: 'plano-2',
    titulo: 'Cobrar fornecedor',
    passos: const [PassoPlano(id: 'a', titulo: 'Cobrar')],
    agora: agora,
  );
  final b = marcarPasso(plano2, 'a', EstadoPlano.bloqueado, agora: agora);
  assert(b.estado == EstadoPlano.bloqueado);
  final retentado = tentarNovamente(b, agora: agora);
  assert(retentado.tentativas == 1);
  assert(retentado.passos.first.estado == EstadoPlano.pendente);

  // Limite de tentativas.
  var p = b;
  for (var i = 0; i < 5; i++) {
    p = tentarNovamente(p, agora: agora);
  }
  assert(p.tentativas <= p.maxTentativas || p.estado == EstadoPlano.bloqueado);

  // Parar tudo e retomar.
  final parado = pararTudo(plano2, agora: agora);
  assert(parado.parado);
  assert(parado.estado == EstadoPlano.bloqueado);
  assert(tudoParado([parado]));
  final retomado = retomarPlano(parado, agora: agora);
  assert(!retomado.parado);

  // Agendamento local.
  final agendado = criarPlano(
    id: 'plano-3',
    titulo: 'Resumo semanal',
    passos: const [PassoPlano(id: 'r', titulo: 'Resumir')],
    agora: agora,
    agendadoPara: agora.add(const Duration(minutes: 2)),
  );
  assert(!planoVencido(agendado, agora));
  assert(planoVencido(agendado, agora.add(const Duration(minutes: 2))));
  assert(proximaOcorrenciaPlano(agendado, agora) != null);
  assert(planosVencidos([agendado], agora: agora.add(const Duration(minutes: 2))).length == 1);

  // Prazo de acompanhamento.
  assert(prazoDeAcompanhamento('cobrar em 3 dias', agora) ==
      agora.add(const Duration(days: 3)));
  assert(prazoDeAcompanhamento('amanha', agora) == agora.add(const Duration(days: 1)));
  assert(prazoDeAcompanhamento('em uma semana', agora) == agora.add(const Duration(days: 7)));

  // JSON round-trip.
  final json = jsonDePlanos([plano]);
  final lidos = planosDeJson(json);
  assert(lidos.length == 1);
  assert(lidos.first.id == 'plano-1');
  assert(lidos.first.passos.length == 2);

  // Notificação.
  assert(planosAguardandoNotificacao([concluido]) == 1);

  // Histórico: marcado concluído tem concluidoEm.
  assert(marcado.passos.firstWhere((x) => x.id == 'p1').concluidoEm != null);

  // Parar tudo não apaga passos.
  assert(parado.passos.length == 1);

  print('ok — agente_persistente');
}

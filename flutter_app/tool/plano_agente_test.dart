// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/plano_agente.dart';

void main() {
  assert(EstadoPlano.values.length == 5);
  final agora = DateTime(2026, 12, 21, 10, 0);
  final plano = criarPlano(
    id: 'a',
    titulo: 'Agente persistente',
    passos: const [PassoPlano(id: '1', titulo: 'Passo')],
    agora: agora,
    agendadoPara: agora.add(const Duration(hours: 1)),
  );
  assert(validarPlano(plano) == null);
  assert(!planoVencido(plano, agora));
  assert(proximaOcorrenciaPlano(plano, agora) != null);
  assert(prazoDeAcompanhamento('em 2 dias', agora) == agora.add(const Duration(days: 2)));
  assert(planosAguardandoNotificacao([marcarPasso(plano, '1', EstadoPlano.concluido, agora: agora)]) >= 0);
  print('ok — plano_agente');
}

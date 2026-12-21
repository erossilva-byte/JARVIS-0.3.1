// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/tarefa_persistente.dart';

void main() {
  assert(EstadoPlano.values.length == 5);
  final agora = DateTime(2026, 12, 21, 10, 0);
  final plano = criarPlano(
    id: 't',
    titulo: 'Tarefa persistente',
    passos: const [PassoPlano(id: '1', titulo: 'Passo')],
    agora: agora,
  );
  assert(plano.estado == EstadoPlano.pendente);
  assert(plano.proximoPasso?.id == '1');
  final retomado = retomarPlano(pararTudo(plano, agora: agora), agora: agora);
  assert(!retomado.parado);
  print('ok — tarefa_persistente');
}

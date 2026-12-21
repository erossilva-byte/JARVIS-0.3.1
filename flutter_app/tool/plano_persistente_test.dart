// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/plano_persistente.dart';

void main() {
  assert(EstadoPlano.values.length == 5);
  final agora = DateTime(2026, 12, 21, 10, 0);
  final plano = criarPlano(
    id: 'p',
    titulo: 'Plano persistente',
    passos: const [PassoPlano(id: '1', titulo: 'Passo')],
    agora: agora,
  );
  assert(plano.estado == EstadoPlano.pendente);
  assert(validarPlano(plano) == null);
  final iniciado = iniciarPlano(plano, agora: agora);
  assert(iniciado.estado == EstadoPlano.emAndamento);
  final concluido = marcarPasso(iniciado, '1', EstadoPlano.concluido, agora: agora);
  assert(concluido.estado == EstadoPlano.concluido);
  assert(concluido.deveNotificar);
  final parado = pararTudo(concluido, agora: agora);
  assert(parado.parado);
  assert(tudoParado([parado]));
  final lidos = planosDeJson(jsonDePlanos([plano]));
  assert(lidos.length == 1);
  print('ok — plano_persistente');
}

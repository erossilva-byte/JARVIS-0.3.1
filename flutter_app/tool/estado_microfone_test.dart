// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/estado_microfone.dart';

void main() {
  final m = criarMaquinaEstadoMicrofone();
  assert(m.estadoAtual == 'ocioso');
  final r = m.transitar('iniciar');
  assert(r['ok'] == true && m.estadoAtual == 'ouvindo');
  final r2 = m.transitar('fala_detectada');
  assert(r2['ok'] == true && m.estadoAtual == 'processando');
  assert(m.podeTransitar('resposta_pronta') == true);
  final r3 = m.transitar('resposta_pronta');
  assert(r3['ok'] == true && m.estadoAtual == 'falando');
  assert(m.historico().length == 3);
  assert(estadoValidoEstadoMicrofone('ocioso') == true);
  assert(eventoValidoEstadoMicrofone('iniciar') == true);
  m.resetar();
  assert(m.estadoAtual == 'ocioso');
  print('ok estado_microfone');
}

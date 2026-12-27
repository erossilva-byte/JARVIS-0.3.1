// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/hermes.dart';

void main() {
  assert(normHermes('Bom Dia!') == 'bom dia');
  final t = tarefaDeHermes('calcule 2+2');
  assert(t == 'raciocinio');
  final cfg = configAtivacaoHermes(55, null);
  assert(cfg['tolerancia'] != null);
  assert(casaTokenHermes('jarvis', cfg) == true);
  assert(ativacaoPresenteHermes('oi jarvis', cfg) == true);
  assert(ecoUnicoHermes(<String, Object?>{}, 'oi', janelaMs: 3000, agora: 1000) == false);
  final e = erroTranscricaoHermes(401, '{}');
  assert(e['tipo'] == 'chave');
  final plan = planejarIaHermes(<String, Object?>{'texto': 'oi', 'provedores': <String>['groq']});
  assert((plan['ordem'] as List).contains('groq'));
  final v = validarDecisaoHermes(<String, Object?>{'fala': 'oi'}, <String, Object?>{});
  assert(v['fala'] == 'oi');
  final o = normalizarObjetosHermes(<Object?>[
    <String, Object?>{'nome': 'mesa', 'info': 'x', 'caixa': <Object?>[0.1, 0.2, 0.3, 0.4]},
  ]);
  assert(o.length == 1);
  final d = descreverObjetosHermes(o, <String, Object?>{'tratamento': 'senhor'});
  assert(d.isNotEmpty);
  final p = promptVisaoHermes('o que é isso?', <String, Object?>{'tratamento': 'senhor'});
  assert(p.contains('JSON'));
  final est = HermesEstado();
  est.contar('ia', 100);
  assert(est.metricas()['turnos'] == 1);
  print('ok hermes');
}

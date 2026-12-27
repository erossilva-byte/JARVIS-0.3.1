// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/escuta_voz.dart';

void main() {
  final n = nivelEscutaVoz(<double>[0.5, 0.5]);
  assert(n['db'] != null);
  assert(classificarEscutaVoz(-80, 0.1) == 'mudo');
  assert(wakeWordDetectadoEscutaVoz('oi jarvis tudo bem') == true);
  assert(normalizarTextoEscutaVoz('Árvore') == 'arvore');
  assert(isEchoEscutaVoz('oi', 'oi') == true);
  assert(deveInterromperEscutaVoz('fala', 400) == true);
  final r = resumirEscutaVoz(<Map<String, Object?>>[{'ms': 100, 'fala': true, 'db': -20, 'pico': 0.5, 'classe': 'bom'}]);
  assert(r['duracaoMs'] == 100);
  final g = gravarAteSilencioEscutaVoz(List<double>.filled(16000, 0.5), opcoes: {'sampleRate': 16000});
  assert(g['fim'] != null);
  final det = criarDetectorEscutaVoz();
  final st = det.processar(<double>[0.5], 16000);
  assert(st['db'] != null);
  assert(modoValidoEscutaVoz('wake'));
  assert(nomeModoEscutaVoz('wake') == 'ativacao');
  assert(precisaContinuarEscutaVoz('e ') == true);
  assert(juntarFalaEscutaVoz(['a', 'b']) == 'a b');
  final j = criarJuncaoFalaEscutaVoz();
  j.adicionar('oi,', agora: 0);
  assert(j.texto().isNotEmpty);
  final dp = criarDetectorPalmaEscutaVoz();
  assert(dp.processar(<double>[0.5], 16000)['db'] != null);
  final pal = detectarPalmaEscutaVoz(List<double>.filled(1600, 0.9));
  assert(pal['palma'] is bool);
  print('ok escuta_voz');
}

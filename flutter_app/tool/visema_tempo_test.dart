// ignore_for_file: avoid_print

import '../lib/core/visema_tempo.dart';
import '../lib/core/avatar_facial.dart';

void main() {
  final l = linhaDoTempoDeTexto('ola', segundosPorCaractere: 0.1);
  assert(l.trechos.length == 3, 'trechos');
  assert(l.duracaoTotal > 0, 'duracao');
  assert(l.visemaNoTempo(0.05) == Visema.o || l.visemaNoTempo(0.05) == Visema.o, 'visema tempo');
  assert(l.visemaNoTempo(10.0) == Visema.silencio, 'fim silencio');
  assert(l.aberturaNoTempo(0.05) >= 0, 'abertura');
  final b = l.blendNoTempo(0.05);
  assert(b.jawOpen >= 0, 'blend');
  // roundtrip
  final m = l.paraMapa();
  final r = LinhaDoTempoVisema.deMapa(m);
  assert(r != null && r.trechos.length == 3, 'roundtrip');
  // aliases
  final l2 = linha('ab');
  assert(l2.trechos.length == 2, 'alias linha');
  assert(visemaAtual(l, 0.05) == l.visemaNoTempo(0.05), 'alias visemaAtual');
  assert(aberturaAtual(l, 0.05) == l.aberturaNoTempo(0.05), 'alias aberturaAtual');
  print('ok — visema_tempo: linha do tempo, visema e aliases');
}

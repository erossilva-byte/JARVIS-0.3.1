// ignore_for_file: avoid_print

import '../lib/core/avatar_facial.dart';

void main() {
  assert(visemaDeFonema('a') == Visema.a, 'visema a');
  assert(visemaDeFonema('p') == Visema.p, 'visema p');
  assert(visemaDeFonema('') == Visema.silencio, 'silencio');

  final vs = visemasDeTexto('ola');
  assert(vs.length == 3, 'visemas texto');

  final bs = blendShapesDeVisema(Visema.a);
  assert(bs.jawOpen > 0.5, 'blend a');

  final interp = interpolarBlendShapes(
      blendShapesDeVisema(Visema.silencio),
      blendShapesDeVisema(Visema.a),
      0.5);
  assert(interp.jawOpen > 0 && interp.jawOpen < 0.7, 'interp');

  final seq = blendShapesDeTexto('oi');
  assert(seq.length == 2, 'seq');

  final rigMuscular = rigDeBlendShapes(bs);
  assert(rigMuscular.pesoDe(MusculoFacial.mandibula) > 0, 'rig');

  assert(aberturaDeVisema(Visema.a) > 0.5, 'abertura');

  // roundtrip
  final m = bs.paraMapa();
  final r = BlendShapesFacial.deMapa(m);
  assert(r != null && r.jawOpen == bs.jawOpen, 'roundtrip bs');
  final rm = rigMuscular.paraMapa();
  final rr = RigMuscular.deMapa(rm);
  assert(rr != null, 'roundtrip rig');
  final pm = PesoMuscular(musculo: MusculoFacial.mandibula, peso: 0.5).paraMapa();
  final pr = PesoMuscular.deMapa(pm);
  assert(pr != null, 'roundtrip peso');

  // alias
  assert(visema('i') == Visema.i, 'alias visema');
  assert(visemas('ab').length == 2, 'alias visemas');
  assert(blend(Visema.u).jawOpen > 0, 'alias blend');
  assert(rig(bs).pesoDe(MusculoFacial.mandibula) >= 0, 'alias rig');
  assert(abertura(Visema.o) > 0, 'alias abertura');
  assert(blends('x').isNotEmpty, 'alias blends');
  assert(pedido('avatar'), 'alias pedido');
  print('ok — avatar_facial: visemas, blend shapes, rig e aliases');
}

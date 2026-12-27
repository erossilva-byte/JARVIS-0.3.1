// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/pecas_3d.dart';

void main() {
  final m0 = novoModeloPecas3D();
  assert(m0.vertices.isEmpty);

  final c = caixaPecas3D(2, 1, 1);
  assert(c.vertices.length == 8);
  assert(c.faces.length == 6);

  final proj = projetarModeloPecas3D(c, <String, Object?>{'escala': 100, 'cx': 0, 'cy': 0});
  assert(proj['vertices'] is List && (proj['vertices'] as List).length == 8);
  assert(proj['faces'] is List && (proj['faces'] as List).length == 6);

  final r = rotacionarPecas3D(c, 10, 20, 0);
  assert(r.rotacao['x'] == 10 && r.rotacao['y'] == 20);

  final z = aplicarZoomPecas3D(c, 2);
  assert(z.zoom == 2);
  final zabs = zoomAbsolutoPecas3D(c, 10);
  assert(zabs.zoom == 6);

  final parte = adicionarPartePecas3D(c, <String, Object?>{'nome': 'parafuso', 'vertices': <Object?>[0, 1]});
  assert(parte['ok'] == true);
  final dest = destacarPartePecas3D(c, 0);
  assert(dest['ok'] == true);
  assert(c.parteAtiva == 0);
  final dest2 = destacarPartePecas3D(c, 99);
  assert(dest2['ok'] == false);

  final res = resumoPecas3D(c);
  assert(res['vertices'] == 8 && res['faces'] == 6);

  print('ok pecas_3d');
}

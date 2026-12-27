// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/imagem_zoom.dart';

void main() {
  final e0 = novoEstadoImagemZoom();
  assert(e0.aberto == false);
  assert(e0.zoom == 1);
  assert(e0.regioes.isEmpty);

  final e1 = abrirImagemZoom(null, <String, Object?>{
    'imagem': 'foto.png',
    'titulo': 'Peça',
    'explicacao': 'Explique a peça.',
    'regioes': <Object?>[
      <String, Object?>{'x': 0.3, 'y': 0.4, 'raio': 0.1, 'rotulo': 'parafuso'},
    ],
  });
  assert(e1.aberto == true);
  assert(e1.imagem == 'foto.png');
  assert(e1.titulo == 'Peça');
  assert(e1.regioes.length == 1);
  assert(e1.regiaoAtiva == 0);

  final z = zoomImagemZoom(e1, 2);
  assert(z.zoom == 2);
  final z2 = zoomImagemZoom(z, 0.5);
  assert(z2.zoom == 1);
  final zmax = zoomAbsolutoImagemZoom(null, 100);
  assert(zmax.zoom == 8);
  final zmin = zoomAbsolutoImagemZoom(null, 0.1);
  assert(zmin.zoom == 1);

  final p = panImagemZoom(e1, 10, 10);
  assert(p.panX <= 0.5 && p.panX >= -0.5);

  final t = transformacaoImagemZoom(e1);
  assert(t['css'] is String && (t['css'] as String).contains('scale'));

  final d = destacarImagemZoom(e1, 0);
  assert(d['ok'] == true);
  assert(e1.regiaoAtiva == 0);
  final d2 = destacarImagemZoom(e1, 5);
  assert(d2['ok'] == false);

  final a = adicionarRegiaoImagemZoom(e1, <String, Object?>{'x': 0.8, 'y': 0.2, 'raio': 0.05, 'rotulo': 'furo'});
  assert(a['ok'] == true);
  assert(e1.regioes.length == 2);
  final rem = removerRegiaoImagemZoom(e1, 1);
  assert(rem['ok'] == true);
  assert(e1.regioes.length == 1);

  final nr = normalizarRegiaoImagemZoom(<String, Object?>{'x': 2, 'y': -1, 'raio': 10, 'tipo': 'retangulo', 'w': 0.2, 'h': 0.3});
  assert(nr != null);
  assert(nr!['x'] == 1);
  assert(nr!['y'] == 0);
  assert(nr!['tipo'] == 'retangulo');

  final f = fecharImagemZoom(e1);
  assert(f.aberto == false);
  assert(f.imagem == null);
  assert(f.regioes.isEmpty);

  final res = resumoImagemZoom(abrirImagemZoom(null, <String, Object?>{
    'imagem': 'x.png',
    'regioes': <Object?>[<String, Object?>{'x': 0.1, 'y': 0.1}],
  }));
  assert(res['aberto'] == true);
  assert(res['temImagem'] == true);
  assert(res['regioes'] == 1);

  print('ok imagem_zoom');
}

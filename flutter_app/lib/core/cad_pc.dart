/// CAD PC — Dart puro (helpers; IO injetado).
library;

import 'dart:math' as math;

const int limiteArquivoCadPc = 64 * 1024 * 1024;
const int limiteTriangulosCadPc = 200000;

String escaparCadPc(Object? s) {
  var t = (s ?? '').toString().replaceAll(RegExp(r'[^A-Za-z0-9._-]+'), '-').replaceAll(RegExp(r'^-+'), '');
  if (t.isEmpty) t = 'modelo';
  return t;
}

List<List<Object?>> paresDxfCadPc(String texto) {
  final linhas = texto.replaceAll(RegExp(r'\r\n?'), '\n').split('\n');
  final pares = <List<Object?>>[];
  var i = 0;
  while (i + 1 < linhas.length) {
    final codigo = int.tryParse(linhas[i].trim());
    if (codigo == null) { i -= 1; i++; continue; }
    pares.add(<Object?>[codigo, linhas[i + 1]]);
    i += 2;
  }
  return pares;
}

Map<String, Object?> malhaParaVisualCadPc(Map<String, Object?> m) {
  final trisAll = (m['triangulos'] as List?) ?? <Object?>[];
  final tris = trisAll.length > limiteTriangulosCadPc ? trisAll.sublist(0, limiteTriangulosCadPc) : trisAll;
  final usados = <int>{};
  for (final t in tris) {
    if (t is List && t.length >= 3) {
      usados.add((t[0] as num).toInt());
      usados.add((t[1] as num).toInt());
      usados.add((t[2] as num).toInt());
    }
  }
  return <String, Object?>{
    'tipo': '3d',
    'vertices': m['vertices'],
    'triangulos': tris,
    'totalTriangulos': trisAll.length,
    'truncada': trisAll.length > tris.length,
    'bbox': null,
  };
}

Map<String, Object?> geometriaDxfCadPc(String texto) {
  final pares = paresDxfCadPc(texto);
  final segmentos = <Map<String, Object?>>[];
  final camadas = <String>{};
  final tipos = <String, int>{};
  var atual = '';
  var camada = '0';
  var pontos = <List<double>>[];
  final mapa = <int, List<double>>{};
  var fechada = false;
  var raioCirculo = double.nan;
  final min = <double>[double.infinity, double.infinity];
  final max = <double>[-double.infinity, -double.infinity];

  void atualizarCaixa(double x, double y) {
    if (!x.isFinite || !y.isFinite) return;
    if (x < min[0]) min[0] = x;
    if (x > max[0]) max[0] = x;
    if (y < min[1]) min[1] = y;
    if (y > max[1]) max[1] = y;
  }

  void guardarSegmento(double x1, double y1, double x2, double y2) {
    if (![x1, y1, x2, y2].every((v) => v.isFinite)) return;
    segmentos.add(<String, Object?>{'x1': x1, 'y1': y1, 'x2': x2, 'y2': y2, 'camada': camada});
    atualizarCaixa(x1, y1);
    atualizarCaixa(x2, y2);
  }

  void fecharPoligono(List<List<double>> lista) {
    for (var i = 0; i + 1 < lista.length; i++) {
      guardarSegmento(lista[i][0], lista[i][1], lista[i + 1][0], lista[i + 1][1]);
    }
    if (fechada && lista.length > 2) {
      guardarSegmento(lista[lista.length - 1][0], lista[lista.length - 1][1], lista[0][0], lista[0][1]);
    }
  }

  void concluir() {
    if (atual.isEmpty) return;
    tipos[atual] = (tipos[atual] ?? 0) + 1;
    if (pontos.isEmpty) {
      final ks = mapa.keys.toList()..sort();
      pontos = ks.map((k) => mapa[k]!).where((p) => p[0].isFinite && p[1].isFinite).toList();
    }
    if (atual == 'LINE' && pontos.length >= 2) {
      guardarSegmento(pontos[0][0], pontos[0][1], pontos[1][0], pontos[1][1]);
    } else if (atual == 'LWPOLYLINE' || atual == 'POLYLINE') {
      fecharPoligono(pontos);
    } else if (atual == '3DFACE' && pontos.length >= 3) {
      guardarSegmento(pontos[0][0], pontos[0][1], pontos[1][0], pontos[1][1]);
      guardarSegmento(pontos[1][0], pontos[1][1], pontos[2][0], pontos[2][1]);
      guardarSegmento(pontos[2][0], pontos[2][1], pontos[0][0], pontos[0][1]);
      if (pontos.length > 3) {
        guardarSegmento(pontos[3][0], pontos[3][1], pontos[0][0], pontos[0][1]);
        guardarSegmento(pontos[2][0], pontos[2][1], pontos[3][0], pontos[3][1]);
      }
    } else if (atual == 'CIRCLE' && pontos.isNotEmpty && raioCirculo.isFinite && raioCirculo > 0) {
      final cx = pontos[0][0];
      final cy = pontos[0][1];
      var px = cx + raioCirculo;
      var py = cy;
      for (var i = 1; i <= 48; i++) {
        final a = (i / 48) * math.pi * 2;
        final x = cx + raioCirculo * math.cos(a);
        final y = cy + raioCirculo * math.sin(a);
        guardarSegmento(px, py, x, y);
        px = x;
        py = y;
      }
    }
    atual = '';
    pontos = <List<double>>[];
    mapa.clear();
    fechada = false;
    raioCirculo = double.nan;
  }

  for (final par in pares) {
    final codigo = (par[0] as num).toInt();
    final valor = (par[1] ?? '').toString().trim();
    if (codigo == 0) {
      if (valor == 'VERTEX' || valor == 'SEQEND') continue;
      concluir();
      atual = valor;
      camada = '0';
      continue;
    }
    if (atual.isEmpty) continue;
    if (codigo == 8) {
      camada = valor.isEmpty ? '0' : valor;
      camadas.add(camada);
      continue;
    }
    if (codigo == 70 && (atual == 'POLYLINE' || atual == 'LWPOLYLINE')) {
      fechada = (int.tryParse(valor) ?? 0) & 1 == 1;
      continue;
    }
    if (codigo == 40 && atual == 'CIRCLE') {
      raioCirculo = double.tryParse(valor) ?? double.nan;
      continue;
    }
    if (atual == 'LWPOLYLINE' || atual == 'POLYLINE') {
      if (codigo == 10) {
        pontos.add(<double>[double.tryParse(valor) ?? double.nan, double.nan]);
        continue;
      }
      if (codigo == 20 && pontos.isNotEmpty) {
        pontos[pontos.length - 1][1] = double.tryParse(valor) ?? double.nan;
        continue;
      }
      continue;
    }
    if (codigo >= 10 && codigo <= 13) {
      final k = codigo - 10;
      mapa.putIfAbsent(k, () => <double>[double.nan, double.nan]);
      mapa[k]![0] = double.tryParse(valor) ?? double.nan;
      continue;
    }
    if (codigo >= 20 && codigo <= 23) {
      final k = codigo - 20;
      mapa.putIfAbsent(k, () => <double>[double.nan, double.nan]);
      mapa[k]![1] = double.tryParse(valor) ?? double.nan;
      continue;
    }
  }
  concluir();

  Map<String, Object?> bbox;
  if (min[0].isFinite) {
    bbox = <String, Object?>{
      'min': <double>[min[0], min[1], 0],
      'max': <double>[max[0], max[1], 0],
      'tamanho': <double>[max[0] - min[0], max[1] - min[1], 0],
    };
  } else {
    bbox = <String, Object?>{'min': <double>[0, 0], 'max': <double>[0, 0], 'tamanho': <double>[0, 0, 0]};
  }
  return <String, Object?>{
    'ok': segmentos.isNotEmpty,
    'tipo': '2d',
    'segmentos': segmentos.length > 60000 ? segmentos.sublist(0, 60000) : segmentos,
    'camadas': camadas.toList(),
    'tipos': tipos,
    'bbox': bbox,
    'aviso': segmentos.isNotEmpty ? '' : 'O DXF não tem LINE/LWPOLYLINE/POLYLINE/CIRCLE/3DFACE legíveis para desenhar.',
  };
}

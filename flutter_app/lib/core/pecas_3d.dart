/// Visualizador 3D simplificado de peças — Dart puro.
///
/// Modelo 3D mínimo (vértices, faces, partes), rotação, zoom, projeção
/// perspectiva e destaque de partes. Sem Flutter, sem rede, sem aparelho.
library;

import 'dart:math' as math;

double _numeroPecas3D(Object? v, double padrao) {
  if (v is num) {
    final n = v.toDouble();
    if (n.isFinite) return n;
  }
  final n = double.tryParse(v?.toString() ?? '');
  if (n == null || !n.isFinite) return padrao;
  return n;
}

double _limitarPecas3D(double v, double min, double max) {
  if (v < min) return min;
  if (v > max) return max;
  return v;
}

double _radPecas3D(double g) => g * math.pi / 180.0;

Map<String, Object?> rotacionarPontoPecas3D(Map<String, Object?> p, double rx, double ry, double rz) {
  var x = _numeroPecas3D(p['x'], 0);
  var y = _numeroPecas3D(p['y'], 0);
  var z = _numeroPecas3D(p['z'], 0);
  final cy = math.cos(rx);
  final sy = math.sin(rx);
  final y1 = y * cy - z * sy;
  final z1 = y * sy + z * cy;
  final cx = math.cos(ry);
  final sx = math.sin(ry);
  final x2 = x * cx + z1 * sx;
  final z2 = -x * sx + z1 * cx;
  final cz = math.cos(rz);
  final sz = math.sin(rz);
  final x3 = x2 * cz - y1 * sz;
  final y3 = x2 * sz + y1 * cz;
  return <String, Object?>{'x': x3, 'y': y3, 'z': z2};
}

Map<String, Object?> projetarPecas3D(Map<String, Object?> p, double escala, double cx, double cy) {
  final z = _numeroPecas3D(p['z'], 0);
  final f = escala / (escala + z);
  final x = _numeroPecas3D(p['x'], 0);
  final y = _numeroPecas3D(p['y'], 0);
  return <String, Object?>{'x': x * f + cx, 'y': y * f + cy, 'z': z, 'escala': f};
}

class ModeloPecas3D {
  List<Map<String, Object?>> vertices = <Map<String, Object?>>[];
  List<Map<String, Object?>> faces = <Map<String, Object?>>[];
  List<Map<String, Object?>> partes = <Map<String, Object?>>[];
  Map<String, double> rotacao = <String, double>{'x': 0, 'y': 0, 'z': 0};
  double zoom = 1;
  int parteAtiva = -1;
}

ModeloPecas3D novoModeloPecas3D() => ModeloPecas3D();

ModeloPecas3D caixaPecas3D(Object? l, Object? a, Object? p) {
  final L = _numeroPecas3D(l, 1);
  final A = _numeroPecas3D(a, 1);
  final P = _numeroPecas3D(p, 1);
  final v = <List<double>>[
    [-L / 2, -A / 2, -P / 2],
    [L / 2, -A / 2, -P / 2],
    [L / 2, A / 2, -P / 2],
    [-L / 2, A / 2, -P / 2],
    [-L / 2, -A / 2, P / 2],
    [L / 2, -A / 2, P / 2],
    [L / 2, A / 2, P / 2],
    [-L / 2, A / 2, P / 2],
  ];
  final f = <List<int>>[
    [0, 1, 2, 3],
    [4, 5, 6, 7],
    [0, 1, 5, 4],
    [2, 3, 7, 6],
    [0, 3, 7, 4],
    [1, 2, 6, 5],
  ];
  final m = novoModeloPecas3D();
  m.vertices = v.map((c) => <String, Object?>{'x': c[0], 'y': c[1], 'z': c[2]}).toList();
  m.faces = f.map((c) => <String, Object?>{'vertices': c.toList(), 'cor': '#64e6b1'}).toList();
  m.partes = <Map<String, Object?>>[
    <String, Object?>{'nome': 'corpo', 'vertices': <int>[0, 1, 2, 3, 4, 5, 6, 7]},
  ];
  return m;
}

ModeloPecas3D deVerticesPecas3D(Object? vertices, Object? faces) {
  final m = novoModeloPecas3D();
  if (vertices is List) {
    m.vertices = vertices.map((v) {
      final mm = v is Map ? Map<String, Object?>.from(v) : <String, Object?>{};
      return <String, Object?>{
        'x': _numeroPecas3D(mm['x'], 0),
        'y': _numeroPecas3D(mm['y'], 0),
        'z': _numeroPecas3D(mm['z'], 0),
      };
    }).toList();
  } else {
    m.vertices = <Map<String, Object?>>[];
  }
  if (faces is List) {
    m.faces = faces.map((f) {
      final mm = f is Map ? Map<String, Object?>.from(f) : <String, Object?>{};
      List<int> verts;
      if (mm['vertices'] is List) {
        verts = (mm['vertices'] as List).map((e) => (e is num) ? e.toInt() : int.tryParse(e.toString()) ?? 0).toList();
      } else if (f is List) {
        verts = f.map((e) => (e is num) ? e.toInt() : int.tryParse(e.toString()) ?? 0).toList();
      } else {
        verts = <int>[];
      }
      final cor = (mm['cor'] ?? mm['color'] ?? '#64e6b1').toString();
      return <String, Object?>{'vertices': verts, 'cor': cor};
    }).toList();
  } else {
    m.faces = <Map<String, Object?>>[];
  }
  return m;
}

ModeloPecas3D rotacionarPecas3D(ModeloPecas3D? modelo, Object? rx, Object? ry, Object? rz) {
  final m = modelo ?? novoModeloPecas3D();
  m.rotacao['x'] = (m.rotacao['x'] ?? 0) + _numeroPecas3D(rx, 0);
  m.rotacao['y'] = (m.rotacao['y'] ?? 0) + _numeroPecas3D(ry, 0);
  m.rotacao['z'] = (m.rotacao['z'] ?? 0) + _numeroPecas3D(rz, 0);
  return m;
}

ModeloPecas3D rotacaoAbsolutaPecas3D(ModeloPecas3D? modelo, Object? rx, Object? ry, Object? rz) {
  final m = modelo ?? novoModeloPecas3D();
  m.rotacao['x'] = _numeroPecas3D(rx, 0);
  m.rotacao['y'] = _numeroPecas3D(ry, 0);
  m.rotacao['z'] = _numeroPecas3D(rz, 0);
  return m;
}

ModeloPecas3D aplicarZoomPecas3D(ModeloPecas3D? modelo, Object? fator) {
  final m = modelo ?? novoModeloPecas3D();
  m.zoom = _limitarPecas3D(_numeroPecas3D(m.zoom, 1) * _numeroPecas3D(fator, 1), 0.3, 6);
  return m;
}

ModeloPecas3D zoomAbsolutoPecas3D(ModeloPecas3D? modelo, Object? valor) {
  final m = modelo ?? novoModeloPecas3D();
  m.zoom = _limitarPecas3D(_numeroPecas3D(valor, 1), 0.3, 6);
  return m;
}

Map<String, Object?> projetarModeloPecas3D(ModeloPecas3D? modelo, [Map<String, Object?>? opcoes]) {
  final m = modelo ?? novoModeloPecas3D();
  final o = opcoes ?? <String, Object?>{};
  final escala = _numeroPecas3D(o['escala'], 200) * _numeroPecas3D(m.zoom, 1);
  final cx = _numeroPecas3D(o['cx'], 0);
  final cy = _numeroPecas3D(o['cy'], 0);
  final rx = _radPecas3D(_numeroPecas3D(m.rotacao['x'], 0));
  final ry = _radPecas3D(_numeroPecas3D(m.rotacao['y'], 0));
  final rz = _radPecas3D(_numeroPecas3D(m.rotacao['z'], 0));
  final projetados = m.vertices.map((v) {
    final r = rotacionarPontoPecas3D(v, rx, ry, rz);
    return projetarPecas3D(r, escala, cx, cy);
  }).toList();
  final facesProjetadas = m.faces.asMap().entries.map((entry) {
    final fi = entry.key;
    final f = entry.value;
    final vertsRaw = f['vertices'];
    final verts = <Map<String, Object?>>[];
    if (vertsRaw is List) {
      for (final i in vertsRaw) {
        final idx = (i is num) ? i.toInt() : int.tryParse(i.toString());
        if (idx != null && idx >= 0 && idx < projetados.length) {
          verts.add(projetados[idx]);
        }
      }
    }
    final zMedio = verts.isEmpty
        ? 0.0
        : verts.map((p) => _numeroPecas3D(p['z'], 0)).reduce((a, b) => a + b) / verts.length;
    return <String, Object?>{
      'indice': fi,
      'vertices': verts,
      'z': zMedio,
      'cor': f['cor'],
    };
  }).toList();
  facesProjetadas.sort((a, b) => _numeroPecas3D(a['z'], 0).compareTo(_numeroPecas3D(b['z'], 0)));
  return <String, Object?>{
    'vertices': projetados,
    'faces': facesProjetadas,
    'rotacao': Map<String, Object?>.from(m.rotacao.map((k, v) => MapEntry(k, v))),
    'zoom': m.zoom,
  };
}

Map<String, Object?> destacarPartePecas3D(ModeloPecas3D? modelo, Object? indice) {
  final m = modelo ?? novoModeloPecas3D();
  int? i;
  if (indice is num) {
    i = indice.toInt();
  } else {
    i = int.tryParse(indice?.toString() ?? '');
  }
  if (i == null || i < 0 || i >= m.partes.length) {
    return <String, Object?>{'ok': false, 'erro': 'Parte inexistente.'};
  }
  m.parteAtiva = i;
  if (m.zoom < 1.5) m.zoom = 1.5;
  return <String, Object?>{'ok': true, 'parte': m.partes[i]};
}

Map<String, Object?> adicionarPartePecas3D(ModeloPecas3D? modelo, Object? parte) {
  final m = modelo ?? novoModeloPecas3D();
  if (parte is! Map || (parte['nome'] == null)) {
    return <String, Object?>{'ok': false, 'erro': 'Parte invalida.'};
  }
  final pm = Map<String, Object?>.from(parte);
  final nomeRaw = (pm['nome'] ?? '').toString().trim();
  final nome = nomeRaw.length > 60 ? nomeRaw.substring(0, 60) : nomeRaw;
  final verts = pm['vertices'];
  m.partes.add(<String, Object?>{
    'nome': nome,
    'vertices': verts is List ? List<Object?>.from(verts) : <Object?>[],
  });
  return <String, Object?>{'ok': true, 'total': m.partes.length};
}

Map<String, Object?> resumoPecas3D(ModeloPecas3D? modelo) {
  final m = modelo ?? novoModeloPecas3D();
  return <String, Object?>{
    'vertices': m.vertices.length,
    'faces': m.faces.length,
    'partes': m.partes.length,
    'parteAtiva': m.parteAtiva,
    'rotacao': Map<String, Object?>.from(m.rotacao.map((k, v) => MapEntry(k, v))),
    'zoom': m.zoom,
  };
}

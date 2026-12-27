/// Overlay de imagem com zoom, pan e destaque — Dart puro.
///
/// Estado mutável de um overlay de imagem: aberto/fechado, imagem, título,
/// explicação, zoom, pan, regiões de destaque. Sem Flutter, sem rede,
/// sem aparelho. Lógica de zoom/pan/destaque/regiões.
library;

const zoomMinImagemZoom = 1.0;
const zoomMaxImagemZoom = 8.0;
const zoomPassoImagemZoom = 0.25;

double _numeroImagemZoom(Object? v, double padrao) {
  if (v is num) {
    final n = v.toDouble();
    if (n.isFinite) return n;
  }
  final n = double.tryParse(v?.toString() ?? '');
  if (n == null || !n.isFinite) return padrao;
  return n;
}

double _limitarImagemZoom(double v, double min, double max) {
  if (v < min) return min;
  if (v > max) return max;
  return v;
}

Map<String, Object?>? normalizarRegiaoImagemZoom(Object? r) {
  if (r is! Map) return null;
  final m = Map<String, Object?>.from(r);
  final tipoRaw = (m['tipo'] ?? m['type'])?.toString();
  final tipo = (tipoRaw == 'retangulo' || tipoRaw == 'rect') ? 'retangulo' : 'circulo';
  final x = _limitarImagemZoom(_numeroImagemZoom(m['x'], 0.5), 0, 1);
  final y = _limitarImagemZoom(_numeroImagemZoom(m['y'], 0.5), 0, 1);
  final w = _limitarImagemZoom(_numeroImagemZoom(m['w'], 0.1), 0.01, 1);
  final h = _limitarImagemZoom(_numeroImagemZoom(m['h'], 0.1), 0.01, 1);
  final raio = _limitarImagemZoom(_numeroImagemZoom(m['raio'] ?? m['radius'], 0.08), 0.01, 0.5);
  final rotuloRaw = (m['rotulo'] ?? m['label'] ?? '').toString().trim();
  final rotulo = rotuloRaw.length > 80 ? rotuloRaw.substring(0, 80) : rotuloRaw;
  final corRaw = (m['cor'] ?? m['color'] ?? '#64e6b1').toString().trim();
  final cor = corRaw.length > 20 ? corRaw.substring(0, 20) : corRaw;
  return <String, Object?>{
    'tipo': tipo,
    'x': x,
    'y': y,
    'w': w,
    'h': h,
    'raio': raio,
    'rotulo': rotulo,
    'cor': cor,
  };
}

class ImagemZoomEstado {
  bool aberto = false;
  Object? imagem;
  String titulo = '';
  String explicacao = '';
  double zoom = 1;
  double panX = 0;
  double panY = 0;
  List<Map<String, Object?>> regioes = <Map<String, Object?>>[];
  int regiaoAtiva = -1;
}

ImagemZoomEstado novoEstadoImagemZoom() => ImagemZoomEstado();

ImagemZoomEstado abrirImagemZoom(ImagemZoomEstado? estado, [Map<String, Object?>? opcoes]) {
  final e = estado ?? novoEstadoImagemZoom();
  final o = opcoes ?? <String, Object?>{};
  e.aberto = true;
  e.imagem = o['imagem'] ?? o['src'];
  var titulo = (o['titulo'] ?? '').toString().trim();
  if (titulo.length > 120) titulo = titulo.substring(0, 120);
  e.titulo = titulo;
  var explicacao = (o['explicacao'] ?? o['texto'] ?? '').toString().trim();
  if (explicacao.length > 2000) explicacao = explicacao.substring(0, 2000);
  e.explicacao = explicacao;
  e.zoom = 1;
  e.panX = 0;
  e.panY = 0;
  final reg = o['regioes'];
  if (reg is List) {
    e.regioes = reg.map(normalizarRegiaoImagemZoom).whereType<Map<String, Object?>>().toList();
  } else {
    e.regioes = <Map<String, Object?>>[];
  }
  e.regiaoAtiva = e.regioes.isNotEmpty ? 0 : -1;
  return e;
}

ImagemZoomEstado fecharImagemZoom(ImagemZoomEstado? estado) {
  final e = estado ?? novoEstadoImagemZoom();
  e.aberto = false;
  e.imagem = null;
  e.regioes = <Map<String, Object?>>[];
  e.regiaoAtiva = -1;
  e.zoom = 1;
  e.panX = 0;
  e.panY = 0;
  return e;
}

ImagemZoomEstado ajustarPanImagemZoom(ImagemZoomEstado? estado) {
  final e = estado ?? novoEstadoImagemZoom();
  final z = _numeroImagemZoom(e.zoom, 1);
  final maxPan = (z - 1) * 0.5;
  e.panX = _limitarImagemZoom(_numeroImagemZoom(e.panX, 0), -maxPan, maxPan);
  e.panY = _limitarImagemZoom(_numeroImagemZoom(e.panY, 0), -maxPan, maxPan);
  return e;
}

ImagemZoomEstado zoomImagemZoom(ImagemZoomEstado? estado, Object? fator) {
  final e = estado ?? novoEstadoImagemZoom();
  var z = _limitarImagemZoom(
      _numeroImagemZoom(e.zoom, 1) * _numeroImagemZoom(fator, 1), zoomMinImagemZoom, zoomMaxImagemZoom);
  z = (z / zoomPassoImagemZoom).round() * zoomPassoImagemZoom;
  z = _limitarImagemZoom(z, zoomMinImagemZoom, zoomMaxImagemZoom);
  e.zoom = z;
  return ajustarPanImagemZoom(e);
}

ImagemZoomEstado zoomAbsolutoImagemZoom(ImagemZoomEstado? estado, Object? valor) {
  final e = estado ?? novoEstadoImagemZoom();
  e.zoom = _limitarImagemZoom(_numeroImagemZoom(valor, 1), zoomMinImagemZoom, zoomMaxImagemZoom);
  return ajustarPanImagemZoom(e);
}

ImagemZoomEstado panImagemZoom(ImagemZoomEstado? estado, Object? dx, Object? dy) {
  final e = estado ?? novoEstadoImagemZoom();
  e.panX += _numeroImagemZoom(dx, 0);
  e.panY += _numeroImagemZoom(dy, 0);
  return ajustarPanImagemZoom(e);
}

Map<String, Object?> transformacaoImagemZoom(ImagemZoomEstado? estado) {
  final e = estado ?? novoEstadoImagemZoom();
  final z = _numeroImagemZoom(e.zoom, 1);
  final px = _numeroImagemZoom(e.panX, 0);
  final py = _numeroImagemZoom(e.panY, 0);
  return <String, Object?>{
    'escala': z,
    'translateX': px * 100,
    'translateY': py * 100,
    'css': 'scale($z) translate(${px * 100}%, ${py * 100}%)',
  };
}

Map<String, Object?> destacarImagemZoom(ImagemZoomEstado? estado, Object? indice) {
  final e = estado ?? novoEstadoImagemZoom();
  int? i;
  if (indice is num) {
    i = indice.toInt();
  } else {
    i = int.tryParse(indice?.toString() ?? '');
  }
  if (i == null || i < 0 || i >= e.regioes.length) {
    e.regiaoAtiva = -1;
    return <String, Object?>{'ok': false, 'erro': 'Região inexistente.'};
  }
  e.regiaoAtiva = i;
  final r = e.regioes[i];
  e.panX = 0.5 - _numeroImagemZoom(r['x'], 0.5);
  e.panY = 0.5 - _numeroImagemZoom(r['y'], 0.5);
  ajustarPanImagemZoom(e);
  if (e.zoom < 2) e.zoom = 2;
  return <String, Object?>{'ok': true, 'regiao': r};
}

Map<String, Object?> adicionarRegiaoImagemZoom(ImagemZoomEstado? estado, Object? regiao) {
  final e = estado ?? novoEstadoImagemZoom();
  final r = normalizarRegiaoImagemZoom(regiao);
  if (r == null) return <String, Object?>{'ok': false, 'erro': 'Região inválida.'};
  if (e.regioes.length >= 20) {
    return <String, Object?>{'ok': false, 'erro': 'Limite de regiões atingido.'};
  }
  e.regioes.add(r);
  return <String, Object?>{'ok': true, 'total': e.regioes.length};
}

Map<String, Object?> removerRegiaoImagemZoom(ImagemZoomEstado? estado, Object? indice) {
  final e = estado ?? novoEstadoImagemZoom();
  int? i;
  if (indice is num) {
    i = indice.toInt();
  } else {
    i = int.tryParse(indice?.toString() ?? '');
  }
  if (i == null || i < 0 || i >= e.regioes.length) {
    return <String, Object?>{'ok': false, 'erro': 'Região inexistente.'};
  }
  e.regioes.removeAt(i);
  if (e.regiaoAtiva >= e.regioes.length) {
    e.regiaoAtiva = e.regioes.isNotEmpty ? e.regioes.length - 1 : -1;
  }
  return <String, Object?>{'ok': true, 'total': e.regioes.length};
}

Map<String, Object?>? regiaoAtivaImagemZoom(ImagemZoomEstado? estado) {
  final e = estado ?? novoEstadoImagemZoom();
  if (e.regiaoAtiva >= 0 && e.regiaoAtiva < e.regioes.length) {
    return e.regioes[e.regiaoAtiva];
  }
  return null;
}

Map<String, Object?> resumoImagemZoom(ImagemZoomEstado? estado) {
  final e = estado ?? novoEstadoImagemZoom();
  return <String, Object?>{
    'aberto': e.aberto,
    'temImagem': e.imagem != null,
    'zoom': _numeroImagemZoom(e.zoom, 1),
    'pan': <String, Object?>{'x': _numeroImagemZoom(e.panX, 0), 'y': _numeroImagemZoom(e.panY, 0)},
    'regioes': e.regioes.length,
    'regiaoAtiva': e.regiaoAtiva,
    'titulo': e.titulo,
  };
}

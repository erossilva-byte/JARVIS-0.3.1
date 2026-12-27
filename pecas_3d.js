/* J.A.R.V.I.S. Nova - Visualizador 3D simplificado de pecas (puro, UMD). */
(function (raiz, fabrica) {
  var api = fabrica();
  if (typeof module === 'object' && module.exports) module.exports = api;
  if (raiz) raiz.Pecas3D = api;
})(typeof window !== 'undefined' ? window : null, function () {
  'use strict';

  function numero(v, padrao) {
    var n = Number(v);
    return Number.isFinite(n) ? n : padrao;
  }

  function limitar(v, min, max) {
    return Math.min(max, Math.max(min, v));
  }

  function rad(g) { return g * Math.PI / 180; }

  function rotacionarPonto(p, rx, ry, rz) {
    var x = p.x, y = p.y, z = p.z;
    var cy = Math.cos(rx), sy = Math.sin(rx);
    var y1 = y * cy - z * sy;
    var z1 = y * sy + z * cy;
    var cx = Math.cos(ry), sx = Math.sin(ry);
    var x2 = x * cx + z1 * sx;
    var z2 = -x * sx + z1 * cx;
    var cz = Math.cos(rz), sz = Math.sin(rz);
    var x3 = x2 * cz - y1 * sz;
    var y3 = x2 * sz + y1 * cz;
    return { x: x3, y: y3, z: z2 };
  }

  function projetar(p, escala, cx, cy) {
    var f = escala / (escala + p.z);
    return { x: p.x * f + cx, y: p.y * f + cy, z: p.z, escala: f };
  }

  function novoModelo() {
    return {
      vertices: [],
      faces: [],
      partes: [],
      rotacao: { x: 0, y: 0, z: 0 },
      zoom: 1,
      parteAtiva: -1,
    };
  }

  function caixa(l, a, p) {
    var L = numero(l, 1), A = numero(a, 1), P = numero(p, 1);
    var v = [
      [-L/2,-A/2,-P/2],[L/2,-A/2,-P/2],[L/2,A/2,-P/2],[-L/2,A/2,-P/2],
      [-L/2,-A/2,P/2],[L/2,-A/2,P/2],[L/2,A/2,P/2],[-L/2,A/2,P/2]
    ];
    var f = [
      [0,1,2,3],[4,5,6,7],[0,1,5,4],[2,3,7,6],[0,3,7,4],[1,2,6,5]
    ];
    var m = novoModelo();
    m.vertices = v.map(function (c) { return { x: c[0], y: c[1], z: c[2] }; });
    m.faces = f.map(function (c) { return { vertices: c.slice(), cor: '#64e6b1' }; });
    m.partes = [{ nome: 'corpo', vertices: [0,1,2,3,4,5,6,7] }];
    return m;
  }

  function deVertices(vertices, faces) {
    var m = novoModelo();
    m.vertices = Array.isArray(vertices) ? vertices.map(function (v) { return { x: numero(v.x,0), y: numero(v.y,0), z: numero(v.z,0) }; }) : [];
    m.faces = Array.isArray(faces) ? faces.map(function (f) {
      return { vertices: Array.isArray(f.vertices) ? f.vertices.slice() : (Array.isArray(f) ? f.slice() : []), cor: String(f.cor || '#64e6b1') };
    }) : [];
    return m;
  }

  function rotacionar(modelo, rx, ry, rz) {
    var m = modelo || novoModelo();
    m.rotacao.x += numero(rx, 0);
    m.rotacao.y += numero(ry, 0);
    m.rotacao.z += numero(rz, 0);
    return m;
  }

  function rotacaoAbsoluta(modelo, rx, ry, rz) {
    var m = modelo || novoModelo();
    m.rotacao.x = numero(rx, 0);
    m.rotacao.y = numero(ry, 0);
    m.rotacao.z = numero(rz, 0);
    return m;
  }

  function aplicarZoom(modelo, fator) {
    var m = modelo || novoModelo();
    m.zoom = limitar(numero(m.zoom, 1) * numero(fator, 1), 0.3, 6);
    return m;
  }

  function zoomAbsoluto(modelo, valor) {
    var m = modelo || novoModelo();
    m.zoom = limitar(numero(valor, 1), 0.3, 6);
    return m;
  }

  function projetarModelo(modelo, opcoes) {
    var m = modelo || novoModelo();
    var o = opcoes || {};
    var escala = numero(o.escala, 200) * numero(m.zoom, 1);
    var cx = numero(o.cx, 0);
    var cy = numero(o.cy, 0);
    var rx = rad(numero(m.rotacao.x, 0));
    var ry = rad(numero(m.rotacao.y, 0));
    var rz = rad(numero(m.rotacao.z, 0));
    var projetados = m.vertices.map(function (v) {
      var r = rotacionarPonto(v, rx, ry, rz);
      return projetar(r, escala, cx, cy);
    });
    var facesProjetadas = m.faces.map(function (f, fi) {
      var verts = (f.vertices || []).map(function (i) { return projetados[i]; }).filter(Boolean);
      var zMedio = verts.reduce(function (a, p) { return a + (p.z || 0); }, 0) / Math.max(1, verts.length);
      return { indice: fi, vertices: verts, z: zMedio, cor: f.cor };
    });
    facesProjetadas.sort(function (a, b) { return a.z - b.z; });
    return { vertices: projetados, faces: facesProjetadas, rotacao: m.rotacao, zoom: m.zoom };
  }

  function destacarParte(modelo, indice) {
    var m = modelo || novoModelo();
    var i = Number(indice);
    if (!Number.isInteger(i) || i < 0 || i >= m.partes.length) return { ok: false, erro: 'Parte inexistente.' };
    m.parteAtiva = i;
    if (m.zoom < 1.5) m.zoom = 1.5;
    return { ok: true, parte: m.partes[i] };
  }

  function adicionarParte(modelo, parte) {
    var m = modelo || novoModelo();
    if (!parte || !parte.nome) return { ok: false, erro: 'Parte invalida.' };
    m.partes.push({ nome: String(parte.nome).trim().slice(0, 60), vertices: Array.isArray(parte.vertices) ? parte.vertices.slice() : [] });
    return { ok: true, total: m.partes.length };
  }

  function resumo(modelo) {
    var m = modelo || novoModelo();
    return {
      vertices: m.vertices.length,
      faces: m.faces.length,
      partes: m.partes.length,
      parteAtiva: m.parteAtiva,
      rotacao: m.rotacao,
      zoom: m.zoom,
    };
  }

  return {
    novoModelo: novoModelo,
    caixa: caixa,
    deVertices: deVertices,
    rotacionar: rotacionar,
    rotacaoAbsoluta: rotacaoAbsoluta,
    aplicarZoom: aplicarZoom,
    zoomAbsoluto: zoomAbsoluto,
    projetarModelo: projetarModelo,
    destacarParte: destacarParte,
    adicionarParte: adicionarParte,
    resumo: resumo,
    rotacionarPonto: rotacionarPonto,
    projetar: projetar,
  };
});

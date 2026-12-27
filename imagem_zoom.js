/* J.A.R.V.I.S. Nova - Overlay de imagem com zoom, pan e destaque (puro, UMD). */
(function (raiz, fabrica) {
  var api = fabrica();
  if (typeof module === 'object' && module.exports) module.exports = api;
  if (raiz) raiz.ImagemZoom = api;
})(typeof window !== 'undefined' ? window : null, function () {
  'use strict';

  var ZOOM_MIN = 1;
  var ZOOM_MAX = 8;
  var ZOOM_PASSO = 0.25;

  function numero(v, padrao) {
    var n = Number(v);
    return Number.isFinite(n) ? n : padrao;
  }

  function limitar(v, min, max) {
    return Math.min(max, Math.max(min, v));
  }

  function normalizarRegiao(r) {
    if (!r || typeof r !== 'object') return null;
    var tipo = (r.tipo === 'retangulo' || r.tipo === 'rect') ? 'retangulo' : 'circulo';
    var x = limitar(numero(r.x, 0.5), 0, 1);
    var y = limitar(numero(r.y, 0.5), 0, 1);
    var w = limitar(numero(r.w, 0.1), 0.01, 1);
    var h = limitar(numero(r.h, 0.1), 0.01, 1);
    var raio = limitar(numero(r.raio, 0.08), 0.01, 0.5);
    return {
      tipo: tipo,
      x: x, y: y, w: w, h: h, raio: raio,
      rotulo: String(r.rotulo || r.label || '').trim().slice(0, 80),
      cor: String(r.cor || '#64e6b1').trim().slice(0, 20),
    };
  }

  function novoEstado() {
    return {
      aberto: false,
      imagem: null,
      titulo: '',
      explicacao: '',
      zoom: 1,
      panX: 0,
      panY: 0,
      regioes: [],
      regiaoAtiva: -1,
    };
  }

  function abrir(estado, opcoes) {
    var e = estado || novoEstado();
    var o = opcoes || {};
    e.aberto = true;
    e.imagem = o.imagem || o.src || null;
    e.titulo = String(o.titulo || '').trim().slice(0, 120);
    e.explicacao = String(o.explicacao || o.texto || '').trim().slice(0, 2000);
    e.zoom = 1;
    e.panX = 0;
    e.panY = 0;
    e.regioes = Array.isArray(o.regioes) ? o.regioes.map(normalizarRegiao).filter(Boolean) : [];
    e.regiaoAtiva = e.regioes.length ? 0 : -1;
    return e;
  }

  function fechar(estado) {
    var e = estado || novoEstado();
    e.aberto = false;
    e.imagem = null;
    e.regioes = [];
    e.regiaoAtiva = -1;
    e.zoom = 1;
    e.panX = 0;
    e.panY = 0;
    return e;
  }

  function ajustarPan(estado) {
    var e = estado || novoEstado();
    var z = numero(e.zoom, 1);
    var maxPan = (z - 1) * 0.5;
    e.panX = limitar(numero(e.panX, 0), -maxPan, maxPan);
    e.panY = limitar(numero(e.panY, 0), -maxPan, maxPan);
    return e;
  }

  function zoom(estado, fator) {
    var e = estado || novoEstado();
    var z = limitar(numero(e.zoom, 1) * numero(fator, 1), ZOOM_MIN, ZOOM_MAX);
    z = Math.round(z / ZOOM_PASSO) * ZOOM_PASSO;
    z = limitar(z, ZOOM_MIN, ZOOM_MAX);
    e.zoom = z;
    return ajustarPan(e);
  }

  function zoomAbsoluto(estado, valor) {
    var e = estado || novoEstado();
    e.zoom = limitar(numero(valor, 1), ZOOM_MIN, ZOOM_MAX);
    return ajustarPan(e);
  }

  function pan(estado, dx, dy) {
    var e = estado || novoEstado();
    e.panX += numero(dx, 0);
    e.panY += numero(dy, 0);
    return ajustarPan(e);
  }

  function transformacao(estado) {
    var e = estado || novoEstado();
    var z = numero(e.zoom, 1);
    return {
      escala: z,
      translateX: numero(e.panX, 0) * 100,
      translateY: numero(e.panY, 0) * 100,
      css: 'scale(' + z + ') translate(' + (numero(e.panX, 0) * 100) + '%, ' + (numero(e.panY, 0) * 100) + '%)',
    };
  }

  function destacar(estado, indice) {
    var e = estado || novoEstado();
    var i = Number(indice);
    if (!Number.isInteger(i) || i < 0 || i >= e.regioes.length) {
      e.regiaoAtiva = -1;
      return { ok: false, erro: 'Região inexistente.' };
    }
    e.regiaoAtiva = i;
    var r = e.regioes[i];
    e.panX = 0.5 - r.x;
    e.panY = 0.5 - r.y;
    ajustarPan(e);
    if (e.zoom < 2) e.zoom = 2;
    return { ok: true, regiao: r };
  }

  function adicionarRegiao(estado, regiao) {
    var e = estado || novoEstado();
    var r = normalizarRegiao(regiao);
    if (!r) return { ok: false, erro: 'Região inválida.' };
    if (e.regioes.length >= 20) return { ok: false, erro: 'Limite de regiões atingido.' };
    e.regioes.push(r);
    return { ok: true, total: e.regioes.length };
  }

  function removerRegiao(estado, indice) {
    var e = estado || novoEstado();
    var i = Number(indice);
    if (!Number.isInteger(i) || i < 0 || i >= e.regioes.length) return { ok: false, erro: 'Região inexistente.' };
    e.regioes.splice(i, 1);
    if (e.regiaoAtiva >= e.regioes.length) e.regiaoAtiva = e.regioes.length ? e.regioes.length - 1 : -1;
    return { ok: true, total: e.regioes.length };
  }

  function regiaoAtiva(estado) {
    var e = estado || novoEstado();
    return e.regiaoAtiva >= 0 && e.regiaoAtiva < e.regioes.length ? e.regioes[e.regiaoAtiva] : null;
  }

  function resumo(estado) {
    var e = estado || novoEstado();
    return {
      aberto: !!e.aberto,
      temImagem: !!e.imagem,
      zoom: numero(e.zoom, 1),
      pan: { x: numero(e.panX, 0), y: numero(e.panY, 0) },
      regioes: e.regioes.length,
      regiaoAtiva: e.regiaoAtiva,
      titulo: e.titulo,
    };
  }

  return {
    ZOOM_MIN: ZOOM_MIN, ZOOM_MAX: ZOOM_MAX, ZOOM_PASSO: ZOOM_PASSO,
    novoEstado: novoEstado,
    abrir: abrir,
    fechar: fechar,
    zoom: zoom,
    zoomAbsoluto: zoomAbsoluto,
    pan: pan,
    ajustarPan: ajustarPan,
    transformacao: transformacao,
    destacar: destacar,
    adicionarRegiao: adicionarRegiao,
    removerRegiao: removerRegiao,
    regiaoAtiva: regiaoAtiva,
    normalizarRegiao: normalizarRegiao,
    resumo: resumo,
  };
});

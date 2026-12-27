/* J.A.R.V.I.S. Nova - RAG vetorial puro (UMD). Recupera conhecimento por similaridade de cosseno. */
(function (raiz, fabrica) {
  var api = fabrica();
  if (typeof module === 'object' && module.exports) module.exports = api;
  if (raiz) raiz.RagVetorial = api;
})(typeof window !== 'undefined' ? window : null, function () {
  'use strict';

  function norma(v) {
    var s = 0;
    for (var i = 0; i < v.length; i++) s += v[i] * v[i];
    return Math.sqrt(s);
  }

  function cosseno(a, b) {
    if (!Array.isArray(a) || !Array.isArray(b) || !a.length || a.length !== b.length) return 0;
    var dot = 0, na = norma(a), nb = norma(b);
    if (na === 0 || nb === 0) return 0;
    for (var i = 0; i < a.length; i++) dot += a[i] * b[i];
    return dot / (na * nb);
  }

  function indexar(documentos) {
    if (!Array.isArray(documentos)) return { ok: false, erro: 'documentos deve ser lista.' };
    var docs = documentos.map(function (d, i) {
      return { id: (d && d.id) || ('doc_' + i), texto: String((d && d.texto) || ''), vetor: Array.isArray(d && d.vetor) ? d.vetor.slice() : null, meta: (d && d.meta) || {} };
    });
    return { ok: true, total: docs.length, documentos: docs };
  }

  function buscar(indice, vetorConsulta, k) {
    var limite = Math.max(1, Math.min(50, Number(k) || 5));
    if (!indice || !Array.isArray(indice.documentos)) return { ok: false, erro: 'indice invalido.' };
    if (!Array.isArray(vetorConsulta)) return { ok: false, erro: 'vetorConsulta deve ser lista de numeros.' };
    var ranqueados = indice.documentos
      .filter(function (d) { return Array.isArray(d.vetor); })
      .map(function (d) { return { id: d.id, texto: d.texto, meta: d.meta, similaridade: cosseno(d.vetor, vetorConsulta) }; })
      .sort(function (a, b) { return b.similaridade - a.similaridade; })
      .slice(0, limite);
    return { ok: true, total: ranqueados.length, resultados: ranqueados };
  }

  function vetorizarSimples(texto) {
    // Vetor esparso baseado em palavras (bag of words) para uso sem modelo externo.
    var t = String(texto == null ? '' : texto).toLowerCase().replace(/[^a-z0-9\u00e0-\u00ff]+/g, ' ');
    var palavras = t.split(/\s+/).filter(Boolean);
    var vocab = {};
    palavras.forEach(function (p) { vocab[p] = (vocab[p] || 0) + 1; });
    return { vocab: vocab, palavras: palavras };
  }

  function similaridadeTexto(a, b) {
    var va = vetorizarSimples(a), vb = vetorizarSimples(b);
    var termos = {};
    Object.keys(va.vocab).forEach(function (k) { termos[k] = true; });
    Object.keys(vb.vocab).forEach(function (k) { termos[k] = true; });
    var chaves = Object.keys(termos);
    var va2 = chaves.map(function (k) { return va.vocab[k] || 0; });
    var vb2 = chaves.map(function (k) { return vb.vocab[k] || 0; });
    return cosseno(va2, vb2);
  }

  function buscarTexto(documentos, consulta, k) {
    var limite = Math.max(1, Math.min(50, Number(k) || 5));
    if (!Array.isArray(documentos)) return { ok: false, erro: 'documentos deve ser lista.' };
    var ranqueados = documentos.map(function (d, i) {
      return { id: (d && d.id) || ('doc_' + i), texto: String((d && d.texto) || ''), meta: (d && d.meta) || {}, similaridade: similaridadeTexto((d && d.texto) || '', consulta) };
    }).sort(function (a, b) { return b.similaridade - a.similaridade; }).slice(0, limite);
    return { ok: true, total: ranqueados.length, resultados: ranqueados };
  }

  return { cosseno: cosseno, indexar: indexar, buscar: buscar, vetorizarSimples: vetorizarSimples, similaridadeTexto: similaridadeTexto, buscarTexto: buscarTexto };
});

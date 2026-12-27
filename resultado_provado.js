/* J.A.R.V.I.S. Nova — verificação de resultado provado na automação (puro).

   Dado um esperado (texto/estado) e um observado (texto/estado), decide se o
   resultado foi provado, sem depender de DOM, rede ou aparelho. Normaliza
   (trim, minúsculas, sem acento) para comparar. Modos: 'contem' (padrão),
   'igual', 'nao-vazio' e 'estado'.
*/
(function (raiz, fabrica) {
  const api = fabrica();
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  if (raiz) raiz.ResultadoProvado = api;
})(typeof window !== 'undefined' ? window : null, function () {
  'use strict';

  function normalizar(v) {
    return String(v == null ? '' : v).trim().toLowerCase()
      .normalize('NFD').replace(/[\u0300-\u036f]/g, '');
  }

  function extrairTexto(v) {
    if (v == null) return '';
    if (typeof v === 'string') return v;
    if (typeof v === 'object') {
      if (v.texto != null) return String(v.texto);
      if (v.estado != null) return String(v.estado);
      if (v.valor != null) return String(v.valor);
    }
    return String(v);
  }

  function verificar(esperado, observado, opts) {
    opts = opts || {};
    const modo = String(opts.modo || 'contem').toLowerCase();
    const eTxt = normalizar(extrairTexto(esperado));
    const oTxt = normalizar(extrairTexto(observado));
    const eEstado = (esperado && typeof esperado === 'object') ? esperado.estado : null;
    const oEstado = (observado && typeof observado === 'object') ? observado.estado : null;

    let provado = false;
    let motivo = '';

    if (modo === 'nao-vazio') {
      provado = oTxt.length > 0;
      motivo = provado ? 'observacao-nao-vazia' : 'sem-observacao';
    } else if (modo === 'igual') {
      provado = eTxt.length > 0 && eTxt === oTxt;
      motivo = provado ? 'igual' : (oTxt.length === 0 ? 'sem-observacao' : 'diferente');
    } else if (modo === 'estado') {
      provado = eEstado != null && eEstado === oEstado;
      motivo = provado ? 'estado-igual' : 'estado-diferente';
    } else {
      if (oTxt.length === 0) { provado = false; motivo = 'sem-observacao'; }
      else if (eTxt.length === 0) { provado = oTxt.length > 0; motivo = provado ? 'observacao-nao-vazia' : 'sem-observacao'; }
      else { provado = oTxt.indexOf(eTxt) >= 0; motivo = provado ? 'contem' : 'nao-contem'; }
    }

    return {
      ok: true,
      provado: !!provado,
      motivo: motivo,
      esperado: extrairTexto(esperado),
      observado: extrairTexto(observado)
    };
  }

  return {
    normalizar: normalizar,
    extrairTexto: extrairTexto,
    verificar: verificar,
    MODOS: ['contem', 'igual', 'nao-vazio', 'estado']
  };
});
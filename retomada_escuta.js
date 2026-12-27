/* J.A.R.V.I.S. Nova — retomada automática da escuta (Fase B2).
 *
 * Módulo puro: calcula o atraso de retomada e decide se a escuta deve voltar
 * sozinha após uma falha temporária (microfone ocupado, fone desconectado,
 * bateria baixa, serviço encerrado). Sem aparelho real, a lógica fica testável
 * em Node; o app.js usa proximaTentativa() para o atraso com recuo.
 */
(function (raiz, fabrica) {
  var api = fabrica();
  if (typeof module === 'object' && module.exports) module.exports = api;
  if (raiz) raiz.RetomadaEscuta = api;
})(typeof window !== 'undefined' ? window : null, function () {
  'use strict';

  var MAX_TENTATIVAS = 5;
  var ATRASOS_MS = [2000, 5000, 10000, 20000, 30000];

  function motivoValido(m) { return typeof m === 'string' && m.trim().length > 0; }

  // Decide se a escuta deve voltar sozinha, a partir do estado atual.
  function deveRetomar(estado) {
    var e = estado || {};
    if (e.ocupado) return false;
    if (e.wakeAtivo) return false;
    if (!e.wakeLigado) return false;
    if (e.paradaAtiva) return false;
    return true;
  }

  // Atraso (ms) para a próxima tentativa, com recuo e teto.
  function proximaTentativa(tentativa, motivo) {
    var t = Number(tentativa);
    if (!isFinite(t) || t < 0) t = 0;
    var idx = Math.min(t, ATRASOS_MS.length - 1);
    return ATRASOS_MS[idx];
  }

  function podeTentarMais(tentativa) {
    var t = Number(tentativa);
    if (!isFinite(t) || t < 0) t = 0;
    return t < MAX_TENTATIVAS;
  }

  return {
    MAX_TENTATIVAS: MAX_TENTATIVAS,
    ATRASOS_MS: ATRASOS_MS.slice(),
    deveRetomar: deveRetomar,
    proximaTentativa: proximaTentativa,
    podeTentarMais: podeTentarMais,
    motivoValido: motivoValido
  };
});
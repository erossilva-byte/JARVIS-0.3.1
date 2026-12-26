/* J.A.R.V.I.S. Nova — reconhecimento de música (Fase D).
 *
 * Identifica a música a partir de um trecho de áudio, usando um provedor
 * externo injetável (AcoustID/Shazam). Mantém cache e estado. Referência:
 * sukeesh/Jarvis (music_recognition.py).
 */
(function (raiz, fabrica) {
  var api = fabrica();
  if (typeof module === 'object' && module.exports) module.exports = api;
  if (raiz) raiz.ReconhecimentoMusica = api;
})(typeof window !== 'undefined' ? window : null, function () {
  'use strict';

  function criarReconhecedor(opcoes) {
    var o = opcoes || {};
    var fetcher = typeof o.fetcher === 'function' ? o.fetcher : null;
    var cache = {};
    var estado = 'ocioso';
    var ultimo = null;

    function chaveCache(amostra) {
      // Chave simples: tamanho + primeiros valores.
      var a = amostra || [];
      return a.length + ':' + (a.slice(0, 5).map(function (x) { return (x || 0).toFixed(3); }).join(','));
    }

    function identificar(amostra) {
      var k = chaveCache(amostra);
      if (Object.prototype.hasOwnProperty.call(cache, k)) {
        ultimo = cache[k];
        estado = ultimo ? 'identificado' : 'desconhecido';
        return Promise.resolve(ultimo);
      }
      if (!fetcher) {
        estado = 'sem-provedor';
        return Promise.resolve(null);
      }
      estado = 'ouvindo';
      return Promise.resolve().then(function () { return fetcher(amostra); })
        .then(function (res) {
          var r = res || null;
          cache[k] = r;
          ultimo = r;
          estado = r ? 'identificado' : 'desconhecido';
          return r;
        })
        .catch(function () {
          estado = 'erro';
          return null;
        });
    }

    function resetar() { estado = 'ocioso'; ultimo = null; }

    return {
      identificar: identificar,
      estado: function () { return estado; },
      ultimo: function () { return ultimo; },
      resetar: resetar,
      temCache: function (amostra) { return Object.prototype.hasOwnProperty.call(cache, chaveCache(amostra)); }
    };
  }

  return { criarReconhecedor: criarReconhecedor };
});

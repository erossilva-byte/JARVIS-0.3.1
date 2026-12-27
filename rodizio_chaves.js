/* J.A.R.V.I.S. Nova — rodízio de chaves de API (Fase D).
 *
 * Mantém um pool de chaves, escolhe a próxima disponível e aplica cooldown
 * quando uma chave falha (cota, 401, 429). Referência: jgm-source/jarvis-opensource.
 */
(function (raiz, fabrica) {
  var api = fabrica();
  if (typeof module === 'object' && module.exports) module.exports = api;
  if (raiz) raiz.RodizioChaves = api;
})(typeof window !== 'undefined' ? window : null, function () {
  'use strict';

  function criarPool(chaves, opcoes) {
    var o = opcoes || {};
    var cooldownMs = Number(o.cooldownMs) > 0 ? Number(o.cooldownMs) : 60000;
    var maxErros = Number(o.maxErros) > 0 ? Number(o.maxErros) : 3;
    var lista = (chaves || []).map(function (c) { return String(c).trim(); }).filter(Boolean);
    var estado = lista.map(function (c) { return { chave: c, erros: 0, cooldownAte: 0, usos: 0, ok: 0 }; });
    var cursor = 0;

    function agora() { return Date.now(); }

    function disponiveis() {
      var t = agora();
      // Cooldown vencido devolve a chave ao pool: sem isso, a chave que falhou
      // `maxErros` vezes ficaria fora para sempre, mesmo depois do descanso.
      estado.forEach(function (e) {
        if (e.erros >= maxErros && e.cooldownAte <= t) { e.erros = 0; }
      });
      return estado.filter(function (e) { return e.cooldownAte <= t && e.erros < maxErros; });
    }

    function proxima() {
      var disp = disponiveis();
      if (!disp.length) return null;
      // Round-robin entre as disponíveis.
      var escolhida = disp[cursor % disp.length];
      cursor = (cursor + 1) % Math.max(1, disp.length);
      escolhida.usos++;
      return escolhida.chave;
    }

    function reportarSucesso(chave) {
      var e = estado.find(function (x) { return x.chave === chave; });
      if (!e) return false;
      e.ok++;
      e.erros = 0;
      e.cooldownAte = 0;
      return true;
    }

    function reportarErro(chave, motivo) {
      var e = estado.find(function (x) { return x.chave === chave; });
      if (!e) return false;
      e.erros++;
      if (e.erros >= maxErros) {
        e.cooldownAte = agora() + cooldownMs;
      }
      return true;
    }

    function status() {
      return estado.map(function (e) {
        return { chave: e.chave.slice(0, 6) + '…', erros: e.erros, usos: e.usos, ok: e.ok,
          emCooldown: e.cooldownAte > agora() };
      });
    }

    function resetar() {
      estado.forEach(function (e) { e.erros = 0; e.cooldownAte = 0; });
    }

    return { proxima: proxima, reportarSucesso: reportarSucesso,
      reportarErro: reportarErro, status: status, resetar: resetar,
      disponiveis: disponiveis, total: estado.length };
  }

  return { criarPool: criarPool };
});

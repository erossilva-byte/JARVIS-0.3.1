/* J.A.R.V.I.S. Nova — reciclagem da engine KWS (decisão pura).
 *
 * Puro e sem timer real: decide quando a engine de palavra de ativação deve ser
 * reiniciada com base no tempo monotônico decorrido desde a última reciclagem.
 * Quem abre/fecha a engine (Android/JS) fica com a camada de plataforma; aqui
 * só fica a regra testável: a cada INTERVALO (8 min por padrão) a engine é
 * reciclada para se recuperar de travamento silencioso.
 *
 * Regras:
 *  - desabilitado → nunca recicla;
 *  - primeira execução (sem última reciclagem) não recicla: apenas agenda;
 *  - relógio anômalo (agora < última) reseta a agenda sem reciclar;
 *  - intervalo vencido → recicla agora;
 *  - senão → aguarda, devolve o tempo restante.
 * A lista/estado recebido nunca é modificado.
 */
(function (raiz, fabrica) {
  var api = fabrica();
  if (typeof module === 'object' && module.exports) module.exports = api;
  if (raiz) raiz.ReciclagemKws = api;
})(typeof window !== 'undefined' ? window : (typeof globalThis !== 'undefined' ? globalThis : null), function () {
  'use strict';

  var INTERVALO_PADRAO_MS = 8 * 60 * 1000;
  var INTERVALO_MIN_MS = 60 * 1000;
  var INTERVALO_MAX_MS = 60 * 60 * 1000;

  function erro(mensagem, codigo) {
    var e = new Error(mensagem);
    e.codigo = codigo || 'reciclagem';
    return e;
  }

  function tempoDe(valor) {
    if (valor == null || valor === '') return null;
    if (typeof valor === 'number') return isFinite(valor) && valor >= 0 ? Math.round(valor) : null;
    if (valor instanceof Date) {
      var ms = valor.getTime();
      return isFinite(ms) && ms >= 0 ? ms : null;
    }
    if (typeof valor === 'string' && valor.trim()) {
      var d = Date.parse(valor);
      return isFinite(d) && d >= 0 ? d : null;
    }
    return null;
  }

  function normalizarIntervalo(valor) {
    if (valor == null) return INTERVALO_PADRAO_MS;
    var n = Number(valor);
    if (!isFinite(n)) return INTERVALO_PADRAO_MS;
    n = Math.round(n);
    if (n < INTERVALO_MIN_MS) n = INTERVALO_MIN_MS;
    if (n > INTERVALO_MAX_MS) n = INTERVALO_MAX_MS;
    return n;
  }

  /**
   * Decide se a engine KWS deve ser reciclada agora.
   * `opcoes`: `{ intervaloMs, habilitado }`.
   * Devolve `{ ok, codigo, erro, reciclar, motivo, intervaloMs, agora,
   * ultimaReciclagem, proximaEm, restanteMs }`.
   */
  function decidirReciclagem(agora, ultimaReciclagem, opcoes) {
    try {
      var o = opcoes || {};
      var agoraMs = tempoDe(agora == null ? Date.now() : agora);
      if (agoraMs == null) throw erro('agora inválido.', 'opcoes');
      var habilitado = o.habilitado == null ? true : !!o.habilitado;
      var intervaloMs = normalizarIntervalo(o.intervaloMs);
      var ultima = (ultimaReciclagem == null) ? null : tempoDe(ultimaReciclagem);
      if (ultimaReciclagem != null && ultima == null) {
        throw erro('ultimaReciclagem inválida.', 'opcoes');
      }

      if (!habilitado) {
        return {
          ok: true, codigo: '', erro: '', reciclar: false, motivo: 'desabilitado',
          intervaloMs: intervaloMs, agora: agoraMs, ultimaReciclagem: ultima,
          proximaEm: ultima == null ? null : ultima + intervaloMs,
          restanteMs: ultima == null ? null : Math.max(0, (ultima + intervaloMs) - agoraMs)
        };
      }
      if (ultima == null) {
        return {
          ok: true, codigo: '', erro: '', reciclar: false, motivo: 'primeira-execucao',
          intervaloMs: intervaloMs, agora: agoraMs, ultimaReciclagem: null,
          proximaEm: agoraMs + intervaloMs, restanteMs: intervaloMs
        };
      }
      if (agoraMs < ultima) {
        return {
          ok: true, codigo: '', erro: '', reciclar: false, motivo: 'relogio-anomalo',
          intervaloMs: intervaloMs, agora: agoraMs, ultimaReciclagem: ultima,
          proximaEm: agoraMs + intervaloMs, restanteMs: intervaloMs
        };
      }
      var decorrido = agoraMs - ultima;
      if (decorrido >= intervaloMs) {
        return {
          ok: true, codigo: '', erro: '', reciclar: true, motivo: 'intervalo-vencido',
          intervaloMs: intervaloMs, agora: agoraMs, ultimaReciclagem: ultima,
          proximaEm: agoraMs, restanteMs: 0
        };
      }
      var restante = intervaloMs - decorrido;
      return {
        ok: true, codigo: '', erro: '', reciclar: false, motivo: 'aguardando',
        intervaloMs: intervaloMs, agora: agoraMs, ultimaReciclagem: ultima,
        proximaEm: ultima + intervaloMs, restanteMs: restante
      };
    } catch (e) {
      return {
        ok: false, codigo: (e && e.codigo) || 'reciclagem', erro: String((e && e.message) || e),
        reciclar: false, motivo: '', intervaloMs: INTERVALO_PADRAO_MS, agora: null,
        ultimaReciclagem: null, proximaEm: null, restanteMs: null
      };
    }
  }

  function tempoAteReciclagem(agora, ultimaReciclagem, opcoes) {
    var r = decidirReciclagem(agora, ultimaReciclagem, opcoes);
    return r.ok ? r.restanteMs : null;
  }

  return {
    INTERVALO_PADRAO_MS: INTERVALO_PADRAO_MS,
    INTERVALO_MIN_MS: INTERVALO_MIN_MS,
    INTERVALO_MAX_MS: INTERVALO_MAX_MS,
    decidirReciclagem: decidirReciclagem,
    tempoAteReciclagem: tempoAteReciclagem
  };
});

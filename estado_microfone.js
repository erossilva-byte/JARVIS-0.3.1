/* J.A.R.V.I.S. Nova — máquina de estado do microfone (Fase D).
 *
 * Formaliza os estados do microfone (ocioso, ouvindo, processando, falando,
 * erro) com transições explícitas e testáveis, em vez de flags soltas.
 * Referência: VarsshanCoder/JARVIS-OS (GlobalAssistantStateMachine).
 */
(function (raiz, fabrica) {
  var api = fabrica();
  if (typeof module === 'object' && module.exports) module.exports = api;
  if (raiz) raiz.EstadoMicrofone = api;
})(typeof window !== 'undefined' ? window : null, function () {
  'use strict';

  var ESTADOS = ['ocioso', 'ouvindo', 'processando', 'falando', 'erro'];
  var EVENTOS = ['iniciar', 'fala_detectada', 'silencio', 'resposta_pronta',
    'fala_iniciada', 'fala_terminou', 'erro', 'resetar', 'pausar', 'retomar'];

  // Tabela de transições: estado -> { evento: proximoEstado }.
  var TRANSICOES = {
    ocioso: { iniciar: 'ouvindo', erro: 'erro', resetar: 'ocioso' },
    ouvindo: { fala_detectada: 'processando', silencio: 'ouvindo',
      pausar: 'ocioso', erro: 'erro', resetar: 'ocioso' },
    processando: { resposta_pronta: 'falando', silencio: 'ouvindo',
      erro: 'erro', resetar: 'ocioso' },
    falando: { fala_iniciada: 'falando', fala_terminou: 'ouvindo',
      pausar: 'ocioso', erro: 'erro', resetar: 'ocioso' },
    erro: { resetar: 'ocioso', iniciar: 'ouvindo' }
  };

  function criarMaquina(opcoes) {
    var o = opcoes || {};
    var estado = o.inicial || 'ocioso';
    var historico = [];
    var listeners = [];

    function podeTransitar(evento) {
      var t = TRANSICOES[estado];
      return !!(t && Object.prototype.hasOwnProperty.call(t, evento));
    }

    function transitar(evento, detalhe) {
      if (!podeTransitar(evento)) {
        return { ok: false, estado: estado, motivo: 'transicao invalida: ' + evento + ' em ' + estado };
      }
      var anterior = estado;
      estado = TRANSICOES[estado][evento];
      var entrada = { de: anterior, evento: evento, para: estado, detalhe: detalhe || null, em: Date.now() };
      historico.push(entrada);
      listeners.forEach(function (fn) { try { fn(entrada); } catch (e) { /* ignora */ } });
      return { ok: true, anterior: anterior, estado: estado };
    }

    function aoMudar(fn) { if (typeof fn === 'function') listeners.push(fn); }

    function resetar() { estado = 'ocioso'; historico = []; }

    return {
      estado: function () { return estado; },
      historico: function () { return historico.slice(); },
      podeTransitar: podeTransitar,
      transitar: transitar,
      aoMudar: aoMudar,
      resetar: resetar,
      ESTADOS: ESTADOS,
      EVENTOS: EVENTOS
    };
  }

  function estadoValido(e) { return ESTADOS.indexOf(e) >= 0; }
  function eventoValido(e) { return EVENTOS.indexOf(e) >= 0; }

  return {
    ESTADOS: ESTADOS,
    EVENTOS: EVENTOS,
    TRANSICOES: TRANSICOES,
    criarMaquina: criarMaquina,
    estadoValido: estadoValido,
    eventoValido: eventoValido
  };
});

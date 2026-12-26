/* J.A.R.V.I.S. Nova — Modo Pilot (Fase D).
 *
 * Automação de UI por cursor: fila de ações (clicar, digitar, abrir), com
 * confirmação para ações sensíveis. Referência: OpenUltron (Pilot).
 * Implementação de estado puro; a execução real fica na camada de plataforma.
 */
(function (raiz, fabrica) {
  var api = fabrica();
  if (typeof module === 'object' && module.exports) module.exports = api;
  if (raiz) raiz.Pilot = api;
})(typeof window !== 'undefined' ? window : null, function () {
  'use strict';

  var ACOES_SENSIVEIS = ['apagar', 'enviar', 'confirmar-pagamento', 'desligar', 'formatar'];

  function ehSensivel(acao) {
    return ACOES_SENSIVEIS.indexOf(acao && acao.tipo) >= 0;
  }

  function criarPilot(opcoes) {
    var o = opcoes || {};
    var fila = [];
    var estado = 'ocioso'; // ocioso | executando | aguardando-confirmacao | pausado | concluido
    var atual = null;
    var historico = [];
    var executor = typeof o.executor === 'function' ? o.executor : function () { return true; };

    function enfileirar(acao) {
      if (!acao || !acao.tipo) return false;
      fila.push(Object.assign({}, acao));
      if (estado === 'ocioso') estado = 'executando';
      return true;
    }

    function proximo() {
      if (!fila.length) { estado = 'concluido'; atual = null; return null; }
      atual = fila.shift();
      if (ehSensivel(atual)) {
        estado = 'aguardando-confirmacao';
        return { acao: atual, requerConfirmacao: true };
      }
      estado = 'executando';
      return { acao: atual, requerConfirmacao: false };
    }

    function confirmar() {
      if (estado !== 'aguardando-confirmacao' || !atual) return { ok: false, motivo: 'nada a confirmar' };
      var r = executor(atual);
      historico.push({ acao: atual, resultado: r, confirmado: true });
      estado = 'executando';
      atual = null;
      return { ok: true, resultado: r };
    }

    function cancelar() {
      if (estado !== 'aguardando-confirmacao' || !atual) return { ok: false, motivo: 'nada a cancelar' };
      historico.push({ acao: atual, resultado: null, confirmado: false, cancelado: true });
      estado = 'executando';
      atual = null;
      return { ok: true };
    }

    function executarProxima() {
      var p = proximo();
      if (!p) return { ok: true, concluido: true };
      if (p.requerConfirmacao) return { ok: true, aguardando: true, acao: p.acao };
      var r = executor(p.acao);
      historico.push({ acao: p.acao, resultado: r, confirmado: false });
      atual = null;
      return { ok: true, resultado: r, acao: p.acao };
    }

    function executarTudo() {
      var resultados = [];
      while (fila.length || atual) {
        if (estado === 'aguardando-confirmacao') break;
        var r = executarProxima();
        resultados.push(r);
        if (r.aguardando) break;
        if (r.concluido) break;
      }
      return resultados;
    }

    function pausar() { if (estado === 'executando') estado = 'pausado'; }
    function retomar() { if (estado === 'pausado') estado = 'executando'; }
    function resetar() { fila = []; atual = null; estado = 'ocioso'; historico = []; }

    return {
      enfileirar: enfileirar,
      proximo: proximo,
      confirmar: confirmar,
      cancelar: cancelar,
      executarProxima: executarProxima,
      executarTudo: executarTudo,
      pausar: pausar,
      retomar: retomar,
      resetar: resetar,
      estado: function () { return estado; },
      filaRestante: function () { return fila.length; },
      historico: function () { return historico.slice(); },
      ehSensivel: ehSensivel,
      ACOES_SENSIVEIS: ACOES_SENSIVEIS
    };
  }

  return { criarPilot: criarPilot, ehSensivel: ehSensivel, ACOES_SENSIVEIS: ACOES_SENSIVEIS };
});

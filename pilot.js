/* J.A.R.V.I.S. Nova — Modo Pilot (Fase D).
 *
 * Automação de UI por cursor: fila de ações (clicar, digitar, abrir), com
 * confirmação para ações sensíveis. Referência: OpenUltron (Pilot).
 * Implementação de estado puro; a execução real fica na camada de plataforma.
 *
 * Política de segurança aplicada aqui (testável sem aparelho):
 *  - apps de banco, pagamento e senha/autenticador são bloqueados sempre, ao
 *    enfileirar e de novo na hora de executar;
 *  - toda ação executada recebe estado "provado" ou "nao-provado" (ou "falhou");
 *    sem prova na tela/verificador, o app não deve dizer "feito" — o Pilot
 *    devolve aviso e marca o histórico. A prova pode vir do resultado
 *    ({ provado: true/false }), de um verificador injetado ou de falha explícita;
 *  - STOP (parar) limpa a fila e cancela a ação pendente na hora; nada executa
 *    até retomar ou resetar.
 */
(function (raiz, fabrica) {
  var api = fabrica();
  if (typeof module === 'object' && module.exports) module.exports = api;
  if (raiz) raiz.Pilot = api;
})(typeof window !== 'undefined' ? window : null, function () {
  'use strict';

  var ACOES_SENSIVEIS = ['apagar', 'enviar', 'confirmar-pagamento', 'desligar', 'formatar'];

  // Pacotes conhecidos de banco, pagamento e senha/autenticador (comparados por prefixo).
  var PACOTES_BLOQUEADOS = [
    'com.nu.production', 'com.itau', 'br.com.bradesco', 'com.santander',
    'br.com.caixa', 'com.picpay', 'com.mercadopago', 'com.paypal',
    'com.lastpass', 'com.onepassword', 'com.x8bit.bitwarden',
    'com.google.android.apps.authenticator2', 'com.microsoft.authenticator',
    'com.authy', 'com.pagseguro', 'br.com.bb', 'com.bradescoseguros'
  ];

  // Palavras (já sem acento) que delatam banco, pagamento ou senha no nome do app/alvo.
  var PALAVRAS_BLOQUEADAS = [
    'banco', 'bancos', 'bank', 'banking', 'nubank', 'nu bank', 'itau', 'bradesco',
    'santander', 'caixa economica', 'picpay', 'mercado pago', 'mercadopago',
    'pagseguro', 'paypal', 'pix', 'stone', 'infinitepay', 'senha', 'senhas',
    'password', 'passwords', 'gerenciador de senhas', 'cofre', 'keystore',
    'autenticador', 'authenticator', '1password', 'bitwarden', 'lastpass',
    'totp', 'cvv', 'cartao de credito', 'cartao de debito'
  ];

  function normalizar(v) {
    var s = String(v == null ? '' : v);
    if (s.normalize) s = s.normalize('NFD').replace(/[\u0300-\u036f]/g, '');
    return s.toLowerCase().trim();
  }

  function escaparRegex(s) {
    return s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
  }

  var RE_PALAVRAS = new RegExp('(?:^|[^a-z0-9])(?:' +
    PALAVRAS_BLOQUEADAS.map(escaparRegex).join('|') + ')(?:[^a-z0-9]|$)');

  function alvosDaAcao(acao) {
    if (!acao || typeof acao !== 'object') return [];
    var lista = [acao.pacote, acao.app, acao.aplicativo, acao.alvo, acao.nome];
    if (acao.tipo === 'digitar' || acao.tipo === 'preencher' || acao.tipo === 'colar') {
      lista.push(acao.campo);
    }
    return lista.filter(function (x) { return x != null && String(x).trim() !== ''; });
  }

  /** Devolve o motivo do bloqueio ou '' se a ação pode seguir. */
  function motivoBloqueio(acao) {
    var alvos = alvosDaAcao(acao);
    for (var i = 0; i < alvos.length; i++) {
      var bruto = String(alvos[i]);
      var n = normalizar(bruto);
      if (!n) continue;
      for (var p = 0; p < PACOTES_BLOQUEADOS.length; p++) {
        if (n === PACOTES_BLOQUEADOS[p] || n.indexOf(PACOTES_BLOQUEADOS[p] + '.') === 0) {
          return 'app-bloqueado: ' + bruto + ' (banco, pagamento ou senha)';
        }
      }
      if (RE_PALAVRAS.test(n)) {
        return 'app-bloqueado: ' + bruto + ' (banco, pagamento ou senha)';
      }
    }
    return '';
  }

  function appBloqueado(acao) { return motivoBloqueio(acao) !== ''; }

  function ehSensivel(acao) {
    return ACOES_SENSIVEIS.indexOf(acao && acao.tipo) >= 0;
  }

  function criarPilot(opcoes) {
    var o = opcoes || {};
    var fila = [];
    var estado = 'ocioso'; // ocioso | executando | aguardando-confirmacao | pausado | parado | concluido
    var atual = null;
    var historico = [];
    var executor = typeof o.executor === 'function' ? o.executor : function () { return true; };
    var verificador = typeof o.verificador === 'function' ? o.verificador : null;

    function enfileirar(acao) {
      if (!acao || !acao.tipo) return false;
      var motivo = motivoBloqueio(acao);
      if (motivo) {
        historico.push({ acao: Object.assign({}, acao), resultado: null, confirmado: false, bloqueado: true, provado: false, estado: 'bloqueado', motivo: motivo });
        return false;
      }
      fila.push(Object.assign({}, acao));
      if (estado === 'ocioso' || estado === 'concluido') estado = 'executando';
      return true;
    }

    function proximo() {
      if (estado === 'parado') return null;
      if (!fila.length) { if (estado !== 'parado') estado = 'concluido'; atual = null; return null; }
      atual = fila.shift();
      var motivo = motivoBloqueio(atual);
      if (motivo) {
        historico.push({ acao: atual, resultado: null, confirmado: false, bloqueado: true, provado: false, estado: 'bloqueado', motivo: motivo });
        var acaoBloqueada = atual;
        atual = null;
        return { acao: acaoBloqueada, bloqueado: true, motivo: motivo };
      }
      if (ehSensivel(atual)) {
        estado = 'aguardando-confirmacao';
        return { acao: atual, requerConfirmacao: true };
      }
      estado = 'executando';
      return { acao: atual, requerConfirmacao: false };
    }

    function avaliar(acao, resultado) {
      if (resultado === false || resultado === null || resultado === undefined) {
        return { estado: 'falhou', provado: false, aviso: 'A ação não retornou resultado.' };
      }
      if (typeof resultado === 'object') {
        if (resultado.ok === false || resultado.falhou === true || resultado.erro) {
          return { estado: 'falhou', provado: false, aviso: 'A ação falhou: ' + String(resultado.erro || resultado.motivo || 'sem detalhe').slice(0, 160) + '.' };
        }
        if (typeof resultado.provado === 'boolean') {
          return resultado.provado
            ? { estado: 'provado', provado: true }
            : { estado: 'nao-provado', provado: false, aviso: 'Ação executada, mas o resultado não foi comprovado na tela.' };
        }
      }
      if (verificador) {
        try {
          var v = verificador(acao, resultado);
          if (v === true) return { estado: 'provado', provado: true };
          if (v && typeof v === 'object') {
            if (v.provado === true || v.ok === true) return { estado: 'provado', provado: true };
            if (v.provado === false || v.ok === false) {
              return { estado: v.ok === false ? 'falhou' : 'nao-provado', provado: false, aviso: String(v.motivo || 'Ação executada, mas o resultado não foi comprovado na tela.').slice(0, 200) };
            }
          }
        } catch (e) { /* verificador falhou: não prova nada */ }
      }
      return { estado: 'nao-provado', provado: false, aviso: 'Ação executada, mas o resultado não foi comprovado na tela.' };
    }

    function rodar(acao, confirmado) {
      var resultado, erro = '';
      try { resultado = executor(acao); }
      catch (e) { erro = String((e && e.message) || e); resultado = { ok: false, erro: erro }; }
      var av = avaliar(acao, resultado);
      var registro = { acao: acao, resultado: resultado, confirmado: !!confirmado, provado: av.provado, estado: av.estado };
      if (av.aviso) registro.aviso = av.aviso;
      historico.push(registro);
      atual = null;
      if (av.estado === 'falhou') {
        return { ok: false, falhou: true, resultado: resultado, acao: acao, provado: false, estado: 'falhou', aviso: av.aviso, erro: erro || undefined };
      }
      return { ok: true, resultado: resultado, acao: acao, provado: av.provado, estado: av.estado, aviso: av.aviso };
    }

    function confirmar() {
      if (estado !== 'aguardando-confirmacao' || !atual) return { ok: false, motivo: 'nada a confirmar' };
      var acao = atual;
      var motivo = motivoBloqueio(acao);
      if (motivo) {
        historico.push({ acao: acao, resultado: null, confirmado: false, bloqueado: true, provado: false, estado: 'bloqueado', motivo: motivo });
        atual = null;
        estado = fila.length ? 'executando' : 'concluido';
        return { ok: false, bloqueado: true, motivo: motivo, acao: acao, provado: false, estado: 'bloqueado' };
      }
      estado = 'executando';
      var r = rodar(acao, true);
      if (r.estado !== 'falhou' && !fila.length) estado = 'concluido';
      return r;
    }

    function cancelar() {
      if (estado !== 'aguardando-confirmacao' || !atual) return { ok: false, motivo: 'nada a cancelar' };
      historico.push({ acao: atual, resultado: null, confirmado: false, cancelado: true, provado: false, estado: 'cancelado' });
      atual = null;
      estado = fila.length ? 'executando' : 'ocioso';
      return { ok: true };
    }

    function executarProxima() {
      if (estado === 'parado') return { ok: false, motivo: 'parado', estado: 'parado', parado: true };
      if (estado === 'aguardando-confirmacao' && atual) return { ok: true, aguardando: true, acao: atual };
      var p = proximo();
      if (!p) return { ok: true, concluido: true };
      if (p.bloqueado) return { ok: false, bloqueado: true, motivo: p.motivo, acao: p.acao, provado: false, estado: 'bloqueado' };
      if (p.requerConfirmacao) return { ok: true, aguardando: true, acao: p.acao };
      var r = rodar(p.acao, false);
      if (!fila.length && r.estado !== 'falhou') estado = 'concluido';
      return r;
    }

    function executarTudo() {
      var resultados = [];
      while (fila.length || atual) {
        if (estado === 'aguardando-confirmacao' || estado === 'parado') break;
        var r = executarProxima();
        resultados.push(r);
        if (r.aguardando || r.concluido || r.falhou || r.bloqueado || r.parado) break;
      }
      return resultados;
    }

    function pausar() { if (estado === 'executando') estado = 'pausado'; }

    function retomar() {
      if (estado === 'pausado' || estado === 'parado') estado = (fila.length || atual) ? 'executando' : 'ocioso';
    }

    /** STOP: cancela a ação pendente, limpa a fila e bloqueia a execução até retomar/resetar. */
    function parar() {
      var restantes = fila.length;
      var cancelouAtual = false;
      if (atual) {
        historico.push({ acao: atual, resultado: null, confirmado: false, cancelado: true, motivo: 'parado', provado: false, estado: 'cancelado' });
        atual = null;
        cancelouAtual = true;
      }
      fila = [];
      estado = 'parado';
      return { ok: true, paradas: restantes, cancelouAtual: cancelouAtual };
    }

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
      parar: parar,
      resetar: resetar,
      estado: function () { return estado; },
      filaRestante: function () { return fila.length; },
      historico: function () { return historico.slice(); },
      ehSensivel: ehSensivel,
      appBloqueado: appBloqueado,
      motivoBloqueio: motivoBloqueio,
      ACOES_SENSIVEIS: ACOES_SENSIVEIS
    };
  }

  return {
    criarPilot: criarPilot,
    ehSensivel: ehSensivel,
    appBloqueado: appBloqueado,
    motivoBloqueio: motivoBloqueio,
    ACOES_SENSIVEIS: ACOES_SENSIVEIS,
    PACOTES_BLOQUEADOS: PACOTES_BLOQUEADOS,
    PALAVRAS_BLOQUEADAS: PALAVRAS_BLOQUEADAS
  };
});

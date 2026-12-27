/* J.A.R.V.I.S. Nova — Desfazer (Fase 6.3 do roteiro).
 *
 * Pilha persistente de ações reversíveis que o app já executou. Cada reversor
 * é registrado pelo próprio app (ex.: remover a tarefa que acabou de entrar,
 * cancelar o lembrete agendado, pausar a música iniciada). Só a ação e os
 * argumentos mínimos ficam gravados; nada sensível entra na pilha.
 *
 * Módulo puro, sem DOM, sem rede: roda no navegador/WebView e em Node.
 */
(function (raiz, fabrica) {
  var api = fabrica();
  if (typeof module === 'object' && module.exports) module.exports = api;
  if (raiz) raiz.JarvisDesfazer = api;
})(typeof window !== 'undefined' ? window : null, function () {
  'use strict';

  var CHAVE = 'jv_desfazer';
  var MAXIMO = 12;
  var TAMANHO_ARGS = 2000;
  var SENSIVEL = /(senha|passcode|token|chave\s*(?:api|de\s*api)?|cart[aã]o|cpf|cnpj|conta\s*banc|ag[eê]ncia|pix|biometria)/i;

  function adaptar(base) {
    if (base && typeof base.getItem === 'function' && typeof base.setItem === 'function') {
      return { ler: function (k) { try { return base.getItem(k) || ''; } catch (e) { return ''; } },
               gravar: function (k, v) { try { base.setItem(k, v); return true; } catch (e) { return false; } } };
    }
    if (base && typeof base.get === 'function' && typeof base.set === 'function') {
      return { ler: function (k) { try { return base.get(k, '') || ''; } catch (e) { return ''; } },
               gravar: function (k, v) { try { base.set(k, v); return true; } catch (e) { return false; } } };
    }
    if (base && typeof base.ler === 'function' && typeof base.gravar === 'function') return base;
    var mem = Object.create(null);
    return { ler: function (k) { return mem[k] || ''; }, gravar: function (k, v) { mem[k] = String(v); return true; } };
  }

  function criarDesfazer(opcoes) {
    var o = opcoes || {};
    var arm = adaptar(o.armazenamento);
    var maximo = Math.max(1, Math.min(30, Number(o.maximo) || MAXIMO));
    var relogio = typeof o.agora === 'function' ? o.agora : function () { return Date.now(); };
    var reversores = Object.create(null);
    var pilha = carregar();

    function carregar() {
      try {
        var bruto = arm.ler(CHAVE);
        var lista = bruto ? JSON.parse(bruto) : [];
        if (!Array.isArray(lista)) return [];
        return lista.filter(function (x) { return x && typeof x.acao === 'string' && x.acao; }).slice(-maximo);
      } catch (e) { return []; }
    }
    function gravar() {
      pilha = pilha.slice(-maximo);
      try { arm.gravar(CHAVE, JSON.stringify(pilha)); return true; } catch (e) { return false; }
    }
    function clone(x) { try { return JSON.parse(JSON.stringify(x)); } catch (e) { return null; } }

    function definirReversor(acao, fn) {
      if (typeof acao !== 'string' || !acao || typeof fn !== 'function') return false;
      reversores[acao] = fn;
      return true;
    }

    function registrar(entrada) {
      if (!entrada || typeof entrada.acao !== 'string' || !entrada.acao) return { ok: false, erro: 'Ação inválida.' };
      if (typeof reversores[entrada.acao] !== 'function') return { ok: false, erro: 'Ação não reversível.' };
      var args = entrada.args && typeof entrada.args === 'object' && !Array.isArray(entrada.args) ? entrada.args : {};
      var texto;
      try { texto = JSON.stringify(args); } catch (e) { return { ok: false, erro: 'Argumentos inválidos.' }; }
      if (texto.length > TAMANHO_ARGS) return { ok: false, erro: 'Argumentos grandes demais para desfazer.' };
      if (SENSIVEL.test(texto)) return { ok: false, erro: 'Ação com dado sensível não entra na pilha.' };
      var item = {
        id: 'd' + relogio().toString(36) + '_' + Math.random().toString(36).slice(2, 6),
        acao: entrada.acao,
        args: clone(args) || {},
        descricao: String(entrada.descricao || entrada.acao).slice(0, 120),
        em: relogio()
      };
      pilha.push(item);
      gravar();
      return { ok: true, item: clone(item) };
    }

    function podeDesfazer() {
      var topo = pilha[pilha.length - 1];
      if (!topo) return null;
      return { id: topo.id, acao: topo.acao, descricao: topo.descricao, em: topo.em };
    }
    function listar() { return clone(pilha) || []; }
    function tamanho() { return pilha.length; }

    async function desfazer() {
      var topo = pilha[pilha.length - 1];
      if (!topo) return { ok: false, motivo: 'vazia', erro: 'Não há nada para desfazer.' };
      var rev = reversores[topo.acao];
      if (typeof rev !== 'function') return { ok: false, motivo: 'sem-reversor', erro: 'Não sei desfazer esta ação.', acao: topo.acao };
      try {
        var r = await Promise.resolve(rev(clone(topo.args) || {}, clone(topo)));
        if (r === false || (r && r.ok === false)) {
          return { ok: false, motivo: 'falhou', erro: (r && (r.erro || r.info)) || 'Não foi possível desfazer.', acao: topo.acao };
        }
        pilha.pop();
        gravar();
        return { ok: true, acao: topo.acao, descricao: topo.descricao, info: (r && (r.info || r.fala)) || ('Desfeito: ' + topo.descricao) };
      } catch (e) {
        return { ok: false, motivo: 'erro', erro: String((e && e.message) || e), acao: topo.acao };
      }
    }

    function limpar() { pilha = []; gravar(); return true; }

    return {
      CHAVE: CHAVE,
      registrar: registrar,
      definirReversor: definirReversor,
      desfazer: desfazer,
      podeDesfazer: podeDesfazer,
      listar: listar,
      limpar: limpar,
      tamanho: tamanho
    };
  }

  return { criarDesfazer: criarDesfazer, CHAVE: CHAVE, MAXIMO: MAXIMO };
});

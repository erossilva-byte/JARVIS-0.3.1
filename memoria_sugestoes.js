/* J.A.R.V.I.S. Nova — sugestões de memória (Fase 6.3 do roteiro).
 *
 * Extrai fatos declarados pelo usuário (gosto, preferência, onde mora, o que
 * estuda...) e guarda como SUGESTÃO pendente de revisão. Nada vira nota da
 * memória sem o aceite explícito do usuário; itens recusados não voltam a ser
 * sugeridos. Dados sensíveis são ignorados. Módulo puro, sem DOM, sem rede.
 */
(function (raiz, fabrica) {
  var api = fabrica();
  if (typeof module === 'object' && module.exports) module.exports = api;
  if (raiz) raiz.JarvisMemoriaSugestoes = api;
})(typeof window !== 'undefined' ? window : null, function () {
  'use strict';

  var CHAVE = 'jv_memoria_sugestoes';
  var MAXIMO = 5;
  var MAX_RECUSADAS = 30;
  var TEXTO_MAX = 220;
  var SENSIVEL = /(senha|passcode|token|chave\s*(?:api|de\s*api)?|cart[aã]o|cpf|cnpj|conta\s*banc|ag[eê]ncia|pix|biometria|cripto)/i;
  var PADROES = [
    /^(?:eu\s+)?(gosto\s+(?:muito\s+)?de\s+.{3,160})$/i,
    /^(?:eu\s+)?(n[aã]o\s+gosto\s+de\s+.{3,160})$/i,
    /^(?:eu\s+)?(prefiro\s+.{3,160})$/i,
    /^(?:eu\s+)?(moro\s+em\s+.{2,120})$/i,
    /^(?:eu\s+)?(trabalho\s+(?:com|em|como)\s+.{2,140})$/i,
    /^(?:meu|minha)\s+(nome|apelido|anivers[aá]rio|cidade|profiss[aã]o|time|cor favorita|comida favorita|m[uú]sica favorita)\s+(?:e|é|:)\s*(.{2,120})$/i,
    /^(?:eu\s+)?(estudo\s+.{2,120})$/i,
    /^(?:eu\s+)?(tenho\s+(?:um|uma)\s+(?:filho|filha|cachorro|gato|carro|moto|casa|apartamento|empresa|projeto)\b.{0,100})$/i
  ];

  function limpar(txt) {
    return String(txt == null ? '' : txt)
      .replace(/[<>]/g, ' ')
      .replace(/\s+/g, ' ')
      .trim()
      .replace(/[.!?;:]+$/, '')
      .slice(0, TEXTO_MAX);
  }
  function normalizar(txt) {
    return String(txt == null ? '' : txt).normalize('NFD').replace(/[\u0300-\u036f]/g, '')
      .toLowerCase().replace(/[^a-z0-9 ]+/g, ' ').replace(/\s+/g, ' ').trim();
  }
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

  /** Frases que claramente são fato declarado pelo usuário. Nunca perguntas nem ordens. */
  function extrair(texto) {
    if (/[?]/.test(String(texto == null ? '' : texto))) return [];
    var t = limpar(texto)
      .replace(/^(?:jarvis|jarves|jervis|jarbis|jarvi)\b[\s,]*/i, '')
      .trim();
    if (!t || t.length < 6) return [];
    if (SENSIVEL.test(t)) return [];
    for (var i = 0; i < PADROES.length; i++) {
      var m = t.match(PADROES[i]);
      if (!m) continue;
      var fato = m.length > 2 && m[1] && m[2]
        ? (m[1] + ' é ' + m[2])
        : (m[1] || '');
      fato = limpar(fato);
      if (fato.length < 4 || SENSIVEL.test(fato)) return [];
      return [fato];
    }
    return [];
  }

  function criarSugestoes(opcoes) {
    var o = opcoes || {};
    var arm = adaptar(o.armazenamento);
    var maximo = Math.max(1, Math.min(20, Number(o.maximo) || MAXIMO));
    var relogio = typeof o.agora === 'function' ? o.agora : function () { return Date.now(); };
    var estado = carregar();
    var pendentes = estado.pendentes;
    var recusadas = estado.recusadas;

    function carregar() {
      try {
        var bruto = arm.ler(CHAVE);
        var j = bruto ? JSON.parse(bruto) : null;
        if (Array.isArray(j)) return { pendentes: j, recusadas: [] };
        if (j && Array.isArray(j.pendentes)) return { pendentes: j.pendentes, recusadas: Array.isArray(j.recusadas) ? j.recusadas : [] };
      } catch (e) { /* armazenamento inválido: começa vazio */ }
      return { pendentes: [], recusadas: [] };
    }
    function gravar() {
      pendentes = pendentes.slice(-maximo);
      recusadas = recusadas.slice(-MAX_RECUSADAS);
      try { arm.gravar(CHAVE, JSON.stringify({ pendentes: pendentes, recusadas: recusadas })); return true; } catch (e) { return false; }
    }
    function clone(x) { try { return JSON.parse(JSON.stringify(x)); } catch (e) { return null; } }

    function sugerir(texto) {
      var fatos = extrair(texto);
      var adicionadas = [];
      for (var i = 0; i < fatos.length; i++) {
        var chave = normalizar(fatos[i]);
        if (!chave) continue;
        if (pendentes.some(function (s) { return normalizar(s.texto) === chave; })) continue;
        if (recusadas.indexOf(chave) >= 0) continue;
        var item = { id: 'sg' + relogio().toString(36) + '_' + Math.random().toString(36).slice(2, 6), texto: fatos[i], origem: 'conversa', em: relogio() };
        pendentes.push(item);
        adicionadas.push(clone(item));
      }
      if (adicionadas.length) gravar();
      return { ok: true, adicionadas: adicionadas };
    }
    function listar() { return clone(pendentes) || []; }
    function obter(id) {
      var x = pendentes.filter(function (s) { return s.id === id; })[0];
      return x ? clone(x) : null;
    }
    function aceitar(id) {
      var i = -1;
      for (var k = 0; k < pendentes.length; k++) if (pendentes[k].id === id) { i = k; break; }
      if (i < 0) return { ok: false, erro: 'Sugestão não encontrada.' };
      var item = pendentes.splice(i, 1)[0];
      gravar();
      return { ok: true, item: clone(item) };
    }
    function recusar(id) {
      var i = -1;
      for (var k = 0; k < pendentes.length; k++) if (pendentes[k].id === id) { i = k; break; }
      if (i < 0) return { ok: false, erro: 'Sugestão não encontrada.' };
      var item = pendentes.splice(i, 1)[0];
      var chave = normalizar(item.texto);
      if (chave && recusadas.indexOf(chave) < 0) recusadas.push(chave);
      gravar();
      return { ok: true, item: clone(item) };
    }
    function limpar() { pendentes = []; recusadas = []; gravar(); return true; }
    function tamanho() { return pendentes.length; }

    return { CHAVE: CHAVE, sugerir: sugerir, listar: listar, obter: obter, aceitar: aceitar, recusar: recusar, limpar: limpar, tamanho: tamanho };
  }

  return { criarSugestoes: criarSugestoes, extrair: extrair, CHAVE: CHAVE, MAXIMO: MAXIMO };
});

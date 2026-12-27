/* J.A.R.V.I.S. Nova — avaliação de qualidade (Fase 6.3).
 *
 * Banco local e revisável de chamadas reais: comando, provedor, rota, sucesso,
 * latência da resposta, latência da primeira palavra (quando medida), tokens e
 * custo informados pelo provedor. Nada é estimado: campo ausente fica null e o
 * resumo diz "não medido". Chaves e segredos são mascarados/recusados.
 * Referência de ideia: OpenJarvis (custo/energia como métrica) e TaskBench.
 * Puro e UMD: roda no navegador como window.JarvisAvaliacao e no Node por require.
 */
(function (raiz, fabrica) {
  var api = fabrica();
  if (typeof module === 'object' && module.exports) module.exports = api;
  if (raiz) raiz.JarvisAvaliacao = api;
})(typeof window !== 'undefined' ? window : null, function () {
  'use strict';

  var CHAVE_PADRAO = 'avaliacao_ia';
  var MAX_AMOSTRAS_PADRAO = 200;

  function numeroOuNull(v) {
    if (v === null || v === undefined || v === '') return null;
    var n = Number(v);
    if (!isFinite(n) || n < 0) return null;
    return n;
  }

  function mascarar(texto) {
    return String(texto == null ? '' : texto)
      .replace(/\b(gsk_|csk-|sk-|AIza)[A-Za-z0-9_-]{8,}/g, '••••')
      .replace(/\bBearer\s+[A-Za-z0-9._-]{8,}/gi, 'Bearer ••••');
  }

  function limparComando(texto) {
    return mascarar(texto).replace(/\s+/g, ' ').trim().slice(0, 160);
  }

  function criarAvaliacao(opcoes) {
    var o = opcoes || {};
    var arm = o.armazenamento || null;
    var chave = String(o.chave || CHAVE_PADRAO);
    var max = Math.max(10, Math.min(1000, Math.round(Number(o.maxAmostras) || MAX_AMOSTRAS_PADRAO)));
    var agora = typeof o.agora === 'function' ? o.agora : function () { return Date.now(); };

    function carregar() {
      if (!arm || typeof arm.get !== 'function') return [];
      var bruto;
      try { bruto = arm.get(chave, '[]'); } catch (e) { return []; }
      var lista;
      try { lista = JSON.parse(bruto || '[]'); } catch (e) { return []; }
      if (!Array.isArray(lista)) return [];
      return lista.filter(function (x) { return x && typeof x === 'object' && typeof x.comando === 'string'; }).slice(-max);
    }

    function salvar(lista) {
      if (!arm || typeof arm.set !== 'function') return false;
      try { arm.set(chave, JSON.stringify(lista.slice(-max))); return true; } catch (e) { return false; }
    }

    function registrar(amostra) {
      var a = amostra || {};
      var comando = limparComando(a.comando);
      if (!comando) return { ok: false, motivo: 'comando-vazio' };
      var item = {
        t: isFinite(Number(a.quando)) ? Number(a.quando) : agora(),
        comando: comando,
        provedor: mascarar(a.provedor || 'local').slice(0, 40),
        rota: mascarar(a.rota || '').slice(0, 120),
        motorVoz: mascarar(a.motorVoz || '').slice(0, 40),
        sucesso: a.sucesso === true,
        latenciaMs: numeroOuNull(a.latenciaMs),
        primeiraPalavraMs: numeroOuNull(a.primeiraPalavraMs),
        tokens: numeroOuNull(a.tokens),
        custoUsd: numeroOuNull(a.custoUsd)
      };
      var lista = carregar();
      lista.push(item);
      if (lista.length > max) lista = lista.slice(-max);
      salvar(lista);
      return { ok: true, item: item, total: lista.length };
    }

    function resumo() {
      var lista = carregar();
      var total = lista.length, acertos = 0;
      var somaLat = 0, nLat = 0, somaPP = 0, nPP = 0;
      var somaTok = 0, nTok = 0, somaCusto = 0, nCusto = 0;
      var porProvedor = {}, porRota = {};
      lista.forEach(function (x) {
        if (x.sucesso) acertos++;
        if (isFinite(x.latenciaMs) && x.latenciaMs !== null) { somaLat += Number(x.latenciaMs); nLat++; }
        if (isFinite(x.primeiraPalavraMs) && x.primeiraPalavraMs !== null) { somaPP += Number(x.primeiraPalavraMs); nPP++; }
        if (isFinite(x.tokens) && x.tokens !== null) { somaTok += Number(x.tokens); nTok++; }
        if (isFinite(x.custoUsd) && x.custoUsd !== null) { somaCusto += Number(x.custoUsd); nCusto++; }
        var p = x.provedor || 'local';
        porProvedor[p] = porProvedor[p] || { total: 0, acertos: 0 };
        porProvedor[p].total++;
        if (x.sucesso) porProvedor[p].acertos++;
        if (x.rota) {
          porRota[x.rota] = porRota[x.rota] || { total: 0, acertos: 0 };
          porRota[x.rota].total++;
          if (x.sucesso) porRota[x.rota].acertos++;
        }
      });
      return {
        total: total,
        acertos: acertos,
        erros: total - acertos,
        taxaAcertoPct: total ? Math.round((acertos / total) * 1000) / 10 : null,
        latenciaMediaMs: nLat ? Math.round(somaLat / nLat) : null,
        primeiraPalavraMediaMs: nPP ? Math.round(somaPP / nPP) : null,
        tokensTotal: nTok ? somaTok : null,
        custoTotalUsd: nCusto ? Math.round(somaCusto * 1e6) / 1e6 : null,
        porProvedor: porProvedor,
        porRota: porRota,
        ultima: total ? lista[total - 1].t : null
      };
    }

    function textoResumo() {
      var r = resumo();
      if (!r.total) return 'Avaliação de qualidade: nenhuma chamada medida ainda. Faça uma pergunta para começar a medir.';
      var partes = ['Avaliação de qualidade:', r.total + ' chamada(s),',
        r.acertos + ' com sucesso (' + String(r.taxaAcertoPct).replace('.', ',') + '%).'];
      partes.push(r.latenciaMediaMs !== null
        ? 'Latência média da resposta: ' + r.latenciaMediaMs + ' ms.'
        : 'Latência média: não informada.');
      partes.push(r.primeiraPalavraMediaMs !== null
        ? 'Primeira palavra: ' + r.primeiraPalavraMediaMs + ' ms em média.'
        : 'Primeira palavra: não medida (só o streaming permite medir).');
      partes.push(r.tokensTotal !== null
        ? 'Tokens informados: ' + r.tokensTotal + '.'
        : 'Tokens: nenhum provedor informou.');
      if (r.custoTotalUsd !== null) partes.push('Custo informado: US$ ' + String(r.custoTotalUsd).replace('.', ',') + '.');
      return partes.join(' ');
    }

    function exportar() {
      return carregar().map(function (x) { return Object.assign({}, x); });
    }

    function importar(lista) {
      if (!Array.isArray(lista)) return { ok: false, aceitos: 0, recusados: 0 };
      var aceitos = 0, recusados = 0;
      lista.slice(0, max).forEach(function (x) {
        var r = registrar(x);
        if (r.ok) aceitos++; else recusados++;
      });
      return { ok: true, aceitos: aceitos, recusados: recusados };
    }

    function limpar() {
      var antes = carregar().length;
      salvar([]);
      return { ok: true, removidos: antes };
    }

    return {
      registrar: registrar,
      resumo: resumo,
      textoResumo: textoResumo,
      exportar: exportar,
      importar: importar,
      limpar: limpar,
      maxAmostras: max
    };
  }

  return {
    criarAvaliacao: criarAvaliacao,
    mascarar: mascarar,
    CHAVE_PADRAO: CHAVE_PADRAO,
    MAX_AMOSTRAS_PADRAO: MAX_AMOSTRAS_PADRAO
  };
});

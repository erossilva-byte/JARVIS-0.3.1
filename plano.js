/* J.A.R.V.I.S. Nova — planos multi-etapas supervisionados.
 *
 * O modelo propõe etapas; este módulo NÃO confia nelas. Normaliza, limita a seis
 * passos, recusa ação desconhecida/indisponível e impede recursão de plano. A
 * execução usa o recibo de cada ferramenta (agentes.js): só avança em "ok".
 * Etapa "incerta" pausa e pede decisão humana; falha/bloqueio/cancelamento param
 * o plano e nenhuma etapa seguinte roda.
 *
 * Módulo puro: recebe o executor e as confirmações por injeção, então é testável
 * sem DOM, rede ou aparelho.
 */
(function (raiz, fabrica) {
  const api = fabrica();
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  if (raiz) raiz.PlanoJarvis = api;
})(typeof window !== 'undefined' ? window : null, function () {
  'use strict';

  const MAX_PASSOS = 6;
  // Roteiro, Fase 3: a mesma etapa (ação + argumentos) só pode se repetir 2 vezes.
  const MAX_REPETICOES = 2;
  const MAX_ARGS = 2000;

  function normalizarDependencias(raw) {
    if (raw == null) return [];
    if (Array.isArray(raw)) return raw.map((x) => String(x).trim()).filter(Boolean);
    if (typeof raw === 'string') return raw.split(/[,\s]+/).map((x) => x.trim()).filter(Boolean);
    if (typeof raw === 'number') return [String(raw)];
    return [];
  }

  function inferirDependenciasDeValor(valor, acumulador, passos, indice) {
    if (typeof valor === 'string') {
      const re = /\{\{\s*([^}]+)\s*\}\}/g;
      let m;
      while ((m = re.exec(valor)) !== null) {
        const token = m[1].trim();
        const primeiro = token.split('.')[0].trim();
        let id = primeiro;
        if (/^\d+$/.test(id)) id = 'p' + id;
        if (/^p\d+$/.test(id) && passos.some((x, j) => j < indice && x.id === id) && acumulador.indexOf(id) < 0) {
          acumulador.push(id);
        }
      }
    } else if (Array.isArray(valor)) {
      valor.forEach((v) => inferirDependenciasDeValor(v, acumulador, passos, indice));
    } else if (valor && typeof valor === 'object') {
      Object.keys(valor).forEach((k) => inferirDependenciasDeValor(valor[k], acumulador, passos, indice));
    }
  }

  function extrairResultado(res, item) {
    if (res && Object.prototype.hasOwnProperty.call(res, 'resultado')) return res.resultado;
    if (res && res.recibo && Object.prototype.hasOwnProperty.call(res.recibo, 'resultado')) return res.recibo.resultado;
    if (res && (res.info || res.fala)) return res.info || res.fala;
    return res == null ? null : res;
  }

  function resolverToken(token, resultados, ultimo) {
    const partes = String(token || '').trim().split('.').map((x) => x.trim()).filter(Boolean);
    if (!partes.length) return { ok: false, erro: 'dependência inválida' };
    let id = null, registro = null, rest = partes.slice();
    const nome = partes[0];
    if (nome === 'resultado' || nome === 'ultimo' || nome === 'last') {
      registro = ultimo; rest = partes.slice(1);
    } else if (nome === 'etapa' && partes.length > 1) {
      id = partes[1]; if (/^\d+$/.test(id)) id = 'p' + id;
      registro = resultados[id] || null; rest = partes.slice(2);
    } else {
      id = nome; if (/^\d+$/.test(id)) id = 'p' + id;
      registro = resultados[id] || null; rest = partes.slice(1);
    }
    if (!registro || registro.estado !== 'ok') {
      return { ok: false, erro: 'dependência não concluída: ' + (id || 'resultado anterior') };
    }
    let valor;
    if (rest.length === 0) {
      valor = (registro.resultado !== undefined) ? registro.resultado : (registro.info !== undefined ? registro.info : registro);
    } else {
      const primeiro = rest[0];
      let r = rest;
      if (primeiro === 'resultado' || primeiro === 'result') { valor = registro.resultado; r = rest.slice(1); }
      else if (primeiro === 'info') { valor = registro.info; r = rest.slice(1); }
      else if (primeiro === 'motivo') { valor = registro.motivo; r = rest.slice(1); }
      else if (primeiro === 'estado') { valor = registro.estado; r = rest.slice(1); }
      else if (Object.prototype.hasOwnProperty.call(registro, primeiro)) { valor = registro[primeiro]; r = rest.slice(1); }
      else { valor = registro.resultado; }
      for (const seg of r) {
        if (valor && typeof valor === 'object' && Object.prototype.hasOwnProperty.call(valor, seg)) valor = valor[seg];
        else return { ok: false, erro: 'campo inexistente na dependência: ' + seg };
      }
    }
    return { ok: true, value: valor };
  }

  function resolverArgs(valor, resultados, ultimo) {
    if (typeof valor === 'string') {
      const m = valor.trim().match(/^\{\{\s*([^}]+)\s*\}\}$/);
      if (m) return resolverToken(m[1], resultados, ultimo);
      let saida = valor;
      const re = /\{\{\s*([^}]+)\s*\}\}/g;
      let mm, falha = null;
      saida = saida.replace(re, (full, token) => {
        const r = resolverToken(token, resultados, ultimo);
        if (!r.ok) { falha = r; return full; }
        const v = r.value;
        return (v == null ? '' : (typeof v === 'object' ? JSON.stringify(v) : String(v)));
      });
      if (falha) return falha;
      return { ok: true, value: saida };
    }
    if (Array.isArray(valor)) {
      const out = [];
      for (const item of valor) {
        const r = resolverArgs(item, resultados, ultimo);
        if (!r.ok) return r;
        out.push(r.value);
      }
      return { ok: true, value: out };
    }
    if (valor && typeof valor === 'object') {
      const out = {};
      for (const k of Object.keys(valor)) {
        const r = resolverArgs(valor[k], resultados, ultimo);
        if (!r.ok) return r;
        out[k] = r.value;
      }
      return { ok: true, value: out };
    }
    return { ok: true, value: valor };
  }

  function extrairJson(texto) {
    let s = String(texto == null ? '' : texto).trim();
    s = s.replace(/^```(?:json)?\s*/i, '').replace(/\s*```$/,'').trim();
    const i = s.indexOf('{'), j = s.lastIndexOf('}');
    if (i < 0 || j <= i) return null;
    try { return JSON.parse(s.slice(i, j + 1)); } catch (e) { return null; }
  }

  /**
   * Valida a proposta do modelo. Devolve { ok, plano } ou { ok:false, erro }.
   * Nunca trunca em silêncio: plano com passos demais é recusado.
   */
  function normalizar(bruto, ctx) {
    const c = ctx || {};
    const obj = typeof bruto === 'string' ? extrairJson(bruto) : bruto;
    if (!obj || typeof obj !== 'object' || Array.isArray(obj)) {
      return { ok: false, erro: 'A resposta não contém um objeto de plano válido.' };
    }
    const objetivo = String(obj.objetivo || c.objetivo || '').trim().slice(0, 240);
    if (!objetivo) return { ok: false, erro: 'O plano não tem objetivo.' };
    const passos = Array.isArray(obj.passos) ? obj.passos : [];
    const max = Math.max(1, Math.min(MAX_PASSOS, Number(c.maxPassos) || MAX_PASSOS));
    if (!passos.length) return { ok: false, erro: 'O plano não tem etapas.' };
    if (passos.length > max) return { ok: false, erro: 'O plano tem ' + passos.length + ' etapas; o limite é ' + max + '.' };
    const acoes = c.acoes || {};
    const disp = Array.isArray(c.disponiveis) ? c.disponiveis : null;
    const saida = [];
    for (let i = 0; i < passos.length; i++) {
      const p = passos[i];
      if (!p || typeof p !== 'object' || Array.isArray(p)) return { ok: false, erro: 'Etapa ' + (i + 1) + ' inválida.' };
      const acao = String(p.acao || '').trim();
      if (!/^[a-z][a-z0-9_]{1,39}$/.test(acao)) return { ok: false, erro: 'Etapa ' + (i + 1) + ' tem nome de ação inválido.' };
      if (acao === 'executar_plano' || acao === 'planejar' || acao === 'plano') {
        return { ok: false, erro: 'Etapa ' + (i + 1) + ' tenta criar um plano dentro do plano.' };
      }
      if (!Object.prototype.hasOwnProperty.call(acoes, acao)) {
        return { ok: false, erro: 'Etapa ' + (i + 1) + ' usa ação inexistente: ' + acao + '.' };
      }
      if (disp && disp.indexOf(acao) < 0) {
        return { ok: false, erro: 'Etapa ' + (i + 1) + ' usa ação indisponível nesta plataforma: ' + acao + '.' };
      }
      const args = (p.args && typeof p.args === 'object' && !Array.isArray(p.args)) ? p.args : {};
      const depBruto = p.dependeDe || p.dependsOn || p.dependencias || p.depende_de || p.depends || p.after || null;
      let tamanho = 0;
      try { tamanho = JSON.stringify(args).length; } catch (e) { return { ok: false, erro: 'Etapa ' + (i + 1) + ' tem argumentos inválidos.' }; }
      if (tamanho > MAX_ARGS) return { ok: false, erro: 'Etapa ' + (i + 1) + ' tem argumentos grandes demais.' };
      saida.push({
        id: 'p' + (i + 1),
        acao,
        args,
        porque: String(p.porque || p.motivo || '').trim().slice(0, 140),
        risco: Number(acoes[acao] && acoes[acao].risco) || 0,
        dependencias: [],
        _deps: depBruto
      });
    }
    // Resolve e valida dependências entre etapas (só etapas anteriores).
    for (let i = 0; i < saida.length; i++) {
      const p = saida[i];
      const deps = normalizarDependencias(p._deps);
      inferirDependenciasDeValor(p.args, deps, saida, i);
      const validos = [], vistos = new Set();
      for (const d of deps) {
        let id = String(d).trim();
        if (/^\d+$/.test(id)) id = 'p' + id;
        if (id === p.id) return { ok: false, erro: 'Etapa ' + (i + 1) + ' não pode depender de si mesma.' };
        const alvo = saida.find((x) => x.id === id);
        if (!alvo) return { ok: false, erro: 'Etapa ' + (i + 1) + ' depende de etapa inexistente: ' + id + '.' };
        if (saida.indexOf(alvo) >= i) return { ok: false, erro: 'Etapa ' + (i + 1) + ' só pode depender de etapa anterior: ' + id + '.' };
        if (vistos.has(id)) continue;
        vistos.add(id);
        validos.push(id);
      }
      p.dependencias = validos;
      delete p._deps;
    }
    return {
      ok: true,
      plano: {
        objetivo,
        passos: saida,
        riscoMax: saida.reduce((m, p) => Math.max(m, p.risco), 0)
      }
    };
  }

  function descrever(passo) {
    return String(passo && passo.acao || '').replace(/_/g, ' ') + (passo && passo.porque ? ' — ' + passo.porque : '');
  }

  function resumoArgs(args) {
    const a = args && typeof args === 'object' ? args : {};
    return Object.keys(a).slice(0, 6).map((k) => {
      let v = a[k];
      if (v == null) return k;
      if (typeof v === 'object') { try { v = JSON.stringify(v); } catch (e) { v = '[objeto]'; } }
      return k + '=' + String(v).replace(/\s+/g, ' ').slice(0, 80);
    }).join(', ');
  }

  /** Resumo para exibição. Com { args: true }, mostra o que será enviado antes da confirmação. */
  function resumo(plano, opcoes) {
    const ps = (plano && plano.passos) || [];
    const comArgs = !!(opcoes && opcoes.args);
    return ps.map((p, i) => {
      const extra = comArgs ? resumoArgs(p.args) : '';
      return (i + 1) + '. ' + descrever(p) + (extra ? ' [' + extra + ']' : '');
    }).join(' · ');
  }

  function vazio() {
    return { passos: [], ok: 0, incerto: 0, falhou: 0, executados: 0 };
  }

  /**
   * Executa o plano. `op`:
   *  - executar(passo) -> resultado com `recibo` (obrigatório para "ok");
   *  - cancelado() -> true para parar antes da próxima etapa;
   *  - aoIniciar(passo, indice), aoConcluir(passo, indice, resultado);
   *  - confirmarIncerteza(passo, resultado, estado) -> true para seguir;
   *  - classificar(resultado) opcional (padrão: usa recibo).
   */
  async function executar(plano, op) {
    const o = op || {};
    const passos = (plano && plano.passos) || [];
    const estados = [];
    const resultados = {};
    let ok = 0, incerto = 0, falhou = 0, ultimoResultado = null;
    function fechar(status) {
      return {
        status, objetivo: plano && plano.objetivo, passos: estados,
        total: passos.length, executados: estados.length, ok, incerto, falhou,
        ultimo: estados.length ? estados[estados.length - 1] : null
      };
    }
    if (!passos.length) return fechar('falhou');
    const repetidas = {};
    for (let i = 0; i < passos.length; i++) {
      const p = passos[i];
      // Guarda de laço (roteiro, Fase 3): não executa a mesma etapa mais de MAX_REPETICOES vezes.
      let assinatura = '';
      try { assinatura = String(p.acao || '') + ':' + JSON.stringify(p.args || {}); } catch (e) { assinatura = String(p.acao || '') + ':?'; }
      repetidas[assinatura] = (repetidas[assinatura] || 0) + 1;
      if (repetidas[assinatura] > MAX_REPETICOES) {
        const motivoLaco = 'laço: etapa idêntica repetida mais de ' + MAX_REPETICOES + ' vezes';
        const itemLaco = { id: p.id, acao: p.acao, estado: 'falhou', motivo: motivoLaco, info: '' };
        estados.push(itemLaco); falhou++;
        if (typeof o.aoFalhar === 'function') await o.aoFalhar(p, { falhou: true, erro: motivoLaco }, itemLaco, i);
        return fechar('falhou');
      }
      if (typeof o.cancelado === 'function' && o.cancelado()) return fechar('cancelado');
      const dependencias = Array.isArray(p.dependencias) ? p.dependencias : [];
      const naoOk = dependencias.filter((id) => !(resultados[id] && resultados[id].estado === 'ok'));
      if (naoOk.length) {
        const motivoDep = 'dependência não concluída: ' + naoOk.join(', ');
        const item = { id: p.id, acao: p.acao, estado: 'pulado', motivo: motivoDep, info: '' };
        estados.push(item); falhou++;
        if (typeof o.aoFalhar === 'function') await o.aoFalhar(p, { falhou: true, erro: motivoDep }, item, i);
        return fechar('falhou');
      }
      const resolucao = resolverArgs(p.args || {}, resultados, ultimoResultado);
      if (!resolucao.ok) {
        const item = { id: p.id, acao: p.acao, estado: 'falhou', motivo: resolucao.erro, info: '' };
        estados.push(item); falhou++;
        if (typeof o.aoFalhar === 'function') await o.aoFalhar(p, { falhou: true, erro: resolucao.erro }, item, i);
        return fechar('falhou');
      }
      const passoExec = Object.assign({}, p, { args: resolucao.value });
      if (typeof o.aoIniciar === 'function') await o.aoIniciar(passoExec, i);
      let res = null;
      try { res = await o.executar(passoExec, i); }
      catch (e) { res = { falhou: true, info: String((e && e.message) || e || 'erro') }; }
      let est = null;
      if (res && res.recibo) est = res.recibo;
      else if (typeof o.classificar === 'function') est = o.classificar(res);
      let estado = est && est.estado ? est.estado : '';
      if (!estado) {
        if (res === null) estado = 'cancelado';
        else if (res && (res.falhou === true || res.erro || res.bloqueado === true)) estado = res.bloqueado === true ? 'bloqueado' : 'falhou';
        else estado = 'incerto';
      }
      const motivo = (est && est.motivo) || (res === null ? 'cancelado antes de executar' : (res && (res.erro || res.info)) || 'a ferramenta não devolveu recibo');
      const item = { id: p.id, acao: p.acao, estado, motivo, info: String((res && (res.info || res.fala)) || '').slice(0, 220) };
      estados.push(item);
      const registro = { estado: estado, motivo: item.motivo, info: item.info, resultado: extrairResultado(res, item) };
      resultados[p.id] = registro;
      if (estado === 'ok') {
        ok++;
        ultimoResultado = registro;
        if (typeof o.aoConcluir === 'function') await o.aoConcluir(p, i, res, item);
        continue;
      }
      if (estado === 'incerto') {
        incerto++;
        if (typeof o.aoIncertar === 'function') await o.aoIncertar(p, res, item, i);
        const seguir = typeof o.confirmarIncerteza === 'function' ? !!(await o.confirmarIncerteza(p, res, item, i)) : false;
        if (seguir) {
          if (typeof o.aoConcluir === 'function') await o.aoConcluir(p, i, res, item);
          continue;
        }
        return fechar('pausado');
      }
      falhou++;
      if (typeof o.aoFalhar === 'function') await o.aoFalhar(p, res, item, i);
      return fechar(estado === 'cancelado' ? 'cancelado' : estado === 'bloqueado' ? 'bloqueado' : 'falhou');
    }
    return fechar('concluido');
  }

  return { MAX_PASSOS, MAX_REPETICOES, extrairJson, normalizar, executar, resumo, descrever, resolverArgs, extrairResultado };
});

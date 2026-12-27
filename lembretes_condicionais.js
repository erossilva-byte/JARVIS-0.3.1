/* J.A.R.V.I.S. Nova — lembretes condicionais (decisão pura).
 *
 * Puro e sem execução: um lembrete condicional só avisa quando a condição
 * informada se cumpre (hora do dia, dia da semana, bateria abaixo de um
 * limite ou SSID conectado), respeitando a janela de repetição e pedindo o
 * toque do usuário para executar. Nada roda sozinho.
 *
 * Regras:
 *  - condição inválida ou ausente → lembrete recusado na validação;
 *  - `executarAutomaticamente` é sempre false;
 *  - primeira avaliação (sem `ultimaEm`) pode disparar;
 *  - dentro da janela de repetição → não dispara;
 *  - `marcarDisparado` devolve lista nova.
 */
(function (raiz, fabrica) {
  var api = fabrica();
  if (typeof module === 'object' && module.exports) module.exports = api;
  if (raiz) raiz.LembretesCondicionais = api;
})(typeof window !== 'undefined' ? window : (typeof globalThis !== 'undefined' ? globalThis : null), function () {
  'use strict';

  var TIPOS_CONDICAO = ['sempre', 'hora', 'dia', 'bateria', 'rede'];
  var LIMITE_LEMBRETES = 100;
  var JANELA_PADRAO_MS = 60 * 60 * 1000; // 1 h
  var AVISO_PADRAO = 'Toque para ver';

  function erro(mensagem, codigo) {
    var e = new Error(mensagem);
    e.codigo = codigo || 'lembrete';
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

  function normalizarHora(txt) {
    var s = String(txt == null ? '' : txt).trim();
    var m = s.match(/^(\d{1,2}):(\d{2})$/);
    if (!m) return null;
    var h = Number(m[1]), mi = Number(m[2]);
    if (!isFinite(h) || !isFinite(mi) || h < 0 || h > 23 || mi < 0 || mi > 59) return null;
    return h * 60 + mi;
  }

  function minutosDoDia(ms) {
    var d = new Date(ms);
    return d.getHours() * 60 + d.getMinutes();
  }

  function diaDaSemana(ms) {
    var d = new Date(ms);
    var n = d.getDay(); // 0=dom
    return n === 0 ? 7 : n; // 1=seg..7=dom
  }

  function _validarCondicao(c) {
    if (!c || typeof c !== 'object' || Array.isArray(c)) throw erro('condicao inválida.', 'condicao');
    var tipo = c.tipo;
    if (TIPOS_CONDICAO.indexOf(tipo) < 0) throw erro('tipo de condição inválido: ' + tipo, 'condicao');
    if (tipo === 'sempre') return { tipo: 'sempre' };
    if (tipo === 'hora') {
      var de = normalizarHora(c.de);
      var ate = normalizarHora(c.ate);
      if (de == null || ate == null) throw erro('hora inválida: use HH:MM.', 'condicao');
      return { tipo: 'hora', de: de, ate: ate };
    }
    if (tipo === 'dia') {
      var dias = c.dias;
      if (!Array.isArray(dias) || !dias.length) throw erro('dias inválidos.', 'condicao');
      var set = [];
      for (var i = 0; i < dias.length; i++) {
        var n = Number(dias[i]);
        if (!isFinite(n) || Math.floor(n) !== n || n < 1 || n > 7) throw erro('dia inválido: ' + dias[i], 'condicao');
        if (set.indexOf(n) < 0) set.push(n);
      }
      return { tipo: 'dia', dias: set };
    }
    if (tipo === 'bateria') {
      var lim = Number(c.abaixoDe);
      if (!isFinite(lim) || lim < 0 || lim > 100) throw erro('abaixoDe inválido (0–100).', 'condicao');
      return { tipo: 'bateria', abaixoDe: lim };
    }
    if (tipo === 'rede') {
      var ssid = String(c.ssid == null ? '' : c.ssid).trim();
      if (!ssid || ssid.length > 64) throw erro('ssid inválido.', 'condicao');
      return { tipo: 'rede', ssid: ssid };
    }
    throw erro('condição não suportada.', 'condicao');
  }

  function _normalizarLembrete(bruto, indice, vistos) {
    if (!bruto || typeof bruto !== 'object' || Array.isArray(bruto)) throw erro('Lembrete[' + indice + '] inválido.', 'lembrete');
    var m = bruto;
    var id = String(m.id == null ? '' : m.id).trim();
    if (!/^[A-Za-z0-9_.:-]{1,80}$/.test(id)) throw erro('lembrete[' + indice + '].id inválido.', 'lembrete');
    if (vistos.has(id)) throw erro('Lembrete repetido: ' + id, 'repetido');
    vistos.add(id);
    var texto = String(m.texto == null ? '' : m.texto).trim();
    if (!texto || texto.length > 300) throw erro('lembrete[' + indice + '].texto inválido.', 'lembrete');
    var condicao = _validarCondicao(m.condicao);
    var ativa = true;
    if (m.ativa != null) {
      if (typeof m.ativa !== 'boolean') throw erro('lembrete[' + indice + '].ativa inválido.', 'lembrete');
      ativa = m.ativa;
    }
    var ultimaEm = null;
    if (m.ultimaEm != null) {
      ultimaEm = tempoDe(m.ultimaEm);
      if (ultimaEm == null) throw erro('lembrete[' + indice + '].ultimaEm inválido.', 'lembrete');
    }
    var criadaEm = null;
    if (m.criadaEm != null) {
      criadaEm = tempoDe(m.criadaEm);
      if (criadaEm == null) throw erro('lembrete[' + indice + '].criadaEm inválido.', 'lembrete');
    }
    var janelaMs = m.janelaMs == null ? JANELA_PADRAO_MS : Number(m.janelaMs);
    if (!isFinite(janelaMs) || janelaMs < 0) throw erro('lembrete[' + indice + '].janelaMs inválido.', 'lembrete');
    janelaMs = Math.round(janelaMs);
    var aviso = m.aviso == null ? AVISO_PADRAO : String(m.aviso).trim();
    if (!aviso) aviso = AVISO_PADRAO;
    if (aviso.length > 120) throw erro('lembrete[' + indice + '].aviso muito longo.', 'lembrete');
    return {
      id: id, texto: texto, condicao: condicao, ativa: ativa,
      ultimaEm: ultimaEm, criadaEm: criadaEm, janelaMs: janelaMs, aviso: aviso
    };
  }

  function validarLembretes(bruto) {
    try {
      var lista = bruto;
      if (bruto && typeof bruto === 'object' && !Array.isArray(bruto)) lista = bruto.lembretes;
      if (!Array.isArray(lista)) throw erro('Lembretes inválidos: esperado lista.', 'lembrete');
      if (lista.length > LIMITE_LEMBRETES) throw erro('Passou de ' + LIMITE_LEMBRETES + ' lembretes.', 'limite');
      var vistos = new Set();
      var out = [];
      for (var i = 0; i < lista.length; i++) out.push(_normalizarLembrete(lista[i], i, vistos));
      return { ok: true, codigo: '', erro: '', lembretes: out };
    } catch (e) {
      return { ok: false, codigo: (e && e.codigo) || 'lembrete', erro: String((e && e.message) || e), lembretes: [] };
    }
  }

  function condicaoCumprida(lembrete, contexto) {
    var c = lembrete.condicao;
    var ctx = contexto || {};
    if (c.tipo === 'sempre') return true;
    if (c.tipo === 'hora') {
      if (ctx.agora == null) return false;
      var ms = tempoDe(ctx.agora);
      if (ms == null) return false;
      var min = minutosDoDia(ms);
      if (c.de <= c.ate) return min >= c.de && min <= c.ate;
      // janela que cruza meia-noite
      return min >= c.de || min <= c.ate;
    }
    if (c.tipo === 'dia') {
      if (ctx.agora == null) return false;
      var ms2 = tempoDe(ctx.agora);
      if (ms2 == null) return false;
      return c.dias.indexOf(diaDaSemana(ms2)) >= 0;
    }
    if (c.tipo === 'bateria') {
      var bat = Number(ctx.bateria);
      if (!isFinite(bat)) return false;
      return bat < c.abaixoDe;
    }
    if (c.tipo === 'rede') {
      var ssid = String(ctx.ssid == null ? '' : ctx.ssid).trim().toLowerCase();
      return ssid !== '' && ssid === c.ssid.trim().toLowerCase();
    }
    return false;
  }

  function avaliarLembretes(lembretes, contexto) {
    try {
      if (!Array.isArray(lembretes)) throw erro('Lembretes inválidos: esperado lista.', 'lembrete');
      var ctx = contexto || {};
      var agora = ctx.agora == null ? Date.now() : tempoDe(ctx.agora);
      if (agora == null) throw erro('agora inválido.', 'contexto');
      var eventos = [];
      for (var i = 0; i < lembretes.length; i++) {
        var l = lembretes[i];
        if (!l || !l.ativa) continue;
        if (!condicaoCumprida(l, ctx)) continue;
        if (l.ultimaEm != null) {
          var decorrido = agora - l.ultimaEm;
          if (decorrido < l.janelaMs) continue;
        }
        eventos.push({
          lembreteId: l.id,
          texto: l.texto,
          aviso: l.aviso,
          executarAutomaticamente: false
        });
      }
      return { ok: true, codigo: '', erro: '', agora: agora, eventos: eventos };
    } catch (e) {
      return { ok: false, codigo: (e && e.codigo) || 'lembrete', erro: String((e && e.message) || e), agora: null, eventos: [] };
    }
  }

  function marcarDisparado(lembretes, id, quando) {
    var alvo = String(id == null ? '' : id).trim();
    var ms = tempoDe(quando == null ? Date.now() : quando);
    if (ms == null) ms = Date.now();
    return (Array.isArray(lembretes) ? lembretes : []).map(function (l) {
      if (!l || l.id !== alvo) return l;
      var copia = {};
      for (var k in l) if (Object.prototype.hasOwnProperty.call(l, k)) copia[k] = l[k];
      copia.ultimaEm = ms;
      return copia;
    });
  }

  function textoDoAviso(evento) {
    if (!evento) return '';
    var partes = ['Lembrete: ' + (evento.texto || '')];
    if (evento.aviso) partes.push(evento.aviso);
    return partes.join(' — ') + '.';
  }

  return {
    TIPOS_CONDICAO: TIPOS_CONDICAO,
    LIMITE_LEMBRETES: LIMITE_LEMBRETES,
    JANELA_PADRAO_MS: JANELA_PADRAO_MS,
    validarLembretes: validarLembretes,
    condicaoCumprida: condicaoCumprida,
    avaliarLembretes: avaliarLembretes,
    marcarDisparado: marcarDisparado,
    textoDoAviso: textoDoAviso
  };
});

/* J.A.R.V.I.S. Nova — sondagem de capacidades antes de prometer na interface.
 *
 * Módulo puro e UMD (referência: adewaskar capabilities.ts). Lê o ambiente
 * (window/navigator) sem tocar em DOM, rede ou microfone e devolve o que existe
 * de fato. A interface só pode prometer um recurso quando `pode()` ou `exigir()`
 * confirmam. Getters que lançam erro contam como ausentes.
 *
 * Uso:
 *   const s = CapacidadesJarvis.sondar();
 *   if (CapacidadesJarvis.pode(s, 'microfone')) { ... }
 *   status.textContent = CapacidadesJarvis.mensagem(s, ['microfone', 'audioContext'], 'Pronto para ouvir.');
 */
(function (raiz, fabrica) {
  var api = fabrica();
  if (typeof module === 'object' && module.exports) module.exports = api;
  if (raiz) raiz.CapacidadesJarvis = api;
})(typeof window !== 'undefined' ? window : null, function () {
  'use strict';

  function ambiente(env) {
    if (env && (env.window !== undefined || env.navigator !== undefined)) {
      var win = env.window || {};
      return { win: win, nav: env.navigator || (win && win.navigator) || {} };
    }
    if (env && typeof env === 'object') return { win: env, nav: env.navigator || {} };
    var g = typeof globalThis !== 'undefined' ? globalThis : {};
    var w = g.window !== undefined ? g.window : g;
    return { win: w || {}, nav: (w && w.navigator) || g.navigator || {} };
  }

  function funcao(v) { return typeof v === 'function'; }
  function objeto(v) { return !!v && (typeof v === 'object' || typeof v === 'function'); }

  // Cada item diz como verificar e o motivo honesto quando falta.
  var DEFS = [
    { id: 'microfone', rotulo: 'Microfone', falta: 'getUserMedia não disponível',
      ok: function (a) { return !!(a.nav.mediaDevices && funcao(a.nav.mediaDevices.getUserMedia)); } },
    { id: 'gravador', rotulo: 'Gravador de áudio', falta: 'MediaRecorder não disponível',
      ok: function (a) { return funcao(a.win.MediaRecorder); } },
    { id: 'audioContext', rotulo: 'Processamento de áudio', falta: 'AudioContext não disponível',
      ok: function (a) { return funcao(a.win.AudioContext) || funcao(a.win.webkitAudioContext); } },
    { id: 'fala', rotulo: 'Síntese de voz', falta: 'speechSynthesis não disponível',
      ok: function (a) { return !!(a.win.speechSynthesis && funcao(a.win.SpeechSynthesisUtterance)); } },
    { id: 'reconhecimento', rotulo: 'Reconhecimento de voz', falta: 'SpeechRecognition não disponível',
      ok: function (a) { return funcao(a.win.SpeechRecognition) || funcao(a.win.webkitSpeechRecognition); } },
    { id: 'tela', rotulo: 'Captura de tela', falta: 'getDisplayMedia não disponível',
      ok: function (a) { return !!(a.nav.mediaDevices && funcao(a.nav.mediaDevices.getDisplayMedia)); } },
    { id: 'compartilhar', rotulo: 'Compartilhamento', falta: 'navigator.share não disponível',
      ok: function (a) { return funcao(a.nav.share); } },
    { id: 'clipboard', rotulo: 'Área de transferência', falta: 'navigator.clipboard não disponível',
      ok: function (a) { return !!(a.nav.clipboard && funcao(a.nav.clipboard.writeText)); } },
    { id: 'armazenamento', rotulo: 'Armazenamento local', falta: 'localStorage bloqueado ou ausente',
      ok: function (a) { return !!(a.win.localStorage && funcao(a.win.localStorage.setItem) && funcao(a.win.localStorage.getItem)); } },
    { id: 'armazenamentoEstimativa', rotulo: 'Estimativa de armazenamento', falta: 'navigator.storage.estimate não disponível',
      ok: function (a) { return !!(a.nav.storage && funcao(a.nav.storage.estimate)); } },
    { id: 'rede', rotulo: 'Estado da rede', falta: 'navigator.onLine não disponível',
      ok: function (a) { return typeof a.nav.onLine === 'boolean'; } },
    { id: 'notificacao', rotulo: 'Notificações', falta: 'Notification não disponível',
      ok: function (a) { return funcao(a.win.Notification); } },
    { id: 'vibrar', rotulo: 'Vibração', falta: 'navigator.vibrate não disponível',
      ok: function (a) { return funcao(a.nav.vibrate); } },
    { id: 'wakelock', rotulo: 'Manter tela ligada', falta: 'navigator.wakeLock não disponível',
      ok: function (a) { return !!(a.nav.wakeLock && funcao(a.nav.wakeLock.request)); } },
    { id: 'camera', rotulo: 'Câmera', falta: 'getUserMedia não disponível',
      ok: function (a) { return !!(a.nav.mediaDevices && funcao(a.nav.mediaDevices.getUserMedia)); } },
    { id: 'geolocalizacao', rotulo: 'Localização', falta: 'navigator.geolocation não disponível',
      ok: function (a) { return !!(objeto(a.nav.geolocation) && funcao(a.nav.geolocation.getCurrentPosition)); } }
  ];

  var ROTULOS = {};
  DEFS.forEach(function (d) { ROTULOS[d.id] = d.rotulo; });

  function sondar(env) {
    var a = ambiente(env);
    var capacidades = {}, itens = [], faltando = [], disponiveis = [];
    DEFS.forEach(function (d) {
      var ok = false;
      try { ok = !!d.ok(a); } catch (e) { ok = false; }
      var motivo = ok ? '' : d.falta;
      capacidades[d.id] = { ok: ok, rotulo: d.rotulo, motivo: motivo };
      itens.push({ id: d.id, ok: ok, rotulo: d.rotulo, motivo: motivo });
      if (ok) disponiveis.push(d.id); else faltando.push(d.id);
    });
    var online = false;
    try { online = a.nav.onLine === true; } catch (e) { online = false; }
    return { capacidades: capacidades, itens: itens, disponiveis: disponiveis, faltando: faltando, online: online };
  }

  function info(sondagem, id) {
    return (sondagem && sondagem.capacidades && sondagem.capacidades[id]) || null;
  }
  function pode(sondagem, id) {
    var c = info(sondagem, id);
    return !!(c && c.ok === true);
  }
  function motivo(sondagem, id) {
    var c = info(sondagem, id);
    if (!c) return 'capacidade desconhecida';
    return c.ok ? '' : c.motivo;
  }
  function listaIds(ids) {
    if (Array.isArray(ids)) return ids;
    return ids == null ? [] : [ids];
  }
  function exigir(sondagem, ids) {
    var lista = listaIds(ids);
    var faltando = [], motivos = {};
    lista.forEach(function (id) {
      if (!pode(sondagem, id)) { faltando.push(id); motivos[id] = motivo(sondagem, id); }
    });
    return { ok: faltando.length === 0, faltando: faltando, motivos: motivos };
  }
  /** Só devolve o texto de sucesso quando todas as capacidades existem. */
  function mensagem(sondagem, ids, textoOk) {
    var r = exigir(sondagem, ids);
    if (r.ok) return String(textoOk == null ? '' : textoOk);
    var partes = r.faltando.map(function (id) {
      var rotulo = ROTULOS[id] || id;
      return rotulo + ' (' + (r.motivos[id] || 'indisponível') + ')';
    });
    return 'Indisponível neste aparelho: falta ' + partes.join('; ') + '.';
  }
  function listar(sondagem) {
    return (sondagem && Array.isArray(sondagem.itens) ? sondagem.itens : []).map(function (x) { return Object.assign({}, x); });
  }
  function textoResumo(sondagem) {
    var itens = listar(sondagem);
    var ok = itens.filter(function (x) { return x.ok; }).map(function (x) { return x.rotulo; });
    var falta = itens.filter(function (x) { return !x.ok; }).map(function (x) { return x.rotulo + ' (' + x.motivo + ')'; });
    return 'Recursos disponíveis: ' + (ok.length ? ok.join(', ') : 'nenhum') +
      '. Indisponíveis: ' + (falta.length ? falta.join(', ') : 'nenhum') + '.';
  }

  return {
    DEFS: DEFS,
    ROTULOS: ROTULOS,
    sondar: sondar,
    pode: pode,
    motivo: motivo,
    exigir: exigir,
    mensagem: mensagem,
    listar: listar,
    textoResumo: textoResumo
  };
});

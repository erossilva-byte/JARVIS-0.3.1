/* J.A.R.V.I.S. Nova — segurança de ferramentas (Fase 3 do roteiro).
 *
 * Três regras puras, sem DOM e sem rede, que o núcleo aplica antes de uma
 * ferramenta agir:
 *
 *  - urlSegura(url): recusa protocolo que não seja http(s), credenciais na URL,
 *    endereços de metadados de nuvem e (por padrão) IPs privados/locais.
 *    Referência de comportamento: OpenJarvis (security/ssrf.py).
 *  - criarLimitadorTaxa: balde de fichas por ferramenta, para um laço de modelo
 *    não chamar a mesma ação sem parar. Referência: OpenJarvis (rate_limiter.py).
 *  - criarGuardaCiclo: detecta a mesma chamada (nome + argumentos) repetida na
 *    janela. Referência: OpenJarvis (agents/loop_guard.py).
 *
 * O módulo não bloqueia nada sozinho: quem chama decide o que fazer com o
 * resultado. O código foi escrito aqui; nenhuma linha foi copiada.
 */
(function (raiz, fabrica) {
  var api = fabrica();
  if (typeof module === 'object' && module.exports) module.exports = api;
  if (raiz) raiz.JarvisSegurancaFerramentas = api;
})(typeof window !== 'undefined' ? window : null, function () {
  'use strict';

  function ipv4Privado(partes) {
    var a = partes[0], b = partes[1];
    if (a === 0 || a === 10 || a === 127) return true;
    if (a === 100 && b >= 64 && b <= 127) return true;   // CGNAT
    if (a === 169 && b === 254) return true;             // link-local e metadados
    if (a === 172 && b >= 16 && b <= 31) return true;
    if (a === 192 && b === 168) return true;
    if (a === 198 && (b === 18 || b === 19)) return true;
    if (a >= 224) return true;                           // multicast e reservado
    return false;
  }

  function analisarIp(host) {
    var h = String(host || '').toLowerCase().replace(/^\[|\]$/g, '');
    var m = /^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$/.exec(h);
    if (m) {
      var p = m.slice(1).map(Number);
      if (p.some(function (n) { return n > 255; })) return null;
      var texto = p.join('.');
      return {
        ip: texto,
        privado: ipv4Privado(p),
        metadados: texto === '169.254.169.254'
      };
    }
    if (h.indexOf(':') >= 0) {
      var v6 = h;
      // IPv4 mapeado em IPv6: ::ffff:127.0.0.1 (o navegador também normaliza para
      // a forma hexadecimal ::ffff:7f00:1, que precisa ser convertida).
      var map = /(?:^|:)(?:\:ffff\:)?(\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3})$/.exec(v6);
      if (map) return analisarIp(map[1]);
      var mapHex = /^(?:::ffff:|0:0:0:0:0:ffff:)([0-9a-f]{1,4}):([0-9a-f]{1,4})$/.exec(v6);
      if (mapHex) {
        var hi = parseInt(mapHex[1], 16), lo = parseInt(mapHex[2], 16);
        return analisarIp([(hi >> 8) & 255, hi & 255, (lo >> 8) & 255, lo & 255].join('.'));
      }
      var loop = /^(?:0*:){7}0*1$/.test(v6) || v6 === '::1' || v6 === '0:0:0:0:0:0:0:1';
      var naoEspec = v6 === '::' || /^(?:0*:){7}0*$/.test(v6);
      var local = /^f[cd][0-9a-f]{0,2}:/.test(v6) || /^fe[89ab][0-9a-f]?:/.test(v6);
      var meta = /^fd00:ec2::254$/.test(v6);
      return {
        ip: v6,
        privado: loop || naoEspec || local,
        metadados: meta
      };
    }
    return null;
  }

  function ehIpPrivado(host) {
    var r = analisarIp(host);
    return !!(r && r.privado);
  }

  /**
   * @param {string} url
   * @param {{permitirPrivados?: boolean}} [opcoes] padrão: privados bloqueados
   * @returns {{ok: boolean, motivo: string, host?: string}}
   */
  function urlSegura(url, opcoes) {
    var o = opcoes || {};
    var texto = String(url == null ? '' : url).trim();
    if (!texto) return { ok: false, motivo: 'URL vazia' };
    if (texto.length > 2048) return { ok: false, motivo: 'URL grande demais' };
    var u;
    try { u = new URL(texto); } catch (e) { return { ok: false, motivo: 'URL inválida' }; }
    if (u.protocol !== 'http:' && u.protocol !== 'https:') {
      return { ok: false, motivo: 'protocolo não permitido: ' + u.protocol };
    }
    if (u.username || u.password) return { ok: false, motivo: 'credenciais na URL' };
    var host = String(u.hostname || '').toLowerCase().replace(/^\[|\]$/g, '');
    if (!host) return { ok: false, motivo: 'URL sem host' };
    if (host === 'metadata.google.internal' || host === 'metadata' || /\.metadata\.google\.internal$/.test(host)) {
      return { ok: false, motivo: 'endereço de metadados de nuvem', host: host };
    }
    var ip = analisarIp(host);
    if (ip) {
      if (ip.metadados) return { ok: false, motivo: 'endereço de metadados de nuvem', host: host };
      if (ip.privado && !o.permitirPrivados) return { ok: false, motivo: 'endereço privado ou local', host: host };
      return { ok: true, motivo: '', host: host };
    }
    if (!o.permitirPrivados && (host === 'localhost' || /\.localhost$/.test(host))) {
      return { ok: false, motivo: 'endereço local', host: host };
    }
    return { ok: true, motivo: '', host: host };
  }

  /**
   * Balde de fichas por chave. Capacidade máxima e recarga total em `janelaMs`.
   * @param {{capacidade?: number, janelaMs?: number}} [opcoes]
   */
  function criarLimitadorTaxa(opcoes) {
    var o = opcoes || {};
    var capacidade = Number(o.capacidade) > 0 ? Number(o.capacidade) : 20;
    var janelaMs = Number(o.janelaMs) > 0 ? Number(o.janelaMs) : 60000;
    var taxaPorMs = capacidade / janelaMs;
    var baldes = {};

    function balde(chave) {
      var agora = typeof o.agora === 'function' ? o.agora() : Date.now();
      var b = baldes[chave];
      if (!b) { b = baldes[chave] = { fichas: capacidade, ultimo: agora }; }
      var decorrido = Math.max(0, agora - b.ultimo);
      b.fichas = Math.min(capacidade, b.fichas + decorrido * taxaPorMs);
      b.ultimo = agora;
      return b;
    }

    return {
      permite: function (chave) {
        var b = balde(String(chave || ''));
        if (b.fichas >= 1) { b.fichas -= 1; return true; }
        return false;
      },
      restante: function (chave) { return Math.floor(balde(String(chave || '')).fichas); },
      resetar: function (chave) {
        if (chave === undefined) baldes = {};
        else delete baldes[String(chave || '')];
      },
      config: function () { return { capacidade: capacidade, janelaMs: janelaMs }; }
    };
  }

  /**
   * Guarda de laço: a mesma chamada (nome + argumentos) só pode se repetir
   * `maxRepeticoes` vezes dentro de `janelaMs`. A checagem seguinte recusa.
   * @param {{maxRepeticoes?: number, janelaMs?: number, agora?: function}} [opcoes]
   */
  function criarGuardaCiclo(opcoes) {
    var o = opcoes || {};
    var maxRepeticoes = Number(o.maxRepeticoes) > 0 ? Number(o.maxRepeticoes) : 2;
    var janelaMs = Number(o.janelaMs) > 0 ? Number(o.janelaMs) : 120000;
    var vistos = {};

    function assinatura(nome, args) {
      var texto = '';
      try { texto = JSON.stringify(args == null ? {} : args); } catch (e) { texto = String(args); }
      // Ordena as chaves para "a,b" e "b,a" contarem como a mesma chamada.
      try {
        var ord = JSON.parse(texto);
        if (ord && typeof ord === 'object' && !Array.isArray(ord)) {
          texto = JSON.stringify(Object.keys(ord).sort().map(function (k) { return [k, ord[k]]; }));
        }
      } catch (e) { /* mantém o texto bruto */ }
      return String(nome || '') + ':' + texto;
    }

    return {
      verificar: function (nome, args) {
        var agora = typeof o.agora === 'function' ? o.agora() : Date.now();
        var chave = assinatura(nome, args);
        var registro = vistos[chave];
        if (!registro || agora - registro.desde > janelaMs) {
          vistos[chave] = { desde: agora, vezes: 0 };
          registro = vistos[chave];
        }
        registro.vezes += 1;
        if (registro.vezes > maxRepeticoes) {
          return { ok: false, repeticao: registro.vezes, motivo: 'a mesma chamada já se repetiu ' + maxRepeticoes + ' vez(es) na janela' };
        }
        return { ok: true, repeticao: registro.vezes, motivo: '' };
      },
      resetar: function () { vistos = {}; },
      config: function () { return { maxRepeticoes: maxRepeticoes, janelaMs: janelaMs }; }
    };
  }

  return {
    urlSegura: urlSegura,
    ehIpPrivado: ehIpPrivado,
    analisarIp: analisarIp,
    criarLimitadorTaxa: criarLimitadorTaxa,
    criarGuardaCiclo: criarGuardaCiclo
  };
});

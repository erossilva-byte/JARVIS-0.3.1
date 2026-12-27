/* J.A.R.V.I.S. Nova — reconhecimento de música (Fase D).
 *
 * Identifica a música a partir de um trecho de áudio, usando um provedor
 * externo injetável (AcoustID/Shazam ou endpoint próprio). Mantém cache e estado.
 * Referência: sukeesh/Jarvis (music_recognition.py).
 */
(function (raiz, fabrica) {
  var api = fabrica();
  if (typeof module === 'object' && module.exports) module.exports = api;
  if (raiz) raiz.ReconhecimentoMusica = api;
})(typeof window !== 'undefined' ? window : null, function () {
  'use strict';

  function criarReconhecedor(opcoes) {
    var o = opcoes || {};
    var fetcher = typeof o.fetcher === 'function' ? o.fetcher : null;
    var cache = {};
    var estado = 'ocioso';
    var ultimo = null;

    function chaveCache(amostra) {
      // Chave simples: tamanho + primeiros valores.
      var a = amostra || [];
      return a.length + ':' + (a.slice(0, 5).map(function (x) { return (x || 0).toFixed(3); }).join(','));
    }

    function identificar(amostra) {
      var k = chaveCache(amostra);
      if (Object.prototype.hasOwnProperty.call(cache, k)) {
        ultimo = cache[k];
        estado = ultimo ? 'identificado' : 'desconhecido';
        return Promise.resolve(ultimo);
      }
      if (!fetcher) {
        estado = 'sem-provedor';
        return Promise.resolve(null);
      }
      estado = 'ouvindo';
      return Promise.resolve().then(function () { return fetcher(amostra); })
        .then(function (res) {
          var r = res || null;
          cache[k] = r;
          ultimo = r;
          estado = r ? 'identificado' : 'desconhecido';
          return r;
        })
        .catch(function () {
          estado = 'erro';
          return null;
        });
    }

    function resetar() { estado = 'ocioso'; ultimo = null; }

    return {
      identificar: identificar,
      estado: function () { return estado; },
      ultimo: function () { return ultimo; },
      resetar: resetar,
      temCache: function (amostra) { return Object.prototype.hasOwnProperty.call(cache, chaveCache(amostra)); }
    };
  }

  /* Provedor HTTP configurável: envia o trecho por POST (multiparte) a um endereço
   * HTTPS informado pelo usuário, com a chave no cabeçalho Authorization. A resposta
   * precisa ser JSON com titulo/title e artista/artist (ou em `resultado`). Nada é
   * enviado sem endereço HTTPS válido, chave e amostra. */
  function criarProvedorHttp(opcoes) {
    var o = opcoes || {};
    var url = String(o.url || '').trim();
    var chave = String(o.chave || '').trim();
    var fetcher = typeof o.fetcher === 'function' ? o.fetcher
      : (typeof fetch === 'function' ? fetch : null);

    function urlValida() {
      if (!/^https:\/\//i.test(url) || url.length > 500) return false;
      if (/^https:\/\/[^/@]+@/i.test(url)) return false;
      return true;
    }
    function configurado() { return urlValida() && !!chave && !!fetcher; }

    function identificar(amostra) {
      if (!configurado() || !amostra) return Promise.resolve(null);
      var fd;
      try {
        if (typeof FormData !== 'function' || typeof Blob !== 'function') return Promise.resolve(null);
        fd = new FormData();
        var arquivo = (amostra instanceof Blob) ? amostra : new Blob([amostra]);
        var tipo = String(amostra.type || '');
        var nome = 'trecho.' + (tipo.indexOf('wav') >= 0 ? 'wav' : 'webm');
        fd.append(o.campo || 'audio', arquivo, nome);
      } catch (e) { return Promise.resolve(null); }
      var cab = {};
      cab[o.cabecalho || 'Authorization'] = (o.prefixo != null ? o.prefixo : 'Bearer ') + chave;
      var opts = { method: 'POST', headers: cab, body: fd };
      var controlador = (typeof AbortController === 'function') ? new AbortController() : null;
      if (controlador) opts.signal = controlador.signal;
      var prazo = Number(o.timeoutMs) > 0 ? Number(o.timeoutMs) : 20000;
      var relogio = controlador ? setTimeout(function () { controlador.abort(); }, prazo) : null;
      return Promise.resolve().then(function () { return fetcher(url, opts); })
        .then(function (res) {
          if (relogio) clearTimeout(relogio);
          if (!res || res.ok === false || Number(res.status) >= 400) return null;
          return res.json();
        })
        .then(function (j) {
          if (!j || typeof j !== 'object') return null;
          var r = (j.resultado && typeof j.resultado === 'object') ? j.resultado : j;
          var titulo = String(r.titulo || r.title || '').trim().slice(0, 200);
          var artista = String(r.artista || r.artist || '').trim().slice(0, 200);
          if (!titulo) return null;
          return { titulo: titulo, artista: artista };
        })
        .catch(function () {
          if (relogio) clearTimeout(relogio);
          return null;
        });
    }

    return { identificar: identificar, configurado: configurado };
  }

  /* Fluxo que o app executa no comando “que música é essa?”: sem provedor, responde
   * com honestidade e não abre o microfone; com provedor, captura um trecho curto e
   * consulta. A fala é devolvida para o app dizer, nunca inventada aqui. */
  function criarFluxoMusica(opcoes) {
    var o = opcoes || {};
    var provedor = o.provedor || null;
    var capturar = typeof o.capturar === 'function' ? o.capturar : null;
    var registrar = typeof o.registrar === 'function' ? o.registrar : function () {};
    var estado = 'ocioso';
    var executando = false;

    function executar() {
      if (executando) {
        return Promise.resolve({ ok: false, motivo: 'ocupado', fala: 'Já estou ouvindo para reconhecer a música.' });
      }
      if (!provedor || typeof provedor.identificar !== 'function') {
        estado = 'sem-provedor';
        registrar('voz', 'reconhecimento de música sem provedor configurado');
        return Promise.resolve({
          ok: false, motivo: 'sem-provedor',
          fala: 'Não tenho provedor de música configurado. Configure o reconhecimento de música em Ajustes para eu identificar o trecho.'
        });
      }
      if (!capturar) {
        estado = 'erro';
        return Promise.resolve({ ok: false, motivo: 'captura', fala: 'Não consigo gravar áudio neste ambiente para identificar a música.' });
      }
      executando = true;
      estado = 'ouvindo';
      return Promise.resolve()
        .then(function () { return capturar(); })
        .then(function (amostra) {
          if (!amostra) {
            estado = 'erro';
            registrar('voz', 'reconhecimento de música: captura vazia');
            return { ok: false, motivo: 'captura', fala: 'Não consegui gravar um trecho de áudio para identificar a música.' };
          }
          return Promise.resolve(provedor.identificar(amostra)).then(function (r) {
            if (!r || !r.titulo) {
              estado = 'desconhecido';
              registrar('voz', 'reconhecimento de música: trecho não reconhecido');
              return { ok: false, motivo: 'desconhecido', fala: 'Não reconheci a música.' };
            }
            var titulo = String(r.titulo).trim().slice(0, 200);
            var artista = String(r.artista || '').trim().slice(0, 200);
            if (!titulo) {
              estado = 'desconhecido';
              return { ok: false, motivo: 'desconhecido', fala: 'Não reconheci a música.' };
            }
            estado = 'identificado';
            registrar('voz', 'música reconhecida: ' + titulo + (artista ? ' — ' + artista : ''));
            return {
              ok: true, motivo: 'identificado',
              resultado: { titulo: titulo, artista: artista },
              fala: 'É ' + titulo + (artista ? ', de ' + artista : '') + '.'
            };
          });
        })
        .catch(function (e) {
          estado = 'erro';
          registrar('erro', 'reconhecimento de música: ' + ((e && e.message) || e));
          return { ok: false, motivo: 'erro', fala: 'Não consegui identificar a música agora.' };
        })
        .then(function (res) {
          executando = false;
          return res;
        });
    }

    return { executar: executar, estado: function () { return estado; } };
  }

  return {
    criarReconhecedor: criarReconhecedor,
    criarProvedorHttp: criarProvedorHttp,
    criarFluxoMusica: criarFluxoMusica
  };
});

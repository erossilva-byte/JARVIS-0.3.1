/* J.A.R.V.I.S. Nova — regras por chegada em Wi-Fi (e lembretes condicionais).
 *
 * Puro e sem rede/sem Android: define as regras, detecta a chegada comparando
 * o SSID anterior com o atual e devolve um aviso "toque para executar". Nada
 * roda sozinho e nada usa permissão de localização: o SSID conectado já chega
 * pela camada de plataforma; a execução fica com quem recebe o aviso.
 *
 * Regras:
 *  - SSID é comparado sem diferenciar caixa e sem espaços nas pontas;
 *  - só dispara na transição (SSID anterior diferente do atual); chegar de
 *    "sem rede" para o Wi-Fi da regra conta como chegada;
 *  - primeira leitura (SSID anterior desconhecido) não dispara: evita repetir
 *    o aviso a cada abertura do app;
 *  - ssidAtual vazio (sem Wi-Fi) não dispara nada;
 *  - janela de repetição (60 s por padrão) usa `ultimaEm` da regra;
 *  - `marcarExecutada` devolve lista nova, sem modificar a recebida;
 *  - o aviso nunca executa a rotina: quem executa é o toque do usuário.
 */
(function (raiz, fabrica) {
  var api = fabrica();
  if (typeof module === 'object' && module.exports) module.exports = api;
  if (raiz) raiz.RegrasWifi = api;
})(typeof window !== 'undefined' ? window : (typeof globalThis !== 'undefined' ? globalThis : null), function () {
  'use strict';

  var TIPO = 'wifi';
  var LIMITE_REGRAS = 100;
  var JANELA_PADRAO_MS = 60 * 1000;
  var ID_RE = /^[A-Za-z0-9_.:-]{1,80}$/;
  var CAMPOS = ['id', 'tipo', 'ssid', 'rotinaId', 'texto', 'ativa', 'ultimaEm', 'criadaEm'];
  var AVISO_PADRAO = 'Toque para executar';

  function erro(mensagem, codigo) {
    var e = new Error(mensagem);
    e.codigo = codigo || 'regra';
    return e;
  }

  function objetoSimples(valor) {
    return valor !== null && typeof valor === 'object' && !Array.isArray(valor) &&
      Object.prototype.toString.call(valor) === '[object Object]';
  }

  function controla(texto) {
    return /[\u0000-\u001f\u007f]/.test(texto);
  }

  function semAcento(texto) {
    var s = String(texto == null ? '' : texto).toLowerCase();
    if (s.normalize) s = s.normalize('NFD').replace(/[\u0300-\u036f]/g, '');
    return s.replace(/\s+/g, ' ').trim();
  }

  function tempoDe(valor, padrao) {
    if (valor == null || valor === '') return padrao == null ? null : padrao;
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

  function normalizarRegra(bruto, indice, vistos) {
    if (!objetoSimples(bruto)) throw erro('Regra[' + indice + '] inválida.');
    Object.keys(bruto).forEach(function (chave) {
      if (CAMPOS.indexOf(chave) < 0) throw erro('Campo desconhecido em regra[' + indice + ']: “' + chave + '”.');
    });
    var id = typeof bruto.id === 'string' ? bruto.id.trim() : '';
    if (!ID_RE.test(id)) throw erro('regra[' + indice + '].id inválido.');
    if (vistos[id]) throw erro('Regra repetida: ' + id + '.', 'repetida');
    vistos[id] = true;

    if (bruto.tipo != null && bruto.tipo !== TIPO) {
      throw erro('regra[' + indice + '].tipo inválido: use "' + TIPO + '".', 'tipo');
    }
    var ssid = typeof bruto.ssid === 'string' ? bruto.ssid.trim() : '';
    if (!ssid) throw erro('regra[' + indice + '].ssid não pode ficar vazio.');
    if (ssid.length > 64) throw erro('regra[' + indice + '].ssid passou de 64 caracteres.', 'limite');
    if (controla(ssid)) throw erro('regra[' + indice + '].ssid contém caractere de controle.');

    var rotinaId = null;
    if (bruto.rotinaId != null) {
      if (typeof bruto.rotinaId !== 'number' || !Number.isInteger(bruto.rotinaId) || bruto.rotinaId < 1) {
        throw erro('regra[' + indice + '].rotinaId inválido.');
      }
      rotinaId = bruto.rotinaId;
    }
    var texto = '';
    if (bruto.texto != null) {
      if (typeof bruto.texto !== 'string') throw erro('regra[' + indice + '].texto deve ser texto.');
      texto = bruto.texto.trim();
      if (texto.length > 300) throw erro('regra[' + indice + '].texto passou de 300 caracteres.', 'limite');
      if (controla(texto)) throw erro('regra[' + indice + '].texto contém caractere de controle.');
    }
    if (rotinaId == null && !texto) {
      throw erro('regra[' + indice + '] precisa de rotinaId ou de texto para avisar.');
    }
    var ativa = true;
    if (bruto.ativa != null) {
      if (typeof bruto.ativa !== 'boolean') throw erro('regra[' + indice + '].ativa deve ser verdadeiro ou falso.');
      ativa = bruto.ativa;
    }
    var ultimaEm = tempoDe(bruto.ultimaEm, null);
    if (bruto.ultimaEm != null && ultimaEm == null) throw erro('regra[' + indice + '].ultimaEm inválido.');
    var criadaEm = tempoDe(bruto.criadaEm, null);
    if (bruto.criadaEm != null && criadaEm == null) throw erro('regra[' + indice + '].criadaEm inválido.');
    return {
      id: id, tipo: TIPO, ssid: ssid, rotinaId: rotinaId, texto: texto,
      ativa: ativa, ultimaEm: ultimaEm, criadaEm: criadaEm
    };
  }

  /** Valida a lista de regras (ou `{ regras: [...] }`). Nunca lança. */
  function validarRegras(bruto) {
    try {
      var lista = Array.isArray(bruto) ? bruto : (objetoSimples(bruto) ? bruto.regras : null);
      if (!Array.isArray(lista)) throw erro('Regras inválidas: esperado lista.');
      if (lista.length > LIMITE_REGRAS) throw erro('Passou de ' + LIMITE_REGRAS + ' regras.', 'limite');
      var vistos = {};
      var regras = lista.map(function (item, i) { return normalizarRegra(item, i, vistos); });
      return { ok: true, codigo: '', erro: '', regras: regras };
    } catch (e) {
      return { ok: false, codigo: (e && e.codigo) || 'regra', erro: String((e && e.message) || e), regras: [] };
    }
  }

  function ssidIgual(a, b) {
    var x = String(a == null ? '' : a).trim().toLowerCase();
    var y = String(b == null ? '' : b).trim().toLowerCase();
    return x === y;
  }

  function textoDoAviso(evento) {
    if (!evento || typeof evento !== 'object') return '';
    var partes = ['Chegou em "' + String(evento.ssid || '') + '"'];
    if (evento.rotinaId != null) partes.push('toque para executar a rotina ' + evento.rotinaId);
    else partes.push('toque para ver: ' + String(evento.texto || ''));
    return partes.join(': ') + '.';
  }

  /**
   * Avalia uma mudança de Wi-Fi.
   * estado: `{ ssidAnterior, ssidAtual, agora }` (`agora` em ms, Date ou ISO).
   * Devolve `{ ok, motivo, ssid, eventos: [{ regraId, rotinaId, texto, ssid, aviso, executarAutomaticamente:false }] }`.
   */
  function avaliarChegada(regras, estado, opcoes) {
    try {
      if (!Array.isArray(regras)) throw erro('Regras inválidas.');
      var e = estado || {};
      var o = opcoes || {};
      if (e.ssidAnterior === undefined) throw erro('Informe ssidAnterior (use null quando desconhecido).');
      if (e.ssidAtual === undefined) throw erro('Informe ssidAtual (use "" quando desconectado).');
      var agora = tempoDe(e.agora, null);
      if (e.agora == null) agora = Date.now();
      if (agora == null) throw erro('agora inválido.');
      var janela = o.janelaMs == null ? JANELA_PADRAO_MS : Number(o.janelaMs);
      if (!isFinite(janela) || janela < 0) throw erro('janelaMs inválido.', 'opcoes');
      var atual = String(e.ssidAtual == null ? '' : e.ssidAtual).trim();
      if (!atual) return { ok: true, motivo: 'sem-rede', ssid: '', eventos: [] };
      if (e.ssidAnterior == null) return { ok: true, motivo: 'primeira-leitura', ssid: atual, eventos: [] };
      var anterior = String(e.ssidAnterior).trim();
      if (anterior && ssidIgual(anterior, atual)) {
        return { ok: true, motivo: 'mesma-rede', ssid: atual, eventos: [] };
      }
      var eventos = [];
      regras.forEach(function (regra) {
        if (!regra || !regra.ativa || !ssidIgual(regra.ssid, atual)) return;
        if (regra.ultimaEm != null && agora - regra.ultimaEm < janela) return;
        eventos.push({
          regraId: regra.id, rotinaId: regra.rotinaId == null ? null : regra.rotinaId,
          texto: regra.texto || '', ssid: atual, aviso: AVISO_PADRAO,
          executarAutomaticamente: false
        });
      });
      return { ok: true, motivo: 'chegada', ssid: atual, eventos: eventos };
    } catch (err) {
      return { ok: false, codigo: (err && err.codigo) || 'regra', erro: String((err && err.message) || err), motivo: '', ssid: '', eventos: [] };
    }
  }

  function clonar(regra) {
    return {
      id: regra.id, tipo: regra.tipo || TIPO, ssid: regra.ssid,
      rotinaId: regra.rotinaId == null ? null : regra.rotinaId,
      texto: regra.texto || '', ativa: regra.ativa !== false,
      ultimaEm: regra.ultimaEm == null ? null : regra.ultimaEm,
      criadaEm: regra.criadaEm == null ? null : regra.criadaEm
    };
  }

  /** Devolve lista nova com `ultimaEm` atualizado na regra indicada (sem modificar a original). */
  function marcarExecutada(regras, id, quando) {
    var alvo = String(id == null ? '' : id).trim();
    var ms = tempoDe(quando, null);
    if (quando == null) ms = Date.now();
    if (ms == null) ms = Date.now();
    return (Array.isArray(regras) ? regras : []).map(function (regra) {
      var copia = clonar(regra);
      if (copia.id === alvo) copia.ultimaEm = ms;
      return copia;
    });
  }

  return {
    TIPO: TIPO,
    LIMITE_REGRAS: LIMITE_REGRAS,
    JANELA_PADRAO_MS: JANELA_PADRAO_MS,
    AVISO_PADRAO: AVISO_PADRAO,
    ssidIgual: ssidIgual,
    validarRegras: validarRegras,
    avaliarChegada: avaliarChegada,
    marcarExecutada: marcarExecutada,
    textoDoAviso: textoDoAviso
  };
});

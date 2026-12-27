/* J.A.R.V.I.S. Nova — catálogo de skills (formato agentskills.io simplificado).
 *
 * Puro e sem rede: valida o JSON do catálogo, busca por texto, confere o
 * SHA-256 e o tamanho do Markdown baixado e prepara a instalação. Quem baixa o
 * catálogo e o Markdown é a camada de rede; aqui nada é instalado sozinho.
 *
 * Regras de segurança:
 *  - o catálogo só lista entradas com `id`, `nome`, `url` http/https sem
 *    usuário/senha, `hash` (SHA-256 de 64 hex) e `tamanho` em bytes;
 *  - o Markdown só passa como verificado quando o SHA-256 e o tamanho batem
 *    com os do catálogo; sem hash no catálogo, não há verificação;
 *  - o conteúdo é texto (sem byte NUL/controle), com até 64 KB;
 *  - a revisão devolve o resumo antes de instalar; a instalação só aceita a
 *    entrada que está no catálogo e com o conteúdo conferido;
 *  - `buscarNoCatalogo` ignora acento e caixa e ordena por relevância.
 *
 * O SHA-256 vem do `sync_pacote.js` (implementação pura), carregado de forma
 * preguiçosa para o módulo continuar UMD no Node, no Electron e no WebView.
 */
(function (raiz, fabrica) {
  var api = fabrica(raiz);
  if (typeof module === 'object' && module.exports) module.exports = api;
  if (raiz) raiz.SkillsCatalogo = api;
})(typeof window !== 'undefined' ? window : (typeof globalThis !== 'undefined' ? globalThis : null), function (raiz) {
  'use strict';

  var PROTOCOLO = 'jarvis-skills/1';
  var LIMITE_ENTRADAS = 200;
  var LIMITE_CONTEUDO_BYTES = 64 * 1024;
  var LIMITE_URL = 500;
  var LIMITE_NOME = 120;
  var LIMITE_DESCRICAO = 400;
  var LIMITE_TAGS = 10;
  var LIMITE_BUSCA = 20;
  var ID_RE = /^[A-Za-z0-9][A-Za-z0-9_.-]{0,63}$/;
  var HEX_RE = /^[0-9a-f]{64}$/;
  var URL_RE = /^https?:\/\/[^\s/@?#]+(?::\d{1,5})?(?:[\/?#][^\s]*)?$/i;
  var URL_BASE_RE = /^https?:\/\/[^\s/@]+(?::\d{1,5})?(?:[\/?#][^\s]*)?$/i;

  function erro(mensagem, codigo) {
    var e = new Error(mensagem);
    e.codigo = codigo || 'catalogo';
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

  function obterSyncPacote() {
    if (typeof module === 'object' && module.exports) {
      try { return require('./sync_pacote.js'); } catch (e) { /* segue para o global */ }
    }
    if (raiz && raiz.SyncPacote) return raiz.SyncPacote;
    if (typeof globalThis !== 'undefined' && globalThis.SyncPacote) return globalThis.SyncPacote;
    return null;
  }

  function hashDe(texto) {
    var SP = obterSyncPacote();
    if (!SP || typeof SP.sha256Hex !== 'function') return '';
    return SP.sha256Hex(texto);
  }

  function tamanhoUtf8(texto) {
    var SP = obterSyncPacote();
    if (SP && typeof SP.bytesUtf8 === 'function') return SP.bytesUtf8(texto).length;
    // Reserva: conta code points UTF-8 sem depender do módulo.
    var n = 0;
    for (var i = 0; i < texto.length; i++) {
      var c = texto.charCodeAt(i);
      if (c < 0x80) n += 1;
      else if (c < 0x800) n += 2;
      else if (c >= 0xd800 && c <= 0xdbff && i + 1 < texto.length) { n += 4; i++; }
      else n += 3;
    }
    return n;
  }

  function compararSeguro(a, b) {
    if (typeof a !== 'string' || typeof b !== 'string' || a.length !== b.length) return false;
    var diferenca = 0;
    for (var i = 0; i < a.length; i++) diferenca |= a.charCodeAt(i) ^ b.charCodeAt(i);
    return diferenca === 0;
  }

  function urlValida(url) {
    if (typeof url !== 'string') return false;
    var t = url.trim();
    if (!t || t.length > LIMITE_URL || controla(t) || /\s/.test(t)) return false;
    if (t.indexOf('@') >= 0) return false; // sem usuário/senha na URL
    return URL_RE.test(t) || URL_BASE_RE.test(t);
  }

  function normalizarEntrada(bruto, indice, vistos) {
    if (!objetoSimples(bruto)) throw erro('skills[' + indice + '] inválido.');
    var id = typeof bruto.id === 'string' ? bruto.id.trim() : '';
    if (!ID_RE.test(id)) {
      throw erro('skills[' + indice + '].id inválido: use letras, números, ponto, hífen ou sublinhado (até 64).');
    }
    if (vistos[id]) throw erro('Skill repetida no catálogo: ' + id + '.', 'repetida');
    vistos[id] = true;

    var nome = typeof bruto.nome === 'string' ? bruto.nome.trim() : '';
    if (!nome) throw erro('skills[' + indice + '].nome não pode ficar vazio.');
    if (nome.length > LIMITE_NOME) throw erro('skills[' + indice + '].nome passou de ' + LIMITE_NOME + ' caracteres.', 'limite');
    if (controla(nome)) throw erro('skills[' + indice + '].nome contém caractere de controle.');

    var descricao = '';
    if (bruto.descricao != null) {
      if (typeof bruto.descricao !== 'string') throw erro('skills[' + indice + '].descricao deve ser texto.');
      descricao = bruto.descricao.trim();
      if (descricao.length > LIMITE_DESCRICAO) throw erro('skills[' + indice + '].descricao passou de ' + LIMITE_DESCRICAO + ' caracteres.', 'limite');
      if (controla(descricao)) throw erro('skills[' + indice + '].descricao contém caractere de controle.');
    }

    if (!urlValida(bruto.url)) {
      throw erro('skills[' + indice + '].url inválida: use http/https, sem usuário ou senha.');
    }

    var hash = typeof bruto.hash === 'string' ? bruto.hash.trim().toLowerCase() : '';
    if (!HEX_RE.test(hash)) {
      throw erro('skills[' + indice + '].hash inválido: o catálogo precisa do SHA-256 (64 hex) em minúsculas.', 'hash');
    }

    var tamanho = bruto.tamanho;
    if (typeof tamanho !== 'number' || !Number.isInteger(tamanho) || tamanho < 1) {
      throw erro('skills[' + indice + '].tamanho inválido: informe os bytes do Markdown.', 'tamanho');
    }
    if (tamanho > LIMITE_CONTEUDO_BYTES) {
      throw erro('skills[' + indice + '].tamanho passou de ' + LIMITE_CONTEUDO_BYTES + ' bytes.', 'limite');
    }

    var tags = [];
    if (bruto.tags != null) {
      if (!Array.isArray(bruto.tags)) throw erro('skills[' + indice + '].tags deve ser lista.');
      if (bruto.tags.length > LIMITE_TAGS) throw erro('skills[' + indice + '].tags passou de ' + LIMITE_TAGS + ' itens.', 'limite');
      bruto.tags.forEach(function (tag) {
        if (typeof tag !== 'string') throw erro('Cada tag deve ser texto.');
        var t = tag.trim();
        if (!t) return;
        if (t.length > 30) throw erro('Tag passou de 30 caracteres.', 'limite');
        if (tags.indexOf(t) < 0) tags.push(t);
      });
    }

    return {
      id: id, nome: nome, descricao: descricao, url: bruto.url.trim(),
      hash: hash, tamanho: tamanho, tags: tags
    };
  }

  /** Valida o catálogo JSON (`{ protocolo, skills: [...] }`). Nunca lança. */
  function validarCatalogo(bruto) {
    try {
      if (!objetoSimples(bruto)) throw erro('Catálogo inválido: esperado objeto com "skills".');
      if (bruto.protocolo != null && bruto.protocolo !== PROTOCOLO) {
        throw erro('Protocolo de catálogo desconhecido: use ' + PROTOCOLO + '.', 'protocolo');
      }
      if (!Array.isArray(bruto.skills)) throw erro('Catálogo sem lista "skills".');
      if (bruto.skills.length > LIMITE_ENTRADAS) {
        throw erro('Catálogo passou de ' + LIMITE_ENTRADAS + ' skills.', 'limite');
      }
      var vistos = {};
      var entradas = bruto.skills.map(function (item, i) {
        return normalizarEntrada(item, i, vistos);
      });
      return { ok: true, codigo: '', erro: '', entradas: entradas };
    } catch (e) {
      return { ok: false, codigo: (e && e.codigo) || 'catalogo', erro: String((e && e.message) || e), entradas: [] };
    }
  }

  function pontuar(entrada, q) {
    var id = semAcento(entrada.id);
    var nome = semAcento(entrada.nome);
    var desc = semAcento(entrada.descricao);
    var tags = (entrada.tags || []).map(semAcento);
    if (id === q || nome === q) return 4;
    if (id.indexOf(q) === 0 || nome.indexOf(q) === 0) return 3;
    if (nome.indexOf(q) >= 0 || id.indexOf(q) >= 0) return 2;
    if (tags.some(function (t) { return t.indexOf(q) >= 0; })) return 2;
    if (desc.indexOf(q) >= 0) return 1;
    return 0;
  }

  /** Busca por texto no catálogo (lista de entradas já validadas). */
  function buscarNoCatalogo(entradas, consulta, opcoes) {
    var o = opcoes || {};
    var limite = Number(o.limite);
    if (!isFinite(limite) || limite < 1) limite = LIMITE_BUSCA;
    if (limite > 100) limite = 100;
    var lista = Array.isArray(entradas) ? entradas : [];
    var q = semAcento(consulta);
    if (!q) return lista.slice(0, limite);
    var achados = [];
    lista.forEach(function (entrada, indice) {
      var p = pontuar(entrada, q);
      if (p > 0) achados.push({ entrada: entrada, pontuacao: p, indice: indice });
    });
    achados.sort(function (a, b) { return b.pontuacao - a.pontuacao || a.indice - b.indice; });
    return achados.slice(0, limite).map(function (x) { return x.entrada; });
  }

  function falhaVerificacao(codigo, mensagem, hash, tamanho) {
    return {
      ok: false, codigo: codigo, erro: mensagem, verificado: false,
      hash: hash || '', tamanho: tamanho == null ? 0 : tamanho
    };
  }

  /** Confere o SHA-256 e o tamanho do Markdown contra a entrada do catálogo. */
  function verificarConteudoSkill(entrada, conteudo) {
    if (!objetoSimples(entrada)) return falhaVerificacao('entrada', 'Entrada do catálogo inválida.');
    var hashEsperado = typeof entrada.hash === 'string' ? entrada.hash.trim().toLowerCase() : '';
    if (!HEX_RE.test(hashEsperado)) {
      return falhaVerificacao('sem-hash', 'A entrada do catálogo não tem SHA-256: não dá para confirmar a integridade.');
    }
    if (typeof entrada.tamanho !== 'number' || !Number.isInteger(entrada.tamanho) || entrada.tamanho < 1) {
      return falhaVerificacao('sem-tamanho', 'A entrada do catálogo não tem tamanho em bytes.');
    }
    if (typeof conteudo !== 'string') return falhaVerificacao('conteudo', 'O conteúdo baixado não é texto.');
    if (controla(conteudo.replace(/[\n\r\t]/g, ' '))) {
      return falhaVerificacao('conteudo', 'O conteúdo baixado contém caractere de controle.');
    }
    var tamanho = tamanhoUtf8(conteudo);
    if (tamanho > LIMITE_CONTEUDO_BYTES) {
      return falhaVerificacao('limite', 'O conteúdo passou de ' + LIMITE_CONTEUDO_BYTES + ' bytes.', '', tamanho);
    }
    if (tamanho !== entrada.tamanho) {
      return falhaVerificacao('tamanho', 'O tamanho do conteúdo não confere com o catálogo.', '', tamanho);
    }
    var hash = hashDe(conteudo);
    if (!hash) return falhaVerificacao('sem-hash', 'SHA-256 indisponível neste ambiente.');
    if (!compararSeguro(hash, hashEsperado)) {
      return falhaVerificacao('hash', 'O SHA-256 do conteúdo não confere com o catálogo.', hash, tamanho);
    }
    return { ok: true, codigo: '', erro: '', verificado: true, hash: hash, tamanho: tamanho };
  }

  function falhaRevisao(codigo, mensagem, hash, tamanho) {
    return {
      ok: false, codigo: codigo, erro: mensagem, verificado: false,
      id: '', nome: '', descricao: '', url: '', hash: hash || '',
      tamanho: tamanho == null ? 0 : tamanho, gatilhos: [], conteudo: '', origem: ''
    };
  }

  /**
   * Revisão antes de instalar: confere o conteúdo e devolve o resumo.
   * `verificado` só é verdadeiro quando o SHA-256 e o tamanho batem.
   */
  function revisarHabilidade(entrada, conteudo) {
    if (!objetoSimples(entrada)) return falhaRevisao('entrada', 'Entrada do catálogo inválida.');
    var v = verificarConteudoSkill(entrada, conteudo);
    if (!v.ok) return falhaRevisao(v.codigo, v.erro, v.hash, v.tamanho);
    if (typeof conteudo !== 'string' || !conteudo.trim()) {
      return falhaRevisao('conteudo', 'O Markdown da habilidade está vazio.');
    }
    var id = String(entrada.id || '').trim();
    return {
      ok: true, codigo: '', erro: '', verificado: true,
      id: id,
      nome: String(entrada.nome || '').trim(),
      descricao: typeof entrada.descricao === 'string' ? entrada.descricao.trim() : '',
      url: String(entrada.url || '').trim(),
      hash: v.hash,
      tamanho: v.tamanho,
      gatilhos: Array.isArray(entrada.tags) ? entrada.tags.slice() : [],
      conteudo: conteudo,
      origem: 'Skills/' + id + '.md'
    };
  }

  /** Busca a entrada no catálogo e devolve a revisão; não grava nada. */
  function instalarDoCatalogo(catalogoBruto, id, conteudo) {
    var alvo = String(id == null ? '' : id).trim();
    if (!alvo) return falhaRevisao('id', 'Informe o id da skill no catálogo.');
    var catalogo;
    if (objetoSimples(catalogoBruto) && catalogoBruto.ok === true && Array.isArray(catalogoBruto.entradas)) {
      catalogo = catalogoBruto;
    } else {
      catalogo = validarCatalogo(catalogoBruto);
    }
    if (!catalogo.ok) return falhaRevisao(catalogo.codigo, catalogo.erro);
    var entrada = null;
    catalogo.entradas.forEach(function (item) { if (item.id === alvo) entrada = item; });
    if (!entrada) return falhaRevisao('nao-encontrada', 'Skill não encontrada no catálogo: ' + alvo + '.');
    return revisarHabilidade(entrada, conteudo);
  }

  /** Texto curto do cartão de revisão (o que a tela mostra antes de instalar). */
  function textoResumoRevisao(r) {
    if (!r) return 'Nada para revisar.';
    if (!r.ok) return 'Não instalada: ' + String(r.erro || 'conteúdo inválido') + '.';
    return 'Habilidade "' + r.nome + '": SHA-256 confere (' + r.tamanho + ' bytes). ' +
      'Pronta para instalar em ' + r.origem + (r.descricao ? ' — ' + r.descricao : '') + '.';
  }

  return {
    PROTOCOLO: PROTOCOLO,
    LIMITE_ENTRADAS: LIMITE_ENTRADAS,
    LIMITE_CONTEUDO_BYTES: LIMITE_CONTEUDO_BYTES,
    LIMITE_BUSCA: LIMITE_BUSCA,
    validarCatalogo: validarCatalogo,
    buscarNoCatalogo: buscarNoCatalogo,
    verificarConteudoSkill: verificarConteudoSkill,
    revisarHabilidade: revisarHabilidade,
    instalarDoCatalogo: instalarDoCatalogo,
    textoResumoRevisao: textoResumoRevisao
  };
});

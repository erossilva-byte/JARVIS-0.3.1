/* J.A.R.V.I.S. Nova — payload e assinatura de sincronização de memória/rotinas.
 *
 * Puro e sem rede: define o envelope trocado entre aparelhos pareados
 * (`jarvis-sync/1`), valida o formato, assina com HMAC-SHA256 e confere a
 * assinatura, o prazo e a origem/destino. O transporte (HTTPS, Tailscale-like,
 * pasta) e a aplicação das notas/rotinas ficam nas camadas de ambiente.
 *
 * Decisões de segurança:
 *  - assinatura sobre `jarvis-sync/1 + '\n' + JSON canônico do payload`;
 *    chaves de objeto são ordenadas, então a ordem vinda do JSON não importa;
 *  - chaves desconhecidas, tipos errados, caminho com `..`/absoluto, ids
 *    repetidos e excesso de tamanho são recusados;
 *  - o segredo do pareamento nunca vai no payload; só alimenta o HMAC;
 *  - a verificação checa primeiro a assinatura; só depois valida o conteúdo,
 *    o prazo (5 min por padrão), origem/destino esperados e repetição por id;
 *  - depende de `crypto`? Não: SHA-256 e HMAC-SHA256 são implementados aqui
 *    para rodar igual no Node, no Electron e no WebView, sem async.
 */
(function (raiz, fabrica) {
  var api = fabrica(raiz);
  if (typeof module === 'object' && module.exports) module.exports = api;
  if (raiz) raiz.SyncPacote = api;
})(typeof window !== 'undefined' ? window : (typeof globalThis !== 'undefined' ? globalThis : null), function (raiz) {
  'use strict';

  var PROTOCOLO = 'jarvis-sync/1';
  var VERSAO = 1;
  var LIMITE_BYTES = 512 * 1024;
  var LIMITE_TEXTO_NOTA = 200 * 1024;
  var MAX_MEMORIA = 500;
  var MAX_ROTINAS = 200;
  var MAX_LICOES = 200;
  var MAX_PASSOS = 60;
  var MAX_TAGS = 50;
  var MAX_EXTRAS = 30;
  var VALIDADE_PADRAO_MS = 5 * 60 * 1000;
  var TOLERANCIA_FUTURO_MS = 60 * 1000;
  var TIPOS_PASSO = ['falar', 'abrir_app', 'musica', 'mensagem', 'volume', 'sem_tela'];
  var CAMPOS_PAYLOAD = ['protocolo', 'versao', 'id', 'emitidoEm', 'origem', 'destino', 'memoria', 'rotinas', 'licoes'];
  var CAMPOS_NOTA = ['id', 'titulo', 'texto', 'tema', 'tags', 'importancia', 'criadaEm', 'atualizadaEm', 'usos', 'caminho', 'hashSincronizado', 'extras'];
  var CAMPOS_ROTINA = ['id', 'nome', 'hora', 'minuto', 'dias', 'passos', 'ativa', 'ultimaEm'];
  var CAMPOS_PASSO = ['tipo', 'texto'];
  var CAMPOS_ENVELOPE = ['protocolo', 'payload', 'assinatura'];
  var ID_RE = /^[A-Za-z0-9_.:-]{1,80}$/;
  var ID_NOTA_RE = /^[A-Za-z0-9_.:-]{1,120}$/;
  var HEX_RE = /^[0-9a-f]{64}$/;

  function erro(mensagem, codigo) {
    var e = new Error(mensagem);
    if (codigo) e.codigo = codigo;
    return e;
  }

  function falha(codigo, mensagem) {
    throw erro(mensagem, codigo || 'payload');
  }

  function objetoSimples(valor) {
    return valor !== null && typeof valor === 'object' &&
      !Array.isArray(valor) && Object.prototype.toString.call(valor) === '[object Object]';
  }

  /* ---------- UTF-8, SHA-256 e HMAC-SHA256 puros ---------- */

  function bytesUtf8(texto) {
    var s = String(texto == null ? '' : texto);
    var saida = [];
    for (var i = 0; i < s.length; i++) {
      var c = s.charCodeAt(i);
      if (c >= 0xd800 && c <= 0xdbff && i + 1 < s.length) {
        var c2 = s.charCodeAt(i + 1);
        if (c2 >= 0xdc00 && c2 <= 0xdfff) {
          c = 0x10000 + ((c - 0xd800) << 10) + (c2 - 0xdc00);
          i++;
        }
      }
      if (c < 0x80) {
        saida.push(c);
      } else if (c < 0x800) {
        saida.push(0xc0 | (c >> 6), 0x80 | (c & 0x3f));
      } else if (c < 0x10000) {
        saida.push(0xe0 | (c >> 12), 0x80 | ((c >> 6) & 0x3f), 0x80 | (c & 0x3f));
      } else {
        saida.push(0xf0 | (c >> 18), 0x80 | ((c >> 12) & 0x3f), 0x80 | ((c >> 6) & 0x3f), 0x80 | (c & 0x3f));
      }
    }
    return saida;
  }

  var K = [
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
    0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
    0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
    0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
    0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
    0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2
  ];

  function rotr(x, n) {
    return ((x >>> n) | (x << (32 - n))) >>> 0;
  }

  function sha256Bytes(bytes) {
    var dados = bytes.slice();
    var totalBits = bytes.length * 8;
    dados.push(0x80);
    while (dados.length % 64 !== 56) dados.push(0);
    var hi = Math.floor(totalBits / 0x100000000) >>> 0;
    var lo = totalBits >>> 0;
    dados.push((hi >>> 24) & 0xff, (hi >>> 16) & 0xff, (hi >>> 8) & 0xff, hi & 0xff);
    dados.push((lo >>> 24) & 0xff, (lo >>> 16) & 0xff, (lo >>> 8) & 0xff, lo & 0xff);

    var H = [0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19];
    var w = new Array(64);
    for (var off = 0; off < dados.length; off += 64) {
      var i;
      for (i = 0; i < 16; i++) {
        w[i] = ((dados[off + i * 4] << 24) | (dados[off + i * 4 + 1] << 16) |
          (dados[off + i * 4 + 2] << 8) | dados[off + i * 4 + 3]) >>> 0;
      }
      for (i = 16; i < 64; i++) {
        var s0 = (rotr(w[i - 15], 7) ^ rotr(w[i - 15], 18) ^ (w[i - 15] >>> 3)) >>> 0;
        var s1 = (rotr(w[i - 2], 17) ^ rotr(w[i - 2], 19) ^ (w[i - 2] >>> 10)) >>> 0;
        w[i] = (w[i - 16] + s0 + w[i - 7] + s1) >>> 0;
      }
      var a = H[0], b = H[1], c = H[2], d = H[3];
      var e = H[4], f = H[5], g = H[6], h = H[7];
      for (i = 0; i < 64; i++) {
        var S1 = (rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25)) >>> 0;
        var ch = ((e & f) ^ (~e & g)) >>> 0;
        var temp1 = (h + S1 + ch + K[i] + w[i]) >>> 0;
        var S0 = (rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22)) >>> 0;
        var maj = ((a & b) ^ (a & c) ^ (b & c)) >>> 0;
        var temp2 = (S0 + maj) >>> 0;
        h = g; g = f; f = e; e = (d + temp1) >>> 0;
        d = c; c = b; b = a; a = (temp1 + temp2) >>> 0;
      }
      H[0] = (H[0] + a) >>> 0; H[1] = (H[1] + b) >>> 0;
      H[2] = (H[2] + c) >>> 0; H[3] = (H[3] + d) >>> 0;
      H[4] = (H[4] + e) >>> 0; H[5] = (H[5] + f) >>> 0;
      H[6] = (H[6] + g) >>> 0; H[7] = (H[7] + h) >>> 0;
    }
    var saida = new Array(32);
    for (var j = 0; j < 8; j++) {
      saida[j * 4] = (H[j] >>> 24) & 0xff;
      saida[j * 4 + 1] = (H[j] >>> 16) & 0xff;
      saida[j * 4 + 2] = (H[j] >>> 8) & 0xff;
      saida[j * 4 + 3] = H[j] & 0xff;
    }
    return saida;
  }

  function hexDeBytes(bytes) {
    var saida = '';
    for (var i = 0; i < bytes.length; i++) {
      saida += ('0' + (bytes[i] & 0xff).toString(16)).slice(-2);
    }
    return saida;
  }

  /** SHA-256 do texto em UTF-8, hexadecimal minúsculo (usado por módulos que conferem hash). */
  function sha256Hex(mensagem) {
    return hexDeBytes(sha256Bytes(bytesUtf8(mensagem)));
  }

  /** HMAC-SHA256 em hexadecimal minúsculo (exposto para conferir contra o Node). */
  function hmacSha256Hex(segredo, mensagem) {
    if (typeof segredo !== 'string' || segredo.length === 0) {
      falha('segredo', 'Segredo vazio: use a chave do pareamento.');
    }
    var chave = bytesUtf8(segredo);
    if (chave.length > 64) chave = sha256Bytes(chave);
    while (chave.length < 64) chave.push(0);
    var ipad = new Array(64), opad = new Array(64);
    for (var i = 0; i < 64; i++) {
      ipad[i] = chave[i] ^ 0x36;
      opad[i] = chave[i] ^ 0x5c;
    }
    var interno = sha256Bytes(ipad.concat(bytesUtf8(mensagem)));
    var externo = sha256Bytes(opad.concat(interno));
    return hexDeBytes(externo);
  }

  /* ---------- JSON canônico ---------- */

  function ordenar(valor, profundidade) {
    if (profundidade > 8) falha('payload', 'Payload aninhado demais.');
    if (valor === null || typeof valor === 'string' || typeof valor === 'boolean') return valor;
    if (typeof valor === 'number') {
      if (!isFinite(valor)) falha('payload', 'Número inválido no payload.');
      return valor;
    }
    if (Array.isArray(valor)) {
      return valor.map(function (item) { return ordenar(item, profundidade + 1); });
    }
    if (objetoSimples(valor)) {
      var saida = {};
      Object.keys(valor).sort().forEach(function (chave) {
        if (valor[chave] !== undefined) saida[chave] = ordenar(valor[chave], profundidade + 1);
      });
      return saida;
    }
    falha('payload', 'Valor inválido no payload.');
  }

  /** JSON estável: mesmas chaves, mesma ordem, independente da ordem de entrada. */
  function canonizar(valor) {
    return JSON.stringify(ordenar(valor, 0));
  }

  /* ---------- Validação e normalização ---------- */

  function conferirChaves(obj, permitidas, rotulo) {
    if (!objetoSimples(obj)) falha('payload', rotulo + ' inválido.');
    Object.keys(obj).forEach(function (chave) {
      if (permitidas.indexOf(chave) < 0) {
        falha('payload', 'Campo desconhecido em ' + rotulo + ': “' + chave + '”.');
      }
    });
  }

  function textoObrigatorio(valor, campo, maximo) {
    if (typeof valor !== 'string') falha('payload', campo + ' deve ser texto.');
    var t = valor.trim();
    if (!t) falha('payload', campo + ' não pode ficar vazio.');
    if (t.length > maximo) falha('limite', campo + ' passou do tamanho máximo (' + maximo + ').');
    if (/[\u0000-\u001f\u007f]/.test(t)) falha('payload', campo + ' contém caractere de controle.');
    return t;
  }

  function textoOpcional(valor, campo, maximo) {
    if (valor == null) return '';
    if (typeof valor !== 'string') falha('payload', campo + ' deve ser texto.');
    var t = valor.trim();
    if (t.length > maximo) falha('limite', campo + ' passou do tamanho máximo (' + maximo + ').');
    if (/[\u0000-\u001f\u007f]/.test(t)) falha('payload', campo + ' contém caractere de controle.');
    return t;
  }

  function inteiro(valor, campo, minimo, maximo) {
    if (typeof valor !== 'number' || !Number.isInteger(valor) || valor < minimo || valor > maximo) {
      falha('payload', campo + ' deve ser inteiro entre ' + minimo + ' e ' + maximo + '.');
    }
    return valor;
  }

  function tempoMs(valor, campo, obrigatorio) {
    if (valor == null) {
      if (obrigatorio) falha('payload', campo + ' é obrigatório.');
      return null;
    }
    if (valor instanceof Date) {
      var msData = valor.getTime();
      if (!isFinite(msData) || msData < 0) falha('payload', campo + ' inválido.');
      return Math.round(msData);
    }
    if (typeof valor === 'number') {
      if (!isFinite(valor) || valor < 0) falha('payload', campo + ' inválido.');
      return Math.round(valor);
    }
    if (typeof valor === 'string' && valor.trim()) {
      var ms = Date.parse(valor);
      if (!isFinite(ms)) falha('payload', campo + ' inválido.');
      return ms;
    }
    falha('payload', campo + ' inválido.');
  }

  function isoDeTempo(valor, campo, obrigatorio) {
    var ms = tempoMs(valor, campo, obrigatorio);
    return ms == null ? null : new Date(ms).toISOString();
  }

  function normalizarIdNota(valor) {
    if (typeof valor !== 'string') falha('payload', 'id da nota deve ser texto.');
    var id = valor.trim();
    if (!ID_NOTA_RE.test(id)) {
      falha('payload', 'id da nota inválido: use 1 a 120 caracteres entre letras, números, ponto, dois-pontos, sublinhado ou hífen.');
    }
    return id;
  }

  function normalizarIdPayload(valor) {
    if (typeof valor !== 'string') falha('payload', 'id do pacote deve ser texto.');
    var id = valor.trim();
    if (!ID_RE.test(id)) falha('payload', 'id do pacote inválido.');
    return id;
  }

  function novoId() {
    return ('sync-' + Date.now().toString(36) + '-' +
      Math.floor(Math.random() * 0x100000000).toString(36)).slice(0, 80);
  }

  function normalizarCaminhoNota(valor) {
    if (valor == null || valor === '') return '';
    if (typeof valor !== 'string') falha('payload', 'caminho da nota deve ser texto.');
    var bruto = valor.trim().replace(/\\/g, '/');
    if (!bruto) return '';
    if (bruto.charAt(0) === '/' || /^[A-Za-z]:/.test(bruto)) {
      falha('payload', 'Caminho de nota não pode ser absoluto.');
    }
    var partes = bruto.split('/').filter(function (parte) { return parte.length > 0; });
    if (!partes.length || partes.some(function (parte) { return parte === '.' || parte === '..'; })) {
      falha('payload', 'Caminho de nota inválido.');
    }
    var relativo = partes.join('/');
    if (relativo.length > 240) falha('limite', 'Caminho de nota passou de 240 caracteres.');
    if (/[\u0000-\u001f\u007f]/.test(relativo)) falha('payload', 'Caminho de nota contém caractere de controle.');
    if (relativo.toLowerCase().slice(-3) !== '.md') falha('payload', 'Nota de memória precisa terminar em .md.');
    return relativo;
  }

  function normalizarExtras(valor) {
    if (valor == null) return {};
    if (!objetoSimples(valor)) falha('payload', 'extras da nota deve ser um objeto de textos.');
    var chaves = Object.keys(valor);
    if (chaves.length > MAX_EXTRAS) falha('limite', 'extras da nota passou de ' + MAX_EXTRAS + ' campos.');
    var saida = {};
    chaves.sort().forEach(function (chave) {
      if (!chave || chave.length > 40 || /[\u0000-\u001f\u007f:]/.test(chave)) {
        falha('payload', 'Chave de extra inválida.');
      }
      if (typeof valor[chave] !== 'string') falha('payload', 'Extra “' + chave + '” deve ser texto.');
      if (valor[chave].length > 500) falha('limite', 'Extra “' + chave + '” passou de 500 caracteres.');
      saida[chave] = valor[chave];
    });
    return saida;
  }

  function normalizarNota(nota, indice) {
    conferirChaves(nota, CAMPOS_NOTA, 'nota[' + indice + ']');
    var texto = nota.texto;
    if (typeof texto !== 'string') falha('payload', 'nota[' + indice + '].texto deve ser texto.');
    if (bytesUtf8(texto).length > LIMITE_TEXTO_NOTA) {
      falha('limite', 'nota[' + indice + '].texto passou de ' + LIMITE_TEXTO_NOTA + ' bytes.');
    }
    var tema = nota.tema == null ? 'contextos' : textoObrigatorio(nota.tema, 'nota[' + indice + '].tema', 40);
    var tags = [];
    if (nota.tags != null) {
      if (!Array.isArray(nota.tags)) falha('payload', 'nota[' + indice + '].tags deve ser lista.');
      if (nota.tags.length > MAX_TAGS) falha('limite', 'nota[' + indice + '].tags passou de ' + MAX_TAGS + ' itens.');
      nota.tags.forEach(function (tag) {
        if (typeof tag !== 'string') falha('payload', 'Cada tag deve ser texto.');
        var t = tag.trim();
        if (!t) return;
        if (t.length > 60) falha('limite', 'Tag passou de 60 caracteres.');
        if (tags.indexOf(t) < 0) tags.push(t);
      });
    }
    var importancia = nota.importancia == null ? 1 : inteiro(nota.importancia, 'nota[' + indice + '].importancia', 0, 3);
    var usos = nota.usos == null ? 0 : inteiro(nota.usos, 'nota[' + indice + '].usos', 0, 1000000);
    var caminho = normalizarCaminhoNota(nota.caminho);
    var hash = textoOpcional(nota.hashSincronizado, 'nota[' + indice + '].hashSincronizado', 64);
    if (hash && !/^[0-9a-fA-F]+$/.test(hash)) falha('payload', 'Hash de sincronização inválido.');
    return {
      id: normalizarIdNota(nota.id),
      titulo: textoObrigatorio(nota.titulo, 'nota[' + indice + '].titulo', 300),
      texto: texto,
      tema: tema,
      tags: tags,
      importancia: importancia,
      criadaEm: tempoMs(nota.criadaEm, 'nota[' + indice + '].criadaEm', false) || 0,
      atualizadaEm: tempoMs(nota.atualizadaEm, 'nota[' + indice + '].atualizadaEm', false) || 0,
      usos: usos,
      caminho: caminho,
      hashSincronizado: hash,
      extras: normalizarExtras(nota.extras)
    };
  }

  function normalizarPasso(passo, indice) {
    conferirChaves(passo, CAMPOS_PASSO, 'passo[' + indice + ']');
    var tipo = passo.tipo;
    if (typeof tipo !== 'string' || TIPOS_PASSO.indexOf(tipo) < 0) {
      falha('payload', 'passo[' + indice + '].tipo inválido. Use: ' + TIPOS_PASSO.join(', ') + '.');
    }
    return {
      tipo: tipo,
      texto: textoObrigatorio(passo.texto, 'passo[' + indice + '].texto', 1000)
    };
  }

  function normalizarRotina(rotina, indice) {
    conferirChaves(rotina, CAMPOS_ROTINA, 'rotina[' + indice + ']');
    var id = inteiro(rotina.id, 'rotina[' + indice + '].id', 1, 1000000);
    var nome = textoObrigatorio(rotina.nome, 'rotina[' + indice + '].nome', 120);
    var hora = inteiro(rotina.hora, 'rotina[' + indice + '].hora', 0, 23);
    var minuto = inteiro(rotina.minuto, 'rotina[' + indice + '].minuto', 0, 59);
    var dias = [];
    if (rotina.dias != null) {
      if (!Array.isArray(rotina.dias)) falha('payload', 'rotina[' + indice + '].dias deve ser lista.');
      if (rotina.dias.length > 7) falha('payload', 'rotina[' + indice + '].dias passou de 7 itens.');
      rotina.dias.forEach(function (dia) {
        if (typeof dia !== 'number' || !Number.isInteger(dia) || dia < 1 || dia > 7) {
          falha('payload', 'Dia da rotina deve ser inteiro de 1 (segunda) a 7 (domingo).');
        }
        if (dias.indexOf(dia) < 0) dias.push(dia);
      });
      dias.sort(function (a, b) { return a - b; });
    }
    var passos = [];
    if (rotina.passos != null) {
      if (!Array.isArray(rotina.passos)) falha('payload', 'rotina[' + indice + '].passos deve ser lista.');
      if (rotina.passos.length > MAX_PASSOS) falha('limite', 'rotina[' + indice + '].passos passou de ' + MAX_PASSOS + ' itens.');
      rotina.passos.forEach(function (passo, j) {
        passos.push(normalizarPasso(passo, indice + '.' + j));
      });
    }
    var ativa = true;
    if (rotina.ativa != null) {
      if (typeof rotina.ativa !== 'boolean') falha('payload', 'rotina[' + indice + '].ativa deve ser verdadeiro ou falso.');
      ativa = rotina.ativa;
    }
    var ultimaEm = tempoMs(rotina.ultimaEm, 'rotina[' + indice + '].ultimaEm', false);
    return {
      id: id,
      nome: nome,
      hora: hora,
      minuto: minuto,
      dias: dias,
      passos: passos,
      ativa: ativa,
      ultimaEm: ultimaEm == null ? null : ultimaEm
    };
  }

  function obterLicoesApp() {
    if (typeof module === 'object' && module.exports) {
      try { return require('./licoes_app.js'); } catch (e) { /* segue para o global */ }
    }
    if (raiz && raiz.LicoesApp) return raiz.LicoesApp;
    if (typeof globalThis !== 'undefined' && globalThis.LicoesApp) return globalThis.LicoesApp;
    return null;
  }

  /** Valida e normaliza as lições do pacote; recusa app bloqueado, segredo e repetida. */
  function normalizarLicoesPayload(valor) {
    if (valor == null || !Array.isArray(valor)) falha('payload', 'licoes deve ser lista.');
    if (valor.length > MAX_LICOES) falha('limite', 'Pacote passou de ' + MAX_LICOES + ' lições.');
    var L = obterLicoesApp();
    if (!L || typeof L.carregarLicoes !== 'function') {
      falha('payload', 'Lições indisponíveis para validar o pacote.');
    }
    var r = L.carregarLicoes(valor, { maximo: MAX_LICOES });
    if (!r.ok) falha('payload', r.erro || 'Lição inválida no pacote.');
    if (r.ignoradas > 0) {
      falha('payload', 'Lição inválida no pacote: app bloqueado, segredo ou formato incorreto.');
    }
    if (r.duplicadas > 0) falha('payload', 'Lição repetida no pacote.');
    if (r.licoes.length > MAX_LICOES) falha('limite', 'Pacote passou de ' + MAX_LICOES + ' lições.');
    return r.licoes;
  }

  function normalizarPayload(payload) {
    conferirChaves(payload, CAMPOS_PAYLOAD, 'payload');
    if (payload.protocolo !== PROTOCOLO) {
      falha('protocolo', 'Protocolo de sincronização desconhecido: use ' + PROTOCOLO + '.');
    }
    if (payload.versao !== VERSAO) {
      falha('versao', 'Versão de sincronização não suportada: use ' + VERSAO + '.');
    }
    if (!Array.isArray(payload.memoria)) falha('payload', 'memoria deve ser lista.');
    if (!Array.isArray(payload.rotinas)) falha('payload', 'rotinas deve ser lista.');
    if (payload.memoria.length > MAX_MEMORIA) falha('limite', 'Pacote passou de ' + MAX_MEMORIA + ' notas.');
    if (payload.rotinas.length > MAX_ROTINAS) falha('limite', 'Pacote passou de ' + MAX_ROTINAS + ' rotinas.');
    var memoria = payload.memoria.map(normalizarNota);
    var rotinas = payload.rotinas.map(normalizarRotina);
    var ids = {};
    memoria.forEach(function (nota) {
      if (ids[nota.id]) falha('payload', 'Nota repetida no pacote: ' + nota.id + '.');
      ids[nota.id] = true;
    });
    ids = {};
    rotinas.forEach(function (rotina) {
      if (ids[rotina.id]) falha('payload', 'Rotina repetida no pacote: ' + rotina.id + '.');
      ids[rotina.id] = true;
    });
    var saida = {
      protocolo: PROTOCOLO,
      versao: VERSAO,
      id: normalizarIdPayload(payload.id),
      emitidoEm: isoDeTempo(payload.emitidoEm, 'emitidoEm', true),
      origem: textoObrigatorio(payload.origem, 'origem', 120),
      destino: textoOpcional(payload.destino, 'destino', 120),
      memoria: memoria,
      rotinas: rotinas
    };
    if (Object.prototype.hasOwnProperty.call(payload, 'licoes')) {
      saida.licoes = normalizarLicoesPayload(payload.licoes);
    }
    if (bytesUtf8(canonizar(saida)).length > LIMITE_BYTES) {
      falha('limite', 'Pacote passou de ' + LIMITE_BYTES + ' bytes.');
    }
    return saida;
  }

  /** Monta o payload normalizado a partir dos dados soltos (id, origem, memoria, rotinas...). */
  function criarPayload(dados) {
    if (!objetoSimples(dados)) falha('payload', 'Dados do pacote inválidos.');
    conferirChaves(dados, ['id', 'emitidoEm', 'origem', 'destino', 'memoria', 'rotinas', 'licoes'], 'dados');
    var memoria = dados.memoria == null ? [] : dados.memoria;
    var rotinas = dados.rotinas == null ? [] : dados.rotinas;
    if (!Array.isArray(memoria)) falha('payload', 'memoria deve ser lista.');
    if (!Array.isArray(rotinas)) falha('payload', 'rotinas deve ser lista.');
    var montado = {
      protocolo: PROTOCOLO,
      versao: VERSAO,
      id: dados.id == null ? novoId() : normalizarIdPayload(dados.id),
      emitidoEm: dados.emitidoEm == null ? new Date().toISOString() : isoDeTempo(dados.emitidoEm, 'emitidoEm', true),
      origem: textoObrigatorio(dados.origem, 'origem', 120),
      destino: textoOpcional(dados.destino, 'destino', 120),
      memoria: memoria,
      rotinas: rotinas
    };
    if (dados.licoes != null) montado.licoes = dados.licoes;
    return normalizarPayload(montado);
  }

  /** Confere o payload sem lançar erro; devolve `{ ok, codigo, erro, payload }`. */
  function validarPayload(payload) {
    try {
      return { ok: true, codigo: '', erro: '', payload: normalizarPayload(payload) };
    } catch (e) {
      return { ok: false, codigo: e.codigo || 'payload', erro: e.message, payload: null };
    }
  }

  /* ---------- Assinatura e envelope ---------- */

  function assinarPayload(payload, segredo) {
    if (!objetoSimples(payload)) falha('payload', 'Payload inválido.');
    if (typeof segredo !== 'string' || segredo.length === 0) {
      falha('segredo', 'Segredo vazio: use a chave do pareamento.');
    }
    return hmacSha256Hex(segredo, PROTOCOLO + '\n' + canonizar(payload));
  }

  function criarPacote(dados, segredo) {
    var payload = criarPayload(dados);
    return {
      protocolo: PROTOCOLO,
      payload: payload,
      assinatura: assinarPayload(payload, segredo)
    };
  }

  function compararSeguro(a, b) {
    if (typeof a !== 'string' || typeof b !== 'string' || a.length !== b.length) return false;
    var diferenca = 0;
    for (var i = 0; i < a.length; i++) diferenca |= a.charCodeAt(i) ^ b.charCodeAt(i);
    return diferenca === 0;
  }

  /**
   * Confere o envelope: protocolo, assinatura HMAC-SHA256, formato do payload,
   * origem/destino esperados (opcionais), prazo e repetição por id.
   * Devolve `{ ok, codigo, erro, payload, resumo }` sem lançar erro.
   */
  function verificarPacote(envelope, segredo, opcoes) {
    var o = opcoes || {};
    try {
      if (typeof segredo !== 'string' || segredo.length === 0) {
        falha('segredo', 'Segredo vazio: use a chave do pareamento.');
      }
      conferirChaves(envelope, CAMPOS_ENVELOPE, 'envelope');
      if (envelope.protocolo !== PROTOCOLO) {
        falha('protocolo', 'Protocolo de sincronização desconhecido: use ' + PROTOCOLO + '.');
      }
      var assinatura = typeof envelope.assinatura === 'string' ? envelope.assinatura.trim().toLowerCase() : '';
      if (!HEX_RE.test(assinatura)) falha('assinatura', 'Assinatura ausente ou malformada.');
      if (!objetoSimples(envelope.payload)) falha('payload', 'Payload ausente.');
      var canonico;
      try {
        canonico = canonizar(envelope.payload);
      } catch (e) {
        falha(e.codigo || 'payload', e.message);
      }
      if (bytesUtf8(canonico).length > LIMITE_BYTES) falha('limite', 'Pacote passou de ' + LIMITE_BYTES + ' bytes.');
      var esperada = hmacSha256Hex(segredo, PROTOCOLO + '\n' + canonico);
      if (!compararSeguro(assinatura, esperada)) falha('assinatura', 'Assinatura não confere.');
      var payload = normalizarPayload(envelope.payload);

      if (o.origem != null && payload.origem !== String(o.origem).trim()) {
        falha('origem', 'Pacote veio de outro aparelho.');
      }
      if (o.destino != null && payload.destino !== String(o.destino).trim()) {
        falha('destino', 'Pacote destinado a outro aparelho.');
      }

      if (o.validarTempo !== false) {
        var agora = o.agora == null ? Date.now() : Number(o.agora);
        if (!isFinite(agora)) falha('opcoes', 'agora inválido.');
        var validade = o.validadeMs == null ? VALIDADE_PADRAO_MS : Number(o.validadeMs);
        var futuro = o.toleranciaFuturoMs == null ? TOLERANCIA_FUTURO_MS : Number(o.toleranciaFuturoMs);
        if (!isFinite(validade) || validade < 0) falha('opcoes', 'validadeMs inválido.');
        if (!isFinite(futuro) || futuro < 0) falha('opcoes', 'toleranciaFuturoMs inválido.');
        var quando = Date.parse(payload.emitidoEm);
        if (agora - quando > validade) falha('expirado', 'Pacote expirado.');
        if (quando - agora > futuro) falha('futuro', 'Pacote com data no futuro.');
      }

      if (typeof o.idUsado === 'function' && o.idUsado(payload.id)) {
        falha('repetido', 'Pacote já recebido.');
      }
      return {
        ok: true,
        codigo: '',
        erro: '',
        payload: payload,
        resumo: { memoria: payload.memoria.length, rotinas: payload.rotinas.length, licoes: payload.licoes ? payload.licoes.length : 0 }
      };
    } catch (e) {
      return {
        ok: false,
        codigo: e && e.codigo ? e.codigo : 'payload',
        erro: String((e && e.message) || e),
        payload: null,
        resumo: null
      };
    }
  }

  return {
    PROTOCOLO: PROTOCOLO,
    VERSAO: VERSAO,
    LIMITE_BYTES: LIMITE_BYTES,
    LIMITE_TEXTO_NOTA: LIMITE_TEXTO_NOTA,
    MAX_MEMORIA: MAX_MEMORIA,
    MAX_ROTINAS: MAX_ROTINAS,
    MAX_LICOES: MAX_LICOES,
    MAX_PASSOS: MAX_PASSOS,
    VALIDADE_PADRAO_MS: VALIDADE_PADRAO_MS,
    TOLERANCIA_FUTURO_MS: TOLERANCIA_FUTURO_MS,
    TIPOS_PASSO: TIPOS_PASSO,
    canonizar: canonizar,
    bytesUtf8: bytesUtf8,
    sha256Hex: sha256Hex,
    hmacSha256Hex: hmacSha256Hex,
    criarPayload: criarPayload,
    normalizarPayload: normalizarPayload,
    validarPayload: validarPayload,
    assinarPayload: assinarPayload,
    criarPacote: criarPacote,
    verificarPacote: verificarPacote
  };
});

/* J.A.R.V.I.S. Nova — instalação pura de skills do catálogo (PC e testes).
 *
 * Reaproveita `skills_catalogo.js` (catálogo, busca, revisão e SHA-256) e
 * `sync_pacote.js` (`sha256Hex`). Não baixa nem grava arquivo: devolve a
 * revisão conferida, a habilidade pronta para `habilidadesQueCasam`, o caminho
 * `Skills/<id>.md` com o Markdown e o registro para quem for persistir.
 */
(function (raiz, fabrica) {
  var api = fabrica(raiz);
  if (typeof module === 'object' && module.exports) module.exports = api;
  if (raiz) raiz.SkillsInstalar = api;
})(typeof window !== 'undefined' ? window : (typeof globalThis !== 'undefined' ? globalThis : null), function (raiz) {
  'use strict';

  var LIMITE_INSTRUCOES = 2400;
  var LIMITE_HABILIDADES = 24;
  var ID_RE = /^[A-Za-z0-9][A-Za-z0-9_.-]{0,63}$/;

  function obterCatalogo() {
    if (typeof module === 'object' && module.exports) {
      try { return require('./skills_catalogo.js'); } catch (e) { /* segue para o global */ }
    }
    if (raiz && raiz.SkillsCatalogo) return raiz.SkillsCatalogo;
    if (typeof globalThis !== 'undefined' && globalThis.SkillsCatalogo) return globalThis.SkillsCatalogo;
    return null;
  }

  function obterSync() {
    if (typeof module === 'object' && module.exports) {
      try { return require('./sync_pacote.js'); } catch (e) { /* segue para o global */ }
    }
    if (raiz && raiz.SyncPacote) return raiz.SyncPacote;
    if (typeof globalThis !== 'undefined' && globalThis.SyncPacote) return globalThis.SyncPacote;
    return null;
  }

  function semAcento(texto) {
    var s = String(texto == null ? '' : texto).toLowerCase();
    if (s.normalize) s = s.normalize('NFD').replace(/[\u0300-\u036f]/g, '');
    return s.replace(/\s+/g, ' ').trim();
  }

  function tituloDoCaminho(origem) {
    var partes = String(origem || '').split('/');
    var arquivo = partes[partes.length - 1] || '';
    var limpo = arquivo.replace(/\.md$/i, '').replace(/[-_]+/g, ' ').trim();
    return limpo || 'Habilidade';
  }

  function extra(extras, chaves) {
    for (var i = 0; i < chaves.length; i++) {
      var valor = extras[chaves[i]];
      if (typeof valor === 'string' && valor.trim()) return valor.trim();
    }
    return '';
  }

  /** Lê o Markdown de habilidade (mesmas regras de `lerHabilidade` do Dart). */
  function lerHabilidadeMarkdown(conteudo, origem) {
    if (typeof conteudo !== 'string' || !conteudo.trim()) return null;
    var linhas = conteudo.replace(/\r\n/g, '\n').split('\n');
    var extras = {};
    var inicioCorpo = 0;
    if (linhas.length && linhas[0].trim() === '---') {
      var fim = -1;
      for (var i = 1; i < linhas.length; i++) {
        if (linhas[i].trim() === '---') { fim = i; break; }
      }
      if (fim > 0) {
        for (var j = 1; j < fim; j++) {
          var linha = linhas[j];
          var separador = linha.indexOf(':');
          if (separador <= 0) continue;
          var chave = linha.slice(0, separador).trim();
          var valor = linha.slice(separador + 1).trim();
          if (valor.charAt(0) === '[' && valor.charAt(valor.length - 1) === ']') {
            valor = valor.slice(1, -1);
          }
          if (chave) extras[chave] = valor;
        }
        inicioCorpo = fim + 1;
      }
    }
    var corpo = linhas.slice(inicioCorpo).join('\n');
    var instrucoes = corpo.trim();
    if (!instrucoes) return null;
    var titulo = extra(extras, ['titulo', 'title', 'nome']);
    if (!titulo) {
      var linhasCorpo = corpo.split('\n');
      for (var k = 0; k < linhasCorpo.length; k++) {
        var t = linhasCorpo[k].trim();
        if (t.indexOf('# ') === 0) { titulo = t.slice(2).trim(); break; }
      }
    }
    if (!titulo) titulo = tituloDoCaminho(origem);
    var nome = extra(extras, ['nome', 'titulo', 'title', 'name']) || titulo;
    if (!nome.trim()) return null;
    var descricao = extra(extras, ['descricao', 'description', 'resumo']);
    var gatilhos = [];
    var bruto = extra(extras, ['gatilhos', 'triggers', 'quando', 'para']);
    if (bruto) {
      bruto.split(/[,;\n]/).forEach(function (item) {
        var g = item.replace(/^[-*+]\s*/, '').trim();
        if (!g) return;
        if (g.length > 60) g = g.slice(0, 60);
        if (gatilhos.length < 12) gatilhos.push(g);
      });
    }
    if (instrucoes.length > LIMITE_INSTRUCOES) {
      instrucoes = instrucoes.slice(0, LIMITE_INSTRUCOES).replace(/\s+$/, '') + '…';
    }
    return {
      nome: nome.trim(),
      descricao: descricao,
      gatilhos: gatilhos,
      instrucoes: instrucoes,
      origem: String(origem == null ? '' : origem)
    };
  }

  /** Caminho seguro da skill no cofre: `Skills/<id>.md`, ou null. */
  function caminhoArquivoSkill(id) {
    var alvo = String(id == null ? '' : id).trim();
    if (!ID_RE.test(alvo)) return null;
    return 'Skills/' + alvo + '.md';
  }

  /** Põe a habilidade nova na frente, sem duplicar por nome ou origem. */
  function mesclarHabilidade(atuais, nova) {
    var lista = Array.isArray(atuais) ? atuais : [];
    if (!nova || typeof nova !== 'object' || typeof nova.nome !== 'string' || !nova.nome.trim()) {
      return lista.slice();
    }
    var nome = semAcento(nova.nome);
    var origem = String(nova.origem == null ? '' : nova.origem).trim().replace(/\\/g, '/').toLowerCase();
    var filtradas = [];
    for (var i = 0; i < lista.length; i++) {
      var h = lista[i];
      if (!h || typeof h !== 'object') continue;
      var mesmoNome = typeof h.nome === 'string' && semAcento(h.nome) === nome;
      var mesmaOrigem = origem !== '' && typeof h.origem === 'string' &&
        h.origem.trim().replace(/\\/g, '/').toLowerCase() === origem;
      if (mesmoNome || mesmaOrigem) continue;
      filtradas.push(h);
    }
    return [nova].concat(filtradas).slice(0, LIMITE_HABILIDADES);
  }

  /** Habilidades que casam com a pergunta (mesma regra de `habilidadesQueCasam`). */
  function habilidadesQueCasam(habilidades, pergunta, limite) {
    var lim = limite == null ? 2 : Number(limite);
    if (!isFinite(lim) || lim < 1) lim = 2;
    lim = Math.floor(lim);
    var texto = semAcento(pergunta);
    if (!texto || !Array.isArray(habilidades) || !habilidades.length) return [];
    var achadas = [];
    for (var i = 0; i < habilidades.length; i++) {
      var h = habilidades[i];
      if (!h || typeof h !== 'object' || typeof h.nome !== 'string') continue;
      var porGatilho = Array.isArray(h.gatilhos) && h.gatilhos.some(function (g) {
        var alvo = semAcento(g);
        return alvo.length >= 3 && texto.indexOf(alvo) >= 0;
      });
      var porNome = h.nome.split(/[^0-9A-Za-zÀ-ÿ]+/).map(semAcento).filter(function (p) {
        return p.length >= 4;
      }).some(function (p) { return texto.indexOf(p) >= 0; });
      if (porGatilho || porNome) achadas.push(h);
      if (achadas.length >= lim) break;
    }
    return achadas;
  }

  function falha(codigo, erro, revisao) {
    return {
      ok: false, codigo: codigo, erro: erro, revisao: revisao || null,
      habilidade: null, arquivo: null, registro: null
    };
  }

  /**
   * Confere catálogo e conteúdo, e devolve a habilidade, o arquivo a gravar em
   * `Skills/<id>.md` e o registro. Não baixa, não grava.
   */
  function instalarHabilidadeDoCatalogo(catalogoBruto, id, conteudo, opcoes) {
    var C = obterCatalogo();
    if (!C || typeof C.instalarDoCatalogo !== 'function') {
      return falha('catalogo', 'Catálogo de skills indisponível.');
    }
    var revisao;
    try { revisao = C.instalarDoCatalogo(catalogoBruto, id, conteudo); }
    catch (e) { return falha('catalogo', String((e && e.message) || e)); }
    if (!revisao || revisao.ok !== true) {
      return falha((revisao && revisao.codigo) || 'catalogo',
        (revisao && revisao.erro) || 'Habilidade não passou na revisão.', revisao);
    }
    if (revisao.verificado !== true) {
      return falha('nao-verificada',
        'A habilidade não passou pela conferência de SHA-256 e tamanho.', revisao);
    }
    var caminho = caminhoArquivoSkill(revisao.id);
    if (!caminho) return falha('id', 'Id da skill inválido para o caminho em Skills/.', revisao);
    var habilidade = lerHabilidadeMarkdown(conteudo, caminho);
    if (!habilidade) {
      return falha('conteudo',
        'O Markdown não tem um passo a passo válido para virar habilidade.', revisao);
    }
    var S = obterSync();
    if (!S || typeof S.sha256Hex !== 'function') {
      return falha('hash', 'SHA-256 indisponível neste ambiente.', revisao);
    }
    var hash = S.sha256Hex(conteudo);
    if (revisao.hash && String(revisao.hash).toLowerCase() !== hash) {
      return falha('hash', 'O SHA-256 recalculado não confere com a revisão.', revisao);
    }
    var registro = {
      id: revisao.id, nome: habilidade.nome,
      descricao: habilidade.descricao || revisao.descricao || '',
      hash: hash, tamanho: revisao.tamanho, origem: caminho, verificado: true
    };
    var o = opcoes || {};
    if (Array.isArray(o.atuais)) {
      registro.habilidades = mesclarHabilidade(o.atuais, habilidade);
    }
    return {
      ok: true, codigo: '', erro: '', revisao: revisao,
      habilidade: habilidade,
      arquivo: { caminho: caminho, conteudo: conteudo },
      registro: registro
    };
  }

  return {
    LIMITE_INSTRUCOES: LIMITE_INSTRUCOES,
    LIMITE_HABILIDADES: LIMITE_HABILIDADES,
    caminhoArquivoSkill: caminhoArquivoSkill,
    lerHabilidadeMarkdown: lerHabilidadeMarkdown,
    mesclarHabilidade: mesclarHabilidade,
    habilidadesQueCasam: habilidadesQueCasam,
    instalarHabilidadeDoCatalogo: instalarHabilidadeDoCatalogo
  };
});

/* J.A.R.V.I.S. Nova — catálogo de vozes neurais multi-provedor (puro).

   Lista de vozes neurais de vários provedores (OpenJarvis, OpenUltron, Fish
   Audio, sherpa-onnx, voz do aparelho, etc.) com validação, busca, filtro,
   ordenação, mescla, revisão de integridade e serialização. Não baixa nem
   instala nada: só decide e valida. Sem DOM, rede ou aparelho.
*/
(function (raiz, fabrica) {
  const api = fabrica();
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  if (raiz) raiz.CatalogoVozesNeurais = api;
})(typeof window !== 'undefined' ? window : null, function () {
  'use strict';

  const PROVEDORES_CONHECIDOS = [
    'openjarvis', 'openultron', 'fish', 'sherpa', 'edge', 'aparelho', 'manual'
  ];
  const MAX_VOZES = 200;
  const MAX_NOME = 80;
  const MAX_ID = 64;
  const SEXOS_VALIDOS = ['feminino', 'masculino', 'neutro', ''];

  function _str(v) {
    if (v == null) return '';
    return String(v).trim();
  }

  function _num(v) {
    const n = Number(v);
    return Number.isFinite(n) ? n : 0;
  }

  function _semAcento(s) {
    return String(s || '')
      .normalize('NFD')
      .replace(/[\u0300-\u036f]/g, '');
  }

  function _minusculo(s) {
    return _semAcento(s).toLowerCase();
  }

  function _lista(catalogo) {
    if (Array.isArray(catalogo)) return catalogo;
    if (catalogo && Array.isArray(catalogo.vozes)) return catalogo.vozes;
    return [];
  }

  function validarVoz(voz) {
    const v = voz || {};
    const erros = [];
    const id = _str(v.id);
    if (!id) erros.push('id vazio');
    else if (id.length > MAX_ID) erros.push('id longo');
    const nome = _str(v.nome || v.name);
    if (!nome) erros.push('nome vazio');
    else if (nome.length > MAX_NOME) erros.push('nome longo');
    const provedor = _str(v.provedor || v.provider).toLowerCase();
    if (!provedor) erros.push('provedor vazio');
    const regiao = _str(v.regiao || v.locale || v.idioma || v.region);
    const sexoRaw = _str(v.sexo || v.sex || v.gender).toLowerCase();
    let sexo = '';
    if (sexoRaw) {
      if (SEXOS_VALIDOS.indexOf(sexoRaw) === -1) erros.push('sexo inválido');
      else sexo = sexoRaw;
    }
    const qualidade = _num(v.qualidade || v.quality);
    if (qualidade < 0 || qualidade > 5) erros.push('qualidade fora de 0 a 5');
    const url = _str(v.url || v.downloadUrl || v.link);
    if (url) {
      try {
        const u = new URL(url);
        if (u.protocol !== 'http:' && u.protocol !== 'https:') erros.push('protocolo inválido');
        if (u.username || u.password) erros.push('credenciais na url');
      } catch (e) {
        erros.push('url inválida');
      }
    }
    const hash = _str(v.hash || v.sha256).toLowerCase();
    if (hash && !/^[0-9a-f]{64}$/.test(hash)) erros.push('hash inválido');
    const tamanho = _num(v.tamanho || v.size);
    if (tamanho < 0) erros.push('tamanho negativo');
    const instalada = v.instalada === true || v.installed === true;
    const verificado = v.verificado === true || v.verified === true;
    const origem = _str(v.origem || v.origin) || 'catalogo';
    const vozNorm = {
      id: id,
      nome: nome,
      provedor: provedor,
      regiao: regiao,
      sexo: sexo,
      qualidade: Math.round(qualidade),
      url: url,
      hash: hash,
      tamanho: tamanho,
      instalada: instalada,
      verificado: verificado,
      origem: origem
    };
    return { ok: erros.length === 0, erros: erros, voz: vozNorm };
  }

  function validarCatalogo(catalogo) {
    const lista = _lista(catalogo);
    const vozes = [];
    const erros = [];
    const vistos = new Set();
    for (let i = 0; i < lista.length; i++) {
      const v = lista[i];
      const r = validarVoz(v);
      if (!r.ok) {
        erros.push('voz ' + (v && (v.id || v.nome) ? (v.id || v.nome) : i) + ': ' + r.erros.join(', '));
        continue;
      }
      if (vistos.has(r.voz.id)) {
        erros.push('id duplicado: ' + r.voz.id);
        continue;
      }
      vistos.add(r.voz.id);
      vozes.push(r.voz);
    }
    if (vozes.length > MAX_VOZES) {
      erros.push('acima do teto de ' + MAX_VOZES);
    }
    return { ok: erros.length === 0, erros: erros, vozes: vozes.slice(0, MAX_VOZES) };
  }

  function buscar(catalogo, texto) {
    const vozes = _lista(catalogo).slice();
    const q = _minusculo(texto);
    if (!q) return vozes;
    return vozes.filter(function (v) {
      return _minusculo([v.id, v.nome, v.provedor, v.regiao, v.sexo].join(' ')).indexOf(q) >= 0;
    });
  }

  function filtrar(catalogo, opts) {
    opts = opts || {};
    const vozes = _lista(catalogo);
    return vozes.filter(function (v) {
      if (opts.provedor && v.provedor !== String(opts.provedor).toLowerCase().trim()) return false;
      if (opts.idioma) {
        const idioma = _minusculo(opts.idioma).split('-')[0];
        const vidioma = _minusculo(v.regiao).split('-')[0];
        if (vidioma && vidioma !== idioma) return false;
      }
      if (opts.sexo && v.sexo !== String(opts.sexo).toLowerCase().trim()) return false;
      if (opts.instaladas === true && !v.instalada) return false;
      if (opts.instaladas === false && v.instalada) return false;
      if (typeof opts.qualidadeMinima === 'number' && v.qualidade < opts.qualidadeMinima) return false;
      if (opts.verificadas === true && !v.verificado) return false;
      return true;
    });
  }

  function ordenar(catalogo, criterio) {
    const vozes = _lista(catalogo).slice();
    const c = String(criterio || 'qualidade').toLowerCase();
    vozes.sort(function (a, b) {
      if (c === 'nome') return a.nome.localeCompare(b.nome);
      if (c === 'provedor') return a.provedor.localeCompare(b.provedor);
      if (c === 'regiao') return a.regiao.localeCompare(b.regiao);
      if (b.qualidade !== a.qualidade) return b.qualidade - a.qualidade;
      if (b.instalada !== a.instalada) return b.instalada ? 1 : -1;
      return a.id.localeCompare(b.id);
    });
    return vozes;
  }

  function mesclarCatalogos(a, b, opts) {
    opts = opts || {};
    const limite = (typeof opts.teto === 'number' && opts.teto > 0) ? opts.teto : MAX_VOZES;
    const mapa = new Map();
    const ordem = [];
    const todos = _lista(a).concat(_lista(b));
    for (let i = 0; i < todos.length; i++) {
      const r = validarVoz(todos[i]);
      if (!r.ok) continue;
      const voz = r.voz;
      if (!mapa.has(voz.id)) {
        mapa.set(voz.id, voz);
        ordem.push(voz.id);
      } else {
        const atual = mapa.get(voz.id);
        const substituir =
          voz.qualidade > atual.qualidade ||
          (voz.qualidade === atual.qualidade && voz.instalada && !atual.instalada) ||
          (voz.qualidade === atual.qualidade && voz.instalada === atual.instalada && voz.verificado && !atual.verificado);
        if (substituir) mapa.set(voz.id, voz);
      }
    }
    const saida = ordem.map(function (id) { return mapa.get(id); }).filter(Boolean);
    return saida.slice(0, limite);
  }

  function revisarVoz(voz, opts) {
    opts = opts || {};
    const r = validarVoz(voz);
    if (!r.ok) return { ok: false, verificado: false, motivos: r.erros };
    const v = r.voz;
    const motivos = [];
    let verificado = false;
    const hashCalculado = _str(opts.hashCalculado).toLowerCase();
    const tamanhoCalculado = (typeof opts.tamanhoCalculado === 'number') ? opts.tamanhoCalculado : null;
    if (!v.hash) {
      motivos.push('sem hash no catálogo: não há como verificar');
    } else if (!hashCalculado) {
      motivos.push('hash calculado não informado');
    } else if (hashCalculado !== v.hash) {
      motivos.push('hash diferente do catálogo');
    } else if (v.tamanho > 0 && tamanhoCalculado != null && tamanhoCalculado !== v.tamanho) {
      motivos.push('tamanho diferente do catálogo');
    } else {
      verificado = true;
      motivos.push('hash e tamanho conferem');
    }
    return { ok: true, verificado: verificado, motivos: motivos };
  }

  function serializar(catalogo) {
    const vozes = _lista(catalogo);
    return JSON.stringify({ versao: 1, vozes: vozes });
  }

  function carregar(texto) {
    let obj = null;
    try {
      obj = (typeof texto === 'string') ? JSON.parse(texto) : texto;
    } catch (e) {
      obj = null;
    }
    if (!obj) return [];
    const lista = Array.isArray(obj) ? obj : (Array.isArray(obj.vozes) ? obj.vozes : []);
    return validarCatalogo(lista).vozes;
  }

  function provedores(catalogo) {
    const set = new Set();
    for (const v of _lista(catalogo)) set.add(v.provedor);
    return Array.from(set).sort();
  }

  function vozesPorProvedor(catalogo, provedor) {
    const p = String(provedor || '').toLowerCase().trim();
    return _lista(catalogo).filter(function (v) { return v.provedor === p; });
  }

  function contar(catalogo) {
    const vozes = _lista(catalogo);
    const porProvedor = {};
    for (let i = 0; i < vozes.length; i++) {
      const v = vozes[i];
      porProvedor[v.provedor] = (porProvedor[v.provedor] || 0) + 1;
    }
    return {
      total: vozes.length,
      instaladas: vozes.filter(function (v) { return v.instalada; }).length,
      verificadas: vozes.filter(function (v) { return v.verificado; }).length,
      porProvedor: porProvedor
    };
  }

  return {
    PROVEDORES_CONHECIDOS: PROVEDORES_CONHECIDOS,
    MAX_VOZES: MAX_VOZES,
    MAX_NOME: MAX_NOME,
    MAX_ID: MAX_ID,
    SEXOS_VALIDOS: SEXOS_VALIDOS,
    validarVoz: validarVoz,
    validarCatalogo: validarCatalogo,
    buscar: buscar,
    filtrar: filtrar,
    ordenar: ordenar,
    mesclarCatalogos: mesclarCatalogos,
    revisarVoz: revisarVoz,
    serializar: serializar,
    carregar: carregar,
    provedores: provedores,
    vozesPorProvedor: vozesPorProvedor,
    contar: contar
  };
});
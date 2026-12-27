/* J.A.R.V.I.S. Nova - Base de conhecimento de programacao (puro, UMD). */
(function (raiz, fabrica) {
  var api = fabrica();
  if (typeof module === 'object' && module.exports) module.exports = api;
  if (raiz) raiz.ProgramacaoBase = api;
})(typeof window !== 'undefined' ? window : null, function () {
  'use strict';

  var CONCEITOS = [
    { id: 'variavel', termo: 'variavel', resumo: 'Nome que guarda um valor na memoria.', detalhe: 'Em JavaScript use let/const; em Python apenas atribua. Evite var global.', tags: ['basico', 'memoria'] },
    { id: 'funcao', termo: 'funcao', resumo: 'Bloco reutilizavel de codigo.', detalhe: 'Recebe parametros, retorna valor. Funcoes puras facilitam teste.', tags: ['basico', 'reuso'] },
    { id: 'loop', termo: 'laco (loop)', resumo: 'Repete um bloco enquanto a condicao for verdadeira.', detalhe: 'for, while, do-while. Cuidado com loop infinito.', tags: ['controle', 'repeticao'] },
    { id: 'condicional', termo: 'condicional', resumo: 'Executa codigo conforme uma condicao.', detalhe: 'if/else, switch, operador ternario.', tags: ['controle'] },
    { id: 'array', termo: 'array / lista', resumo: 'Colecao ordenada de valores.', detalhe: 'Acesso por indice; metodos map/filter/reduce (JS) ou list comprehensions (Python).', tags: ['estrutura', 'colecao'] },
    { id: 'objeto', termo: 'objeto / dicionario', resumo: 'Colecao de pares chave-valor.', detalhe: 'Objeto em JS, dict em Python. Util para modelar entidades.', tags: ['estrutura', 'colecao'] },
    { id: 'classe', termo: 'classe / POO', resumo: 'Molde para criar objetos com estado e comportamento.', detalhe: 'Encapsulamento, heranca, polimorfismo. Prefira composicao a heranca profunda.', tags: ['poo', 'design'] },
    { id: 'async', termo: 'assincrono', resumo: 'Codigo que nao bloqueia a execucao.', detalhe: 'Promises/async-await (JS), asyncio (Python). Trate erros com try/catch.', tags: ['concorrencia'] },
    { id: 'api', termo: 'API', resumo: 'Interface para comunicacao entre sistemas.', detalhe: 'REST, GraphQL. Use verbos HTTP e codigos de status corretos.', tags: ['rede', 'integracao'] },
    { id: 'teste', termo: 'teste automatizado', resumo: 'Codigo que verifica outro codigo.', detalhe: 'Unitario, integracao, ponta a ponta. Teste o comportamento, nao a implementacao.', tags: ['qualidade'] },
    { id: 'git', termo: 'Git / versionamento', resumo: 'Controle de versoes do codigo.', detalhe: 'Commit pequeno e descritivo; branch por funcionalidade.', tags: ['ferramenta'] },
    { id: 'padrao', termo: 'padrao de projeto', resumo: 'Solucao reutilizavel para problema recorrente.', detalhe: 'Singleton, Factory, Observer, Strategy. Use quando o problema pedir, nao por habito.', tags: ['design'] },
  ];

  function normalizar(t) {
    return String(t == null ? '' : t).normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase().trim();
  }

  function buscar(termo) {
    var t = normalizar(termo);
    if (!t) return { ok: false, erro: 'Informe o conceito a buscar.' };
    var achados = CONCEITOS.filter(function (c) {
      return normalizar(c.termo).indexOf(t) >= 0 || normalizar(c.id).indexOf(t) >= 0 ||
        (c.tags || []).some(function (tag) { return normalizar(tag).indexOf(t) >= 0; }) ||
        normalizar(c.resumo).indexOf(t) >= 0;
    });
    if (!achados.length) return { ok: false, erro: 'Conceito nao encontrado na base. Tente: ' + CONCEITOS.map(function (c) { return c.termo; }).join(', ') + '.' };
    return { ok: true, termo: termo, resultados: achados, total: achados.length };
  }

  function explicar(termo) {
    var r = buscar(termo);
    if (!r.ok) return r;
    var c = r.resultados[0];
    return {
      ok: true,
      id: c.id,
      termo: c.termo,
      resumo: c.resumo,
      detalhe: c.detalhe,
      tags: c.tags,
      promptSugerido: 'Explique o conceito de programacao "' + c.termo + '" de forma didatica, com exemplo pratico em JavaScript e Python.',
    };
  }

  function listar() {
    return CONCEITOS.map(function (c) { return { id: c.id, termo: c.termo, resumo: c.resumo }; });
  }

  function porTag(tag) {
    var t = normalizar(tag);
    return CONCEITOS.filter(function (c) { return (c.tags || []).some(function (g) { return normalizar(g) === t; }); });
  }

  return {
    CONCEITOS: CONCEITOS,
    buscar: buscar,
    explicar: explicar,
    listar: listar,
    porTag: porTag,
  };
});

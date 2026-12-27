/* J.A.R.V.I.S. Nova — Modo de estudo (puro, UMD).
 *
 * Área de estudo: explica conceitos, resume texto, gera flashcards e quiz,
 * cria plano de estudo personalizado e acompanha o progresso no aparelho.
 * Não toca em DOM, rede ou IA: a voz e a tela chamam estas funções e montam
 * o prompt para o provedor quando precisarem de explicação longa.
 *
 * Integrado (por injeção) com:
 *  - memoria.js: guardar o que foi estudado (nota no tema 'estudos');
 *  - aprendizado.js: estilo de aprendizado (contexto());
 *  - plano.js / agentes.js: executar o plano de estudo gerado aqui.
 */
(function (raiz, fabrica) {
  var api = fabrica();
  if (typeof module === 'object' && module.exports) module.exports = api;
  if (raiz) raiz.EstudoJarvis = api;
})(typeof window !== 'undefined' ? window : null, function () {
  'use strict';

  function norm(t) {
    return String(t == null ? '' : t).normalize('NFD').replace(/[\u0300-\u036f]/g, '')
      .toLowerCase().replace(/[^a-z0-9? ]+/g, ' ').replace(/\s+/g, ' ').trim();
  }

  function limpar(t, max) {
    return String(t == null ? '' : t).replace(/\s+/g, ' ').trim().slice(0, max || 4000);
  }

  function dividirSentencas(texto) {
    var t = String(texto == null ? '' : texto).trim();
    if (!t) return [];
    return t.split(/(?<=[.!?;])\s+|\n+/).map(function (s) { return s.trim(); }).filter(Boolean);
  }

  function palavrasChave(texto) {
    var vazias = { de:1, da:1, do:1, das:1, dos:1, e:1, ou:1, a:1, o:1, as:1, os:1, um:1, uma:1,
      para:1, por:1, com:1, que:1, em:1, no:1, na:1, nos:1, nas:1, se:1, ao:1, aos:1, sobre:1,
      como:1, qual:1, quais:1, quando:1, onde:1, porque:1, meu:1, minha:1, meus:1, minhas:1 };
    return norm(texto).split(' ').filter(function (w) { return w.length > 3 && !vazias[w]; })
      .slice(0, 12);
  }

  // ---------- Classificação do pedido de estudo ----------
  var TIPOS_ESTUDO = ['explicar', 'resumir', 'flashcards', 'quiz', 'plano', 'duvida', 'progresso'];
  var RX_ESTUDO = [
    { tipo: 'explicar', rx: /\b(explica|explicar|explicacao|explicação|o que e|o que é|como funciona|me ensina|ensina|defina|definir|conceito)s?\b/ },
    { tipo: 'resumir', rx: /\b(resuma|resumir|resumo|sintetize|sintetizar|condense)s?\b/ },
    { tipo: 'flashcards', rx: /\b(flashcard|flash card|flashcards|cartao|cartão|cartoes|cartões|frente e verso)s?\b/ },
    { tipo: 'quiz', rx: /\b(quiz|questionario|questionário|perguntas?|teste|prova|avaliacao|avaliação)s?\b/ },
    { tipo: 'plano', rx: /\b(plano de estudo|cronograma|roteiro de estudo|estudar em|dias de estudo|plano)s?\b/ },
    { tipo: 'progresso', rx: /\b(progresso|acompanhamento|como estou|meu desempenho|estatistica|estatística)s?\b/ },
    { tipo: 'duvida', rx: /\b(duvida|dúvida|duvidas|dúvidas|nao entendi|não entendi|tenho duvida|explica melhor)s?\b/ },
  ];

  function classificarPedidoEstudo(texto) {
    var n = norm(texto);
    if (!n) return { tipo: 'explicar', confianca: 0, motivo: 'texto vazio', scores: {} };
    var scores = {};
    TIPOS_ESTUDO.forEach(function (t) { scores[t] = 0; });
    RX_ESTUDO.forEach(function (re) {
      if (re.rx.test(n)) scores[re.tipo] = (scores[re.tipo] || 0) + 2;
    });
    // Termos de estudo em geral aumentam confiança.
    if (/\b(estud|estudo|aprender|aprendizado|revisar|revisao|revisão)\b/.test(n)) {
      // reforça o tipo detectado; se nenhum, explicar.
      var tem = TIPOS_ESTUDO.some(function (t) { return scores[t] > 0; });
      if (!tem) scores.explicar = (scores.explicar || 0) + 1;
    }
    // Escolhe o maior.
    var max = 0, tipo = 'explicar';
    TIPOS_ESTUDO.forEach(function (t) {
      if (scores[t] > max) { max = scores[t]; tipo = t; }
    });
    if (max === 0) { tipo = 'explicar'; }
    var total = TIPOS_ESTUDO.reduce(function (a, t) { return a + scores[t]; }, 0) || 1;
    var confianca = Math.min(1, max / Math.max(1, total));
    if (max === 0) confianca = 0.4;
    return { tipo: tipo, confianca: Math.round(confianca * 100) / 100, motivo: 'padrão de estudo', scores: scores };
  }

  // ---------- Resumo ----------
  function resumir(texto, opcoes) {
    var o = opcoes || {};
    var maxSentencas = Math.max(1, Math.min(10, Number(o.maxSentencas) || 3));
    var sentencas = dividirSentencas(texto);
    if (!sentencas.length) return { ok: false, erro: 'Texto vazio.', resumo: '', pontos: [] };
    // Pontos-chave: frases com palavras-chave mais frequentes.
    var freq = {};
    sentencas.forEach(function (s) {
      palavrasChave(s).forEach(function (w) { freq[w] = (freq[w] || 0) + 1; });
    });
    var pontuadas = sentencas.map(function (s) {
      var sc = palavrasChave(s).reduce(function (a, w) { return a + (freq[w] || 0); }, 0);
      return { s: s, sc: sc };
    });
    pontuadas.sort(function (a, b) { return b.sc - a.sc; });
    var escolhidas = pontuadas.slice(0, maxSentencas).map(function (x) { return x.s; });
    // Mantém ordem original.
    var conjunto = new Set(escolhidas);
    var ordenadas = sentencas.filter(function (s) { return conjunto.has(s); });
    var resumo = ordenadas.join(' ');
    if (resumo.length > (o.maxChars || 1200)) resumo = resumo.slice(0, o.maxChars || 1200).trim() + '…';
    return { ok: true, resumo: resumo, pontos: ordenadas, totalSentencas: sentencas.length };
  }

  // ---------- Flashcards ----------
  function gerarFlashcards(texto, opcoes) {
    var o = opcoes || {};
    var max = Math.max(1, Math.min(30, Number(o.max) || 8));
    var sentencas = dividirSentencas(texto);
    var cartoes = [];
    sentencas.forEach(function (s) {
      if (cartoes.length >= max) return;
      var kw = palavrasChave(s);
      if (kw.length < 1) return;
      // Frente: pergunta sobre o conceito principal; Verso: a sentença.
      var frente = 'O que é / explique: ' + kw.slice(0, 3).join(', ') + '?';
      cartoes.push({ frente: frente, verso: limpar(s, 400), tags: kw.slice(0, 4) });
    });
    // Se não gerou nenhum, cria um cartão genérico.
    if (!cartoes.length && texto && String(texto).trim()) {
      cartoes.push({ frente: 'Resuma o texto estudado.', verso: limpar(texto, 400), tags: palavrasChave(texto).slice(0, 4) });
    }
    return { ok: true, cartoes: cartoes.slice(0, max), total: cartoes.length };
  }

  // ---------- Quiz ----------
  function gerarQuiz(texto, opcoes) {
    var o = opcoes || {};
    var max = Math.max(1, Math.min(20, Number(o.max) || 5));
    var sentencas = dividirSentencas(texto);
    var perguntas = [];
    sentencas.forEach(function (s) {
      if (perguntas.length >= max) return;
      var kw = palavrasChave(s);
      if (kw.length < 2) return;
      var correta = kw[0];
      // Distratores: outras palavras-chave do texto.
      var todas = [];
      sentencas.forEach(function (x) { todas = todas.concat(palavrasChave(x)); });
      var distratores = todas.filter(function (w) { return w !== correta; })
        .filter(function (w, i, a) { return a.indexOf(w) === i; }).slice(0, 3);
      while (distratores.length < 3) distratores.push('nenhum');
      var opcoesQ = [correta].concat(distratores).sort(function () { return Math.random() - 0.5; });
      perguntas.push({
        pergunta: 'Qual termo está mais relacionado a: "' + limpar(s, 120) + '"?',
        opcoes: opcoesQ,
        resposta: correta,
      });
    });
    if (!perguntas.length && texto && String(texto).trim()) {
      perguntas.push({
        pergunta: 'O texto estudado trata principalmente de qual tema?',
        opcoes: [palavrasChave(texto)[0] || 'geral', 'outro', 'nenhum', 'indefinido'],
        resposta: palavrasChave(texto)[0] || 'geral',
      });
    }
    return { ok: true, perguntas: perguntas.slice(0, max), total: perguntas.length };
  }

  // ---------- Explicar ----------
  function explicar(conceito, opcoes) {
    var o = opcoes || {};
    var nivel = o.nivel || 'basico';
    var c = limpar(conceito, 200);
    if (!c) return { ok: false, erro: 'Conceito vazio.' };
    var passos = [
      'Definição: o que é ' + c + '.',
      'Como funciona: partes principais e relação entre elas.',
      'Exemplo simples aplicado ao dia a day.',
      'Erros comuns e o que evitar.',
      'Resumo em uma frase.',
    ];
    if (nivel === 'avancado') {
      passos.splice(2, 0, 'Detalhes técnicos e limites do conceito.');
    }
    return {
      ok: true,
      conceito: c,
      nivel: nivel,
      passos: passos,
      promptSugerido: 'Explique o conceito "' + c + '" de forma ' + (nivel === 'avancado' ? 'técnica e detalhada' : 'simples e didática') +
        ', com exemplo prático e resumo final em uma frase.',
    };
  }

  // ---------- Plano de estudo ----------
  function gerarPlano(topico, opcoes) {
    var o = opcoes || {};
    var dias = Math.max(1, Math.min(60, Number(o.dias) || 7));
    var minutosPorDia = Math.max(10, Math.min(240, Number(o.minutosPorDia) || 30));
    var t = limpar(topico, 120) || 'o tema';
    var etapas = [
      'Ler/ouvir a explicação inicial',
      'Resumir com suas palavras',
      'Criar flashcards',
      'Responder quiz',
      'Revisar pontos fracos',
      'Aplicar em um exemplo prático',
    ];
    var diasPlano = [];
    for (var i = 0; i < dias; i++) {
      var tarefas = [];
      // Distribui etapas ao longo dos dias.
      var etapa = etapas[i % etapas.length];
      tarefas.push({ tipo: 'estudo', descricao: etapa + ' sobre ' + t, minutos: Math.round(minutosPorDia * 0.6) });
      if (i % 2 === 1) tarefas.push({ tipo: 'revisao', descricao: 'Revisar flashcards anteriores', minutos: Math.round(minutosPorDia * 0.4) });
      diasPlano.push({ dia: i + 1, tarefas: tarefas, totalMinutos: minutosPorDia });
    }
    return {
      ok: true,
      topico: t,
      dias: dias,
      minutosPorDia: minutosPorDia,
      totalMinutos: dias * minutosPorDia,
      plano: diasPlano,
      objetivo: 'Dominar ' + t + ' em ' + dias + ' dias, ' + minutosPorDia + ' min/dia.',
    };
  }

  // ---------- Progresso (armazenamento injetável) ----------
  function criarProgresso(store) {
    var s = store || null;
    var CHAVE = 'jv_estudo_progresso';
    function ler() {
      if (!s) return [];
      try { var j = JSON.parse(s.getItem(CHAVE) || '[]'); return Array.isArray(j) ? j : []; } catch (e) { return []; }
    }
    function gravar(lista) {
      if (!s) return false;
      try { s.setItem(CHAVE, JSON.stringify(lista)); return true; } catch (e) { return false; }
    }
    return {
      CHAVE: CHAVE,
      registrar: function (topico, resultado) {
        var lista = ler();
        var entrada = { topico: limpar(topico, 120), resultado: resultado || {}, quando: Date.now() };
        lista.push(entrada);
        if (lista.length > 200) lista = lista.slice(-200);
        return gravar(lista) ? { ok: true, total: lista.length } : { ok: false, erro: 'Não foi possível gravar o progresso.' };
      },
      listar: function () { return ler().slice().reverse(); },
      resumo: function () {
        var lista = ler();
        var topicos = {};
        lista.forEach(function (e) { topicos[e.topico] = (topicos[e.topico] || 0) + 1; });
        return { total: lista.length, topicos: Object.keys(topicos).length, porTopico: topicos };
      },
      limpar: function () { return gravar([]) ? { ok: true } : { ok: false }; },
    };
  }

  // ---------- Integração com memória (helper puro) ----------
  function notaDeEstudo(topico, conteudo) {
    return {
      tema: 'estudos',
      titulo: limpar(topico, 120) || 'Estudo',
      texto: limpar(conteudo, 4000),
      tags: ['estudo'].concat(palavrasChave(topico)).slice(0, 7),
    };
  }

  // ---------- Conversor para plano.js (execução) ----------
  function planoParaPlanoJS(planoGerado) {
    var p = planoGerado || {};
    var dias = Array.isArray(p.plano) ? p.plano : [];
    var topico = p.topico || 'estudo';
    var passos = [];
    dias.forEach(function (d, i) {
      if (passos.length >= 6) return;
      var tarefas = Array.isArray(d.tarefas) ? d.tarefas : [];
      var desc = tarefas.map(function (t) { return (t && t.descricao) || ''; }).filter(Boolean).join('; ');
      passos.push({
        acao: 'estudar',
        args: { topico: topico, dia: d.dia || (i + 1), tarefas: tarefas },
        porque: desc || ('Dia ' + (d.dia || (i + 1)) + ' de estudo'),
      });
    });
    return {
      ok: passos.length > 0,
      objetivo: p.objetivo || ('Dominar ' + topico),
      passos: passos,
      riscoMax: 0,
    };
  }

  // ---------- Integração com aprendizado (estilo) ----------
  function estiloAprendizado(contextoAprendizado) {
    var c = String(contextoAprendizado || '');
    var estilo = 'padrao';
    if (/curt|diret|curto/i.test(c)) estilo = 'curto';
    if (/detalh|completo|profundo/i.test(c)) estilo = 'detalhado';
    if (/exemplo|pratico|prático/i.test(c)) estilo = 'pratico';
    return estilo;
  }

  function baseDisponivel(nome) {
    try {
      if (typeof globalThis !== 'undefined' && globalThis[nome]) return true;
      if (typeof global !== 'undefined' && global[nome]) return true;
      if (typeof window !== 'undefined' && window[nome]) return true;
    } catch (e) { /* ignore */ }
    return false;
  }

  function estudarTopico(base, termo) {
    var b = String(base || '').toLowerCase();
    if (b !== 'eletrica' && b !== 'programacao') return { ok: false, erro: 'Base desconhecida. Use: eletrica ou programacao.' };
    var nomeModulo = b === 'eletrica' ? 'EletricaBase' : 'ProgramacaoBase';
    if (!baseDisponivel(nomeModulo)) return { ok: false, erro: 'Modulo ' + nomeModulo + ' nao carregado.' };
    return { ok: true, base: b, termo: termo, promptSugerido: 'Explique o topico de ' + b + ': ' + termo + ', de forma didatica.' };
  }

  function basesConhecimento() {
    return {
      eletrica: baseDisponivel('EletricaBase'),
      programacao: baseDisponivel('ProgramacaoBase'),
      rag: baseDisponivel('RagVetorial'),
    };
  }

  return {
    TIPOS_ESTUDO: TIPOS_ESTUDO,
    classificarPedidoEstudo: classificarPedidoEstudo,
    resumir: resumir,
    gerarFlashcards: gerarFlashcards,
    gerarQuiz: gerarQuiz,
    explicar: explicar,
    gerarPlano: gerarPlano,
    planoParaPlanoJS: planoParaPlanoJS,
    criarProgresso: criarProgresso,
    notaDeEstudo: notaDeEstudo,
    estiloAprendizado: estiloAprendizado,
    palavrasChave: palavrasChave,
    dividirSentencas: dividirSentencas,
    baseDisponivel: baseDisponivel,
    estudarTopico: estudarTopico,
    basesConhecimento: basesConhecimento,
  };
});
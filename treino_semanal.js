/* J.A.R.V.I.S. Nova — Treino semanal do modo Personal (puro, UMD).
 *
 * Plano com os 7 dias da semana, exercícios do acervo do modo Academia,
 * horário, intervalo, edição, sugestão, análise local e novo treino inspirado.
 * Não toca em DOM, rede nem IA. Os ids e textos são os mesmos de
 * `treino_semanal.dart` no celular.
 */
(function (raiz, fabrica) {
  var api = fabrica(raiz);
  if (typeof module === 'object' && module.exports) module.exports = api;
  if (raiz) raiz.TreinoSemanalJarvis = api;
})(typeof window !== 'undefined' ? window : (typeof globalThis !== 'undefined' ? globalThis : null), function (raiz) {
  'use strict';

  var ACAD = raiz && raiz.AcademiaJarvis;
  if (!ACAD && typeof require === 'function') {
    try { ACAD = require('./academia.js'); } catch (e) { ACAD = null; }
  }

  var DIAS = [
    { id: 'segunda', rotulo: 'Segunda' },
    { id: 'terca', rotulo: 'Terça' },
    { id: 'quarta', rotulo: 'Quarta' },
    { id: 'quinta', rotulo: 'Quinta' },
    { id: 'sexta', rotulo: 'Sexta' },
    { id: 'sabado', rotulo: 'Sábado' },
    { id: 'domingo', rotulo: 'Domingo' }
  ];

  var FOCOS_ROTACAO = ['corpo todo', 'peito', 'costas', 'pernas', 'ombros e bracos', 'abdomen', 'mobilidade'];
  var OBJETIVOS = ['perder peso', 'calistenia', 'ganhar massa', 'saúde e resistência'];

  function copiar(o) { return JSON.parse(JSON.stringify(o)); }

  function normalizar(t) {
    return String(t == null ? '' : t).toLowerCase()
      .normalize('NFD').replace(/[\u0300-\u036f]/g, '')
      .replace(/[^a-z0-9\s]/g, ' ').replace(/\s+/g, ' ').trim();
  }

  function diaInfo(id) {
    var alvo = normalizar(id);
    for (var i = 0; i < DIAS.length; i++) {
      if (DIAS[i].id === alvo || normalizar(DIAS[i].rotulo) === alvo) return DIAS[i];
    }
    return null;
  }

  function objetivoDoTexto(texto) {
    var n = normalizar(texto);
    if (/perder peso|emagrec|queimar gordura|secar|definir/.test(n)) return 'perder peso';
    if (/calistenia|barra|paralela/.test(n)) return 'calistenia';
    if (/ganhar massa|hipertrofia|musculacao|ficar forte|crescer/.test(n)) return 'ganhar massa';
    return 'saúde e resistência';
  }

  function exerciciosDoFoco(foco) {
    var lista = (ACAD && typeof ACAD.exerciciosDoFoco === 'function')
      ? ACAD.exerciciosDoFoco(foco) : [];
    if (!lista || !lista.length) {
      lista = (ACAD && ACAD.EXERCICIOS) ? ACAD.EXERCICIOS : [];
    }
    return lista;
  }

  function todosExercicios() {
    return (ACAD && ACAD.EXERCICIOS) ? ACAD.EXERCICIOS : [];
  }

  function criarExercicio(e, intervalo) {
    return {
      id: e.id,
      nome: e.nome,
      series: e.series || '3 séries',
      intervalo: typeof intervalo === 'number' && intervalo > 0 ? intervalo : 60,
      observacao: ''
    };
  }

  function diaDescanso(dia) {
    return {
      dia: dia.id,
      rotulo: dia.rotulo,
      descanso: true,
      nome: 'Descanso',
      foco: '',
      horario: '07:00',
      intervalo: 60,
      exercicios: []
    };
  }

  function diaTreino(dia, foco, nome, intervalo) {
    var lista = exerciciosDoFoco(foco).slice(0, 3);
    return {
      dia: dia.id,
      rotulo: dia.rotulo,
      descanso: false,
      nome: nome || 'Treino ' + dia.rotulo,
      foco: foco,
      horario: '07:00',
      intervalo: typeof intervalo === 'number' && intervalo > 0 ? intervalo : 60,
      exercicios: lista.map(function (e) { return criarExercicio(e, intervalo || 60); })
    };
  }

  function planoVazio(objetivo) {
    return {
      objetivo: objetivo || 'saúde e resistência',
      origem: 'usuario',
      atualizadoEm: new Date().toISOString(),
      anterior: null,
      hojeDia: '',
      hojeData: '',
      dias: DIAS.map(diaDescanso)
    };
  }

  function modelosDeTreino(objetivo) {
    if (objetivo === 'perder peso') {
      return [
        { dia: 'segunda', foco: 'corpo todo', nome: 'Circuito corpo todo' },
        { dia: 'quarta', foco: 'corpo todo', nome: 'Circuito corpo todo' },
        { dia: 'sexta', foco: 'corpo todo', nome: 'Circuito corpo todo' }
      ];
    }
    if (objetivo === 'calistenia') {
      return [
        { dia: 'segunda', foco: 'peito', nome: 'Calistenia A — empurrar' },
        { dia: 'quarta', foco: 'costas', nome: 'Calistenia B — puxar' },
        { dia: 'sexta', foco: 'pernas', nome: 'Calistenia C — pernas' },
        { dia: 'sabado', foco: 'abdomen', nome: 'Core e abdômen' }
      ];
    }
    if (objetivo === 'ganhar massa') {
      return [
        { dia: 'segunda', foco: 'peito', nome: 'Peito e tríceps' },
        { dia: 'terca', foco: 'costas', nome: 'Costas e bíceps' },
        { dia: 'quinta', foco: 'pernas', nome: 'Pernas e glúteos' },
        { dia: 'sexta', foco: 'ombros e bracos', nome: 'Ombros e braços' }
      ];
    }
    return [
      { dia: 'segunda', foco: 'corpo todo', nome: 'Corpo todo' },
      { dia: 'quarta', foco: 'abdomen', nome: 'Core e abdômen' },
      { dia: 'sexta', foco: 'pernas', nome: 'Pernas e mobilidade' }
    ];
  }

  function montarTreinoSemanal(objetivoTexto) {
    var objetivo = OBJETIVOS.indexOf(objetivoTexto) >= 0 ? objetivoTexto : objetivoDoTexto(objetivoTexto);
    var plano = planoVazio(objetivo);
    plano.origem = 'jarvis';
    var modelo = modelosDeTreino(objetivo);
    for (var i = 0; i < modelo.length; i++) {
      var info = diaInfo(modelo[i].dia);
      if (!info) continue;
      for (var j = 0; j < plano.dias.length; j++) {
        if (plano.dias[j].dia === info.id) {
          plano.dias[j] = diaTreino(info, modelo[i].foco, modelo[i].nome, 60);
          break;
        }
      }
    }
    return plano;
  }

  function indiceDia(plano, dia) {
    var info = diaInfo(dia);
    if (!plano || !info) return -1;
    for (var i = 0; i < plano.dias.length; i++) {
      if (plano.dias[i].dia === info.id) return i;
    }
    return -1;
  }

  /* ---------- P12: treino/sessão de hoje ligado ao dia da semana ---------- */
  var ORDEM_SEMANA = ['domingo', 'segunda', 'terca', 'quarta', 'quinta', 'sexta', 'sabado'];

  function dataDe(data) {
    if (data instanceof Date) return isNaN(data.getTime()) ? new Date() : data;
    if (data != null && data !== '') {
      var d = new Date(data);
      if (!isNaN(d.getTime())) return d;
    }
    return new Date();
  }

  function dataIsoDia(data) {
    var d = dataDe(data);
    var m = String(d.getMonth() + 1).padStart(2, '0');
    var dd = String(d.getDate()).padStart(2, '0');
    return d.getFullYear() + '-' + m + '-' + dd;
  }

  function diaDaSemana(data) {
    return ORDEM_SEMANA[dataDe(data).getDay()];
  }

  function diaDeHoje(plano, data) {
    var hoje = diaDaSemana(data);
    if (plano && plano.hojeDia && plano.hojeData === dataIsoDia(data) && diaInfo(plano.hojeDia)) {
      return diaInfo(plano.hojeDia).id;
    }
    return hoje;
  }

  function definirDiaDeHoje(plano, dia, data) {
    var novo = copiar(plano || planoVazio());
    var info = diaInfo(dia);
    if (!info) return novo;
    novo.hojeDia = info.id;
    novo.hojeData = dataIsoDia(data);
    novo.atualizadoEm = new Date().toISOString();
    return novo;
  }

  function proximoDiaTreino(plano, diaAtual) {
    if (!plano || !plano.dias) return null;
    var info = diaInfo(diaAtual);
    var alvoAtual = info ? info.id : diaAtual;
    var pos = 0;
    for (var k = 0; k < DIAS.length; k++) if (DIAS[k].id === alvoAtual) pos = k;
    for (var n = 1; n <= DIAS.length; n++) {
      var alvo = DIAS[(pos + n) % DIAS.length].id;
      var i = indiceDia(plano, alvo);
      if (i >= 0 && !plano.dias[i].descanso && plano.dias[i].exercicios && plano.dias[i].exercicios.length) {
        return copiar(plano.dias[i]);
      }
    }
    return null;
  }

  function treinoDeHoje(plano, data) {
    if (!plano || !plano.dias || !plano.dias.some(function (d) { return !d.descanso && d.exercicios && d.exercicios.length; })) {
      return null;
    }
    var id = diaDeHoje(plano, data);
    var info = diaInfo(id);
    var i = indiceDia(plano, id);
    var d = i >= 0 ? plano.dias[i] : diaDescanso(info);
    var descanso = !!(d.descanso || !d.exercicios || !d.exercicios.length);
    var r = {
      dia: id,
      rotulo: info ? info.rotulo : id,
      descanso: descanso,
      nome: d.nome,
      foco: d.foco,
      horario: d.horario,
      intervalo: d.intervalo,
      exercicios: copiar(d.exercicios || []),
      trocado: id !== diaDaSemana(data),
      proximo: null,
      mensagem: ''
    };
    if (descanso) {
      r.mensagem = 'Hoje (' + r.rotulo + ') é dia de descanso no seu treino semanal.';
      var prox = proximoDiaTreino(plano, id);
      if (prox) {
        r.proximo = { dia: prox.dia, rotulo: prox.rotulo, nome: prox.nome, foco: prox.foco, horario: prox.horario };
        r.mensagem += ' Próximo treino: ' + prox.rotulo + ' (' + prox.nome + ') às ' + prox.horario + '.';
      }
    } else {
      r.mensagem = 'Treino de hoje (' + r.rotulo + '): ' + d.nome + ', às ' + d.horario + '. ' + r.exercicios.length + ' exercício(s).';
    }
    return r;
  }

  function criarSessaoDoDia(plano, dia) {
    var i = indiceDia(plano, dia);
    if (i < 0) return null;
    var d = plano.dias[i];
    if (d.descanso || !d.exercicios || !d.exercicios.length) return null;
    var itens = d.exercicios.map(function (item, k) {
      var base = ACAD && typeof ACAD.exercicio === 'function' ? ACAD.exercicio(item.id) : null;
      var obs = String(item.observacao || '').trim();
      var passos = (base && base.comoFazer && base.comoFazer.length)
        ? base.comoFazer.slice()
        : (obs ? [obs] : ['Siga as orientações do seu treino semanal.']);
      return {
        id: item.id || ('semanal-' + k),
        nome: item.nome,
        series: (item.series && item.series !== '3 séries') ? item.series : ((base && base.series) || item.series || ''),
        comoFazer: passos,
        dica: (base && base.dica) || '',
        imagem: (base && base.imagem) || ''
      };
    });
    return {
      ok: true, foco: d.foco || 'corpo todo', origem: 'semanal', treino: d.nome,
      dia: d.dia, rotulo: d.rotulo, horario: d.horario, indice: 0, exercicios: itens
    };
  }

  function trocarTreinoDeHoje(plano, dia, data) {
    if (!plano || !plano.dias || !plano.dias.some(function (d) { return !d.descanso && d.exercicios && d.exercicios.length; })) {
      return { ok: false, plano: plano || planoVazio(), mensagem: 'Monte um treino semanal primeiro para escolher o treino de hoje.' };
    }
    var info = diaInfo(dia);
    if (!info) return { ok: false, plano: copiar(plano), mensagem: 'Não encontrei esse dia no treino.' };
    var i = indiceDia(plano, info.id);
    var d = i >= 0 ? plano.dias[i] : null;
    if (!d || d.descanso || !d.exercicios || !d.exercicios.length) {
      return { ok: false, plano: copiar(plano), mensagem: info.rotulo + ' é dia de descanso no seu treino semanal.' };
    }
    var novo = definirDiaDeHoje(plano, info.id, data);
    return {
      ok: true, plano: novo,
      mensagem: 'Treino de hoje trocado para ' + info.rotulo + ': ' + d.nome + ', às ' + d.horario + '.'
    };
  }

  function editarDia(plano, dia, mudancas) {
    var novo = copiar(plano || planoVazio());
    var i = indiceDia(novo, dia);
    if (i < 0) return novo;
    var d = novo.dias[i];
    var m = mudancas || {};
    if (typeof m.nome === 'string' && m.nome.trim()) d.nome = m.nome.trim();
    if (typeof m.horario === 'string' && /^\d{1,2}:\d{2}$/.test(m.horario.trim())) {
      var p = m.horario.trim().split(':');
      d.horario = (p[0].length === 1 ? '0' : '') + p[0] + ':' + p[1];
    }
    if (m.intervalo != null) {
      var seg = Math.max(10, Math.min(600, Number(m.intervalo) || d.intervalo));
      d.intervalo = Math.round(seg);
      for (var k = 0; k < d.exercicios.length; k++) d.exercicios[k].intervalo = d.intervalo;
    }
    novo.atualizadoEm = new Date().toISOString();
    return novo;
  }

  function removerDia(plano, dia) {
    var novo = copiar(plano || planoVazio());
    var i = indiceDia(novo, dia);
    if (i < 0) return novo;
    var info = diaInfo(dia);
    novo.dias[i] = diaDescanso(info);
    novo.dias[i].horario = (plano.dias[i] && plano.dias[i].horario) || '07:00';
    novo.atualizadoEm = new Date().toISOString();
    return novo;
  }

  function removerExercicio(plano, dia, indice) {
    var novo = copiar(plano || planoVazio());
    var i = indiceDia(novo, dia);
    if (i < 0) return novo;
    var d = novo.dias[i];
    if (indice < 0 || indice >= d.exercicios.length) return novo;
    d.exercicios.splice(indice, 1);
    if (!d.exercicios.length) {
      var info = diaInfo(dia);
      var horario = d.horario;
      novo.dias[i] = diaDescanso(info);
      novo.dias[i].horario = horario;
    }
    novo.atualizadoEm = new Date().toISOString();
    return novo;
  }

  function sugerirOutroExercicio(plano, dia, indice) {
    var novo = copiar(plano || planoVazio());
    var i = indiceDia(novo, dia);
    if (i < 0) return novo;
    var d = novo.dias[i];
    if (indice < 0 || indice >= d.exercicios.length) return novo;
    var usados = {};
    d.exercicios.forEach(function (e) { usados[e.id] = true; });
    var candidatos = exerciciosDoFoco(d.foco);
    var escolhido = null;
    for (var c = 0; c < candidatos.length; c++) {
      if (!usados[candidatos[c].id]) { escolhido = candidatos[c]; break; }
    }
    if (!escolhido) {
      var todos = todosExercicios();
      for (var t = 0; t < todos.length; t++) {
        if (!usados[todos[t].id]) { escolhido = todos[t]; break; }
      }
    }
    if (!escolhido) return novo;
    d.exercicios[indice] = criarExercicio(escolhido, d.intervalo);
    novo.atualizadoEm = new Date().toISOString();
    return novo;
  }

  function sugerirOutroTreino(plano, dia) {
    var novo = copiar(plano || planoVazio());
    var i = indiceDia(novo, dia);
    if (i < 0) return novo;
    var d = novo.dias[i];
    var info = diaInfo(dia);
    var atual = FOCOS_ROTACAO.indexOf(d.foco);
    var proximo = FOCOS_ROTACAO[(atual + 1 + FOCOS_ROTACAO.length) % FOCOS_ROTACAO.length];
    var focoNome = ACAD && typeof ACAD.focoNome === 'function' ? ACAD.focoNome(proximo) : proximo;
    novo.dias[i] = diaTreino(info, proximo, 'Treino de ' + focoNome, d.intervalo);
    novo.dias[i].horario = d.horario;
    novo.atualizadoEm = new Date().toISOString();
    return novo;
  }

  function adicionarExercicio(plano, dia, exercicioId) {
    var novo = copiar(plano || planoVazio());
    var i = indiceDia(novo, dia);
    if (i < 0) return novo;
    var e = ACAD && typeof ACAD.exercicio === 'function' ? ACAD.exercicio(exercicioId) : null;
    if (!e && ACAD && ACAD.EXERCICIOS) {
      for (var x = 0; x < ACAD.EXERCICIOS.length; x++) {
        if (normalizar(ACAD.EXERCICIOS[x].id) === normalizar(exercicioId) || normalizar(ACAD.EXERCICIOS[x].nome) === normalizar(exercicioId)) {
          e = ACAD.EXERCICIOS[x]; break;
        }
      }
    }
    if (!e) return novo;
    var d = novo.dias[i];
    if (d.descanso) {
      var info = diaInfo(dia);
      var horario = d.horario || '07:00';
      var intervaloSeg = d.intervalo || 60;
      d = {
        dia: info.id, rotulo: info.rotulo, descanso: false,
        nome: 'Treino personalizado', foco: (e.focos && e.focos[0]) || 'corpo todo',
        horario: horario, intervalo: intervaloSeg, exercicios: []
      };
      novo.dias[i] = d;
    }
    d.exercicios.push(criarExercicio(e, d.intervalo));
    novo.atualizadoEm = new Date().toISOString();
    return novo;
  }

  function analisarTreino(plano) {
    var pontos = [];
    var sugestoes = [];
    var dias = (plano && plano.dias) ? plano.dias : [];
    var treinos = dias.filter(function (d) { return !d.descanso; });
    if (!treinos.length) {
      return {
        resumo: 'Ainda não há dias de treino neste plano.',
        pontos: ['Nenhum dia de treino definido.'],
        sugestoes: ['Monte um treino semanal pelo objetivo ou adicione exercícios em um dia.']
      };
    }
    if (treinos.length < 3) {
      pontos.push('Poucos dias de treino na semana (' + treinos.length + ').');
      sugestoes.push('Se o objetivo permite, acrescente mais um dia ou aumente o volume com orientação.');
    } else if (treinos.length > 5) {
      pontos.push('Muitos dias seguidos de treino (' + treinos.length + ').');
      sugestoes.push('Inclua pelo menos um dia de descanso para recuperação.');
    } else {
      pontos.push('Frequência semanal de ' + treinos.length + ' dias de treino, dentro de uma faixa equilibrada.');
    }
    var grupos = {};
    var repetidos = {};
    for (var i = 0; i < treinos.length; i++) {
      var d = treinos[i];
      if (!d.exercicios || !d.exercicios.length) {
        pontos.push(d.rotulo + ' está marcado como treino, mas sem exercícios.');
        sugestoes.push('Adicione exercícios em ' + d.rotulo + ' ou marque como descanso.');
        continue;
      }
      if (d.foco) grupos[d.foco] = (grupos[d.foco] || 0) + 1;
      if (i > 0 && treinos[i - 1].foco && treinos[i - 1].foco === d.foco) {
        repetidos[d.foco] = (repetidos[d.foco] || 0) + 1;
      }
      if (!d.horario || !/^\d{1,2}:\d{2}$/.test(d.horario)) {
        pontos.push(d.rotulo + ' está sem horário definido.');
        sugestoes.push('Defina um horário para ' + d.rotulo + '.');
      }
      if (!d.intervalo || d.intervalo < 30) {
        pontos.push('Intervalo curto em ' + d.rotulo + ' (' + (d.intervalo || 0) + ' s).');
        sugestoes.push('Aumente o intervalo para pelo menos 30 a 60 segundos.');
      }
    }
    var gruposLista = Object.keys(grupos);
    if (gruposLista.length === 1 && treinos.length > 2) {
      pontos.push('Todos os dias usam o mesmo foco (' + gruposLista[0] + ').');
      sugestoes.push('Varie os grupos musculares ao longo da semana.');
    }
    var repetidosLista = Object.keys(repetidos);
    for (var r = 0; r < repetidosLista.length; r++) {
      pontos.push('Dias seguidos com o mesmo foco (' + repetidosLista[r] + ').');
      sugestoes.push('Troque o foco de um dos dias seguidos ou inclua descanso entre eles.');
    }
    if (!dias.some(function (x) { return x.descanso; })) {
      pontos.push('Nenhum dia de descanso na semana.');
      sugestoes.push('Deixe pelo menos um dia de descanso.');
    }
    if (!pontos.length) {
      pontos.push('Plano equilibrado para começar: frequência, intervalos e descanso estão adequados.');
    }
    return {
      resumo: 'Análise local do treino: ' + treinos.length + ' dia(s) de treino. ' +
        'Sugestão educativa; não substitui médico ou profissional de educação física.',
      pontos: pontos,
      sugestoes: sugestoes
    };
  }

  function montarTreinoInspirado(plano) {
    if (!plano || !plano.dias) return planoVazio();
    var novo = copiar(plano);
    var anterior = copiar(plano);
    anterior.anterior = null;
    novo.anterior = anterior;
    novo.origem = 'inspirado';
    novo.atualizadoEm = new Date().toISOString();
    for (var i = 0; i < novo.dias.length; i++) {
      var d = novo.dias[i];
      if (d.descanso) continue;
      var info = diaInfo(d.dia);
      var atual = FOCOS_ROTACAO.indexOf(d.foco);
      var foco = atual >= 0 ? FOCOS_ROTACAO[(atual + 2) % FOCOS_ROTACAO.length] : 'corpo todo';
      var antigos = {};
      for (var a = 0; a < d.exercicios.length; a++) antigos[d.exercicios[a].id] = true;
      var lista = exerciciosDoFoco(foco);
      var escolhidos = [];
      for (var c = 0; c < lista.length && escolhidos.length < Math.max(3, d.exercicios.length); c++) {
        if (!antigos[lista[c].id]) escolhidos.push(lista[c]);
      }
      for (var c2 = 0; c2 < lista.length && escolhidos.length < 3; c2++) {
        if (escolhidos.indexOf(lista[c2]) < 0) escolhidos.push(lista[c2]);
      }
      var focoNome = ACAD && typeof ACAD.focoNome === 'function' ? ACAD.focoNome(foco) : foco;
      var novoTreino = diaTreino(info, foco, 'Treino inspirado de ' + focoNome, d.intervalo);
      novoTreino.horario = d.horario;
      novoTreino.exercicios = escolhidos.map(function (e) { return criarExercicio(e, d.intervalo); });
      novo.dias[i] = novoTreino;
    }
    return novo;
  }

  function voltarTreinoAnterior(plano) {
    if (!plano || !plano.anterior) return null;
    return copiar(plano.anterior);
  }

  function trechosTreino(plano) {
    var dias = (plano && plano.dias) ? plano.dias.filter(function (d) { return !d.descanso; }) : [];
    var nomes = dias.map(function (d) { return d.rotulo + ' (' + d.nome + ')'; });
    return 'Treino de ' + ((plano && plano.objetivo) || 'saúde e resistência') + ' com ' + dias.length +
      ' dia(s): ' + (nomes.join(', ') || 'nenhum dia definido') + '.';
  }

  /**
   * Intenção de treino semanal por texto ou voz.
   * Não captura “treino de peito” nem “próximo exercício” (P3 Academia).
   */
  function intencaoTreinoSemanal(texto) {
    var n = normalizar(texto)
      .replace(/^(?:jarvis|jarves|jervis|gervis|garvis|charvis|jarbis|jarvez|jarvs|jarvi) /, '');
    if (!n) return null;
    if (/^(?:(?:abrir|abre|abra|ver|mostra|mostre|qual(?: e)?|que) )?(?:o |meu )?treino de hoje$/.test(n) ||
        /^(?:o )?que (?:eu )?(?:treino|faco|vou treinar) hoje(?: no treino)?$/.test(n)) {
      return { acao: 'hoje' };
    }
    var mtj = /^(?:troca|trocar|troque|muda|mudar|coloca|colocar|passa|passar) (?:o |a )?(?:treino|sessao) de hoje (?:para|pra|na|no) (segunda|terca|quarta|quinta|sexta|sabado|domingo)$/.exec(n);
    if (mtj) return { acao: 'trocarHoje', dia: mtj[1] };
    if (/^(?:abrir|abre|abra|entrar|entra|ver|mostra|mostre) (?:a |o |meus |minha )?(?:aba(?: de)? |meu )?treinos?(?: semanal| da semana)?$/.test(n) ||
        /^(?:meus treinos|minha aba de treinos|aba de treinos)$/.test(n)) {
      return { acao: 'abrir' };
    }
    if (/^(?:analisar|analisa|avaliar|avalia) (?:o |meu |este )?treino(?: semanal)?$/.test(n) ||
        /^(?:analisa|avalia) meu treino$/.test(n)) {
      return { acao: 'analisar' };
    }
    if (/^(?:(?:montar|monta|criar|cria|gera|gerar) )?(?:um )?treino inspirado(?: no| neste)?(?: meu)? treino$/.test(n) ||
        /^(?:treino inspirado|monta inspirado|montar inspirado)$/.test(n)) {
      return { acao: 'inspirado' };
    }
    if (/^(?:montar|monta|criar|cria|gerar|gera|fazer|faz) (?:um |o |meu )?treino(?: semanal)?(?: (?:para|de|com foco em|focado em|visando))?(.*)$/.test(n) ||
        /^(?:quero|queria) (?:um |meu )?treino(?: semanal)?(?: (?:para|de|com foco em|focado em|visando))?(.*)$/.test(n) ||
        /^quero treinos dedicados(?: para| a| em)?(.*)$/.test(n) ||
        /^(?:treino|treinos) (?:para|de) (?:perder peso|calistenia|ganhar massa|hipertrofia|emagrecimento)(.*)$/.test(n)) {
      return { acao: 'montar', objetivo: objetivoDoTexto(n) };
    }
    var mh = /^(?:muda|mudar|troca|trocar|coloca|colocar|ajusta|ajustar) (?:o )?treino de (segunda|terca|quarta|quinta|sexta|sabado|domingo) para (?:as )?(\d{1,2})(?:\s*(?:h|hs|hora|horas)?\s*(\d{2})?)?$/.exec(n);
    if (mh) {
      var hh = mh[2].padStart(2, '0');
      var mm = mh[3] || '00';
      return { acao: 'horario', dia: mh[1], hora: hh + ':' + mm };
    }
    var mi = /^(?:aumenta|aumentar|muda|mudar|define|definir|coloca|colocar) o intervalo(?: entre exercicios)?(?: para| em)? (\d{1,3}) ?(?:segundos|s|seg)?$/.exec(n);
    if (mi) return { acao: 'intervalo', intervalo: Number(mi[1]) };
    var ms = /^(?:sugere|sugerir|sugira|troca|trocar|troque|muda|mudar) (?:outro|outra|o) (?:exercicio|treino) (?:de|para|na|no) (segunda|terca|quarta|quinta|sexta|sabado|domingo)$/.exec(n);
    if (ms) return { acao: 'sugerir', dia: ms[1] };
    var mr = /^(?:tira|tirar|remove|remover|apaga|apagar) (?:o |a |os |as )?(?:exercicio )?(.+?) (?:de|da|do) (segunda|terca|quarta|quinta|sexta|sabado|domingo)$/.exec(n);
    if (mr) return { acao: 'remover', exercicio: mr[1], dia: mr[2] };
    return null;
  }

  function executarComandoTreino(plano, intencao, data) {
    var atual = plano || planoVazio('saúde e resistência');
    if (!intencao || !intencao.acao) {
      return { ok: false, plano: atual, mensagem: 'Não entendi o pedido de treino.', abrir: false };
    }
    if (intencao.acao === 'hoje') {
      var hoje = treinoDeHoje(atual, data);
      if (!hoje) {
        return { ok: false, plano: atual, mensagem: 'Monte um treino semanal primeiro para eu ver o treino de hoje.', abrir: false, sessao: null, descanso: false };
      }
      if (hoje.descanso) {
        return { ok: true, plano: atual, mensagem: hoje.mensagem, abrir: true, sessao: null, descanso: true };
      }
      var sessaoHoje = criarSessaoDoDia(atual, hoje.dia);
      return { ok: true, plano: atual, mensagem: hoje.mensagem, abrir: true, sessao: sessaoHoje, descanso: false };
    }
    if (intencao.acao === 'trocarHoje') {
      var troca = trocarTreinoDeHoje(atual, intencao.dia, data);
      return { ok: troca.ok, plano: troca.ok ? troca.plano : atual, mensagem: troca.mensagem, abrir: troca.ok, sessao: null, descanso: false };
    }
    if (intencao.acao === 'abrir') {
      return { ok: true, plano: atual, mensagem: 'Abrindo a aba de treinos do modo Personal.', abrir: true };
    }
    if (intencao.acao === 'montar') {
      var novo = montarTreinoSemanal(intencao.objetivo || 'saúde e resistência');
      return { ok: true, plano: novo, mensagem: 'Treino semanal montado. ' + trechosTreino(novo), abrir: true };
    }
    if (intencao.acao === 'analisar') {
      var a = analisarTreino(atual);
      var texto = a.resumo + ' ' + a.pontos.join(' ') + (a.sugestoes.length ? ' Sugestões: ' + a.sugestoes.join(' ') : '');
      return { ok: true, plano: atual, mensagem: texto, abrir: true };
    }
    if (intencao.acao === 'inspirado') {
      if (!atual || !atual.dias || !atual.dias.some(function (d) { return !d.descanso; })) {
        return { ok: false, plano: atual, mensagem: 'Monte um treino semanal primeiro para eu criar um treino inspirado nele.', abrir: false };
      }
      var insp = montarTreinoInspirado(atual);
      return { ok: true, plano: insp, mensagem: 'Montei um novo treino inspirado no seu. ' + trechosTreino(insp), abrir: true };
    }
    if (intencao.acao === 'horario') {
      var p1 = editarDia(atual, intencao.dia, { horario: intencao.hora });
      var info1 = diaInfo(intencao.dia);
      return { ok: true, plano: p1, mensagem: 'Horário de ' + (info1 ? info1.rotulo : intencao.dia) + ' mudado para ' + intencao.hora + '.', abrir: true };
    }
    if (intencao.acao === 'intervalo') {
      var seg = Math.max(10, Math.min(600, Number(intencao.intervalo) || 60));
      var p2 = copiar(atual);
      for (var i = 0; i < p2.dias.length; i++) {
        if (p2.dias[i].descanso) continue;
        p2.dias[i].intervalo = seg;
        for (var j = 0; j < p2.dias[i].exercicios.length; j++) p2.dias[i].exercicios[j].intervalo = seg;
      }
      p2.atualizadoEm = new Date().toISOString();
      return { ok: true, plano: p2, mensagem: 'Intervalo entre exercícios mudado para ' + seg + ' segundos.', abrir: true };
    }
    if (intencao.acao === 'sugerir') {
      var idx = indiceDia(atual, intencao.dia);
      if (idx < 0 || atual.dias[idx].descanso || !atual.dias[idx].exercicios.length) {
        return { ok: false, plano: atual, mensagem: 'Não há exercício nesse dia para eu sugerir outro.', abrir: false };
      }
      var p3 = sugerirOutroExercicio(atual, intencao.dia, 0);
      var ex = p3.dias[idx].exercicios[0];
      return { ok: true, plano: p3, mensagem: 'Sugeri trocar o exercício por ' + ex.nome + '.', abrir: true };
    }
    if (intencao.acao === 'remover') {
      var idx2 = indiceDia(atual, intencao.dia);
      if (idx2 < 0) return { ok: false, plano: atual, mensagem: 'Não encontrei esse dia no treino.', abrir: false };
      var d = atual.dias[idx2];
      var alvo = normalizar(intencao.exercicio || '');
      var achou = -1;
      for (var e = 0; e < d.exercicios.length; e++) {
        var nome = normalizar(d.exercicios[e].nome);
        if (alvo && (nome.indexOf(alvo) >= 0 || alvo.indexOf(nome) >= 0)) { achou = e; break; }
      }
      if (achou < 0) return { ok: false, plano: atual, mensagem: 'Não encontrei esse exercício em ' + (d.rotulo || intencao.dia) + '.', abrir: false };
      var removido = d.exercicios[achou].nome;
      var p4 = removerExercicio(atual, intencao.dia, achou);
      return { ok: true, plano: p4, mensagem: 'Removi ' + removido + ' de ' + (d.rotulo || intencao.dia) + '.', abrir: true };
    }
    return { ok: false, plano: atual, mensagem: 'Pedido de treino não reconhecido.', abrir: false };
  }

  return {
    DIAS: DIAS,
    OBJETIVOS: OBJETIVOS,
    diaInfo: diaInfo,
    normalizar: normalizar,
    objetivoDoTexto: objetivoDoTexto,
    planoVazio: planoVazio,
    montarTreinoSemanal: montarTreinoSemanal,
    editarDia: editarDia,
    removerDia: removerDia,
    removerExercicio: removerExercicio,
    sugerirOutroExercicio: sugerirOutroExercicio,
    sugerirOutroTreino: sugerirOutroTreino,
    adicionarExercicio: adicionarExercicio,
    analisarTreino: analisarTreino,
    montarTreinoInspirado: montarTreinoInspirado,
    voltarTreinoAnterior: voltarTreinoAnterior,
    trechosTreino: trechosTreino,
    intencaoTreinoSemanal: intencaoTreinoSemanal,
    executarComandoTreino: executarComandoTreino,
    diaDaSemana: diaDaSemana,
    diaDeHoje: diaDeHoje,
    definirDiaDeHoje: definirDiaDeHoje,
    proximoDiaTreino: proximoDiaTreino,
    treinoDeHoje: treinoDeHoje,
    criarSessaoDoDia: criarSessaoDoDia,
    trocarTreinoDeHoje: trocarTreinoDeHoje
  };
});

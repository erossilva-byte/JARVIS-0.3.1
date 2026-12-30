/* J.A.R.V.I.S. Nova — Modo ENEM (puro, UMD).
 *
 * Lista as matérias do ENEM, sugere os principais temas e perguntas de cada
 * matéria e resolve contas passo a passo (porcentagem, desconto, aumento e
 * expressões com + − × ÷). Não toca em DOM nem em IA.
 * Os ids e textos são os mesmos de `core/enem.dart` no celular.
 */
(function (raiz, fabrica) {
  var api = fabrica();
  if (typeof module === 'object' && module.exports) module.exports = api;
  if (raiz) raiz.EnemJarvis = api;
})(typeof window !== 'undefined' ? window : (typeof globalThis !== 'undefined' ? globalThis : null), function () {
  'use strict';

  var MATERIAS = [
    {
      id: 'matematica',
      nome: 'Matemática',
      temas: ['Porcentagem e juros simples', 'Razão e proporção', 'Regra de três',
        'Funções do 1º e 2º grau', 'Geometria plana: áreas e perímetros',
        'Probabilidade e estatística', 'Grandezas, escalas e gráficos'],
      perguntas: ['Como resolver porcentagem passo a passo?', 'Como montar uma regra de três?',
        'Quais fórmulas de geometria mais caem?']
    },
    {
      id: 'portugues',
      nome: 'Português',
      temas: ['Interpretação de texto', 'Funções da linguagem', 'Figuras de linguagem',
        'Concordância e regência', 'Variação linguística', 'Gêneros textuais'],
      perguntas: ['Como interpretar um texto do ENEM?', 'Quais figuras de linguagem mais caem?',
        'Como revisar concordância e regência?']
    },
    {
      id: 'biologia',
      nome: 'Biologia',
      temas: ['Citologia', 'Ecologia e meio ambiente', 'Genética', 'Evolução',
        'Fisiologia humana', 'Saúde pública e doenças'],
      perguntas: ['Como estudar citologia para o ENEM?', 'O que mais cai em ecologia?',
        'Como resolver questões de genética?']
    },
    {
      id: 'historia',
      nome: 'História',
      temas: ['Brasil colônia e império', 'República brasileira', 'Era Vargas',
        'Ditadura militar', 'Revolução Industrial', 'Guerras mundiais',
        'Iluminismo e revoluções'],
      perguntas: ['O que mais cai em História do Brasil?', 'Como estudar a Era Vargas?',
        'Quais temas de guerras mundiais mais caem?']
    },
    {
      id: 'geografia',
      nome: 'Geografia',
      temas: ['Climatologia', 'Hidrografia e bacias hidrográficas', 'Urbanização',
        'Globalização', 'Geopolítica', 'Meio ambiente', 'Agricultura e agronegócio'],
      perguntas: ['O que mais cai em climatologia?', 'Como estudar geopolítica para o ENEM?',
        'Quais temas de urbanização mais caem?']
    },
    {
      id: 'artes',
      nome: 'Artes',
      temas: ['Movimentos artísticos modernos', 'Semana de Arte Moderna', 'Arte contemporânea',
        'Patrimônio cultural', 'Música e cinema', 'Arte indígena e popular'],
      perguntas: ['O que mais cai em Artes no ENEM?', 'Como estudar a Semana de Arte Moderna?',
        'Quais movimentos artísticos mais caem?']
    },
    {
      id: 'filosofia',
      nome: 'Filosofia',
      temas: ['Filosofia antiga', 'Ética e moral', 'Contrato social', 'Iluminismo',
        'Existencialismo', 'Escola de Frankfurt'],
      perguntas: ['O que mais cai em Filosofia no ENEM?', 'Como estudar ética e moral?',
        'Quais filósofos mais aparecem?']
    },
    {
      id: 'sociologia',
      nome: 'Sociologia',
      temas: ['Cultura e identidade', 'Cidadania e direitos', 'Trabalho e desigualdade',
        'Movimentos sociais', 'Estado e democracia', 'Globalização e consumo'],
      perguntas: ['O que mais cai em Sociologia no ENEM?', 'Como estudar cidadania e direitos?',
        'Quais temas de movimentos sociais mais caem?']
    },
    {
      id: 'ingles',
      nome: 'Inglês',
      temas: ['Compreensão de texto (reading)', 'Vocabulário e cognatos', 'Tempos verbais',
        'Phrasal verbs', 'Conectivos (linking words)'],
      perguntas: ['Como interpretar textos em inglês no ENEM?', 'Quais tempos verbais mais caem?',
        'Como aprender phrasal verbs para o ENEM?']
    },
    {
      id: 'fisica',
      nome: 'Física',
      temas: ['Cinemática', 'Leis de Newton', 'Trabalho e energia',
        'Eletricidade e circuitos', 'Ondulatória', 'Termologia', 'Hidrostática'],
      perguntas: ['Como resolver questões de cinemática?', 'Quais fórmulas de eletricidade mais caem?',
        'O que mais cai em Leis de Newton?']
    },
    {
      id: 'quimica',
      nome: 'Química',
      temas: ['Estequiometria', 'Soluções e concentração', 'Ligações químicas',
        'Ácidos e bases', 'Química orgânica', 'Eletroquímica',
        'Química verde e meio ambiente'],
      perguntas: ['Como resolver cálculo estequiométrico?', 'O que mais cai em química orgânica?',
        'Como estudar ácidos e bases?']
    },
    {
      id: 'redacao',
      nome: 'Redação',
      temas: ['Estrutura dissertativa-argumentativa', 'As 5 competências',
        'Repertório sociocultural', 'Proposta de intervenção', 'Coesão e coerência',
        'Temas sociais contemporâneos'],
      perguntas: ['Quais são as 5 competências da redação?', 'Como montar uma proposta de intervenção?',
        'Como começar a introdução da redação?']
    }
  ];

  var APELIDOS = {
    matematica: ['matematica', 'math'],
    portugues: ['lingua portuguesa', 'portugues'],
    biologia: ['biologia'],
    historia: ['historia'],
    geografia: ['geografia'],
    artes: ['artes', 'arte'],
    filosofia: ['filosofia'],
    sociologia: ['sociologia'],
    ingles: ['lingua inglesa', 'ingles', 'english'],
    fisica: ['fisica'],
    quimica: ['quimica'],
    redacao: ['redacao']
  };

  var MENSAGEM_MATERIAS = 'Matérias do ENEM: Matemática, Português, Biologia, História, Geografia, '
    + 'Artes, Filosofia, Sociologia, Inglês, Física, Química e Redação. Diga o nome de uma matéria '
    + 'para ver os principais temas e perguntas, ou peça uma conta passo a passo.';
  var MENSAGEM_CONTA_INVALIDA = 'Não entendi a conta. Diga assim: quanto é 25% de 80, '
    + 'ou quanto é 12 + 7 vezes 3.';
  var MENSAGEM_DIVISAO_ZERO = 'Não dá para dividir por zero.';

  function normalizarTexto(texto) {
    return String(texto == null ? '' : texto)
      .toLowerCase()
      .normalize('NFD')
      .replace(/[\u0300-\u036f]/g, '')
      .replace(/[^a-z0-9\s]/g, ' ')
      .replace(/\s+/g, ' ')
      .trim();
  }

  function copiarMateria(m) {
    return { id: m.id, nome: m.nome, temas: m.temas.slice(), perguntas: m.perguntas.slice() };
  }

  function listarMaterias() {
    return MATERIAS.map(copiarMateria);
  }

  function materiaPorId(id) {
    var alvo = normalizarTexto(id);
    for (var i = 0; i < MATERIAS.length; i++) {
      if (MATERIAS[i].id === alvo) return MATERIAS[i];
    }
    return null;
  }

  function acharMateria(texto) {
    var n = ' ' + normalizarTexto(texto) + ' ';
    if (!n.trim()) return '';
    for (var i = 0; i < MATERIAS.length; i++) {
      var id = MATERIAS[i].id;
      var lista = APELIDOS[id] || [];
      for (var j = 0; j < lista.length; j++) {
        if (n.indexOf(' ' + lista[j] + ' ') >= 0) return id;
      }
    }
    return '';
  }

  function temasMateria(materia) {
    var m = materiaPorId(materia) || materiaPorNome(materia);
    return m ? m.temas.slice() : [];
  }

  function perguntasMateria(materia) {
    var m = materiaPorId(materia) || materiaPorNome(materia);
    return m ? m.perguntas.slice() : [];
  }

  // Aceita o id ou o texto do nome ("matemática", "Química").
  function materiaPorNome(texto) {
    var n = normalizarTexto(texto);
    if (!n) return null;
    for (var i = 0; i < MATERIAS.length; i++) {
      if (normalizarTexto(MATERIAS[i].nome) === n) return MATERIAS[i];
    }
    return null;
  }

  // ---------- Contas passo a passo ----------
  function fmtNum(valor) {
    var r = Math.round(valor * 1e6) / 1e6;
    var s = String(r);
    if (s.indexOf('e') >= 0 || s.indexOf('E') >= 0) s = r.toFixed(6);
    if (s.indexOf('.') >= 0) s = s.replace(/0+$/, '').replace(/\.$/, '');
    if (s === '-0' || s === '') s = '0';
    return s.replace('.', ',');
  }

  function num(texto) {
    return parseFloat(String(texto).replace(',', '.'));
  }

  function normalizarConta(texto) {
    var t = String(texto == null ? '' : texto)
      .toLowerCase()
      .normalize('NFD')
      .replace(/[\u0300-\u036f]/g, '');
    t = t.replace(/×/g, '*').replace(/÷/g, '/').replace(/−/g, '-');
    t = t.replace(/multiplicado por/g, ' * ').replace(/dividido por/g, ' / ')
      .replace(/dividido/g, ' / ').replace(/vezes/g, ' * ')
      .replace(/por cento/g, '%')
      .replace(/\bmais\b/g, ' + ').replace(/\bmenos\b/g, ' - ');
    t = t.replace(/(\d)\s*x\s*(\d)/g, '$1 * $2');
    return t;
  }

  // Avalia uma expressão sem parênteses, registrando cada passo na ordem
  // das operações (× e ÷ antes de + e −). Devolve { valor, passos } ou { erro }.
  function passosFlat(expr) {
    var tokens = expr.match(/\d+(?:[.,]\d+)?|[+\-*/]/g) || [];
    if (!tokens.length || tokens.length % 2 === 0) return { erro: 'formato' };
    for (var k = 0; k < tokens.length; k++) {
      if (k % 2 === 0 ? !/^\d/.test(tokens[k]) : !/^[+\-*/]$/.test(tokens[k])) {
        return { erro: 'formato' };
      }
    }
    var vals = tokens.slice();
    var passos = [];
    var ordem = ['*', '/', '+', '-'];
    for (var oi = 0; oi < ordem.length; oi++) {
      var op = ordem[oi];
      while (vals.indexOf(op) >= 0) {
        var idx = vals.indexOf(op);
        if (idx <= 0 || idx >= vals.length - 1) return { erro: 'formato' };
        var a = num(vals[idx - 1]);
        var b = num(vals[idx + 1]);
        if (!isFinite(a) || !isFinite(b)) return { erro: 'formato' };
        if (op === '/' && b === 0) return { erro: 'zero' };
        var r = op === '*' ? a * b : op === '/' ? a / b : op === '+' ? a + b : a - b;
        var sinal = op === '*' ? '×' : op === '/' ? '÷' : op;
        passos.push(fmtNum(a) + ' ' + sinal + ' ' + fmtNum(b) + ' = ' + fmtNum(r) + '.');
        vals.splice(idx - 1, 3, String(r));
      }
    }
    if (vals.length !== 1) return { erro: 'formato' };
    var final = num(vals[0]);
    if (!isFinite(final)) return { erro: 'formato' };
    return { valor: final, passos: passos };
  }

  function resolverConta(texto) {
    var base = normalizarConta(texto);
    if (!base.trim()) return { ok: false, erro: '' };

    // Porcentagem: "25% de 80", "10% em 90" (com desconto ou aumento).
    var mp = /(\d+(?:[.,]\d+)?)\s*%\s*(?:de|do|da|em|sobre)\s*(\d+(?:[.,]\d+)?)/.exec(base);
    if (mp) {
      var p = num(mp[1]);
      var v = num(mp[2]);
      if (isFinite(p) && isFinite(v)) {
        var passosP = [];
        passosP.push('Conta: ' + fmtNum(p) + '% de ' + fmtNum(v) + '.');
        var razao = p / 100;
        passosP.push(fmtNum(p) + '% = ' + fmtNum(p) + '/100 = ' + fmtNum(razao) + '.');
        var parte = razao * v;
        passosP.push(fmtNum(razao) + ' × ' + fmtNum(v) + ' = ' + fmtNum(parte) + '.');
        var total = parte;
        if (/descont/.test(base)) {
          total = v - parte;
          passosP.push(fmtNum(v) + ' − ' + fmtNum(parte) + ' = ' + fmtNum(total) + '.');
        } else if (/aument/.test(base)) {
          total = v + parte;
          passosP.push(fmtNum(v) + ' + ' + fmtNum(parte) + ' = ' + fmtNum(total) + '.');
        }
        passosP.push('Resultado: ' + fmtNum(total) + '.');
        return { ok: true, resultado: total, passos: passosP, mensagem: passosP.join(' '), erro: '' };
      }
    }

    // Expressão com + − × ÷ (e parênteses): "12 + 7 * 3", "(12 + 8) × 2".
    var mx = /[0-9(][0-9+\-*/().,\s]*[0-9)]/.exec(base);
    if (!mx) return { ok: false, erro: '' };
    var expr = mx[0].replace(/\s+/g, ' ').trim();
    if (!/[+\-*/]/.test(expr) || !/\d/.test(expr)) return { ok: false, erro: '' };

    var atual = expr.replace(/\s+/g, ' ').trim();
    var passos = [];
    var limite = 20;
    while (atual.indexOf('(') >= 0 && limite > 0) {
      limite--;
      var mi = /\(([^()]+)\)/.exec(atual);
      if (!mi) return { ok: false, erro: '' };
      var interno = passosFlat(mi[1]);
      if (interno.erro === 'zero') return { ok: false, erro: MENSAGEM_DIVISAO_ZERO };
      if (interno.erro || interno.passos.length === 0 || interno.valor < 0) {
        return { ok: false, erro: '' };
      }
      passos = passos.concat(interno.passos);
      atual = (atual.slice(0, mi.index) + ' ' + String(interno.valor) + ' '
        + atual.slice(mi.index + mi[0].length)).replace(/\s+/g, ' ').trim();
    }
    if (atual.indexOf('(') >= 0 || atual.indexOf(')') >= 0) return { ok: false, erro: '' };
    var finalFlat = passosFlat(atual);
    if (finalFlat.erro === 'zero') return { ok: false, erro: MENSAGEM_DIVISAO_ZERO };
    if (finalFlat.erro || finalFlat.passos.length === 0) return { ok: false, erro: '' };
    passos = passos.concat(finalFlat.passos);

    var conta = expr.replace(/\*/g, '×').replace(/\//g, '÷');
    var todos = ['Conta: ' + conta + '.'].concat(passos);
    todos.push('Resultado: ' + fmtNum(finalFlat.valor) + '.');
    return {
      ok: true,
      resultado: finalFlat.valor,
      passos: todos,
      mensagem: todos.join(' '),
      erro: ''
    };
  }

  function resolverContaEnem(texto) {
    var r = resolverConta(texto);
    if (r.ok) return r;
    if (r.erro) return { ok: false, resultado: null, passos: [], mensagem: r.erro, erro: r.erro };
    return { ok: false, resultado: null, passos: [], mensagem: '', erro: '' };
  }

  // ---------- Intenção e resposta ----------
  function intencaoEnem(texto, modo) {
    var bruto = String(texto == null ? '' : texto);
    var n = normalizarTexto(bruto)
      .replace(/^(?:jarvis|jarves|jervis|gervis|garvis|charvis|jarbis|jarvez|jarvs|jarvi) /, '');
    if (!n) return null;
    var modoEnem = normalizarTexto(modo) === 'enem';
    var citouEnem = /(^| )enem( |$)/.test(n) || /(^| )vestibular( |$)/.test(n);

    // Conta passo a passo: no modo ENEM, citando ENEM ou pedindo o passo a passo.
    var conta = resolverContaEnem(bruto);
    var cueConta = modoEnem || citouEnem || /(^| )conta( |$)/.test(n)
      || /passo a passo|como resolver|conta armada/.test(n)
      || /(^| )resolv[ae] (?:essa |a )?conta( |$)/.test(n);
    if (cueConta && (conta.ok || conta.erro)) return { acao: 'conta', materia: '' };

    // Lista de matérias.
    if (/(^| )materias?( |$)/.test(n) && (citouEnem || modoEnem || /(^| )caem( |$)/.test(n))) {
      return { acao: 'materias', materia: '' };
    }
    if (/(^| )o que (?:mais )?cai no enem( |$)/.test(n) || /(^| )conteudo do enem( |$)/.test(n)) {
      return { acao: 'materias', materia: '' };
    }

    var materia = acharMateria(n);
    var pedePerguntas = /(^| )(perguntas?|questoes?|questao|exercicios?)( |$)/.test(n)
      || /(^| )(sugere|sugerir|sugestao|sugestoes)( |$)/.test(n);
    var pedeTemas = /(^| )(temas?|assuntos?|conteudo)( |$)/.test(n)
      || /(^| )o que (?:mais )?cai( |$)/.test(n) || /(^| )revisar( |$)/.test(n)
      || /(^| )estudar( |$)/.test(n);

    if (pedePerguntas && (materia || citouEnem || modoEnem
        || /(^| )(sugere|sugerir|sugestao|sugestoes)( |$)/.test(n))) {
      return { acao: 'perguntas', materia: materia };
    }
    if (materia && pedeTemas) return { acao: 'temas', materia: materia };
    return null;
  }

  function responderEnem(texto, modo) {
    var intencao = intencaoEnem(texto, modo);
    if (!intencao) return '';
    if (intencao.acao === 'conta') {
      var r = resolverContaEnem(texto);
      if (r.ok) return r.mensagem;
      return r.erro || MENSAGEM_CONTA_INVALIDA;
    }
    if (intencao.acao === 'materias') return MENSAGEM_MATERIAS;
    if (intencao.acao === 'perguntas' && !intencao.materia) {
      var destaques = ['matematica', 'portugues', 'biologia', 'historia'];
      var partes = [];
      for (var i = 0; i < destaques.length; i++) {
        var dm = materiaPorId(destaques[i]);
        partes.push(dm.nome + ': “' + dm.perguntas[0] + '”');
      }
      return 'Sugestões de perguntas do ENEM: ' + partes.join('; ')
        + '. Diga uma matéria para ver os temas e mais perguntas.';
    }
    var m = materiaPorId(intencao.materia);
    if (!m) return '';
    if (intencao.acao === 'temas') {
      return 'Principais temas de ' + m.nome + ' no ENEM: ' + m.temas.join('; ')
        + '. Peça uma pergunta dessa matéria para praticar.';
    }
    if (intencao.acao === 'perguntas') {
      var qs = m.perguntas.map(function (q) { return '“' + q + '”'; }).join('; ');
      return 'Perguntas de ' + m.nome + ' no ENEM: ' + qs
        + '. Para resolver uma conta passo a passo, diga por exemplo: quanto é 25% de 80.';
    }
    return '';
  }

  return {
    MATERIAS_ENEM: MATERIAS,
    MENSAGEM_MATERIAS: MENSAGEM_MATERIAS,
    MENSAGEM_CONTA_INVALIDA: MENSAGEM_CONTA_INVALIDA,
    listarMaterias: listarMaterias,
    acharMateria: acharMateria,
    temasMateria: temasMateria,
    perguntasMateria: perguntasMateria,
    intencaoEnem: intencaoEnem,
    responderEnem: responderEnem,
    resolverContaEnem: resolverContaEnem
  };
});

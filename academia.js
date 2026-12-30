/* J.A.R.V.I.S. Nova — Modo Academia (puro, UMD).
 *
 * Academia dentro de Estudo/Cultura: escolhe o foco do treino, monta a sessão
 * com exercícios por foco, reaproveita os treinos prontos de cultura.js, mostra
 * o exercício atual, avança para o próximo, descreve o movimento para a voz e
 * diz qual termo buscar para a imagem. Não toca em DOM, rede nem em IA: a tela,
 * a voz e o armazenamento no aparelho chamam estas funções.
 *
 * Voz: “modo academia”, “treino de peito”, “próximo exercício”, “qual o
 * exercício atual” e “parar treino”.
 */
(function (raiz, fabrica) {
  var api = fabrica(raiz);
  if (typeof module === 'object' && module.exports) module.exports = api;
  if (raiz) raiz.AcademiaJarvis = api;
})(typeof window !== 'undefined' ? window : (typeof globalThis !== 'undefined' ? globalThis : null), function (raiz) {
  'use strict';

  var FOCOS = [
    { id: 'corpo todo', nome: 'Corpo todo', desc: 'Treino completo com exercícios de várias regiões do corpo.' },
    { id: 'peito', nome: 'Peito', desc: 'Flexões e apoios para fortalecer o peitoral.' },
    { id: 'costas', nome: 'Costas', desc: 'Remadas e extensões para as costas e a postura.' },
    { id: 'pernas', nome: 'Pernas', desc: 'Agachamentos, avanços e panturrilha para as pernas.' },
    { id: 'ombros e bracos', nome: 'Ombros e braços', desc: 'Apoios e tríceps para ombros e braços.' },
    { id: 'abdomen', nome: 'Abdômen e core', desc: 'Pranchas e abdominais para o centro do corpo.' },
    { id: 'mobilidade', nome: 'Mobilidade', desc: 'Alongamentos e movimentos para soltar as articulações.' }
  ];

  var EXERCICIOS = [
    {
      id: 'flexao', nome: 'Flexão de braço', series: '3 séries de 8 a 12 repetições', imagem: 'Push-up exercise',
      dica: 'Se precisar, apoie os joelhos no chão ou as mãos numa mesa firme.',
      focos: ['peito', 'corpo todo', 'ombros e bracos'],
      comoFazer: [
        'Apoie as mãos no chão, um pouco mais abertas que os ombros, e estique as pernas para trás.',
        'Mantenha o corpo reto da cabeça aos calcanhares e contraia o abdômen.',
        'Desça o peito até perto do chão e empurre para voltar, sem deixar o quadril cair.'
      ]
    },
    {
      id: 'flexao-inclinada', nome: 'Flexão inclinada', series: '3 séries de 8 a 12 repetições', imagem: 'Incline push-up exercise',
      dica: 'Quanto mais alto o apoio, mais fácil fica.',
      focos: ['peito', 'ombros e bracos'],
      comoFazer: [
        'Apoie as mãos na beirada de uma mesa ou bancada firme, um pouco mais abertas que os ombros.',
        'Estique as pernas para trás e mantenha o corpo reto da cabeça aos calcanhares.',
        'Desça o peito até perto do apoio e empurre para voltar.'
      ]
    },
    {
      id: 'flexao-declinada', nome: 'Flexão declinada', series: '3 séries de 8 a 10 repetições', imagem: 'Decline push-up exercise',
      dica: 'Mantenha o quadril firme; se a lombar afundar, use um apoio mais baixo.',
      focos: ['peito', 'ombros e bracos'],
      comoFazer: [
        'Apoie os pés num banco firme e as mãos no chão, um pouco mais abertas que os ombros.',
        'Mantenha o corpo reto e desça o peito até perto do chão.',
        'Empurre o chão para voltar, sem deixar o quadril cair.'
      ]
    },
    {
      id: 'flexao-pike', nome: 'Flexão pike', series: '3 séries de 6 a 10 repetições', imagem: 'Pike push-up exercise',
      dica: 'Mantenha o quadril alto durante todo o movimento.',
      focos: ['ombros e bracos', 'corpo todo'],
      comoFazer: [
        'Fique de quatro e eleve o quadril, formando um V invertido com o corpo.',
        'Desça a cabeça em direção ao chão entre as mãos, dobrando os cotovelos.',
        'Empurre o chão para voltar.'
      ]
    },
    {
      id: 'triceps-banco', nome: 'Tríceps no banco', series: '3 séries de 8 a 12 repetições', imagem: 'Tricep dip chair exercise',
      dica: 'Use um banco ou cadeira firme e encostada na parede.',
      focos: ['ombros e bracos'],
      comoFazer: [
        'Apoie as mãos na beirada de um banco firme, com os dedos apontando para a frente, e afaste o quadril do banco.',
        'Dobre os cotovelos para trás e desça o quadril até os braços formarem um ângulo reto.',
        'Empurre o banco para subir, sem forçar os ombros.'
      ]
    },
    {
      id: 'circulo-bracos', nome: 'Círculo de braços', series: '2 séries de 15 repetições para cada lado', imagem: 'Arm circles exercise',
      dica: 'Comece com círculos pequenos e aumente aos poucos.',
      focos: ['ombros e bracos', 'mobilidade'],
      comoFazer: [
        'Fique de pé com os braços estendidos na altura dos ombros.',
        'Faça círculos pequenos para a frente, aumentando devagar.',
        'Depois faça para trás, com movimentos controlados.'
      ]
    },
    {
      id: 'remada-invertida', nome: 'Remada invertida', series: '3 séries de 6 a 10 repetições', imagem: 'Inverted row exercise',
      dica: 'Use uma mesa firme ou uma barra baixa que aguente o seu peso.',
      focos: ['costas', 'corpo todo', 'ombros e bracos'],
      comoFazer: [
        'Deite sob uma barra baixa ou mesa firme e segure com as mãos na largura dos ombros.',
        'Mantenha o corpo reto e puxe o peito em direção à barra, levando os cotovelos para trás.',
        'Desça devagar até esticar os braços.'
      ]
    },
    {
      id: 'super-homem', nome: 'Super-homem', series: '3 séries de 10 a 12 repetições', imagem: 'Superman exercise back',
      dica: 'Não force a lombar: levante só até onde for confortável.',
      focos: ['costas', 'abdomen'],
      comoFazer: [
        'Deite de barriga para baixo com braços e pernas estendidos.',
        'Contraia as costas e levante braços e pernas alguns centímetros do chão.',
        'Segure por um ou dois segundos e desça devagar.'
      ]
    },
    {
      id: 'bird-dog', nome: 'Bird-dog', series: '3 séries de 8 a 10 repetições por lado', imagem: 'Bird dog exercise',
      dica: 'Imagine um copo de água nas costas: mantenha o quadril firme, sem balançar.',
      focos: ['costas', 'abdomen', 'mobilidade'],
      comoFazer: [
        'Fique de quatro com mãos sob os ombros e joelhos sob o quadril.',
        'Estenda o braço direito à frente e a perna esquerda para trás ao mesmo tempo.',
        'Segure por um ou dois segundos e troque de lado devagar.'
      ]
    },
    {
      id: 'gato-vaca', nome: 'Gato-vaca', series: '2 séries de 10 repetições lentas', imagem: 'Cat cow stretch exercise',
      dica: 'Mova a coluna devagar, uma vértebra de cada vez.',
      focos: ['mobilidade', 'costas'],
      comoFazer: [
        'Fique de quatro, com mãos sob os ombros e joelhos sob o quadril.',
        'Inspire, leve o peito à frente e o olhar para cima.',
        'Expire, arredonde as costas e olhe para o umbigo.'
      ]
    },
    {
      id: 'agachamento', nome: 'Agachamento', series: '3 séries de 10 a 15 repetições', imagem: 'Bodyweight squat exercise',
      dica: 'Mantenha os joelhos alinhados com os pés, sem deixar cair para dentro.',
      focos: ['pernas', 'corpo todo'],
      comoFazer: [
        'Fique de pé com os pés na largura dos ombros e as pontas ligeiramente para fora.',
        'Leve o quadril para trás e para baixo como se fosse sentar, mantendo o peito aberto.',
        'Desça até onde conseguir sem dor e volte empurrando o chão com os pés.'
      ]
    },
    {
      id: 'avanco', nome: 'Avanço', series: '3 séries de 8 a 10 repetições por perna', imagem: 'Lunge exercise',
      dica: 'Se o equilíbrio ficar difícil, apoie uma mão na parede.',
      focos: ['pernas', 'corpo todo'],
      comoFazer: [
        'Dê um passo à frente e desça o quadril até o joelho de trás quase tocar o chão.',
        'Mantenha o tronco reto e o joelho da frente sobre o pé.',
        'Empurre o pé da frente e volte à posição inicial; alterne as pernas.'
      ]
    },
    {
      id: 'ponte-gluteo', nome: 'Ponte de glúteo', series: '3 séries de 12 a 15 repetições', imagem: 'Glute bridge exercise',
      dica: 'Aperte os glúteos no alto por um segundo antes de descer.',
      focos: ['pernas', 'abdomen'],
      comoFazer: [
        'Deite de barriga para cima com os joelhos dobrados e os pés no chão.',
        'Empurre os pés e eleve o quadril até o corpo formar uma linha dos ombros aos joelhos.',
        'Desça devagar, sem soltar o abdômen.'
      ]
    },
    {
      id: 'panturrilha', nome: 'Elevação de panturrilha', series: '3 séries de 15 a 20 repetições', imagem: 'Calf raise exercise',
      dica: 'Faça perto de uma parede para se apoiar se precisar.',
      focos: ['pernas'],
      comoFazer: [
        'Fique de pé com os pés na largura do quadril.',
        'Suba na ponta dos pés o mais alto que conseguir.',
        'Desça devagar até os calcanhares voltarem ao chão.'
      ]
    },
    {
      id: 'prancha', nome: 'Prancha', series: '3 séries de 20 a 40 segundos', imagem: 'Plank exercise',
      dica: 'Não prenda a respiração: respire normalmente durante a prancha.',
      focos: ['abdomen', 'corpo todo'],
      comoFazer: [
        'Apoie os antebraços no chão, com os cotovelos sob os ombros.',
        'Estique as pernas e mantenha o corpo reto, da cabeça aos calcanhares.',
        'Contraia o abdômen e os glúteos e segure o tempo indicado.'
      ]
    },
    {
      id: 'prancha-lateral', nome: 'Prancha lateral', series: '3 séries de 15 a 30 segundos por lado', imagem: 'Side plank exercise',
      dica: 'Se ficar difícil, apoie o joelho de baixo no chão.',
      focos: ['abdomen', 'ombros e bracos'],
      comoFazer: [
        'Deite de lado e apoie o antebraço no chão, com o cotovelo sob o ombro.',
        'Eleve o quadril até o corpo formar uma linha reta.',
        'Segure o tempo indicado e troque de lado.'
      ]
    },
    {
      id: 'abdominal', nome: 'Abdominal', series: '3 séries de 10 a 15 repetições', imagem: 'Crunch exercise',
      dica: 'Não puxe o pescoço com as mãos: leve só os ombros do chão.',
      focos: ['abdomen'],
      comoFazer: [
        'Deite de barriga para cima com os joelhos dobrados e as mãos na cabeça ou cruzadas no peito.',
        'Contraia o abdômen e leve os ombros do chão, olhando para cima.',
        'Desça devagar, controlando a volta.'
      ]
    },
    {
      id: 'elevacao-pernas', nome: 'Elevação de pernas', series: '3 séries de 8 a 12 repetições', imagem: 'Leg raise exercise',
      dica: 'Se a lombar reclamar, dobre os joelhos e faça a versão mais curta.',
      focos: ['abdomen'],
      comoFazer: [
        'Deite de barriga para cima com as pernas estendidas e as mãos ao lado do corpo.',
        'Contraia o abdômen e levante as pernas até ficarem perpendiculares ao chão.',
        'Desça devagar, sem deixar os pés tocarem o chão de uma vez.'
      ]
    },
    {
      id: 'polichinelo', nome: 'Polichinelo', series: '3 séries de 30 a 60 segundos', imagem: 'Jumping jack exercise',
      dica: 'Pule num ritmo que dê para conversar; pare se sentir falta de ar forte.',
      focos: ['corpo todo', 'pernas', 'ombros e bracos'],
      comoFazer: [
        'Fique de pé com os pés juntos e os braços ao lado do corpo.',
        'Pule abrindo as pernas enquanto os braços sobem acima da cabeça.',
        'Pule de volta à posição inicial, num ritmo constante.'
      ]
    },
    {
      id: 'rotacao-pescoco', nome: 'Rotação de pescoço', series: '2 séries de 5 repetições para cada lado', imagem: 'Neck rotation stretch exercise',
      dica: 'Faça o movimento devagar e pare se sentir tontura ou dor.',
      focos: ['mobilidade'],
      comoFazer: [
        'Sente-se ou fique de pé com a coluna ereta.',
        'Gire a cabeça devagar para um lado, olhando por cima do ombro.',
        'Volte ao centro e gire para o outro lado, sem forçar.'
      ]
    },
    {
      id: 'alongamento-posterior', nome: 'Alongamento posterior', series: '2 séries de 20 a 30 segundos por perna', imagem: 'Hamstring stretch exercise',
      dica: 'Mantenha o joelho levemente solto, sem travar.',
      focos: ['mobilidade', 'pernas'],
      comoFazer: [
        'Sente-se ou fique de pé e estenda uma perna à frente, com o calcanhar apoiado.',
        'Incline o tronco à frente mantendo as costas retas até sentir o alongamento atrás da coxa.',
        'Segure o tempo indicado e troque de perna.'
      ]
    }
  ];

  var ALIASES_FOCO = {
    'corpo todo': 'corpo todo', 'corpo inteiro': 'corpo todo', 'completo': 'corpo todo', 'full body': 'corpo todo',
    'peito': 'peito', 'peitoral': 'peito',
    'costas': 'costas', 'dorsal': 'costas', 'dorsais': 'costas',
    'perna': 'pernas', 'pernas': 'pernas', 'gluteo': 'pernas', 'gluteos': 'pernas', 'inferiores': 'pernas',
    'ombro': 'ombros e bracos', 'ombros': 'ombros e bracos', 'braco': 'ombros e bracos', 'bracos': 'ombros e bracos',
    'ombros e bracos': 'ombros e bracos', 'superiores': 'ombros e bracos',
    'abdomen': 'abdomen', 'abdominal': 'abdomen', 'abdominais': 'abdomen', 'core': 'abdomen', 'abdomen e core': 'abdomen',
    'mobilidade': 'mobilidade', 'alongamento': 'mobilidade', 'alongamentos': 'mobilidade'
  };

  function normalizar(t) {
    return String(t == null ? '' : t).toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '')
      .replace(/[^a-z0-9]+/g, ' ').replace(/\s+/g, ' ').trim();
  }

  function focoNome(id) {
    for (var i = 0; i < FOCOS.length; i++) if (FOCOS[i].id === id) return FOCOS[i].nome;
    return '';
  }

  function focoDoTexto(texto) {
    var n = normalizar(texto);
    if (!n) return '';
    if (ALIASES_FOCO[n]) return ALIASES_FOCO[n];
    var chaves = Object.keys(ALIASES_FOCO).sort(function (a, b) { return b.length - a.length; });
    for (var i = 0; i < chaves.length; i++) {
      var alvo = chaves[i].replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
      if (new RegExp('(^| )' + alvo + '( |$)').test(n)) return ALIASES_FOCO[chaves[i]];
    }
    return '';
  }

  function copiarExercicio(e) {
    return {
      id: e.id, nome: e.nome, series: e.series || '', comoFazer: (e.comoFazer || []).slice(),
      dica: e.dica || '', imagem: e.imagem || ''
    };
  }

  function exerciciosDoFoco(foco) {
    var id = focoDoTexto(foco) || foco;
    var lista = [];
    for (var i = 0; i < EXERCICIOS.length; i++) {
      if (EXERCICIOS[i].focos.indexOf(id) >= 0) lista.push(copiarExercicio(EXERCICIOS[i]));
    }
    return lista;
  }

  function treinosDeCultura(nivel) {
    var c = raiz && raiz.CulturaJarvis;
    if (!c || typeof c.treino !== 'function') return [];
    var lista = c.treino(nivel || '') || [];
    var saida = [];
    for (var i = 0; i < lista.length; i++) {
      var t = lista[i];
      saida.push({
        nome: t.nome, nivel: t.nivel, duracao: t.duracao,
        exercicios: (t.exercicios || []).slice(), origem: 'cultura'
      });
    }
    return saida;
  }

  function criarSessao(opcoes) {
    var o = opcoes || {};
    if (o.treino) {
      var alvo = normalizar(o.treino);
      var achado = null;
      var treinos = treinosDeCultura('');
      for (var i = 0; i < treinos.length; i++) {
        var nome = normalizar(treinos[i].nome);
        if (nome === alvo || nome.indexOf(alvo) >= 0) { achado = treinos[i]; break; }
      }
      if (!achado) return { ok: false, erro: 'Treino não encontrado no acervo local.' };
      var itens = achado.exercicios.map(function (texto, indice) {
        return {
          id: 'cultura-' + indice, nome: texto,
          series: 'Treino ' + achado.nome + ' (' + achado.duracao + ' min, nível ' + achado.nivel + ')',
          comoFazer: [texto],
          dica: 'Siga o tempo ou as repetições indicados e descanse se precisar.',
          imagem: ''
        };
      });
      if (!itens.length) return { ok: false, erro: 'Treino sem exercícios no acervo local.' };
      return { ok: true, foco: 'acervo local', origem: 'cultura', treino: achado.nome, indice: 0, exercicios: itens };
    }
    var foco = focoDoTexto(o.foco) || 'corpo todo';
    var lista = exerciciosDoFoco(foco);
    if (!lista.length) return { ok: false, erro: 'Não há exercícios para esse foco.' };
    return { ok: true, foco: foco, origem: 'foco', treino: '', indice: 0, exercicios: lista };
  }

  function exercicioAtual(sessao) {
    if (!sessao || !sessao.exercicios || !sessao.exercicios.length) return null;
    var i = sessao.indice || 0;
    if (i < 0) i = 0;
    if (i >= sessao.exercicios.length) i = sessao.exercicios.length - 1;
    return sessao.exercicios[i];
  }

  function proximoExercicio(sessao) {
    if (!sessao || !sessao.ok || !sessao.exercicios || !sessao.exercicios.length) {
      return {
        ok: false, erro: 'Nenhum treino ativo.', sessao: sessao || null, exercicio: null,
        acabou: false, mensagem: 'Nenhum treino ativo. Diga “treino de peito” para começar.'
      };
    }
    var total = sessao.exercicios.length;
    if (sessao.indice >= total - 1) {
      return {
        ok: true, sessao: sessao, exercicio: sessao.exercicios[total - 1], acabou: true,
        mensagem: 'Treino concluído: ' + total + ' exercício(s) feitos.'
      };
    }
    var nova = {
      ok: true, foco: sessao.foco, origem: sessao.origem, treino: sessao.treino || '',
      indice: sessao.indice + 1, exercicios: sessao.exercicios
    };
    var ex = nova.exercicios[nova.indice];
    return {
      ok: true, sessao: nova, exercicio: ex, acabou: false,
      mensagem: 'Exercício ' + (nova.indice + 1) + ' de ' + total + ': ' + ex.nome + '.'
    };
  }

  function descreverExercicio(ex) {
    if (!ex) return '';
    var partes = [ex.nome + '.'];
    if (ex.series) partes.push(ex.series + '.');
    (ex.comoFazer || []).forEach(function (passo, i) { partes.push((i + 1) + '. ' + passo); });
    if (ex.dica) partes.push('Dica: ' + ex.dica);
    return partes.join(' ');
  }

  function fraseSessao(sessao) {
    if (!sessao || !sessao.exercicios || !sessao.exercicios.length) return 'Nenhum treino ativo.';
    var atual = exercicioAtual(sessao);
    var titulo = sessao.origem === 'cultura'
      ? ('Treino do acervo local: ' + sessao.treino + '.')
      : (sessao.origem === 'semanal' && sessao.treino
        ? ('Treino da semana: ' + sessao.treino + '.')
        : ('Treino de ' + (focoNome(sessao.foco) || sessao.foco) + '.'));
    return titulo + ' Exercício ' + ((sessao.indice || 0) + 1) + ' de ' + sessao.exercicios.length + ': ' + atual.nome + '.';
  }

  function consultaImagem(ex) {
    if (!ex) return '';
    if (ex.imagem) return ex.imagem;
    return String(ex.nome || '').replace(/^\d+\s*(s|seg|min|minutos)\s+de\s+/i, '').replace(/^\d+\s+/i, '')
      .replace(/\s*\([^)]*\)/g, '').trim() || String(ex.nome || '');
  }

  function intencaoAcademia(texto) {
    var n = normalizar(texto).replace(/^(?:jarvis|jarves|jervis|gervis|garvis|charvis|jarbis|jarvez|jarvs|jarvi) /, '');
    if (!n) return null;
    if (/^(?:parar|encerrar|sair do|finalizar|cancelar) (?:o )?treino$/.test(n) || /^(?:parar|encerrar) (?:o )?modo academia$/.test(n)) {
      return { acao: 'parar', foco: '' };
    }
    if (/^(?:proximo|proxima) (?:exercicio|movimento)$/.test(n) || /^(?:avancar|pular|passar) (?:o )?(?:exercicio|movimento)$/.test(n) || /^(?:proximo|avancar)$/.test(n)) {
      return { acao: 'proximo', foco: '' };
    }
    if (/^(?:qual (?:e )?o )?exercicio atual$/.test(n) || /^(?:repetir|repete|qual o) (?:o )?exercicio(?: atual)?$/.test(n) || /^(?:o que faco agora|qual o exercicio)$/.test(n)) {
      return { acao: 'atual', foco: '' };
    }
    if (/^(?:abrir|abre|abra|entrar|entra|ir para|vai para|mostrar|mostra|exibir|exibe) (?:o |a )?(?:modo )?academia$/.test(n) || /^(?:modo academia|academia)$/.test(n)) {
      return { acao: 'abrir', foco: '' };
    }
    var mt = n.match(/^(?:(?:quero|vamos|bora) )?(?:fazer |iniciar |comecar |comeca |montar |monta )?(?:um |o )?treino(?: de| para| do| da| no| na)?(?: (.*))?$/);
    if (mt) {
      var resto = mt[1] || '';
      var focoT = focoDoTexto(resto);
      if (focoT) return { acao: 'treino', foco: focoT };
      if (!resto || /^(?:hoje|agora|rapido|em casa|completo|para mim)$/.test(resto)) {
        return { acao: 'treino', foco: 'corpo todo' };
      }
      return null;
    }
    if (/^(?:treinar|malhar|treino)$/.test(n)) return { acao: 'treino', foco: 'corpo todo' };
    var mf = n.match(/^(?:(?:quero|vamos|bora) )?(?:treinar|malhar)(?: (?:o |a |os |as )?(.*))?$/);
    if (mf) {
      var foco2 = focoDoTexto(mf[1] || '');
      if (foco2) return { acao: 'treino', foco: foco2 };
      if (!mf[1]) return { acao: 'treino', foco: 'corpo todo' };
    }
    return null;
  }

  function sessaoParaMapa(sessao) {
    if (!sessao || !sessao.ok || !sessao.exercicios || !sessao.exercicios.length) return null;
    return {
      foco: sessao.foco || '', origem: sessao.origem || 'foco', treino: sessao.treino || '',
      indice: sessao.indice || 0,
      exercicios: sessao.exercicios.map(function (e) {
        return {
          id: e.id, nome: e.nome, series: e.series || '',
          comoFazer: (e.comoFazer || []).slice(), dica: e.dica || '', imagem: e.imagem || ''
        };
      })
    };
  }

  function sessaoDeMapa(mapa) {
    if (!mapa || typeof mapa !== 'object' || !Array.isArray(mapa.exercicios) || !mapa.exercicios.length) return null;
    var ex = [];
    for (var i = 0; i < mapa.exercicios.length; i++) {
      var e = mapa.exercicios[i];
      if (!e || typeof e !== 'object' || typeof e.nome !== 'string' || !e.nome.trim()) return null;
      ex.push({
        id: String(e.id || ('importado-' + i)), nome: e.nome, series: String(e.series || ''),
        comoFazer: Array.isArray(e.comoFazer) ? e.comoFazer.map(String) : [],
        dica: String(e.dica || ''), imagem: String(e.imagem || '')
      });
    }
    var indice = typeof mapa.indice === 'number' && isFinite(mapa.indice) ? Math.floor(mapa.indice) : 0;
    if (indice < 0) indice = 0;
    if (indice >= ex.length) indice = ex.length - 1;
    return {
      ok: true, foco: String(mapa.foco || 'corpo todo'), origem: String(mapa.origem || 'foco'),
      treino: String(mapa.treino || ''), indice: indice, exercicios: ex
    };
  }

  return {
    FOCOS: FOCOS,
    EXERCICIOS: EXERCICIOS,
    normalizar: normalizar,
    focos: function () {
      return FOCOS.map(function (f) { return { id: f.id, nome: f.nome, desc: f.desc }; });
    },
    focoNome: focoNome,
    focoDoTexto: focoDoTexto,
    exercicio: function (id) {
      var alvo = normalizar(id);
      for (var i = 0; i < EXERCICIOS.length; i++) {
        if (normalizar(EXERCICIOS[i].id) === alvo || normalizar(EXERCICIOS[i].nome) === alvo) return copiarExercicio(EXERCICIOS[i]);
      }
      return null;
    },
    exerciciosDoFoco: exerciciosDoFoco,
    treinosDeCultura: treinosDeCultura,
    criarSessao: criarSessao,
    exercicioAtual: exercicioAtual,
    proximoExercicio: proximoExercicio,
    descreverExercicio: descreverExercicio,
    fraseSessao: fraseSessao,
    consultaImagem: consultaImagem,
    intencaoAcademia: intencaoAcademia,
    sessaoParaMapa: sessaoParaMapa,
    sessaoDeMapa: sessaoDeMapa
  };
});

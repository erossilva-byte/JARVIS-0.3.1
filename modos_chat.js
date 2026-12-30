/* J.A.R.V.I.S. Nova — Modos de conversa (puro, UMD).
 *
 * Modos do JARVIS na Área de Chat: Normal (padrão), Estudo, Personal (Academia),
 * ENEM e Investimento. Define nome, postura, sugestões e a detecção simples de
 * assunto que troca para Personal com aviso. Não toca em DOM nem em IA.
 * Os ids e textos são os mesmos de `modos_chat.dart` no celular.
 */
(function (raiz, fabrica) {
  var api = fabrica();
  if (typeof module === 'object' && module.exports) module.exports = api;
  if (raiz) raiz.ModosChatJarvis = api;
})(typeof window !== 'undefined' ? window : (typeof globalThis !== 'undefined' ? globalThis : null), function () {
  'use strict';

  var PADRAO = 'normal';
  var MODOS = [
    {
      id: 'normal',
      nome: 'Normal',
      descricao: 'Conversa geral do JARVIS.',
      sugestoes: ['Bom dia', 'Que horas são?', 'Como está o tempo?', 'Conte uma piada']
    },
    {
      id: 'estudo',
      nome: 'Estudo',
      descricao: 'O JARVIS ensina e aprofunda o assunto.',
      sugestoes: ['Me explique fotossíntese', 'Resuma a Revolução Francesa', 'Crie um quiz de frações']
    },
    {
      id: 'personal',
      nome: 'Personal',
      descricao: 'O JARVIS conversa sobre academia e monta treinos.',
      sugestoes: ['Meu foco é perder peso', 'Quero treinos dedicados para calistenia', 'Monta meu treino']
    },
    {
      id: 'enem',
      nome: 'ENEM',
      descricao: 'O JARVIS foca no ENEM e na redação.',
      sugestoes: ['Matérias do ENEM', 'O que mais cai em Matemática?',
        'Me dá uma pergunta de Química', 'Como resolver 25% de 80?',
        'Como cai porcentagem no ENEM?', 'Corrija minha redação', 'Monte um simulado']
    },
    {
      id: 'investimento',
      nome: 'Investimento',
      descricao: 'O JARVIS explica investimentos e riscos, sem prometer rendimento.',
      sugestoes: ['Explique renda fixa e renda variável', 'O que é CDB?', 'Como funcionam juros compostos?']
    }
  ];

  function normalizarTexto(texto) {
    return String(texto == null ? '' : texto)
      .toLowerCase()
      .normalize('NFD')
      .replace(/[\u0300-\u036f]/g, '')
      .replace(/[^a-z0-9\s]/g, ' ')
      .replace(/\s+/g, ' ')
      .trim();
  }

  function listarModos() {
    return MODOS.map(function (m) {
      return { id: m.id, nome: m.nome, descricao: m.descricao, sugestoes: m.sugestoes.slice() };
    });
  }

  function modoValido(id) {
    var alvo = normalizarTexto(id);
    for (var i = 0; i < MODOS.length; i++) {
      if (MODOS[i].id === alvo) return true;
    }
    return false;
  }

  function normalizarModo(id) {
    var alvo = normalizarTexto(id);
    if (alvo === 'academia') alvo = 'personal';
    return modoValido(alvo) ? alvo : PADRAO;
  }

  function achar(id) {
    var alvo = normalizarModo(id);
    for (var i = 0; i < MODOS.length; i++) {
      if (MODOS[i].id === alvo) return MODOS[i];
    }
    return MODOS[0];
  }

  function nomeModo(id) {
    return achar(id).nome;
  }

  function sugestoesModo(id) {
    return achar(id).sugestoes.slice();
  }

  var PALAVRAS = {
    personal: ['academia', 'treino', 'treinar', 'musculacao', 'calistenia', 'exercicio', 'exercicios',
      'flexao', 'agachamento', 'hipertrofia', 'emagrecer', 'perder peso', 'ganhar massa', 'abdominal',
      'abdomen', 'series', 'repeticoes', 'personal'],
    enem: ['enem', 'redacao do enem', 'nota do enem', 'prova do enem', 'vestibular'],
    estudo: ['me explique', 'explicar', 'explicacao', 'resuma', 'resumir', 'resumo', 'flashcards',
      'quiz', 'estudar', 'estudo', 'aula', 'licao', 'conceito'],
    investimento: ['investimento', 'investir', 'renda fixa', 'renda variavel', 'cdb', 'tesouro direto',
      'acoes', 'bolsa de valores', 'dividendos', 'juros compostos', 'poupanca', 'fundo de investimento']
  };

  function contem(texto, lista) {
    for (var i = 0; i < lista.length; i++) {
      if (texto.indexOf(lista[i]) >= 0) return true;
    }
    return false;
  }

  /** Detecta o modo pelo assunto. Devolve '' quando não reconhece. */
  function detectarModoPorAssunto(texto) {
    var t = normalizarTexto(texto);
    if (!t) return '';
    if (contem(t, PALAVRAS.enem)) return 'enem';
    if (contem(t, PALAVRAS.personal)) return 'personal';
    if (contem(t, PALAVRAS.investimento)) return 'investimento';
    if (contem(t, PALAVRAS.estudo)) return 'estudo';
    return '';
  }

  function mensagemTrocaModo(modo, anterior) {
    var alvo = normalizarModo(modo);
    if (alvo === 'personal') {
      return 'Modo Personal ativado porque o assunto é academia.';
    }
    return 'Modo ' + nomeModo(alvo) + ' ativado.';
  }

  /**
   * Troca de modo pelo assunto saindo de qualquer modo.
   * Devolve o modo detectado quando é diferente do atual; '' quando não troca.
   */
  function detectarTrocaModo(texto, modoAtual) {
    var detectado = detectarModoPorAssunto(texto);
    if (!detectado) return '';
    if (normalizarModo(detectado) === normalizarModo(modoAtual)) return '';
    return detectado;
  }

  /** Rótulo do botão de voltar para o modo anterior. */
  function rotuloVoltarModo(anterior) {
    return 'Voltar ao ' + nomeModo(anterior);
  }

  /** Aviso de troca automática com a opção de voltar ao modo anterior. */
  function avisoTrocaModo(modo, anterior) {
    return mensagemTrocaModo(modo, anterior) + ' Toque em ' + nomeModo(anterior) + ' para voltar.';
  }

  function descricaoModo(id) {
    return achar(id).descricao;
  }

  /** Postura de conversa do modo: entra no prompt de sistema. Normal = ''. */
  function instrucaoModo(id) {
    var alvo = normalizarModo(id);
    if (alvo === 'normal') return '';
    if (alvo === 'estudo') {
      return 'MODO ESTUDO ATIVO: aja como um professor paciente e claro. Explique do zero, '
        + 'aprofunde o assunto pedido, use exemplos concretos, indique pré-requisitos quando '
        + 'ajudarem, pergunte se o usuário entendeu e proponha revisão ou exercício curto. '
        + 'Não vire formulário de ferramenta: converse normalmente com postura de ensino. '
        + 'Quando o pedido for resumir, criar flashcards, quiz ou plano, use as regras locais '
        + 'de estudo. Se não houver provedor de IA, avise que a explicação completa precisa dele.';
    }
    if (alvo === 'enem') {
      return 'MODO ENEM ATIVO: aja como professor focado no ENEM. Explique competências e conteúdo '
        + 'que caem no exame, resolva questões passo a passo mostrando o raciocínio, e na redação '
        + 'trate estrutura, repertório, coerência, coesão e proposta de intervenção conforme as '
        + 'regras do ENEM. Não invente edital, nota ou dado oficial; diga quando não tiver certeza. '
        + 'Se não houver provedor de IA, use as regras locais e avise que correção detalhada precisa dele.';
    }
    if (alvo === 'investimento') {
      return 'MODO INVESTIMENTO ATIVO: aja como educador financeiro. Explique conceitos, riscos, '
        + 'juros compostos, tipos de investimento, diversificação e impostos com clareza. '
        + 'Nunca prometa rendimento, nunca diga que um investimento é garantido e não faça '
        + 'recomendação individual de compra ou venda: apresente a lógica, os riscos e os pontos '
        + 'que o usuário deve verificar antes de decidir. Se não houver provedor de IA, use as regras '
        + 'locais, avise que a análise completa precisa dele e lembre que não há garantia de retorno.';
    }
    return 'MODO PERSONAL ATIVO: aja como treinador de academia e calistenia. Converse sobre '
      + 'objetivo (perder peso, ganhar massa, resistência, saúde), rotina, nível e limitações. '
      + 'Monte treinos com dias da semana, exercícios, séries e intervalos, explique a execução '
      + 'e os cuidados, e ajuste pelo que o usuário contar. Não faça diagnóstico médico nem '
      + 'trate lesão ou dor: oriente a procurar profissional de saúde e sugira adaptação leve. '
      + 'Para montar ou registrar um treino, use o modo Academia; se não houver provedor de IA, '
      + 'avise que a conversa completa precisa dele e ofereça os treinos locais.';
  }

  /**
   * Intenção de troca de modo por texto ou voz.
   * Devolve { acao: 'modo', modo: id } ou { acao: 'auto', ligada: bool } ou null.
   * “modo academia” não entra aqui: continua abrindo a tela do Modo Academia.
   */
  function intencaoModoChat(texto) {
    var n = normalizarTexto(texto)
      .replace(/^(?:jarvis|jarves|jervis|gervis|garvis|charvis|jarbis|jarvez|jarvs|jarvi) /, '');
    if (!n) return null;
    if (/^(?:desliga|desligar|desative|desativa|tira|remover) (?:a )?(?:troca|mudanca) automatica(?: de modo)?$/.test(n)
      || /^(?:desliga|desligar|desative|desativa) o modo automatico$/.test(n)) {
      return { acao: 'auto', ligada: false, modo: '' };
    }
    if (/^(?:liga|ligar|ative|ativa|ativa a) (?:a )?(?:troca|mudanca) automatica(?: de modo)?$/.test(n)
      || /^(?:liga|ligar|ative|ativa) o modo automatico$/.test(n)) {
      return { acao: 'auto', ligada: true, modo: '' };
    }
    var alvo = '';
    var m = /^(?:modo|no modo) (normal|padrao|estudo|enem|investimentos?|personal)$/.exec(n);
    if (m) alvo = m[1];
    if (!alvo) {
      m = /^(?:(?:abrir|abre|abra|entrar|entra|ir para|vai para|colocar|coloca|mudar|muda|trocar|troca|ativar|ativa|ative|usar|usa|quero|escolher|escolhe|selecionar|seleciona) (?:o |a )?modo) (normal|padrao|estudo|enem|investimentos?|personal)$/.exec(n);
      if (m) alvo = m[1];
    }
    if (!alvo) {
      m = /^(?:coloca me|muda para|troca para|vai para|entra no|entrar no) (?:o )?modo (normal|padrao|estudo|enem|investimentos?|personal)$/.exec(n);
      if (m) alvo = m[1];
    }
    if (!alvo) {
      m = /^(?:voltar|volta|volte) (?:para|pro|ao) (?:o )?(?:modo )?(normal|padrao)$/.exec(n);
      if (m) alvo = 'normal';
    }
    if (!alvo && /^(?:sair|sai|desligar|desliga) (?:do |o )?modo(?: (?:estudo|enem|investimento|personal))?$/.test(n)) {
      alvo = 'normal';
    }
    if (!alvo) return null;
    if (alvo === 'padrao' || alvo === 'investimentos') alvo = alvo === 'padrao' ? 'normal' : 'investimento';
    return { acao: 'modo', modo: alvo, ligada: true };
  }

  /** Resposta local do modo quando não há provedor de IA. Vazio no Normal. */
  function respostaLocalModo(modo, texto) {
    var alvo = normalizarModo(modo);
    if (alvo === 'normal') return '';
    if (alvo === 'estudo') {
      return 'Modo Estudo ativo. Sem provedor de IA configurado, ainda não consigo explicar o assunto '
        + 'completo. Posso usar os comandos locais de estudo (explicar, resumir, flashcards, quiz e '
        + 'plano). Para uma explicação aprofundada, configure uma chave de IA em Ajustes.';
    }
    if (alvo === 'enem') {
      return 'Modo ENEM ativo. Posso listar as matérias, sugerir temas e perguntas do ENEM e '
        + 'resolver contas passo a passo. Diga “matérias do ENEM”, “o que mais cai em Matemática?” '
        + 'ou “como resolver 25% de 80?”. Para resolver questões completas ou corrigir uma redação, '
        + 'configure um provedor de IA em Ajustes.';
    }
    if (alvo === 'investimento') {
      return 'Modo Investimento ativo. Posso explicar conceitos e calculadoras locais, mas sem '
        + 'provedor de IA configurado não faço uma análise completa. Lembrete: todo investimento '
        + 'tem riscos e não há garantia de rendimento. Configure uma chave em Ajustes para aprofundar.';
    }
    return 'Modo Personal ativo. Posso montar treinos locais: diga “treino de peito” ou '
      + '“montar treino”. Sem provedor de IA configurado, não consigo conversar sobre seu objetivo '
      + 'completo; configure uma chave em Ajustes para isso.';
  }

  return {
    MODO_PADRAO: PADRAO,
    listarModos: listarModos,
    modoValido: modoValido,
    normalizarModo: normalizarModo,
    nomeModo: nomeModo,
    sugestoesModo: sugestoesModo,
    descricaoModo: descricaoModo,
    detectarModoPorAssunto: detectarModoPorAssunto,
    detectarTrocaModo: detectarTrocaModo,
    rotuloVoltarModo: rotuloVoltarModo,
    avisoTrocaModo: avisoTrocaModo,
    mensagemTrocaModo: mensagemTrocaModo,
    instrucaoModo: instrucaoModo,
    intencaoModoChat: intencaoModoChat,
    respostaLocalModo: respostaLocalModo
  };
});

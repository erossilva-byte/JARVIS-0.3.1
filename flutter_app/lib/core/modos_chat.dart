/// Modos de conversa do JARVIS — regras puras, sem Flutter.
///
/// Normal (padrão), Estudo, Personal (Academia), ENEM e Investimento.
/// Os ids e textos são os mesmos de `modos_chat.js` no PC/web.
library;

class ModoChat {
  final String id;
  final String nome;
  final String descricao;
  final List<String> sugestoes;

  const ModoChat(this.id, this.nome, this.descricao, this.sugestoes);
}

const String modoChatPadrao = 'normal';

const List<ModoChat> modosChat = <ModoChat>[
  ModoChat('normal', 'Normal', 'Conversa geral do JARVIS.', <String>[
    'Bom dia',
    'Que horas são?',
    'Como está o tempo?',
    'Conte uma piada',
  ]),
  ModoChat('estudo', 'Estudo', 'O JARVIS ensina e aprofunda o assunto.', <String>[
    'Me explique fotossíntese',
    'Resuma a Revolução Francesa',
    'Crie um quiz de frações',
  ]),
  ModoChat('personal', 'Personal', 'O JARVIS conversa sobre academia e monta treinos.', <String>[
    'Meu foco é perder peso',
    'Quero treinos dedicados para calistenia',
    'Monta meu treino',
  ]),
  ModoChat('enem', 'ENEM', 'O JARVIS foca no ENEM e na redação.', <String>[
    'Matérias do ENEM',
    'O que mais cai em Matemática?',
    'Me dá uma pergunta de Química',
    'Como resolver 25% de 80?',
    'Como cai porcentagem no ENEM?',
    'Corrija minha redação',
    'Monte um simulado',
  ]),
  ModoChat('investimento', 'Investimento',
      'O JARVIS explica investimentos e riscos, sem prometer rendimento.', <String>[
    'Explique renda fixa e renda variável',
    'O que é CDB?',
    'Como funcionam juros compostos?',
  ]),
];

String _normalizarTexto(String? texto) {
  var t = (texto ?? '').toLowerCase();
  const de = 'áàâãäéèêëíìîïóòôõöúùûüç';
  const para = 'aaaaaeeeeiiiiooooouuuuc';
  final buffer = StringBuffer();
  for (final rune in t.runes) {
    final c = String.fromCharCode(rune);
    final i = de.indexOf(c);
    if (i >= 0) {
      buffer.write(para[i]);
    } else if (RegExp(r'[a-z0-9]').hasMatch(c)) {
      buffer.write(c);
    } else {
      buffer.write(' ');
    }
  }
  t = buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  return t;
}

List<ModoChat> listarModosChat() => List<ModoChat>.unmodifiable(modosChat);

bool modoChatValido(String? id) {
  final alvo = _normalizarTexto(id);
  return modosChat.any((m) => m.id == alvo);
}

String normalizarModoChat(String? id) {
  var alvo = _normalizarTexto(id);
  if (alvo == 'academia') alvo = 'personal';
  return modoChatValido(alvo) ? alvo : modoChatPadrao;
}

ModoChat acharModoChat(String? id) {
  final alvo = normalizarModoChat(id);
  for (final m in modosChat) {
    if (m.id == alvo) return m;
  }
  return modosChat.first;
}

String nomeModoChat(String? id) => acharModoChat(id).nome;

List<String> sugestoesModoChat(String? id) =>
    List<String>.unmodifiable(acharModoChat(id).sugestoes);

const Map<String, List<String>> _palavrasModo = <String, List<String>>{
  'personal': <String>[
    'academia', 'treino', 'treinar', 'musculacao', 'calistenia', 'exercicio',
    'exercicios', 'flexao', 'agachamento', 'hipertrofia', 'emagrecer',
    'perder peso', 'ganhar massa', 'abdominal', 'abdomen', 'series',
    'repeticoes', 'personal',
  ],
  'enem': <String>['enem', 'redacao do enem', 'nota do enem', 'prova do enem', 'vestibular'],
  'estudo': <String>[
    'me explique', 'explicar', 'explicacao', 'resuma', 'resumir', 'resumo',
    'flashcards', 'quiz', 'estudar', 'estudo', 'aula', 'licao', 'conceito',
  ],
  'investimento': <String>[
    'investimento', 'investir', 'renda fixa', 'renda variavel', 'cdb',
    'tesouro direto', 'acoes', 'bolsa de valores', 'dividendos',
    'juros compostos', 'poupanca', 'fundo de investimento',
  ],
};

bool _contem(String texto, List<String> lista) =>
    lista.any((p) => texto.contains(p));

/// Detecta o modo pelo assunto. Devolve '' quando não reconhece.
String detectarModoPorAssunto(String? texto) {
  final t = _normalizarTexto(texto);
  if (t.isEmpty) return '';
  if (_contem(t, _palavrasModo['enem']!)) return 'enem';
  if (_contem(t, _palavrasModo['personal']!)) return 'personal';
  if (_contem(t, _palavrasModo['investimento']!)) return 'investimento';
  if (_contem(t, _palavrasModo['estudo']!)) return 'estudo';
  return '';
}

String mensagemTrocaModoChat(String modo) {
  final alvo = normalizarModoChat(modo);
  if (alvo == 'personal') {
    return 'Modo Personal ativado porque o assunto é academia.';
  }
  return 'Modo ${nomeModoChat(alvo)} ativado.';
}

/// Troca de modo pelo assunto saindo de qualquer modo.
/// Devolve o modo detectado quando é diferente do atual; '' quando não troca.
String detectarTrocaModoChat(String? texto, String? modoAtual) {
  final detectado = detectarModoPorAssunto(texto);
  if (detectado.isEmpty) return '';
  if (normalizarModoChat(detectado) == normalizarModoChat(modoAtual)) return '';
  return detectado;
}

/// Rótulo do botão de voltar para o modo anterior.
String rotuloVoltarModoChat(String? anterior) =>
    'Voltar ao ${nomeModoChat(anterior)}';

/// Aviso de troca automática com a opção de voltar ao modo anterior.
String avisoTrocaModoChat(String? modo, String? anterior) =>
    '${mensagemTrocaModoChat(modo ?? '')} Toque em ${nomeModoChat(anterior)} para voltar.';

String descricaoModoChat(String? id) => acharModoChat(id).descricao;

/// Postura de conversa do modo: entra no prompt de sistema. Normal = ''.
String instrucaoModoChat(String? id) {
  final alvo = normalizarModoChat(id);
  if (alvo == 'normal') return '';
  if (alvo == 'estudo') {
    return 'MODO ESTUDO ATIVO: aja como um professor paciente e claro. Explique do zero, '
        'aprofunde o assunto pedido, use exemplos concretos, indique pré-requisitos quando '
        'ajudarem, pergunte se o usuário entendeu e proponha revisão ou exercício curto. '
        'Não vire formulário de ferramenta: converse normalmente com postura de ensino. '
        'Quando o pedido for resumir, criar flashcards, quiz ou plano, use as regras locais '
        'de estudo. Se não houver provedor de IA, avise que a explicação completa precisa dele.';
  }
  if (alvo == 'enem') {
    return 'MODO ENEM ATIVO: aja como professor focado no ENEM. Explique competências e conteúdo '
        'que caem no exame, resolva questões passo a passo mostrando o raciocínio, e na redação '
        'trate estrutura, repertório, coerência, coesão e proposta de intervenção conforme as '
        'regras do ENEM. Não invente edital, nota ou dado oficial; diga quando não tiver certeza. '
        'Se não houver provedor de IA, use as regras locais e avise que correção detalhada precisa dele.';
  }
  if (alvo == 'investimento') {
    return 'MODO INVESTIMENTO ATIVO: aja como educador financeiro. Explique conceitos, riscos, '
        'juros compostos, tipos de investimento, diversificação e impostos com clareza. '
        'Nunca prometa rendimento, nunca diga que um investimento é garantido e não faça '
        'recomendação individual de compra ou venda: apresente a lógica, os riscos e os pontos '
        'que o usuário deve verificar antes de decidir. Se não houver provedor de IA, use as regras '
        'locais, avise que a análise completa precisa dele e lembre que não há garantia de retorno.';
  }
  return 'MODO PERSONAL ATIVO: aja como treinador de academia e calistenia. Converse sobre '
      'objetivo (perder peso, ganhar massa, resistência, saúde), rotina, nível e limitações. '
      'Monte treinos com dias da semana, exercícios, séries e intervalos, explique a execução '
      'e os cuidados, e ajuste pelo que o usuário contar. Não faça diagnóstico médico nem '
      'trate lesão ou dor: oriente a procurar profissional de saúde e sugira adaptação leve. '
      'Para montar ou registrar um treino, use o modo Academia; se não houver provedor de IA, '
      'avise que a conversa completa precisa dele e ofereça os treinos locais.';
}

class IntencaoModoChat {
  final String acao;
  final String modo;
  final bool ligada;
  const IntencaoModoChat(this.acao, this.modo, this.ligada);
}

/// Intenção de troca de modo por texto ou voz.
/// “modo academia” não entra aqui: continua abrindo a tela do Modo Academia.
IntencaoModoChat? intencaoModoChat(String? texto) {
  final n = _normalizarTexto(texto).replaceFirst(
      RegExp(r'^(?:jarvis|jarves|jervis|gervis|garvis|charvis|jarbis|jarvez|jarvs|jarvi) '),
      '');
  if (n.isEmpty) return null;
  if (RegExp(r'^(?:desliga|desligar|desative|desativa|tira|remover) (?:a )?(?:troca|mudanca) automatica(?: de modo)?$')
          .hasMatch(n) ||
      RegExp(r'^(?:desliga|desligar|desative|desativa) o modo automatico$')
          .hasMatch(n)) {
    return const IntencaoModoChat('auto', '', false);
  }
  if (RegExp(r'^(?:liga|ligar|ative|ativa|ativa a) (?:a )?(?:troca|mudanca) automatica(?: de modo)?$')
          .hasMatch(n) ||
      RegExp(r'^(?:liga|ligar|ative|ativa) o modo automatico$').hasMatch(n)) {
    return const IntencaoModoChat('auto', '', true);
  }
  String alvo = '';
  RegExpMatch? m = RegExp(
          r'^(?:modo|no modo) (normal|padrao|estudo|enem|investimentos?|personal)$')
      .firstMatch(n);
  if (m != null) alvo = m.group(1)!;
  if (alvo.isEmpty) {
    m = RegExp(
            r'^(?:(?:abrir|abre|abra|entrar|entra|ir para|vai para|colocar|coloca|mudar|muda|trocar|troca|ativar|ativa|ative|usar|usa|quero|escolher|escolhe|selecionar|seleciona) (?:o |a )?modo) (normal|padrao|estudo|enem|investimentos?|personal)$')
        .firstMatch(n);
    if (m != null) alvo = m.group(1)!;
  }
  if (alvo.isEmpty) {
    m = RegExp(
            r'^(?:coloca me|muda para|troca para|vai para|entra no|entrar no) (?:o )?modo (normal|padrao|estudo|enem|investimentos?|personal)$')
        .firstMatch(n);
    if (m != null) alvo = m.group(1)!;
  }
  if (alvo.isEmpty) {
    m = RegExp(
            r'^(?:voltar|volta|volte) (?:para|pro|ao) (?:o )?(?:modo )?(normal|padrao)$')
        .firstMatch(n);
    if (m != null) alvo = 'normal';
  }
  if (alvo.isEmpty &&
      RegExp(r'^(?:sair|sai|desligar|desliga) (?:do |o )?modo(?: (?:estudo|enem|investimento|personal))?$')
          .hasMatch(n)) {
    alvo = 'normal';
  }
  if (alvo.isEmpty) return null;
  if (alvo == 'padrao') alvo = 'normal';
  if (alvo == 'investimentos') alvo = 'investimento';
  return IntencaoModoChat('modo', alvo, true);
}

/// Resposta local do modo quando não há provedor de IA. Vazia no Normal.
String respostaLocalModoChat(String? modo, String? texto) {
  final alvo = normalizarModoChat(modo);
  if (alvo == 'normal') return '';
  if (alvo == 'estudo') {
    return 'Modo Estudo ativo. Sem provedor de IA configurado, ainda não consigo explicar o assunto '
        'completo. Posso usar os comandos locais de estudo (explicar, resumir, flashcards, quiz e '
        'plano). Para uma explicação aprofundada, configure uma chave de IA em Ajustes.';
  }
  if (alvo == 'enem') {
    return 'Modo ENEM ativo. Posso listar as matérias, sugerir temas e perguntas do ENEM e '
        'resolver contas passo a passo. Diga “matérias do ENEM”, “o que mais cai em Matemática?” '
        'ou “como resolver 25% de 80?”. Para resolver questões completas ou corrigir uma redação, '
        'configure um provedor de IA em Ajustes.';
  }
  if (alvo == 'investimento') {
    return 'Modo Investimento ativo. Posso explicar conceitos e calculadoras locais, mas sem '
        'provedor de IA configurado não faço uma análise completa. Lembrete: todo investimento '
        'tem riscos e não há garantia de rendimento. Configure uma chave em Ajustes para aprofundar.';
  }
  return 'Modo Personal ativo. Posso montar treinos locais: diga “treino de peito” ou '
      '“montar treino”. Sem provedor de IA configurado, não consigo conversar sobre seu objetivo '
      'completo; configure uma chave em Ajustes para isso.';
}

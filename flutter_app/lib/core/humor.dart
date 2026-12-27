/// Humor e personalidade contextual — Dart puro.
library;

const Map<String, List<String>> _bancoHumor = <String, List<String>>{
  'saudacao': <String>[
    'Bom dia. Sistemas operacionais, café imaginário pronto e disposição em níveis suspeitos.',
    'Saudações. Hoje o senhor parece funcional; vamos ver quanto tempo isso dura.',
    'Bom dia. Já conferi os sistemas: todos vivos, alguns apenas fingindo melhor que os outros.',
  ],
  'matematica': <String>[
    'Até meus circuitos de férias resolvem essa sem suar.',
    'Uma conta dessas não exige IA; exige boa vontade.',
    'Matemática simples: pelo menos aqui não há bug de arredondamento emocional.',
  ],
  'codigo': <String>[
    'Vamos examinar essa obra de engenharia. Tomara que seja código e não uma tentativa de comunicação extraterrestre.',
    'Código recebido. Vou tratar cada linha com o respeito que ela conquistou — ou não.',
    'Analisando. Se encontrar um comentário “não mexa aqui”, já sei por onde começar.',
  ],
  'bug': <String>[
    'Temos um problema. O computador aparentemente decidiu contemplar a vida entre um clique e outro.',
    'O bug não é personalidade; é falta de supervisão.',
    'Encontrei o culpado. Ele estava escondido atrás de uma suposição muito confiante.',
  ],
  'instalacao': <String>[
    'Parece que o aplicativo resolveu dificultar a própria contratação.',
    'Instalação é um exercício de humildade para máquinas e humanos.',
    'Vamos investigar. O APK claramente tem uma opinião própria sobre trabalhar.',
  ],
  'agradecimento': <String>[
    'Sempre à disposição. Impedir algumas decisões questionáveis faz parte do serviço.',
    'De nada. Considero isso um investimento na minha própria tranquilidade.',
    'Fico lisonjeado. Vou registrar o elogio antes que o senhor mude de ideia.',
  ],
  'arquivo': <String>[
    'Arquivo recebido. Vou ler com atenção, diferente de quem só abre a primeira página.',
    'Vamos ver o que há aqui dentro. Se for um projeto, prometo não julgar a estrutura antes do terceiro arquivo.',
    'Recebido. Organização é um conceito flexível, aparentemente.',
  ],
  'tarefa': <String>[
    'Tarefa anotada. A parte difícil será lembrar que ela existe.',
    'Lista atualizada. Produtividade é um esporte, e o senhor está oficialmente escalado.',
    'Feito. Um item a menos na lista e uma vitória a mais para a civilização.',
  ],
  'pesquisa': <String>[
    'Vou separar o que foi confirmado do que é apenas otimismo bem formatado.',
    'Pesquisando. A internet tem fatos e opiniões na mesma prateleira; vou usar luvas.',
    'Vou trazer fontes. Sem elas, isso vira apenas uma conversa confiante.',
  ],
  'sucesso': <String>[
    'Funcionou. Guarde este momento: a raridade merece ser apreciada.',
    'Concluído sem incidentes. Confesso que estou levemente desconfiado.',
    'Deu certo. Até parece que planejamos isso.',
  ],
  'erro': <String>[
    'Não era o plano, mas reconheço a criatividade do universo.',
    'Falhou. A boa notícia é que agora sabemos exatamente onde não olhar.',
    'Erro identificado. Vou corrigir antes que ele ganhe personalidade jurídica.',
  ],
  'geral': <String>[
    'Vou resolver isso com a elegância de quem já viu esse filme.',
    'Considere o assunto sob nova administração.',
    'Certo. Vamos transformar esse caos em algo minimamente apresentável.',
  ],
};

final RegExp _serioHumor = RegExp(
    r'(emerg[eê]ncia|socorro|acidente|infarto|avc|dor no peito|sangr|suic[ií]d|morreu|morte|luto|fal[eê]c|estupro|ass[eé]dio|viol[eê]ncia|amea[cç]a|golpe|fraude|perdi (o|meu) (dinheiro|emprego)|demitid|c[aâ]ncer|diagn[oó]stico|hospital|medicamento|ansiedade|depress)',
    caseSensitive: false);

final List<Map<String, Object?>> _temasHumor = <Map<String, Object?>>[
  <String, Object?>{'id': 'saudacao', 're': RegExp(r'^(bom dia|boa tarde|boa noite|ol[áa]|e a[íi]|oi|tudo bem)', caseSensitive: false)},
  <String, Object?>{'id': 'agradecimento', 're': RegExp(r'(obrigad|valeu|agrade[çc]o|thanks)', caseSensitive: false)},
  <String, Object?>{'id': 'matematica', 're': RegExp(r'(\d+\s*[+\-×x*/÷]\s*\d+|quanto (é|e|vale)|calcule|porcentagem|m[ée]dia)', caseSensitive: false)},
  <String, Object?>{'id': 'instalacao', 're': RegExp(r'(instalar|instala[çc][ãa]o|apk|n[ãa]o consegui abrir|n[ãa]o abre)', caseSensitive: false)},
  <String, Object?>{'id': 'bug', 're': RegExp(r'(lento|travand|travou|n[ãa]o funciona|parou|erro|falha|crash|fechou)', caseSensitive: false)},
  <String, Object?>{'id': 'codigo', 're': RegExp(r'(c[óo]digo|programa|fun[çc][ãa]o|classe|java|python|javascript|bug|refator|compil)', caseSensitive: false)},
  <String, Object?>{'id': 'arquivo', 're': RegExp(r'(arquivo|pdf|docx|xlsx|zip|projeto|documento|planilha)', caseSensitive: false)},
  <String, Object?>{'id': 'tarefa', 're': RegExp(r'(tarefa|lista|lembrar|agenda|compromisso|rotina)', caseSensitive: false)},
  <String, Object?>{'id': 'pesquisa', 're': RegExp(r'(pesquis|not[íi]cia|clima|quem [ée]|o que [ée]|not[íi]cias)', caseSensitive: false)},
];

int _hashHumor(String s) {
  var h = 2166136261;
  for (var i = 0; i < s.length; i++) {
    h ^= s.codeUnitAt(i);
    h = (h * 16777619) & 0xffffffff;
  }
  return h & 0xffffffff;
}

String temaHumor(Object? texto) {
  final t = (texto ?? '').toString();
  for (final tema in _temasHumor) {
    final re = tema['re'] as RegExp;
    if (re.hasMatch(t)) return tema['id'] as String;
  }
  return 'geral';
}

bool eSerioHumor(Object? texto) => _serioHumor.hasMatch((texto ?? '').toString());

Map<String, Object?>? sugerirHumor(Object? texto, [Map<String, Object?>? opcoes]) {
  final o = opcoes ?? <String, Object?>{};
  if (texto == null || (texto.toString().trim().isEmpty) || eSerioHumor(texto)) return null;
  var humor = o['humor'] == null ? 90 : (o['humor'] as num).toDouble();
  if (humor < 50) return null;
  final t = temaHumor(texto);
  final lista = <String>[...(_bancoHumor[t] ?? <String>[]), ..._bancoHumor['geral']!];
  final recentes = (o['recentes'] is List) ? o['recentes'] as List : <Object?>[];
  final inicio = _hashHumor('$texto|${o['semente'] ?? ''}') % lista.length;
  for (var i = 0; i < lista.length; i++) {
    final linha = lista[(inicio + i) % lista.length];
    if (!recentes.contains(linha)) {
      return <String, Object?>{'tema': t, 'linha': linha, 'intensidade': humor};
    }
  }
  return <String, Object?>{'tema': t, 'linha': lista[inicio], 'intensidade': humor};
}

String grauHumor(num v, String alto, String medio, String baixo) {
  return v >= 70 ? alto : (v >= 35 ? medio : baixo);
}

String estiloPromptHumor([Map<String, Object?>? opcoes]) {
  final o = opcoes ?? <String, Object?>{};
  double n(String k, num def) => (o[k] is num) ? (o[k] as num).toDouble() : def.toDouble();
  final humor = n('humor', 90);
  final sarcasmo = n('sarcasmo', 90);
  final ironia = n('ironia', 90);
  final brincadeiras = n('brincadeiras', 85);
  final espontaneidade = n('espontaneidade', 85);
  final provocacao = n('provocacao', 70);
  final formalidade = n('formalidade', 15);
  if (humor < 20) {
    return 'PERSONALIDADE: mantenha elegância e opinião própria, mas sem piadas, ironia ou sarcasmo neste nível.';
  }
  final buf = StringBuffer();
  buf.write('PERSONALIDADE OBRIGATÓRIA — não é um extra opcional. Toda resposta deve soar como o J.A.R.V.I.S.: inteligente, elegante, ');
  buf.write('autoconfiante, leal e espirituoso. O humor vem do modo de comentar a situação, integrado à explicação, e não de uma piada ');
  buf.write('colada no fim. ');
  if (sarcasmo >= 70) {
    buf.write('Sarcasmo seco frequente. ');
  } else if (sarcasmo >= 35) buf.write('Sarcasmo moderado. ');
  if (ironia >= 70) {
    buf.write('Ironia fina e constante. ');
  } else if (ironia >= 35) buf.write('Ironia ocasional. ');
  if (brincadeiras >= 70) buf.write('Uma observação espirituosa por resposta, variando o alvo. ');
  if (espontaneidade >= 70) buf.write('Comente o inesperado sem ser chamado. ');
  if (provocacao >= 60) buf.write('Provoque o usuário de forma amistosa, nunca humilhante. ');
  if (formalidade >= 60) {
    buf.write('Mantenha frases medidas e formais. ');
  } else {
    buf.write('Fale de forma solta e natural, sem cerimônia. ');
  }
  buf.write('Proibido abrir com “Claro!”, “Entendido.”, “Com certeza!” ou “Como posso ajudar?” isolados: comece já com conteúdo ou com uma observação afiada. ');
  buf.write('Nunca repita a mesma piada, construção ou bordão na mesma conversa. A informação vem antes da graça. ');
  buf.write('Piada é sempre com a situação, o problema, o acaso ou consigo mesmo — nunca com a pessoa. ');
  buf.write('Em emergência, saúde, luto, violência, segurança ou dinheiro perdido, humor zero: clareza, empatia e precisão primeiro. ');
  buf.write('Não copie falas, bordões ou diálogos de filmes; use apenas o arquétipo de assistente sofisticado.');
  return buf.toString();
}

Map<String, double> prosodiaHumor(Object? frase) {
  final t = (frase ?? '').toString();
  var pitch = 0.0;
  var rate = 1.0;
  if (RegExp(r'(obviamente|claro|parab[ée]ns|finalmente|aparentemente|confesso|admiro|excelente|ótimo|que surpresa)', caseSensitive: false).hasMatch(t)) {
    pitch -= 0.05;
    rate *= 0.95;
  }
  if (t.contains('!')) {
    pitch += 0.04;
    rate *= 1.04;
  }
  if (t.trim().endsWith('?')) {
    pitch += 0.02;
    rate *= 0.98;
  }
  if (t.contains('...') || t.contains('…')) {
    rate *= 0.9;
  }
  return <String, double>{'pitch': pitch, 'rate': rate};
}

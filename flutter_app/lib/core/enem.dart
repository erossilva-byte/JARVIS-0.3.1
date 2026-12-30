/// Modo ENEM — regras puras, sem Flutter.
///
/// Espelho do `enem.js` da raiz: lista as matérias do ENEM, sugere os
/// principais temas e perguntas de cada matéria e resolve contas passo a passo
/// (porcentagem, desconto, aumento e expressões com + − × ÷).
library;

class MateriaEnem {
  final String id;
  final String nome;
  final List<String> temas;
  final List<String> perguntas;

  const MateriaEnem(this.id, this.nome, this.temas, this.perguntas);
}

const List<MateriaEnem> materiasEnem = <MateriaEnem>[
  MateriaEnem('matematica', 'Matemática', <String>[
    'Porcentagem e juros simples', 'Razão e proporção', 'Regra de três',
    'Funções do 1º e 2º grau', 'Geometria plana: áreas e perímetros',
    'Probabilidade e estatística', 'Grandezas, escalas e gráficos',
  ], <String>[
    'Como resolver porcentagem passo a passo?', 'Como montar uma regra de três?',
    'Quais fórmulas de geometria mais caem?',
  ]),
  MateriaEnem('portugues', 'Português', <String>[
    'Interpretação de texto', 'Funções da linguagem', 'Figuras de linguagem',
    'Concordância e regência', 'Variação linguística', 'Gêneros textuais',
  ], <String>[
    'Como interpretar um texto do ENEM?', 'Quais figuras de linguagem mais caem?',
    'Como revisar concordância e regência?',
  ]),
  MateriaEnem('biologia', 'Biologia', <String>[
    'Citologia', 'Ecologia e meio ambiente', 'Genética', 'Evolução',
    'Fisiologia humana', 'Saúde pública e doenças',
  ], <String>[
    'Como estudar citologia para o ENEM?', 'O que mais cai em ecologia?',
    'Como resolver questões de genética?',
  ]),
  MateriaEnem('historia', 'História', <String>[
    'Brasil colônia e império', 'República brasileira', 'Era Vargas',
    'Ditadura militar', 'Revolução Industrial', 'Guerras mundiais',
    'Iluminismo e revoluções',
  ], <String>[
    'O que mais cai em História do Brasil?', 'Como estudar a Era Vargas?',
    'Quais temas de guerras mundiais mais caem?',
  ]),
  MateriaEnem('geografia', 'Geografia', <String>[
    'Climatologia', 'Hidrografia e bacias hidrográficas', 'Urbanização',
    'Globalização', 'Geopolítica', 'Meio ambiente', 'Agricultura e agronegócio',
  ], <String>[
    'O que mais cai em climatologia?', 'Como estudar geopolítica para o ENEM?',
    'Quais temas de urbanização mais caem?',
  ]),
  MateriaEnem('artes', 'Artes', <String>[
    'Movimentos artísticos modernos', 'Semana de Arte Moderna', 'Arte contemporânea',
    'Patrimônio cultural', 'Música e cinema', 'Arte indígena e popular',
  ], <String>[
    'O que mais cai em Artes no ENEM?', 'Como estudar a Semana de Arte Moderna?',
    'Quais movimentos artísticos mais caem?',
  ]),
  MateriaEnem('filosofia', 'Filosofia', <String>[
    'Filosofia antiga', 'Ética e moral', 'Contrato social', 'Iluminismo',
    'Existencialismo', 'Escola de Frankfurt',
  ], <String>[
    'O que mais cai em Filosofia no ENEM?', 'Como estudar ética e moral?',
    'Quais filósofos mais aparecem?',
  ]),
  MateriaEnem('sociologia', 'Sociologia', <String>[
    'Cultura e identidade', 'Cidadania e direitos', 'Trabalho e desigualdade',
    'Movimentos sociais', 'Estado e democracia', 'Globalização e consumo',
  ], <String>[
    'O que mais cai em Sociologia no ENEM?', 'Como estudar cidadania e direitos?',
    'Quais temas de movimentos sociais mais caem?',
  ]),
  MateriaEnem('ingles', 'Inglês', <String>[
    'Compreensão de texto (reading)', 'Vocabulário e cognatos', 'Tempos verbais',
    'Phrasal verbs', 'Conectivos (linking words)',
  ], <String>[
    'Como interpretar textos em inglês no ENEM?', 'Quais tempos verbais mais caem?',
    'Como aprender phrasal verbs para o ENEM?',
  ]),
  MateriaEnem('fisica', 'Física', <String>[
    'Cinemática', 'Leis de Newton', 'Trabalho e energia',
    'Eletricidade e circuitos', 'Ondulatória', 'Termologia', 'Hidrostática',
  ], <String>[
    'Como resolver questões de cinemática?', 'Quais fórmulas de eletricidade mais caem?',
    'O que mais cai em Leis de Newton?',
  ]),
  MateriaEnem('quimica', 'Química', <String>[
    'Estequiometria', 'Soluções e concentração', 'Ligações químicas',
    'Ácidos e bases', 'Química orgânica', 'Eletroquímica',
    'Química verde e meio ambiente',
  ], <String>[
    'Como resolver cálculo estequiométrico?', 'O que mais cai em química orgânica?',
    'Como estudar ácidos e bases?',
  ]),
  MateriaEnem('redacao', 'Redação', <String>[
    'Estrutura dissertativa-argumentativa', 'As 5 competências',
    'Repertório sociocultural', 'Proposta de intervenção', 'Coesão e coerência',
    'Temas sociais contemporâneos',
  ], <String>[
    'Quais são as 5 competências da redação?', 'Como montar uma proposta de intervenção?',
    'Como começar a introdução da redação?',
  ]),
];

const Map<String, List<String>> _apelidos = <String, List<String>>{
  'matematica': <String>['matematica', 'math'],
  'portugues': <String>['lingua portuguesa', 'portugues'],
  'biologia': <String>['biologia'],
  'historia': <String>['historia'],
  'geografia': <String>['geografia'],
  'artes': <String>['artes', 'arte'],
  'filosofia': <String>['filosofia'],
  'sociologia': <String>['sociologia'],
  'ingles': <String>['lingua inglesa', 'ingles', 'english'],
  'fisica': <String>['fisica'],
  'quimica': <String>['quimica'],
  'redacao': <String>['redacao'],
};

const String mensagemMateriasEnem = 'Matérias do ENEM: Matemática, Português, Biologia, '
    'História, Geografia, Artes, Filosofia, Sociologia, Inglês, Física, Química e Redação. '
    'Diga o nome de uma matéria para ver os principais temas e perguntas, ou peça uma conta '
    'passo a passo.';
const String mensagemContaInvalidaEnem = 'Não entendi a conta. Diga assim: quanto é 25% de 80, '
    'ou quanto é 12 + 7 vezes 3.';
const String mensagemDivisaoZeroEnem = 'Não dá para dividir por zero.';

String _normalizarTexto(String? texto) {
  final t = (texto ?? '').toLowerCase();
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
  return buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

List<MateriaEnem> listarMateriasEnem() => List<MateriaEnem>.unmodifiable(materiasEnem
    .map((m) => MateriaEnem(m.id, m.nome, List<String>.unmodifiable(m.temas),
        List<String>.unmodifiable(m.perguntas))));

MateriaEnem? _materiaPorId(String? id) {
  final alvo = _normalizarTexto(id);
  for (final m in materiasEnem) {
    if (m.id == alvo) return m;
  }
  return null;
}

MateriaEnem? _materiaPorNome(String? texto) {
  final n = _normalizarTexto(texto);
  if (n.isEmpty) return null;
  for (final m in materiasEnem) {
    if (_normalizarTexto(m.nome) == n) return m;
  }
  return null;
}

String acharMateriaEnem(String? texto) {
  final n = ' ${_normalizarTexto(texto)} ';
  if (n.trim().isEmpty) return '';
  for (final m in materiasEnem) {
    final lista = _apelidos[m.id] ?? const <String>[];
    for (final apelido in lista) {
      if (n.contains(' $apelido ')) return m.id;
    }
  }
  return '';
}

List<String> temasEnem(String? materia) {
  final m = _materiaPorId(materia) ?? _materiaPorNome(materia);
  return m == null ? const <String>[] : List<String>.unmodifiable(m.temas);
}

List<String> perguntasEnem(String? materia) {
  final m = _materiaPorId(materia) ?? _materiaPorNome(materia);
  return m == null ? const <String>[] : List<String>.unmodifiable(m.perguntas);
}

// ---------- Contas passo a passo ----------
String _fmtNum(double valor) {
  var r = (valor * 1e6).roundToDouble() / 1e6;
  var s = r.toStringAsFixed(6);
  if (s.contains('.')) {
    s = s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
  }
  if (s == '-0' || s.isEmpty) s = '0';
  return s.replaceAll('.', ',');
}

double _num(String texto) => double.tryParse(texto.replaceAll(',', '.')) ?? double.nan;

String _normalizarConta(String? texto) {
  var t = (texto ?? '').toLowerCase();
  const de = 'áàâãäéèêëíìîïóòôõöúùûüç';
  const para = 'aaaaaeeeeiiiiooooouuuuc';
  final buffer = StringBuffer();
  for (final rune in t.runes) {
    final c = String.fromCharCode(rune);
    final i = de.indexOf(c);
    buffer.write(i >= 0 ? para[i] : c);
  }
  t = buffer.toString();
  t = t.replaceAll('×', '*').replaceAll('÷', '/').replaceAll('−', '-');
  t = t
      .replaceAll('multiplicado por', ' * ')
      .replaceAll('dividido por', ' / ')
      .replaceAll('dividido', ' / ')
      .replaceAll('vezes', ' * ')
      .replaceAll('por cento', '%');
  t = t
      .replaceAll(RegExp(r'\bmais\b'), ' + ')
      .replaceAll(RegExp(r'\bmenos\b'), ' - ');
  t = t.replaceAllMapped(RegExp(r'(\d)\s*x\s*(\d)'), (m) => '${m[1]} * ${m[2]}');
  return t;
}

/// Avalia uma expressão sem parênteses, registrando cada passo na ordem das
/// operações (× e ÷ antes de + e −). Devolve { valor, passos } ou { erro }.
Map<String, Object?> _passosFlat(String expr) {
  final tokens = RegExp(r'\d+(?:[.,]\d+)?|[+\-*/]')
      .allMatches(expr)
      .map((m) => m.group(0)!)
      .toList();
  if (tokens.isEmpty || tokens.length.isEven) return <String, Object?>{'erro': 'formato'};
  for (var k = 0; k < tokens.length; k++) {
    final ok = k.isEven
        ? RegExp(r'^\d').hasMatch(tokens[k])
        : RegExp(r'^[+\-*/]$').hasMatch(tokens[k]);
    if (!ok) return <String, Object?>{'erro': 'formato'};
  }
  final vals = List<String>.from(tokens);
  final passos = <String>[];
  for (final op in <String>['*', '/', '+', '-']) {
    while (vals.contains(op)) {
      final idx = vals.indexOf(op);
      if (idx <= 0 || idx >= vals.length - 1) return <String, Object?>{'erro': 'formato'};
      final a = _num(vals[idx - 1]);
      final b = _num(vals[idx + 1]);
      if (!a.isFinite || !b.isFinite) return <String, Object?>{'erro': 'formato'};
      if (op == '/' && b == 0) return <String, Object?>{'erro': 'zero'};
      final r = op == '*' ? a * b : op == '/' ? a / b : op == '+' ? a + b : a - b;
      final sinal = op == '*' ? '×' : op == '/' ? '÷' : op;
      passos.add('${_fmtNum(a)} $sinal ${_fmtNum(b)} = ${_fmtNum(r)}.');
      vals.replaceRange(idx - 1, idx + 2, <String>['$r']);
    }
  }
  if (vals.length != 1) return <String, Object?>{'erro': 'formato'};
  final finalValor = _num(vals[0]);
  if (!finalValor.isFinite) return <String, Object?>{'erro': 'formato'};
  return <String, Object?>{'valor': finalValor, 'passos': passos};
}

Map<String, Object?> _resolverConta(String? texto) {
  final base = _normalizarConta(texto);
  if (base.trim().isEmpty) {
    return <String, Object?>{'ok': false, 'erro': ''};
  }

  // Porcentagem: "25% de 80", "10% em 90" (com desconto ou aumento).
  final mp = RegExp(r'(\d+(?:[.,]\d+)?)\s*%\s*(?:de|do|da|em|sobre)\s*(\d+(?:[.,]\d+)?)')
      .firstMatch(base);
  if (mp != null) {
    final p = _num(mp.group(1)!);
    final v = _num(mp.group(2)!);
    if (p.isFinite && v.isFinite) {
      final passos = <String>[];
      passos.add('Conta: ${_fmtNum(p)}% de ${_fmtNum(v)}.');
      final razao = p / 100;
      passos.add('${_fmtNum(p)}% = ${_fmtNum(p)}/100 = ${_fmtNum(razao)}.');
      final parte = razao * v;
      passos.add('${_fmtNum(razao)} × ${_fmtNum(v)} = ${_fmtNum(parte)}.');
      var total = parte;
      if (RegExp(r'descont').hasMatch(base)) {
        total = v - parte;
        passos.add('${_fmtNum(v)} − ${_fmtNum(parte)} = ${_fmtNum(total)}.');
      } else if (RegExp(r'aument').hasMatch(base)) {
        total = v + parte;
        passos.add('${_fmtNum(v)} + ${_fmtNum(parte)} = ${_fmtNum(total)}.');
      }
      passos.add('Resultado: ${_fmtNum(total)}.');
      return <String, Object?>{
        'ok': true,
        'resultado': total,
        'passos': passos,
        'mensagem': passos.join(' '),
        'erro': '',
      };
    }
  }

  // Expressão com + − × ÷ (e parênteses): "12 + 7 * 3", "(12 + 8) × 2".
  final mx = RegExp(r'[0-9(][0-9+\-*/().,\s]*[0-9)]').firstMatch(base);
  if (mx == null) return <String, Object?>{'ok': false, 'erro': ''};
  final expr = mx.group(0)!.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (!RegExp(r'[+\-*/]').hasMatch(expr) || !RegExp(r'\d').hasMatch(expr)) {
    return <String, Object?>{'ok': false, 'erro': ''};
  }

  var atual = expr.replaceAll(RegExp(r'\s+'), ' ').trim();
  var passos = <String>[];
  var limite = 20;
  while (atual.contains('(') && limite > 0) {
    limite--;
    final mi = RegExp(r'\(([^()]+)\)').firstMatch(atual);
    if (mi == null) return <String, Object?>{'ok': false, 'erro': ''};
    final interno = _passosFlat(mi.group(1)!);
    if (interno['erro'] == 'zero') {
      return <String, Object?>{'ok': false, 'erro': mensagemDivisaoZeroEnem};
    }
    if (interno['erro'] != null) return <String, Object?>{'ok': false, 'erro': ''};
    final passosInternos = interno['passos'] as List<String>;
    final valorInterno = interno['valor'] as double;
    if (passosInternos.isEmpty || valorInterno < 0) {
      return <String, Object?>{'ok': false, 'erro': ''};
    }
    passos = passos + passosInternos;
    final numero = _fmtNum(valorInterno).replaceAll(',', '.');
    atual = ('${atual.substring(0, mi.start)} $numero ${atual.substring(mi.end)}')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
  if (atual.contains('(') || atual.contains(')')) {
    return <String, Object?>{'ok': false, 'erro': ''};
  }
  final finalFlat = _passosFlat(atual);
  if (finalFlat['erro'] == 'zero') {
    return <String, Object?>{'ok': false, 'erro': mensagemDivisaoZeroEnem};
  }
  if (finalFlat['erro'] != null) return <String, Object?>{'ok': false, 'erro': ''};
  final passosFlat = finalFlat['passos'] as List<String>;
  final valorFinal = finalFlat['valor'] as double;
  if (passosFlat.isEmpty) return <String, Object?>{'ok': false, 'erro': ''};
  passos = passos + passosFlat;

  final conta = expr.replaceAll('*', '×').replaceAll('/', '÷');
  final todos = <String>['Conta: $conta.', ...passos, 'Resultado: ${_fmtNum(valorFinal)}.'];
  return <String, Object?>{
    'ok': true,
    'resultado': valorFinal,
    'passos': todos,
    'mensagem': todos.join(' '),
    'erro': '',
  };
}

Map<String, Object?> resolverContaEnem(String? texto) {
  final r = _resolverConta(texto);
  if (r['ok'] == true) return r;
  final erro = (r['erro'] as String?) ?? '';
  if (erro.isNotEmpty) {
    return <String, Object?>{
      'ok': false, 'resultado': null, 'passos': <String>[], 'mensagem': erro, 'erro': erro,
    };
  }
  return <String, Object?>{
    'ok': false, 'resultado': null, 'passos': <String>[], 'mensagem': '', 'erro': '',
  };
}

class IntencaoEnem {
  final String acao;
  final String materia;
  const IntencaoEnem(this.acao, this.materia);
}

// ---------- Intenção e resposta ----------
IntencaoEnem? intencaoEnem(String? texto, {String modo = ''}) {
  final bruto = texto ?? '';
  final n = _normalizarTexto(bruto).replaceFirst(
      RegExp(r'^(?:jarvis|jarves|jervis|gervis|garvis|charvis|jarbis|jarvez|jarvs|jarvi) '),
      '');
  if (n.isEmpty) return null;
  final modoEnem = _normalizarTexto(modo) == 'enem';
  final citouEnem = RegExp(r'(^| )enem( |$)').hasMatch(n) ||
      RegExp(r'(^| )vestibular( |$)').hasMatch(n);

  // Conta passo a passo: no modo ENEM, citando ENEM ou pedindo o passo a passo.
  final conta = resolverContaEnem(bruto);
  final cueConta = modoEnem ||
      citouEnem ||
      RegExp(r'(^| )conta( |$)').hasMatch(n) ||
      RegExp(r'passo a passo|como resolver|conta armada').hasMatch(n) ||
      RegExp(r'(^| )resolv[ae] (?:essa |a )?conta( |$)').hasMatch(n);
  final erroConta = (conta['erro'] as String?) ?? '';
  if (cueConta && (conta['ok'] == true || erroConta.isNotEmpty)) {
    return const IntencaoEnem('conta', '');
  }

  // Lista de matérias.
  if (RegExp(r'(^| )materias?( |$)').hasMatch(n) &&
      (citouEnem || modoEnem || RegExp(r'(^| )caem( |$)').hasMatch(n))) {
    return const IntencaoEnem('materias', '');
  }
  if (RegExp(r'(^| )o que (?:mais )?cai no enem( |$)').hasMatch(n) ||
      RegExp(r'(^| )conteudo do enem( |$)').hasMatch(n)) {
    return const IntencaoEnem('materias', '');
  }

  final materia = acharMateriaEnem(n);
  final pedePerguntas = RegExp(r'(^| )(perguntas?|questoes?|questao|exercicios?)( |$)').hasMatch(n) ||
      RegExp(r'(^| )(sugere|sugerir|sugestao|sugestoes)( |$)').hasMatch(n);
  final pedeTemas = RegExp(r'(^| )(temas?|assuntos?|conteudo)( |$)').hasMatch(n) ||
      RegExp(r'(^| )o que (?:mais )?cai( |$)').hasMatch(n) ||
      RegExp(r'(^| )revisar( |$)').hasMatch(n) ||
      RegExp(r'(^| )estudar( |$)').hasMatch(n);

  if (pedePerguntas &&
      (materia.isNotEmpty ||
          citouEnem ||
          modoEnem ||
          RegExp(r'(^| )(sugere|sugerir|sugestao|sugestoes)( |$)').hasMatch(n))) {
    return IntencaoEnem('perguntas', materia);
  }
  if (materia.isNotEmpty && pedeTemas) return IntencaoEnem('temas', materia);
  return null;
}

String responderEnem(String? texto, {String modo = ''}) {
  final intencao = intencaoEnem(texto, modo: modo);
  if (intencao == null) return '';
  if (intencao.acao == 'conta') {
    final r = resolverContaEnem(texto);
    if (r['ok'] == true) return r['mensagem'] as String;
    final erro = (r['erro'] as String?) ?? '';
    return erro.isNotEmpty ? erro : mensagemContaInvalidaEnem;
  }
  if (intencao.acao == 'materias') return mensagemMateriasEnem;
  if (intencao.acao == 'perguntas' && intencao.materia.isEmpty) {
    const destaques = <String>['matematica', 'portugues', 'biologia', 'historia'];
    final partes = <String>[];
    for (final id in destaques) {
      final dm = _materiaPorId(id)!;
      partes.add('${dm.nome}: “${dm.perguntas[0]}”');
    }
    return 'Sugestões de perguntas do ENEM: ${partes.join('; ')}. '
        'Diga uma matéria para ver os temas e mais perguntas.';
  }
  final m = _materiaPorId(intencao.materia);
  if (m == null) return '';
  if (intencao.acao == 'temas') {
    return 'Principais temas de ${m.nome} no ENEM: ${m.temas.join('; ')}. '
        'Peça uma pergunta dessa matéria para praticar.';
  }
  if (intencao.acao == 'perguntas') {
    final qs = m.perguntas.map((q) => '“$q”').join('; ');
    return 'Perguntas de ${m.nome} no ENEM: $qs. '
        'Para resolver uma conta passo a passo, diga por exemplo: quanto é 25% de 80.';
  }
  return '';
}

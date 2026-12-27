/// Camada cognitiva determinística — Dart puro.
library;

const versaoCognicao = '1.0.0';

final RegExp _serioCognicao = RegExp(
    r'(emerg[eê]ncia|socorro|acidente|infarto|avc|dor no peito|sangr|suic[ií]d|morreu|morte|luto|fal[eê]c|estupro|ass[eé]dio|viol[eê]ncia|amea[cç]a|golpe|fraude|perdi (o|meu) (dinheiro|emprego)|demitid|c[aâ]ncer|diagn[oó]stico|hospital|medicamento|ansiedade|depress)',
    caseSensitive: false);
final RegExp _pressaCognicao = RegExp(
    r'(agora|rapido|r[aá]pido|urgente|correndo|sem tempo|depressa|ja|j[aá]|pra ontem|hoje mesmo)',
    caseSensitive: false);
final RegExp _pesquisaCognicao = RegExp(
    r'(pesquis|not[ií]cia|manchete|cota[cç][aã]o|pre[cç]o|lan[cç]amento|placar|resultado de hoje|quem ganhou|clima|temperatura|previs[aã]o|o que aconteceu|atual|recente|fonte|link)',
    caseSensitive: false);
final RegExp _calculoCognicao = RegExp(
    r'(\d+\s*[+\-×x*/÷]\s*\d+|calcule|quanto (e|é|vale)|porcentagem|m[eé]dia|soma|desconto|juros)',
    caseSensitive: false);
final RegExp _ferramentaCognicao = RegExp(
    r'(arquivo|pdf|docx|xlsx|csv|json|xml|cad|git|github|compil|teste|analise|corrija|abra|abrir|execute|rodar|liga|ligue|mensagem|alarme|lembrete|agenda|site|pesquise|baixe|instale|crie|gere|exporte)',
    caseSensitive: false);
final RegExp _referenciaCognicao = RegExp(
    r'(aquele|aquela|aquilo|isso|isto|ele|ela|mesmo|anterior|ontem|de onde paramos|continue|continuar|o que fizemos|aquele projeto|aquela fun[cç][aã]o|o mesmo)',
    caseSensitive: false);
final RegExp _informalCognicao = RegExp(
    r'(vc|voce|pra|pro|tipo|mano|cara|bagulho|m[oó]|pq|q |tbm|vlw|blz|n[aã]o sei|sei la|sla)',
    caseSensitive: false);
final RegExp _correcaoCognicao =
    RegExp(r'^(nao|n[aã]o|errado|corrig|na verdade|isso esta errado|nao e isso|n[aã]o é isso)', caseSensitive: false);
final RegExp _saudacaoCognicao =
    RegExp(r'^(bom dia|boa tarde|boa noite|ola|ol[aá]|oi|e ai|e a[ií]|tudo bem)', caseSensitive: false);
final RegExp _tarefaCognicao = RegExp(
    r'^(faz|fa[cç]a|crie|cria|gere|abra|abrir|execute|rode|analise|corrija|organize|monte|planeje|pesquise|procure|compare|explique|resuma|instale|baixe|envie|prepare|verifique)',
    caseSensitive: false);

const _paradasCognicao = <String>[
  'a', 'o', 'as', 'os', 'um', 'uma', 'de', 'da', 'do', 'das', 'dos', 'e', 'ou', 'para', 'por', 'com', 'sem', 'em', 'no', 'na', 'nos', 'nas', 'ao', 'aos', 'se',
  'que', 'como', 'qual', 'quais', 'quem', 'quando', 'onde', 'porque', 'meu', 'minha', 'seu', 'sua', 'isso', 'isto', 'aquilo', 'aquele', 'aquela',
  'ja', 'mais', 'muito', 'pouco', 'sobre', 'entre', 'depois', 'antes'
];

String normalizarCognicao(Object? t) {
  var s = t == null ? '' : t.toString();
  const acentos = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
  const sem = 'aaaaaeeeeiiiiooooouuuucn';
  final buf = StringBuffer();
  for (final ch in s.toLowerCase().split('')) {
    final i = acentos.indexOf(ch);
    buf.write(i >= 0 ? sem[i] : ch);
  }
  s = buf.toString();
  s = s.replaceAll(RegExp(r'[^a-z0-9\s]'), ' ');
  s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
  return s;
}

List<String> termosCognicao(Object? t) {
  final n = normalizarCognicao(t);
  if (n.isEmpty) return <String>[];
  return n.split(' ').where((p) => p.length > 2 && !_paradasCognicao.contains(p)).take(16).toList();
}

bool _boolCognicao(Object? v) => v == true || v == '1' || v == 1;

String _opcaoCognicao(Object? v, List<String> validos, String padrao) {
  final s = (v ?? '').toString().toLowerCase();
  return validos.contains(s) ? s : padrao;
}

Map<String, Object?> analisarCognicao(Object? texto, [Map<String, Object?>? opcoes]) {
  final o = opcoes ?? <String, Object?>{};
  final original = (texto ?? '').toString().trim();
  final n = normalizarCognicao(original);
  final palavras = n.isEmpty ? <String>[] : n.split(' ');
  final t = n;
  final serio = _boolCognicao(o['serio']) || _serioCognicao.hasMatch(t);
  final pressa = _boolCognicao(o['pressa']) || _pressaCognicao.hasMatch(t);
  final pergunta = RegExp(r'\?$').hasMatch(original) ||
      RegExp(r'^(o que|quem|qual|quais|quando|onde|como|por que|porque|quanto|voce|vc)').hasMatch(t);
  final correcao = _correcaoCognicao.hasMatch(t);
  final saudacao = _saudacaoCognicao.hasMatch(t);
  final tarefa = _tarefaCognicao.hasMatch(t) ||
      RegExp(r'(preciso que|quero que|me ajude a|pode (fazer|analisar|corrigir|organizar|pesquisar))').hasMatch(t);
  final intencao = correcao ? 'correcao' : saudacao ? 'saudacao' : tarefa ? 'tarefa' : pergunta ? 'pergunta' : 'conversa';
  var complexidade = 1;
  if (original.length > 90 ||
      palavras.length > 16 ||
      RegExp(r'(e depois|alem disso|tambem|passo a passo|compare|analise|explique|implemente|corrija|organize)').hasMatch(t)) {
    complexidade = 2;
  }
  final conectores = RegExp(r'\b(e|depois|entao|porque|mas|porem|enquanto)\b').allMatches(t).length;
  if (original.length > 220 ||
      conectores >= 3 ||
      RegExp(r'(analise|compare|implemente|corrija).*(e|depois).*(teste|valide|explique)').hasMatch(t)) {
    complexidade = 3;
  }
  final precisaPesquisa = _pesquisaCognicao.hasMatch(t);
  final precisaCalculo = _calculoCognicao.hasMatch(t);
  final precisaFerramenta = _ferramentaCognicao.hasMatch(t) ||
      (tarefa && RegExp(r'(arquivo|app|celular|computador|documento|planilha|nota|musica|volume|lanterna|alarme|lembrete)').hasMatch(t));
  final referencia = _referenciaCognicao.hasMatch(t);
  final informal = _informalCognicao.hasMatch(t);
  final ambiguidade = palavras.length <= 4 &&
      (referencia || RegExp(r'^(faz|resolve|continua|manda|abre|explica|ajuda)$').hasMatch(t)) &&
      !_boolCognicao(o['temContexto']);
  final profundidade = _opcaoCognicao(o['profundidade'], <String>['curta', 'equilibrada', 'detalhada'], complexidade >= 3 ? 'detalhada' : 'equilibrada');
  final iniciativa = _opcaoCognicao(o['iniciativa'], <String>['baixa', 'normal', 'alta'], 'normal');
  final conversa = _opcaoCognicao(o['conversa'], <String>['natural', 'objetiva'], 'natural');
  final passos = <Map<String, Object?>>[
    <String, Object?>{'id': 'compreender', 'rotulo': 'Compreender pedido, referências e risco', 'estado': 'pendente'},
    <String, Object?>{'id': 'contexto', 'rotulo': 'Reunir apenas o contexto e as memórias relevantes', 'estado': 'pendente'},
    <String, Object?>{'id': 'decidir', 'rotulo': 'Decidir entre resposta direta, cálculo, pesquisa ou ferramenta', 'estado': 'pendente'},
    <String, Object?>{'id': 'responder', 'rotulo': 'Responder com a profundidade e o tom configurados', 'estado': 'pendente'},
    <String, Object?>{'id': 'verificar', 'rotulo': 'Verificar clareza, repetição, limites e resultado', 'estado': 'pendente'},
  ];
  var confianca = 0.55;
  if (palavras.length >= 5) confianca += 0.15;
  if (!ambiguidade) confianca += 0.15;
  if (!serio) confianca += 0.05;
  if (complexidade >= 2) confianca -= 0.05;
  if (confianca < 0) confianca = 0;
  if (confianca > 0.95) confianca = 0.95;
  final resumo = '$intencao · complexidade $complexidade'
      '${serio ? ' · sensível' : ''}'
      '${pressa ? ' · pressa' : ''}'
      '${precisaPesquisa ? ' · pesquisa' : ''}'
      '${precisaFerramenta ? ' · ferramenta' : ''}';
  return <String, Object?>{
    'versao': versaoCognicao,
    'texto': original,
    'normalizado': n,
    'termos': termosCognicao(original),
    'intencao': intencao,
    'complexidade': complexidade,
    'serio': serio,
    'pressa': pressa,
    'pergunta': pergunta,
    'informal': informal,
    'referencia': referencia,
    'ambiguidade': ambiguidade,
    'precisaPesquisa': precisaPesquisa,
    'precisaCalculo': precisaCalculo,
    'precisaFerramenta': precisaFerramenta,
    'confianca': confianca,
    'profundidade': profundidade,
    'iniciativa': iniciativa,
    'conversa': conversa,
    'plano': passos,
    'resumo': resumo,
  };
}

String promptPlanoCognicao(Map<String, Object?>? a, [Map<String, Object?>? opcoes]) {
  if (a == null) return '';
  final o = opcoes ?? <String, Object?>{};
  final compacto = _boolCognicao(o['compacto']);
  final plano = (a['plano'] is List) ? a['plano'] as List : <Object?>[];
  final linhas = <String>[];
  for (var i = 0; i < plano.length; i++) {
    final p = plano[i];
    if (p is Map) linhas.add('${i + 1}. ${p['rotulo']}.');
  }
  final serio = a['serio'] == true;
  final referencia = a['referencia'] == true;
  final precisaPesquisa = a['precisaPesquisa'] == true;
  final precisaCalculo = a['precisaCalculo'] == true;
  final precisaFerramenta = a['precisaFerramenta'] == true;
  if (compacto) {
    return 'PLANO INTERNO (não mostre): ${serio ? 'assunto sensível, humor zero e empatia primeiro. ' : ''}'
        'compreenda o pedido'
        '${referencia ? ', retome a referência da conversa' : ''}'
        '${precisaPesquisa ? ', confirme informação atual com pesquisa' : ''}'
        '${precisaCalculo ? ', calcule e confira' : ''}'
        '${precisaFerramenta ? ', use somente ferramenta disponível e não finja execução' : ', responda diretamente'}'
        '; entregue o resultado e verifique antes de concluir.';
  }
  return 'PLANO COGNITIVO INTERNO — execute mentalmente, não o exiba: ${linhas.join(' ')} '
      'Complexidade ${a['complexidade']}/3; profundidade ${a['profundidade']}; iniciativa ${a['iniciativa']}. '
      '${serio ? 'Assunto sensível: humor zero, empatia e clareza primeiro. ' : ''}'
      '${a['pressa'] == true ? 'Pressa: resposta curta, sem preâmbulo. ' : ''}'
      '${a['ambiguidade'] == true ? 'Há ambiguidade real: faça no máximo uma pergunta curta e específica. ' : 'Evite perguntar o que o contexto já responde. '}'
      '${referencia ? 'Resolva pronomes e referências usando o histórico e a memória; não peça novamente o que já foi dito. ' : ''}'
      '${precisaPesquisa ? 'Informação atual: use a ferramenta de pesquisa e separe confirmado de incerto. ' : ''}'
      '${precisaCalculo ? 'Cálculo: mostre a conta ou confira o resultado antes de responder. ' : ''}'
      '${precisaFerramenta ? 'Ferramenta: escolha somente uma ação disponível; se não puder executar, diga o limite. ' : ''}'
      'Ao terminar, verifique se a resposta entrega o pedido, não repete a abertura padrão e não inventa resultado.';
}

List<Map<String, Object?>> selecionarHistoricoCognicao(List<Object?>? hist, Map<String, Object?>? a, Object? limite) {
  final lista = <Map<String, Object?>>[];
  if (hist != null) {
    for (final x in hist) {
      if (x is Map && (x['role'] == 'user' || x['role'] == 'assistant') && x['content'] is String && (x['content'] as String).isNotEmpty) {
        lista.add(Map<String, Object?>.from(x));
      }
    }
  }
  var max = 8;
  if (limite is num) {
    max = limite.toInt();
  } else {
    final p = int.tryParse(limite?.toString() ?? '');
    if (p != null) max = p;
  }
  if (max < 2) max = 2;
  if (max > 16) max = 16;
  if (lista.isEmpty) return <Map<String, Object?>>[];
  final teto = max + 4;
  final inicio = lista.length - ((a != null && a['referencia'] == true) ? (teto < 16 ? teto : 16) : max);
  final escolhidos = <int>{};
  for (var k = (inicio < 0 ? 0 : inicio); k < lista.length; k++) {
    escolhidos.add(k);
  }
  final marcados = <int>{};
  final termos = (a != null && a['termos'] is List) ? (a['termos'] as List) : <Object?>[];
  if (termos.isNotEmpty) {
    final relevantes = <Map<String, Object?>>[];
    for (var i = 0; i < lista.length; i++) {
      if (escolhidos.contains(i)) continue;
      final c = normalizarCognicao(lista[i]['content']);
      var pontos = 0;
      for (final termo in termos) {
        if (c.contains(normalizarCognicao(termo))) pontos++;
      }
      if (pontos >= 2) relevantes.add(<String, Object?>{'i': i, 'pontos': pontos});
    }
    relevantes.sort((x, y) => (y['pontos'] as int).compareTo(x['pontos'] as int));
    for (final r in relevantes.take(4)) {
      escolhidos.add(r['i'] as int);
      marcados.add(r['i'] as int);
    }
  }
  var indices = escolhidos.toList()..sort();
  while (indices.length > teto) {
    var cortado = false;
    for (var j = 0; j < indices.length - 1; j++) {
      if (!marcados.contains(indices[j])) {
        escolhidos.remove(indices[j]);
        indices.removeAt(j);
        cortado = true;
        break;
      }
    }
    if (!cortado) {
      escolhidos.remove(indices[0]);
      indices.removeAt(0);
    }
  }
  indices = escolhidos.toList()..sort();
  return indices.map((i) => lista[i]).toList();
}

String falaDoTurnoCognicao(Object? conteudo) {
  final bruto = (conteudo ?? '').toString().trim();
  if (bruto.isEmpty) return '';
  if (bruto.startsWith('{')) {
    try {
      final o = _jsonDecodeSimples(bruto);
      if (o is Map && o['fala'] is String && (o['fala'] as String).trim().isNotEmpty) {
        return (o['fala'] as String).trim();
      }
    } catch (_) {}
  }
  return bruto;
}

Object? _jsonDecodeSimples(String s) {
  // decodificador mínimo para {"fala": "..."} — evita importar dart:convert
  final m = RegExp(r'"fala"\s*:\s*"((?:[^"\\]|\\.)*)"').firstMatch(s);
  if (m == null) return null;
  var v = m.group(1) ?? '';
  v = v.replaceAll(r'\"', '"').replaceAll(r'\\', r'\').replaceAll(r'\n', '\n');
  return <String, Object?>{'fala': v};
}

Map<String, Object?> verificarRespostaCognicao(Object? fala, Map<String, Object?>? a, [Map<String, Object?>? opcoes]) {
  final o = opcoes ?? <String, Object?>{};
  final f = (fala ?? '').toString().trim();
  final problemas = <String>[];
  if (f.isEmpty) problemas.add('vazia');
  if (RegExp(r'^(claro|com certeza|entendido|sem problemas|como posso ajudar|ol[aá]|oi)[!.,;? ]*$', caseSensitive: false).hasMatch(f)) {
    problemas.add('abertura_generica');
  }
  if (RegExp(r'^(claro|com certeza|entendido)[!.,; ]+', caseSensitive: false).hasMatch(f) && f.length < 180) {
    problemas.add('abertura_generica');
  }
  if (a != null && a['serio'] == true && RegExp(r'(haha|hahaha|rsrs|piada|brincadeira|zoeira|deboche)', caseSensitive: false).hasMatch(f)) {
    problemas.add('humor_em_assunto_sensivel');
  }
  if (a != null && (a['complexidade'] is num) && (a['complexidade'] as num) >= 3 && f.length < 20) {
    problemas.add('curta_demais');
  }
  if (a != null &&
      a['precisaFerramenta'] == true &&
      o['acao'] == null &&
      RegExp(r'(ja abri|j[aá] abri|executei|acabei de|liguei|enviei|instalei|baixei|criei o arquivo)', caseSensitive: false).hasMatch(f)) {
    problemas.add('alegacao_sem_execucao');
  }
  if (o['recentes'] is List && f.isNotEmpty) {
    final nf = normalizarCognicao(f);
    final recentes = o['recentes'] as List;
    if (recentes.any((r) => normalizarCognicao(falaDoTurnoCognicao(r)) == nf)) {
      problemas.add('repetida');
    }
  }
  return <String, Object?>{
    'ok': problemas.isEmpty,
    'problemas': problemas,
    'correcao': problemas.isNotEmpty
        ? 'Revise a fala: entregue conteúdo direto, sem abertura neutra, sem alegar ação não executada e sem repetir a resposta anterior.'
        : '',
  };
}

String revisarFalaCognicao(Object? fala, Map<String, Object?>? a, Object? problemas) {
  var f = (fala ?? '').toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  final ps = (problemas is List) ? problemas : <Object?>[];
  if (ps.contains('vazia')) return 'Não consegui formular uma resposta útil agora. Pode reformular o pedido?';
  if (ps.contains('abertura_generica')) {
    f = f.replaceFirst(RegExp(r'^(claro|com certeza|entendido|sem problemas|como posso ajudar)[!.,;:\s-]+', caseSensitive: false), '');
    if (f.isNotEmpty) f = f[0].toUpperCase() + f.substring(1);
  }
  if (a != null && a['serio'] == true) {
    f = f.replaceAll(RegExp(r'\s*(haha|hahaha|rsrs)\s*', caseSensitive: false), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  }
  return f;
}

Map<String, Object?> diagnosticoCognicao() => <String, Object?>{
      'versao': versaoCognicao,
      'funcoes': <String>['analisar', 'promptPlano', 'selecionarHistorico', 'falaDoTurno', 'verificarResposta', 'revisarFala'],
      'rede': false,
      'dom': false,
    };

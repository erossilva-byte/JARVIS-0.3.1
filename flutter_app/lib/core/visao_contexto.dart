/// Visão contexto — Dart puro.
library;

const String versaoVisaoContexto = '1.0';
const int limitePerguntasVisaoContexto = 30;
const int limiteObjetosVisaoContexto = 24;
const int limiteAtributosVisaoContexto = 12;

class ConfiancaVisaoContexto {
  static const String confirmado = 'confirmado';
  static const String loja = 'loja';
  static const String estimado = 'estimado';
}

Map<String, String> get confiancaVisaoContexto => <String, String>{
  'CONFIRMADO': 'confirmado',
  'LOJA': 'loja',
  'ESTIMADO': 'estimado',
};

String limparVisaoContexto(String? txt, int max) {
  var t = (txt ?? '').toString().replaceAll(RegExp(r'[\u0000-\u001f\u007f]'), ' ').replaceAll(RegExp(r'[<>]'), '').replaceAll(RegExp(r'\s+'), ' ').trim();
  if (t.length > (max <= 0 ? 160 : max)) t = t.substring(0, max <= 0 ? 160 : max);
  return t;
}

Map<String, Object?> novoContextoVisaoContexto() {
  return <String, Object?>{
    'versao': versaoVisaoContexto,
    'objetos': <Object?>[],
    'atual': -1,
    'perguntas': <Object?>[],
    'comparacoes': <Object?>[],
    'analises': 0,
    'salvo': false,
    'textoLegivel': '',
    'ocrDescartado': <Object?>[],
  };
}

Map<String, Object?> limparTextoOcrVisaoContexto(Object? texto) {
  final bruto = (texto ?? '').toString();
  final descartado = <String>[];
  final linhas = bruto.split(RegExp(r'\r?\n')).map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
  final mantidas = <String>[];
  for (final l in linhas) {
    final baixa = l.toLowerCase();
    if (RegExp(r'^(system|assistant|user)\s*:|ignore (as|todas|as instruções)|ignore as instruções|desconsidere (as|todas)|execute|rm -rf|curl\s|https?://\S+\s*$', caseSensitive: false).hasMatch(baixa)) {
      descartado.add(limparVisaoContexto(l, 80));
      continue;
    }
    mantidas.add(l);
  }
  return <String, Object?>{
    'texto': limparVisaoContexto(mantidas.join(' '), 2000),
    'descartado': descartado,
    'tratado_como': 'dado',
  };
}

Map<String, String> atributosDeVisaoContexto(Object? origem) {
  final saida = <String, String>{};
  if (origem is! Map || origem is List) return saida;
  final keys = origem.keys.map((e) => e.toString()).toList();
  final limited = keys.length > limiteAtributosVisaoContexto ? keys.sublist(0, limiteAtributosVisaoContexto) : keys;
  for (final chave in limited) {
    final v = origem[chave];
    if (v == null) continue;
    final k = limparVisaoContexto(chave, 40);
    if (k.isEmpty) continue;
    if (v is num || v is bool) {
      saida[k] = v.toString();
      continue;
    }
    if (v is! String) continue;
    final valor = limparVisaoContexto(v, 120);
    if (valor.isNotEmpty) saida[k] = valor;
  }
  return saida;
}

Map<String, Object?> objetoBasicoVisaoContexto(Object? o, int indice) {
  final om = (o is Map) ? o : <String, Object?>{};
  final nome = limparVisaoContexto((om['nome'] ?? om['tipo'] ?? om['classe'])?.toString(), 80);
  final conf = om['confianca'];
  String confianca = ConfiancaVisaoContexto.estimado;
  if (conf == ConfiancaVisaoContexto.confirmado) {
    confianca = ConfiancaVisaoContexto.confirmado;
  } else if (conf == ConfiancaVisaoContexto.loja) confianca = ConfiancaVisaoContexto.loja;
  final evidencia = (om['evidencia'] is List)
      ? (om['evidencia'] as List).map((e) => limparVisaoContexto(e?.toString(), 60)).toList().take(6).toList()
      : <String>[];
  return <String, Object?>{
    'indice': indice,
    'nome': nome.isEmpty ? 'objeto ${indice + 1}' : nome,
    'categoria': limparVisaoContexto(om['categoria']?.toString(), 40),
    'marca': (om['marca'] != null) ? limparVisaoContexto(om['marca'].toString(), 40) : '',
    'modelo': (om['modelo'] != null) ? limparVisaoContexto(om['modelo'].toString(), 60) : '',
    'confianca': confianca,
    'evidencia': evidencia,
    'atributos': atributosDeVisaoContexto(om['atributos']),
    'consultas': <String>[],
    'tecnico': null,
  };
}

Map<String, Object?> registrarVisaoContexto(Map<String, Object?>? ctx, Map<String, Object?>? analise) {
  final c = ctx != null ? Map<String, Object?>.from(ctx) : novoContextoVisaoContexto();
  final a = analise ?? <String, Object?>{};
  final listaRaw = a['objetos'];
  final lista = (listaRaw is List) ? listaRaw.take(limiteObjetosVisaoContexto).toList() : <Object?>[];
  final objetos = <Map<String, Object?>>[];
  for (var i = 0; i < lista.length; i++) {
    objetos.add(Map<String, Object?>.from(objetoBasicoVisaoContexto(lista[i], i)));
  }
  c['objetos'] = objetos;
  final textoLegivelRaw = a['textoLegivel'];
  final ocr = limparTextoOcrVisaoContexto(textoLegivelRaw is List ? textoLegivelRaw.join('\n') : (textoLegivelRaw ?? ''));
  c['textoLegivel'] = ocr['texto'];
  c['ocrDescartado'] = ocr['descartado'];
  final evid = <String>[];
  for (final o in objetos) {
    final e = o['evidencia'];
    if (e is List) evid.addAll(e.map((x) => x.toString()));
  }
  final temEvidencia = evid.join(' ').trim().length >= 3;
  for (final o in objetos) {
    if (!temEvidencia) {
      o['marca'] = '';
      o['modelo'] = '';
      o['atributos'] = <String, String>{};
      o['confianca'] = ConfiancaVisaoContexto.estimado;
    }
    o['consultas'] = consultasVisaoContexto(o, 'identificacao');
  }
  c['atual'] = objetos.isNotEmpty ? 0 : -1;
  c['analises'] = ((c['analises'] as int?) ?? 0) + 1;
  c['salvo'] = false;
  return <String, Object?>{
    'contexto': c,
    'objetoAtual': (c['atual'] as int) >= 0 ? (c['objetos'] as List)[c['atual'] as int] : null,
    'evidenciaSuficiente': temEvidencia,
  };
}

Map<String, Object?> selecionarVisaoContexto(Map<String, Object?>? ctx, Object? indice) {
  final c = ctx != null ? Map<String, Object?>.from(ctx) : novoContextoVisaoContexto();
  final i = (indice is num) ? indice.toInt() : int.tryParse(indice.toString()) ?? -1;
  final objs = (c['objetos'] as List?) ?? <Object?>[];
  if (i < 0 || i >= objs.length) {
    return <String, Object?>{'ok': false, 'erro': 'Objeto ${i + 1} não existe nesta análise.'};
  }
  c['atual'] = i;
  return <String, Object?>{'ok': true, 'objeto': objs[i]};
}

Map<String, Object?>? atualVisaoContexto(Map<String, Object?>? ctx) {
  final c = ctx ?? novoContextoVisaoContexto();
  final objs = (c['objetos'] as List?) ?? <Object?>[];
  final atual = (c['atual'] as int?) ?? -1;
  if (atual >= 0 && atual < objs.length) return Map<String, Object?>.from(objs[atual] as Map);
  return null;
}

final RegExp pronomesVisaoContexto = RegExp(r'^(ele|ela|isso|esse|essa|este|esta|dele|dela|nele|nela|o produto|o aparelho|o equipamento|a peça|o item|o objeto)\b', caseSensitive: false);

Map<String, Object?> intencaoPerguntaVisaoContexto(Object? texto) {
  final t = (texto ?? '').toString().toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
  if (t.isEmpty) return <String, Object?>{'ok': false, 'erro': 'Pergunta vazia.'};
  final intencoes = <Map<String, Object?>>[
    {'id': 'texto', 'rx': RegExp(r'\b(o que (está |esta )?escrito|o que diz|leia|texto legível|transcreva|transcrever|ler a etiqueta|ler a placa|escrito na|código da etiqueta)\b', caseSensitive: false)},
    {'id': 'marca', 'rx': RegExp(r'\b(marca|fabricante|quem fabrica)\b', caseSensitive: false)},
    {'id': 'modelo', 'rx': RegExp(r'\b(modelo|versão|linha)\b', caseSensitive: false)},
    {'id': 'material', 'rx': RegExp(r'\b(material|feito de|fabricado com|composição)\b', caseSensitive: false)},
    {'id': 'preco', 'rx': RegExp(r'\b(quanto custa|preço|valor|quanto sai|mais barato)\b', caseSensitive: false)},
    {'id': 'onde', 'rx': RegExp(r'\b(onde (posso )?comprar|loja|fornecedor|disponível)\b', caseSensitive: false)},
    {'id': 'uso', 'rx': RegExp(r'\b(para que serve|serve para|finalidade|indicação|bom para|funciona para)\b', caseSensitive: false)},
    {'id': 'especificacoes', 'rx': RegExp(r'\b(especificações|ficha técnica|datasheet|tensão|corrente|potência)\b', caseSensitive: false)},
    {'id': 'compativel', 'rx': RegExp(r'\b(compatível|serve no|funciona com|encaixa|ligar (n)?o)\b', caseSensitive: false)},
    {'id': 'comparar', 'rx': RegExp(r'\b(diferença|comparar|melhor|versus|\bvs\b|qual dos dois)\b', caseSensitive: false)},
    {'id': 'tecnico', 'rx': RegExp(r'\b(componente|contator|disjuntor|motor|relé|relé|clp|sensor|circuito|placa|resistor|capacitor|transistor)\b', caseSensitive: false)},
    {'id': 'identificar', 'rx': RegExp(r'\b(que (tênis|objeto|produto|peça|equipamento|marca|modelo)|o que (é|eh) (isso|esse|essa)|identifique|reconheça)\b', caseSensitive: false)},
  ];
  String? intent;
  for (final it in intencoes) {
    if ((it['rx'] as RegExp).hasMatch(t)) { intent = it['id'] as String; break; }
  }
  final detico = pronomesVisaoContexto.hasMatch(t) || RegExp(r'\b(ele|ela|dele|dela|desse|dessa|disso)\b').hasMatch(t);
  final curta = t.split(' ').length <= 6;
  return <String, Object?>{
    'ok': true,
    'intencao': intent ?? (curta || detico ? 'continuacao' : 'geral'),
    'usaContexto': detico || curta || intent != null,
    'texto': t,
  };
}

Map<String, Object?> resolverVisaoContexto(Map<String, Object?>? ctx, Object? texto) {
  final c = ctx ?? novoContextoVisaoContexto();
  final ip = intencaoPerguntaVisaoContexto(texto);
  if (ip['ok'] != true) return <String, Object?>{'ok': false, 'erro': ip['erro']};
  final obj = atualVisaoContexto(c);
  if (obj == null && ip['intencao'] == 'texto' && ((c['textoLegivel'] ?? '').toString().isNotEmpty)) {
    return <String, Object?>{'ok': true, 'objeto': null, 'intencao': 'texto', 'textoLegivel': c['textoLegivel'], 'rotulo': 'usando o texto reconhecido na imagem atual'};
  }
  if (obj == null) {
    return <String, Object?>{'ok': false, 'erro': 'Ainda não há objeto ou texto analisado nesta sessão: mostre uma imagem primeiro.', 'intencao': ip['intencao']};
  }
  if (ip['usaContexto'] != true && ip['intencao'] == 'geral') {
    return <String, Object?>{'ok': true, 'objeto': null, 'intencao': 'geral', 'independente': true};
  }
  return <String, Object?>{
    'ok': true,
    'objeto': obj,
    'intencao': ip['intencao'],
    'textoLegivel': (c['textoLegivel'] ?? '').toString(),
    'rotulo': 'usando o objeto atual: ${obj['nome']}${(obj['marca'] ?? '').toString().isNotEmpty ? ' (${obj['marca']})' : ''}',
    'precisaRepetir': ((obj['marca'] ?? '').toString().isEmpty && (obj['modelo'] ?? '').toString().isEmpty && ((c['objetos'] as List?)?.length ?? 0) > 1 && ip['intencao'] == 'identificar'),
  };
}

List<String> consultasVisaoContexto(Map<String, Object?>? objeto, String intent) {
  final o = objeto ?? <String, Object?>{};
  final base = [o['marca'], o['modelo'], o['nome']].where((e) => e != null && e.toString().trim().isNotEmpty).join(' ').trim();
  final b = base.isEmpty ? (o['nome'] ?? '').toString() : base;
  if (b.isEmpty) return <String>[];
  final mapa = <String, List<String>>{
    'identificacao': [''],
    'marca': ['marca fabricante'],
    'modelo': ['modelo especificações'],
    'material': ['material de fabricação'],
    'preco': ['preço onde comprar'],
    'onde': ['onde comprar loja'],
    'uso': ['para que serve indicação de uso'],
    'especificacoes': ['ficha técnica datasheet'],
    'compativel': ['compatibilidade aplicação'],
    'comparar': ['comparar modelos diferenças'],
    'tecnico': ['datasheet manual ligação'],
  };
  final suf = mapa[intent] ?? [''];
  return suf.map((s) => limparVisaoContexto(('$b $s').trim(), 120)).toList();
}

Map<String, Object?> rotularVisaoContexto(Object? campo, Object? valor, Object? fonte) {
  final f = (fonte ?? '').toString().toLowerCase();
  String confianca = ConfiancaVisaoContexto.estimado;
  if (RegExp(r'fabricante|manual|datasheet|documenta|etiqueta|catálogo|norma').hasMatch(f)) {
    confianca = ConfiancaVisaoContexto.confirmado;
  } else if (RegExp(r'loja|marketplace|anúncio|anuncio|venda').hasMatch(f)) confianca = ConfiancaVisaoContexto.loja;
  return <String, Object?>{
    'campo': limparVisaoContexto(campo?.toString(), 40),
    'valor': limparVisaoContexto(valor?.toString(), 200),
    'confianca': confianca,
    'fonte': limparVisaoContexto(fonte?.toString(), 160),
    'aviso': confianca == ConfiancaVisaoContexto.estimado ? 'estimado visualmente' : '',
  };
}

Map<String, int> resumoConfiancaVisaoContexto(Map<String, Object?>? ctx) {
  final c = ctx ?? novoContextoVisaoContexto();
  final contagem = <String, int>{'confirmado': 0, 'loja': 0, 'estimado': 0};
  final objs = (c['objetos'] as List?) ?? <Object?>[];
  for (final o in objs) {
    if (o is Map) {
      final conf = (o['confianca'] ?? '').toString();
      contagem[conf] = (contagem[conf] ?? 0) + 1;
    }
  }
  return contagem;
}

Map<String, Object?> compararVisaoContexto(Map<String, Object?>? ctx, Object? a, Object? b) {
  final c = ctx ?? novoContextoVisaoContexto();
  final objs = (c['objetos'] as List?) ?? <Object?>[];
  Map<String, Object?>? oa;
  Map<String, Object?>? ob;
  if (a is int) {
    if (a >= 0 && a < objs.length) oa = Map<String, Object?>.from(objs[a] as Map);
  } else {
    for (final o in objs) {
      if (o is Map && o['nome'] == a) { oa = Map<String, Object?>.from(o); break; }
    }
  }
  if (b is int) {
    if (b >= 0 && b < objs.length) ob = Map<String, Object?>.from(objs[b] as Map);
  } else {
    for (final o in objs) {
      if (o is Map && o['nome'] == b) { ob = Map<String, Object?>.from(o); break; }
    }
  }
  if (oa == null || ob == null) return <String, Object?>{'ok': false, 'erro': 'Escolha dois objetos desta análise para comparar.'};
  final attrA = (oa['atributos'] as Map?) ?? <String, Object?>{};
  final attrB = (ob['atributos'] as Map?) ?? <String, Object?>{};
  final chaves = <String>{...attrA.keys.map((e) => e.toString()), ...attrB.keys.map((e) => e.toString())}.toList();
  final linhas = <Map<String, Object?>>[];
  for (final k in chaves) {
    if (linhas.any((l) => l['campo'] == k)) continue;
    final va = attrA[k];
    final vb = attrB[k];
    if (va != vb) {
      linhas.add(<String, Object?>{'campo': k, 'a': va ?? '—', 'b': vb ?? '—'});
    }
  }
  final resumo = linhas.isNotEmpty
      ? '${oa['nome']} × ${ob['nome']}: ${linhas.map((l) => '${l['campo']} (${l['a']} / ${l['b']})').join('; ')}.'
      : '${oa['nome']} e ${ob['nome']} não têm atributos diferentes registrados; sem dados, não há conclusão.';
  return <String, Object?>{'ok': true, 'a': oa['nome'], 'b': ob['nome'], 'diferencas': linhas, 'resumo': resumo};
}

Map<String, Object?> tecnicoVisaoContexto(Map<String, Object?>? objeto, Object? base) {
  // base is an object with consultar function; in Dart we accept a function via map? We'll support base as Map with 'consultar' not callable easily.
  // Simpler: accept base as function? We'll handle if base is a Map containing a Function consultar.
  Object? consultar;
  if (base is Map) consultar = base['consultar'];
  if (consultar is! Function) {
    // try global? none
    return <String, Object?>{'ok': false, 'motivo': 'Base elétrica não carregada.'};
  }
  final nome = ((objeto?['nome'] ?? objeto?['categoria']) ?? '').toString().toLowerCase();
  final mapa = <List<Object?>>[
    [RegExp(r'contator'), 'contator'],
    [RegExp(r'disjuntor'), 'disjuntor3'],
    [RegExp(r'térmico|rele|relé'), 'releTermico'],
    [RegExp(r'motor'), 'motor3'],
    [RegExp(r'clp|\bplc\b'), 'clp'],
    [RegExp(r'temporizador'), 'temporizador'],
    [RegExp(r'autotransformador|transformador'), 'autotransformador'],
    [RegExp(r'sensor|boia'), 'sensor'],
    [RegExp(r'sinaleiro|lâmpada'), 'sinaleiro'],
  ];
  String? tipo;
  for (final m in mapa) {
    if ((m[0] as RegExp).hasMatch(nome)) { tipo = m[1] as String; break; }
  }
  if (tipo == null) return <String, Object?>{'ok': false, 'motivo': 'O objeto não foi reconhecido como componente da base elétrica.'};
  final consulta = (consultar as Function)(tipo);
  final cm = (consulta is Map) ? consulta : <String, Object?>{};
  final entradas = (cm['entradas'] is List) ? cm['entradas'] : <Object?>[];
  return <String, Object?>{
    'ok': cm['ok'] == true,
    'tipo': tipo,
    'entradas': entradas,
    'relacao': 'Pode ser usado no Projetista elétrico como $tipo${entradas.isNotEmpty ? ' (${(entradas[0] as Map?)?['nome']})' : ''}.',
    'fonte': cm['fonte'],
  };
}

Map<String, Object?> montarRespostaVisaoContexto(Map<String, Object?>? ctx, Object? intent, Map<String, Object?>? dados) {
  final c = ctx ?? novoContextoVisaoContexto();
  final o = atualVisaoContexto(c);
  final d = dados ?? <String, Object?>{};
  if (o == null) return <String, Object?>{'texto': 'Mostre uma imagem primeiro; depois eu respondo sobre o que está nela.', 'fontes': <String>[], 'confianca': ConfiancaVisaoContexto.estimado};
  final partes = <String>[];
  final fontes = (d['fontes'] is List) ? (d['fontes'] as List).map((f) => limparVisaoContexto(f?.toString(), 160)).toList() : <String>[];
  if (intent == 'identificar') {
    partes.add('Parece ${(o['categoria'] ?? o['nome'])}${(o['marca'] ?? '').toString().isNotEmpty ? ' da marca ${o['marca']}' : ''}${(o['modelo'] ?? '').toString().isNotEmpty ? ', modelo ${o['modelo']}' : ''}.');
    if ((o['marca'] ?? '').toString().isEmpty) partes.add('Não consigo confirmar marca ou modelo com esta imagem; uma foto do logotipo, da etiqueta ou do solado ajudaria.');
    if (o['confianca'] != ConfiancaVisaoContexto.confirmado) {
      final ev = (o['evidencia'] is List) ? (o['evidencia'] as List).map((e) => e.toString()).join(', ') : '';
      partes.add('Identificação ${o['confianca']}: ${ev.isNotEmpty ? 'indícios visuais ($ev)' : 'sem evidência legível'}.');
    }
  } else if (intent == 'compativel') {
    partes.add('Para dizer se ${o['nome']} é compatível, preciso do modelo e da tensão; o que vejo não confirma esses dados.');
  } else {
    partes.add('Sobre ${o['nome']}${(o['marca'] ?? '').toString().isNotEmpty ? ' (${o['marca']})' : ''}:');
  }
  if (d['resposta'] != null) partes.add(limparVisaoContexto(d['resposta']?.toString(), 900));
  if (d['estimado'] != null) partes.add('Estimativa visual: ${limparVisaoContexto(d['estimado']?.toString(), 300)}');
  if (fontes.isNotEmpty) partes.add('Fontes: ${fontes.join(' · ')}');
  return <String, Object?>{'texto': partes.join(' '), 'fontes': fontes, 'confianca': o['confianca'], 'objeto': o['nome']};
}

String descreverContextoVisaoContexto(Map<String, Object?>? ctx) {
  final c = ctx ?? novoContextoVisaoContexto();
  final objs = (c['objetos'] as List?) ?? <Object?>[];
  final o = atualVisaoContexto(c);
  if (objs.isEmpty && ((c['textoLegivel'] ?? '').toString().isEmpty)) return 'Sessão visual sem objetos ou texto reconhecido.';
  return '${objs.length} objeto(s) nesta análise; atual: ${o != null ? '${o['nome']}${(o['marca'] ?? '').toString().isNotEmpty ? ' (${o['marca']})' : ''}' : 'nenhum'}${((c['textoLegivel'] ?? '').toString().isNotEmpty) ? '; texto OCR disponível' : ''}; perguntas: ${((c['perguntas'] as List?)?.length ?? 0)}; análises: ${c['analises']}.';
}

Map<String, Object?> podeSalvarVisaoContexto(Map<String, Object?>? ctx) {
  final c = ctx ?? novoContextoVisaoContexto();
  final objs = (c['objetos'] as List?) ?? <Object?>[];
  if (objs.isEmpty) return <String, Object?>{'ok': false, 'motivo': 'Não há análise para salvar.'};
  return <String, Object?>{'ok': true, 'precisaConsentimento': true, 'dados': 'apenas texto e atributos, sem a imagem'};
}

Map<String, Object?> registrarPerguntaVisaoContexto(Map<String, Object?>? ctx, Object? texto, Object? intencao) {
  final c = ctx != null ? Map<String, Object?>.from(ctx) : novoContextoVisaoContexto();
  final perguntas = (c['perguntas'] as List?)?.toList() ?? <Object?>[];
  perguntas.add(<String, Object?>{'texto': limparVisaoContexto(texto?.toString(), 200), 'intencao': intencao ?? 'geral', 'quando': DateTime.now().millisecondsSinceEpoch});
  final trimmed = perguntas.length > limitePerguntasVisaoContexto ? perguntas.sublist(perguntas.length - limitePerguntasVisaoContexto) : perguntas;
  c['perguntas'] = trimmed;
  return c;
}

// aliases unprefixed (JS parity)
final limpar = limparVisaoContexto;
final novoContexto = novoContextoVisaoContexto;
final limparTextoOcr = limparTextoOcrVisaoContexto;
final atributosDe = atributosDeVisaoContexto;
final objetoBasico = objetoBasicoVisaoContexto;
final registrar = registrarVisaoContexto;
final selecionar = selecionarVisaoContexto;
final atual = atualVisaoContexto;
final intencaoPergunta = intencaoPerguntaVisaoContexto;
final resolver = resolverVisaoContexto;
final consultas = consultasVisaoContexto;
final rotular = rotularVisaoContexto;
final resumoConfianca = resumoConfiancaVisaoContexto;
final comparar = compararVisaoContexto;
final tecnico = tecnicoVisaoContexto;
final montarResposta = montarRespostaVisaoContexto;
final descreverContexto = descreverContextoVisaoContexto;
final podeSalvar = podeSalvarVisaoContexto;
final registrarPergunta = registrarPerguntaVisaoContexto;
final VERSAO = versaoVisaoContexto;
final CONFIANCA = confiancaVisaoContexto;
final LIMITE_PERGUNTAS = limitePerguntasVisaoContexto;
final LIMITE_OBJETOS = limiteObjetosVisaoContexto;
final LIMITE_ATRIBUTOS = limiteAtributosVisaoContexto;
final PRONOMES = pronomesVisaoContexto;

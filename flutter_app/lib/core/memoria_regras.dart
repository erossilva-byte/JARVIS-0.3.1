/// Regras da memória (busca, contexto, Markdown, sincronização) — Dart puro.
library;

const int dimensoesMemoriaRegras = 128;
const int limiteMarkdownBytesMemoriaRegras = 200 * 1024;

const Map<String, String> semAcentoMemoriaRegras = <String, String>{
  'á': 'a', 'à': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a',
  'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
  'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i',
  'ó': 'o', 'ò': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o',
  'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u',
  'ç': 'c', 'ñ': 'n',
};

const List<String> vaziasMemoriaRegras = <String>[
  'a', 'o', 'as', 'os', 'um', 'uma', 'de', 'da', 'do', 'das', 'dos', 'em', 'no', 'na', 'nos', 'nas', 'por', 'para', 'com', 'que', 'e', 'ou', 'se',
  'ao', 'aos', 'ja', 'foi', 'ser', 'sua', 'seu', 'mais', 'como', 'mas', 'nao', 'meu', 'minha', 'ele', 'ela', 'isso', 'este', 'esta',
];

const Map<String, String> gruposMemoriaRegras = <String, String>{
  'programa': 'software', 'codigo': 'software', 'aplicativo': 'software', 'app': 'software',
  'casa': 'moradia', 'residencia': 'moradia', 'apartamento': 'moradia',
  'carro': 'veiculo', 'automovel': 'veiculo', 'moto': 'veiculo',
  'trabalho': 'servico', 'emprego': 'servico',
  'remedio': 'medicamento', 'medicamentos': 'medicamento',
  'treino': 'exercicio', 'academia': 'exercicio',
  'filho': 'familia', 'filha': 'familia', 'esposa': 'familia', 'marido': 'familia',
};

const Map<String, String> nomesTemaMemoriaRegras = <String, String>{
  'contextos': 'Contextos',
  'pessoas': 'Pessoas',
  'projetos': 'Projetos',
  'preferencias': 'Preferências',
  'aprendizados': 'Aprendizados',
  'rotinas': 'Rotinas',
  'gostos': 'Gostos',
  'pesquisas': 'Pesquisas',
  'objetivos': 'Objetivos',
  'estudos': 'Estudos',
  'dispositivos': 'Dispositivos',
  'mensagens': 'Conversas importantes',
};

String temaNomeMemoriaRegras(Object? id) => nomesTemaMemoriaRegras[id?.toString() ?? ''] ?? 'Contextos';

String normalizarMemoriaRegras(Object? texto) {
  final bruto = (texto ?? '').toString().toLowerCase();
  final buf = StringBuffer();
  for (var i = 0; i < bruto.length; i++) {
    final ch = bruto[i];
    final trocado = semAcentoMemoriaRegras[ch] ?? ch;
    if (RegExp(r'[a-z0-9]').hasMatch(trocado)) {
      buf.write(trocado);
    } else {
      buf.write(' ');
    }
  }
  return buf.toString().split(RegExp(r'\s+')).where((t) => t.isNotEmpty).join(' ');
}

List<String> termosDeMemoriaRegras(Object? texto) {
  final base = normalizarMemoriaRegras(texto).split(' ').where((t) => t.length > 2 && !vaziasMemoriaRegras.contains(t)).toList();
  final vistos = <String>{};
  final saida = <String>[];
  for (final termo in base) {
    final canonico = gruposMemoriaRegras[termo] ?? termo;
    if (!vistos.contains(canonico)) {
      vistos.add(canonico);
      saida.add(canonico);
    }
  }
  saida.sort();
  return saida;
}

int fnv1aMemoriaRegras(String texto) {
  var hash = 0x811c9dc5;
  for (var i = 0; i < texto.length; i++) {
    hash ^= texto.codeUnitAt(i);
    hash = (hash * 0x01000193) & 0xffffffff;
  }
  return hash & 0xffffffff;
}

List<double> embeddingMemoriaRegras(Object? texto) {
  final vetor = List<double>.filled(dimensoesMemoriaRegras, 0.0);
  for (final termo in termosDeMemoriaRegras(texto)) {
    vetor[fnv1aMemoriaRegras(termo) % dimensoesMemoriaRegras] += 1.0;
    final marcado = '^$termo\$';
    for (var i = 0; i + 3 <= marcado.length; i++) {
      vetor[fnv1aMemoriaRegras(marcado.substring(i, i + 3)) % dimensoesMemoriaRegras] += 0.5;
    }
  }
  var norma = 0.0;
  for (var j = 0; j < vetor.length; j++) {
    norma += vetor[j] * vetor[j];
  }
  norma = _sqrt(norma);
  if (norma > 0) {
    for (var k = 0; k < vetor.length; k++) {
      vetor[k] /= norma;
    }
  }
  return vetor;
}

double _sqrt(double x) {
  if (x < 0) return 0;
  return _sqrtNewton(x);
}

double _sqrtNewton(double x) {
  if (x == 0) return 0;
  double r = x;
  for (var i = 0; i < 20; i++) {
    r = (r + x / r) / 2;
  }
  return r;
}

double cossenoMemoriaRegras(List<double>? a, List<double>? b) {
  if (a == null || b == null || a.length != b.length) return 0.0;
  var soma = 0.0;
  for (var i = 0; i < a.length; i++) {
    soma += a[i] * b[i];
  }
  if (soma < -1) return -1;
  if (soma > 1) return 1;
  return soma;
}

int quandoDaNotaMemoriaRegras(Map<String, Object?>? nota, {int? agora}) {
  final valor = (nota != null && nota['atualizadaEm'] != null) ? nota['atualizadaEm'] : (nota != null ? nota['atualizado'] : null);
  if (valor is DateTime) return valor.millisecondsSinceEpoch;
  if (valor is num) {
    final n = valor.toDouble();
    if (n.isFinite && n > 0) return n.toInt();
  }
  final lido = DateTime.tryParse(valor?.toString() ?? '');
  if (lido != null) return lido.millisecondsSinceEpoch;
  return agora ?? DateTime.now().millisecondsSinceEpoch;
}

String textoDaNotaMemoriaRegras(Map<String, Object?>? nota) => (nota != null && nota['texto'] != null) ? nota['texto'].toString() : '';

List<String> tagsDaNotaMemoriaRegras(Map<String, Object?>? nota) {
  final t = nota != null ? nota['tags'] : null;
  if (t is List) return t.map((e) => e.toString()).toList();
  return <String>[];
}

Map<String, bool> _literalMemoriaRegras(Map<String, Object?> nota, List<String> termos, Map<String, bool> encontrados) {
  if (termos.isEmpty) return encontrados;
  final titulo = normalizarMemoriaRegras(nota['titulo']);
  final tags = normalizarMemoriaRegras(tagsDaNotaMemoriaRegras(nota).join(' '));
  final corpo = normalizarMemoriaRegras(textoDaNotaMemoriaRegras(nota));
  var pontos = 0.0;
  for (final termo in termos) {
    if (titulo.contains(termo)) { pontos += 1; encontrados['titulo'] = true; }
    else if (tags.contains(termo)) { pontos += 0.6; encontrados['tag'] = true; }
    else if (corpo.contains(termo)) { pontos += 0.25; encontrados['texto'] = true; }
  }
  final p = (pontos / termos.length).clamp(0.0, 1.0);
  encontrados['_pontos'] = p > 0;
  return encontrados;
}

double _recenciaMemoriaRegras(int atualizada, int agora) {
  final dias = (agora - atualizada) / 86400000.0;
  if (dias <= 0) return 1.0;
  final v = 1.0 - dias / 30.0;
  return v.clamp(0.0, 1.0);
}

String _motivoMemoriaRegras(Map<String, bool> encontrados, Map<String, Object?> nota, int agora, double similaridade, bool aceitaPorSimilaridade) {
  final partes = <String>[];
  if (encontrados['titulo'] == true) partes.add('título contém o termo');
  if (encontrados['tag'] == true) partes.add('tag correspondente');
  if (encontrados['texto'] == true) partes.add('texto contém o termo');
  if (aceitaPorSimilaridade) partes.add('termos parecidos');
  final imp = (nota['importancia'] is num) ? (nota['importancia'] as num).toInt() : 0;
  if (imp >= 2) partes.add('marcada como importante');
  final atualizada = quandoDaNotaMemoriaRegras(nota);
  if (agora - atualizada <= 3 * 86400000) partes.add('atualizada há pouco');
  final usos = (nota['usos'] is num) ? (nota['usos'] as num).toInt() : 0;
  if (usos > 0) partes.add('já usada ${usos}x');
  return partes.isNotEmpty ? partes.join(' · ') : 'nota recente';
}

List<Map<String, Object?>> buscarNotasMemoriaRegras(Object? notas, Object? consulta, {int? limite, int? agora}) {
  final lim = (limite ?? 8).clamp(1, 50);
  final agoraMs = agora ?? DateTime.now().millisecondsSinceEpoch;
  final lista = (notas is List) ? notas : <Object?>[];
  final termos = termosDeMemoriaRegras(consulta);
  if (termos.isEmpty) {
    return lista.take(lim).map((nota) => <String, Object?>{'nota': nota, 'pontuacao': 1.0, 'cosseno': 1.0, 'motivo': 'lista, sem consulta'}).toList();
  }
  final alvo = embeddingMemoriaRegras(consulta);
  final resultados = <Map<String, Object?>>[];
  for (final notaRaw in lista) {
    if (notaRaw is! Map) continue;
    final nota = Map<String, Object?>.from(notaRaw);
    final vetor = embeddingMemoriaRegras('${nota['titulo'] ?? ''} ${tagsDaNotaMemoriaRegras(nota).join(' ')} ${textoDaNotaMemoriaRegras(nota)}');
    final similaridade = cossenoMemoriaRegras(alvo, vetor);
    final encontrados = <String, bool>{};
    _literalMemoriaRegras(nota, termos, encontrados);
    // literal numeric
    // recompute literal number
    double literalNum = 0.0;
    {
      final titulo = normalizarMemoriaRegras(nota['titulo']);
      final tags = normalizarMemoriaRegras(tagsDaNotaMemoriaRegras(nota).join(' '));
      final corpo = normalizarMemoriaRegras(textoDaNotaMemoriaRegras(nota));
      var pontos = 0.0;
      for (final termo in termos) {
        if (titulo.contains(termo)) {
          pontos += 1.0;
        } else if (tags.contains(termo)) pontos += 0.6;
        else if (corpo.contains(termo)) pontos += 0.25;
      }
      literalNum = (pontos / termos.length).clamp(0.0, 1.0);
    }
    if (literalNum == 0.0 && similaridade < 0.35) continue;
    final recente = _recenciaMemoriaRegras(quandoDaNotaMemoriaRegras(nota), agoraMs);
    final usos = (nota['usos'] is num) ? (nota['usos'] as num).toInt() : 0;
    final uso = (usos / 10.0).clamp(0.0, 1.0);
    final imp = (nota['importancia'] is num) ? (nota['importancia'] as num).toInt() : 0;
    final pontuacao = (0.50 * similaridade) + (0.28 * literalNum) +
        (0.07 * (imp / 3.0)) + (0.10 * recente) + (0.05 * uso);
    final aceitaPorSim = literalNum == 0.0 && similaridade >= 0.35;
    resultados.add(<String, Object?>{
      'nota': nota,
      'pontuacao': pontuacao,
      'cosseno': similaridade,
      'motivo': _motivoMemoriaRegras(encontrados, nota, agoraMs, similaridade, aceitaPorSim),
    });
  }
  resultados.sort((a, b) {
    final pa = a['pontuacao'] as double;
    final pb = b['pontuacao'] as double;
    if (pb != pa) return pb.compareTo(pa);
    final na = a['nota'] as Map<String, Object?>;
    final nb = b['nota'] as Map<String, Object?>;
    return quandoDaNotaMemoriaRegras(nb).compareTo(quandoDaNotaMemoriaRegras(na));
  });
  if (resultados.isEmpty) return <Map<String, Object?>>[];
  final melhor = resultados.first['pontuacao'] as double;
  return resultados.where((r) {
    final p = r['pontuacao'] as double;
    final c = r['cosseno'] as double;
    return p >= melhor * 0.5 || c >= 0.35;
  }).take(lim).toList();
}

String trechoDaNotaMemoriaRegras(Map<String, Object?>? nota, {int? limite}) {
  final limpo = textoDaNotaMemoriaRegras(nota).replaceAll(RegExp(r'\s+'), ' ').trim();
  final max = (limite ?? 120) < 20 ? 20 : (limite ?? 120);
  return limpo.length <= max ? limpo : '${limpo.substring(0, max)}…';
}

Map<String, Object?> contextoRelevanteMemoriaRegras(Object? notas, Object? consulta, {int? orcamento, int? limite, int? agora}) {
  final orc = (orcamento ?? 1800) < 200 ? 200 : (orcamento ?? 1800);
  final lim = (limite ?? 3).clamp(1, 12);
  final lista = (notas is List) ? notas : <Object?>[];
  if ((consulta?.toString() ?? '').trim().isEmpty || lista.isEmpty) {
    return <String, Object?>{'texto': '', 'usados': <Object?>[], 'caracteres': 0};
  }
  final achados = buscarNotasMemoriaRegras(lista, consulta, limite: lim, agora: agora);
  if (achados.isEmpty) return <String, Object?>{'texto': '', 'usados': <Object?>[], 'caracteres': 0};
  final partes = <String>[];
  final usados = <Map<String, Object?>>[];
  var total = 0;
  for (final achado in achados) {
    final nota = achado['nota'] as Map<String, Object?>;
    final tema = temaNomeMemoriaRegras(nota['tema']);
    var corpo = textoDaNotaMemoriaRegras(nota).trim().replaceAll(RegExp(r'\n{3,}'), '\n\n');
    if (corpo.length > 500) corpo = '${corpo.substring(0, 500)}…';
    final bloco = '### ${nota['titulo']} ($tema)\n$corpo';
    if (total + bloco.length > orc && usados.isNotEmpty) continue;
    if (bloco.length > orc) {
      partes.add('### ${nota['titulo']} ($tema)\n${corpo.substring(0, (orc - 60).clamp(0, corpo.length))}…');
      usados.add(nota);
      total = orc;
      continue;
    }
    partes.add(bloco);
    usados.add(nota);
    total += bloco.length + 2;
  }
  final texto = partes.join('\n\n');
  return <String, Object?>{'texto': texto, 'usados': usados, 'caracteres': texto.length};
}

List<Map<String, Object?>> citacoesMemoriaRegras(Object? usados) {
  final lista = (usados is List) ? usados : <Object?>[];
  return lista.map((notaRaw) {
    final nota = (notaRaw is Map) ? Map<String, Object?>.from(notaRaw) : <String, Object?>{};
    final tema = temaNomeMemoriaRegras(nota['tema']);
    final referencia = '${nota['titulo']} — $tema';
    return <String, Object?>{
      'id': nota['id'],
      'titulo': nota['titulo'],
      'tema': tema,
      'caminho': nota['caminho'] ?? '',
      'referencia': referencia,
    };
  }).toList();
}

String linhaCitacoesMemoriaRegras(Object? usados) {
  final lista = citacoesMemoriaRegras(usados);
  if (lista.isEmpty) return '';
  return 'Fonte${lista.length == 1 ? '' : 's'}: ${lista.map((c) => '${c['referencia']}${(c['caminho']?.toString() ?? '').isNotEmpty ? ' · ${c['caminho']}' : ''}').join('; ')}';
}

// ---------- Markdown ----------
String _limparValorMemoriaRegras(Object? valor) => (valor ?? '').toString().replaceAll(RegExp(r'\r?\n'), ' ').trim();

Map<String, Object?> lerMarkdownMemoriaRegras(Object? bruto, {String? tituloReserva}) {
  final linhas = (bruto ?? '').toString().replaceAll('\r\n', '\n').split('\n');
  final extras = <String, Object?>{};
  var inicioCorpo = 0;
  if (linhas.isNotEmpty && linhas[0].trim() == '---') {
    var fim = -1;
    for (var i = 1; i < linhas.length; i++) {
      if (linhas[i].trim() == '---') { fim = i; break; }
    }
    if (fim > 0) {
      for (var j = 1; j < fim; j++) {
        final sep = linhas[j].indexOf(':');
        if (sep <= 0) continue;
        final chave = linhas[j].substring(0, sep).trim();
        var valor = linhas[j].substring(sep + 1).trim();
        if (valor.startsWith('[') && valor.endsWith(']')) {
          valor = valor.substring(1, valor.length - 1);
        }
        if (chave.isNotEmpty) extras[chave] = valor;
      }
      inicioCorpo = fim + 1;
    }
  }
  final corpo = linhas.sublist(inicioCorpo).join('\n');
  var titulo = (extras['titulo'] ?? extras['title'] ?? extras['nome'] ?? '').toString();
  if (titulo.trim().isEmpty) {
    final cabecalho = linhas.sublist(inicioCorpo).firstWhere((l) => l.trim().startsWith('# '), orElse: () => '');
    if (cabecalho.isNotEmpty) titulo = cabecalho.trim().substring(2).trim();
  }
  if (titulo.trim().isEmpty) titulo = tituloReserva ?? 'Sem título';
  return <String, Object?>{'titulo': titulo.trim(), 'texto': corpo.trim(), 'extras': extras};
}

String escreverMarkdownMemoriaRegras(Map<String, Object?>? nota) {
  final n = nota ?? <String, Object?>{};
  String data(Object? valor) {
    final ms = quandoDaNotaMemoriaRegras(<String, Object?>{'atualizadaEm': valor});
    return DateTime.fromMillisecondsSinceEpoch(ms).toUtc().toIso8601String();
  }
  final id = (n['id'] ?? '').toString();
  final titulo = _limparValorMemoriaRegras(n['titulo']);
  final tema = (n['tema'] ?? 'contextos').toString();
  final tags = tagsDaNotaMemoriaRegras(n);
  final impRaw = (n['importancia'] is num) ? (n['importancia'] as num).toInt() : 0;
  final importancia = impRaw.clamp(0, 3);
  final conhecidas = <String>{'id', 'titulo', 'title', 'nome', 'tema', 'tags', 'importancia', 'criada', 'atualizada'};
  final linhas = <String>[
    '---',
    'id: $id',
    'titulo: $titulo',
    'tema: $tema',
    'tags: [${tags.join(', ')}]',
    'importancia: $importancia',
    'criada: ${data(n['criadaEm'] ?? n['criado'])}',
    'atualizada: ${data(n['atualizadaEm'] ?? n['atualizado'])}',
  ];
  final extras = (n['extras'] is Map) ? n['extras'] as Map : <String, Object?>{};
  for (final chave in extras.keys) {
    if (conhecidas.contains(chave)) continue;
    linhas.add('$chave: ${_limparValorMemoriaRegras(extras[chave])}');
  }
  linhas.add('---');
  return '${linhas.join('\n')}\n\n${(n['texto'] ?? '').toString().trim()}\n';
}

String hashConteudoMemoriaRegras(Object? texto) {
  var a = 0x811c9dc5;
  var b = 0x9e3779b9;
  final entrada = (texto ?? '').toString();
  for (var i = 0; i < entrada.length; i++) {
    final unidade = entrada.codeUnitAt(i);
    a = (a ^ unidade) * 0x01000193 & 0xffffffff;
    b = (b ^ ((unidade + 0x9e37) & 0xffff)) * 0x85ebca6b & 0xffffffff;
  }
  String hex(int v) => v.toRadixString(16).padLeft(8, '0');
  return '${hex(a)}${hex(b)}';
}

String chaveTituloMemoriaRegras(Object? titulo) => (titulo ?? '').toString().trim().toLowerCase();

String normalizarCaminhoMemoriaRegras(Object? caminho) {
  return (caminho ?? '').toString().replaceAll(r'\', '/').split('/').where((p) => p.isNotEmpty).join('/');
}

String nomeSemExtensaoMemoriaRegras(Object? caminho) {
  final nome = normalizarCaminhoMemoriaRegras(caminho).split('/').last;
  if (nome.toLowerCase().endsWith('.md')) return nome.substring(0, nome.length - 3);
  return nome;
}

String caminhoParaTituloMemoriaRegras(Object? titulo) {
  final base = normalizarMemoriaRegras(titulo).replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-+|-+$'), '');
  return '${base.isEmpty ? 'nota' : base}.md';
}

List<String> tagsDeExtrasMemoriaRegras(Object? extras) {
  final e = (extras is Map) ? extras : <String, Object?>{};
  final s = (e['tags'] ?? '').toString().replaceAll(RegExp(r'[\[\]]'), '');
  return s.split(',').map((t) => t.trim()).where((t) => t.isNotEmpty).toList();
}

Map<String, Object?> importarMarkdownsMemoriaRegras(Object? arquivos, Object? existentes, {int? agora}) {
  final quando = agora ?? DateTime.now().millisecondsSinceEpoch;
  final porTitulo = <String, Map<String, Object?>>{};
  if (existentes is List) {
    for (final nota in existentes) {
      if (nota is! Map) continue;
      final chave = chaveTituloMemoriaRegras(nota['titulo']);
      if (!porTitulo.containsKey(chave)) porTitulo[chave] = Map<String, Object?>.from(nota);
    }
  }
  final adicionadas = <Map<String, Object?>>[];
  var repetidas = 0;
  final conflitos = <String>[];
  var sequencia = 0;
  if (arquivos is List) {
    for (final arquivo in arquivos) {
      if (arquivo is! Map) continue;
      final lido = lerMarkdownMemoriaRegras(arquivo['conteudo'], tituloReserva: (arquivo['nome']?.toString() ?? '').replaceAll(RegExp(r'\.md$', caseSensitive: false), ''));
      final chave = chaveTituloMemoriaRegras(lido['titulo']);
      final existente = porTitulo[chave];
      if (existente != null) {
        if (existente['texto']?.toString().trim() == lido['texto'].toString().trim()) {
          repetidas++;
        } else {
          conflitos.add(lido['titulo'].toString());
        }
        continue;
      }
      final extras = <String, Object?>{};
      final lidoExtras = (lido['extras'] is Map) ? lido['extras'] as Map : <String, Object?>{};
      for (final k in lidoExtras.keys) {
        if (!['id', 'titulo', 'title', 'nome', 'tema', 'tags', 'importancia'].contains(k)) extras[k.toString()] = lidoExtras[k];
      }
      final impRaw = int.tryParse(lidoExtras['importancia']?.toString() ?? '') ?? 1;
      final nota = <String, Object?>{
        'id': 'md-${quando.toRadixString(36)}-${sequencia++}',
        'titulo': lido['titulo'],
        'texto': lido['texto'],
        'tema': lidoExtras['tema'] ?? 'contextos',
        'tags': tagsDeExtrasMemoriaRegras(lidoExtras),
        'importancia': impRaw.clamp(0, 3),
        'criadaEm': quando,
        'atualizadaEm': quando,
        'usos': 0,
        'extras': extras,
      };
      adicionadas.add(nota);
      porTitulo[chave] = nota;
    }
  }
  return <String, Object?>{'adicionadas': adicionadas, 'repetidas': repetidas, 'conflitos': conflitos};
}

// ---------- Sincronização ----------
Map<String, Object?> _copiarNotaMemoriaRegras(Map<String, Object?> nota, Map<String, Object?> campos) {
  final saida = Map<String, Object?>.from(nota);
  for (final k in campos.keys) {
    saida[k] = campos[k];
  }
  return saida;
}

Map<String, Object?> notaDeRemotoMemoriaRegras(Map<String, Object?> remoto, int agora) {
  final caminho = normalizarCaminhoMemoriaRegras(remoto['caminho']);
  final lido = lerMarkdownMemoriaRegras(remoto['conteudo'], tituloReserva: nomeSemExtensaoMemoriaRegras(caminho));
  final extras = <String, Object?>{};
  final lidoExtras = (lido['extras'] is Map) ? lido['extras'] as Map : <String, Object?>{};
  for (final k in lidoExtras.keys) {
    if (!['id', 'titulo', 'title', 'nome', 'tema', 'tags', 'importancia'].contains(k)) extras[k.toString()] = lidoExtras[k];
  }
  final impRaw = int.tryParse(lidoExtras['importancia']?.toString() ?? '') ?? 1;
  final corpo = lido['texto']?.toString().trim() ?? '';
  return <String, Object?>{
    'id': 'md-${hashConteudoMemoriaRegras('$caminho|${hashConteudoMemoriaRegras(corpo)}')}',
    'titulo': lido['titulo'],
    'texto': lido['texto'],
    'tema': lidoExtras['tema'] ?? 'contextos',
    'tags': tagsDeExtrasMemoriaRegras(lidoExtras),
    'importancia': impRaw.clamp(0, 3),
    'criadaEm': agora,
    'atualizadaEm': agora,
    'usos': 0,
    'caminho': caminho,
    'hashSincronizado': hashConteudoMemoriaRegras(corpo),
    'extras': extras,
  };
}

Map<String, Object?> planejarSincronizacaoMemoriaRegras(Object? locais, Object? remotos, {int? agora}) {
  final quando = agora ?? DateTime.now().millisecondsSinceEpoch;
  final plano = <String, Object?>{
    'envios': <Map<String, Object?>>[],
    'recebidas': <Map<String, Object?>>[],
    'marcar': <Map<String, Object?>>[],
    'conflitos': <Map<String, Object?>>[],
    'ausentesNaPasta': <Map<String, Object?>>[],
    'caminhosDuplicados': <String>[],
    'iguais': 0,
  };
  final porCaminho = <String, Map<String, Object?>>{};
  if (remotos is List) {
    for (final remoto in remotos) {
      if (remoto is! Map) continue;
      final caminho = normalizarCaminhoMemoriaRegras(remoto['caminho']);
      if (porCaminho.containsKey(caminho)) {
        (plano['caminhosDuplicados'] as List).add(caminho);
        continue;
      }
      final lido = lerMarkdownMemoriaRegras(remoto['conteudo'], tituloReserva: nomeSemExtensaoMemoriaRegras(caminho));
      porCaminho[caminho] = <String, Object?>{
        'caminho': caminho,
        'conteudo': remoto['conteudo']?.toString() ?? '',
        'corpo': lido['texto']?.toString().trim() ?? '',
      };
    }
  }
  final porCaminhoMinusculo = <String, String>{};
  for (final caminho in porCaminho.keys) {
    final chave = caminho.toLowerCase();
    if (!porCaminhoMinusculo.containsKey(chave)) porCaminhoMinusculo[chave] = caminho;
  }
  final locaisPorTitulo = <String, Map<String, Object?>>{};
  if (locais is List) {
    for (final nota in locais) {
      if (nota is! Map) continue;
      final m = Map<String, Object?>.from(nota);
      final chave = chaveTituloMemoriaRegras(m['titulo']);
      if (!locaisPorTitulo.containsKey(chave)) locaisPorTitulo[chave] = m;
    }
  }

  final usados = <String>{};
  if (locais is List) {
    for (final notaRaw in locais) {
      if (notaRaw is! Map) continue;
      final nota = Map<String, Object?>.from(notaRaw);
      final hashLocal = hashConteudoMemoriaRegras((nota['texto'] ?? '').toString().trim());
      final caminhoDaNota = nota['caminho'] != null ? normalizarCaminhoMemoriaRegras(nota['caminho']) : null;

      if (caminhoDaNota != null && caminhoDaNota.isNotEmpty) {
        final remoto = porCaminho[caminhoDaNota];
        if (remoto == null) {
          (plano['ausentesNaPasta'] as List).add(nota);
          continue;
        }
        usados.add(caminhoDaNota);
        final corpo = remoto['corpo']?.toString() ?? '';
        if (hashLocal == hashConteudoMemoriaRegras(corpo)) {
          plano['iguais'] = (plano['iguais'] as int) + 1;
          if (nota['hashSincronizado']?.toString() != hashConteudoMemoriaRegras(corpo)) {
            (plano['marcar'] as List).add(nota);
          }
          continue;
        }
        final base = nota['hashSincronizado']?.toString();
        if (base != null && base.isNotEmpty && base == hashLocal) {
          final lido = lerMarkdownMemoriaRegras(remoto['conteudo'], tituloReserva: nomeSemExtensaoMemoriaRegras(caminhoDaNota));
          (plano['recebidas'] as List).add(<String, Object?>{
            'caminho': caminhoDaNota,
            'nota': _copiarNotaMemoriaRegras(nota, <String, Object?>{
              'titulo': lido['titulo'],
              'texto': corpo,
              'atualizadaEm': quando,
              'caminho': caminhoDaNota,
              'hashSincronizado': hashConteudoMemoriaRegras(corpo),
            }),
          });
          continue;
        }
        if (base != null && base.isNotEmpty && base == hashConteudoMemoriaRegras(corpo)) {
          (plano['envios'] as List).add(<String, Object?>{
            'nota': nota,
            'caminho': caminhoDaNota,
            'conteudo': escreverMarkdownMemoriaRegras(nota),
            'novo': false,
          });
          continue;
        }
        (plano['conflitos'] as List).add(<String, Object?>{
          'local': nota,
          'remoto': remoto,
          'motivo': base != null && base.isNotEmpty
              ? 'as duas cópias mudaram desde a última sincronização'
              : 'as cópias nunca foram sincronizadas e o texto é diferente',
        });
        continue;
      }

      // sem caminho: destino pelo título
      var alvo = caminhoParaTituloMemoriaRegras(nota['titulo']);
      var encontrado = porCaminho[alvo];
      if (encontrado == null) {
        final real = porCaminhoMinusculo[alvo.toLowerCase()];
        if (real != null) { alvo = real; encontrado = porCaminho[real]; }
      }
      if (encontrado != null) {
        usados.add(alvo);
        final hashRemoto = hashConteudoMemoriaRegras((encontrado['corpo'] ?? '').toString());
        if (hashRemoto == hashLocal) {
          plano['iguais'] = (plano['iguais'] as int) + 1;
          (plano['marcar'] as List).add(nota);
        } else {
          (plano['conflitos'] as List).add(<String, Object?>{
            'local': nota,
            'remoto': encontrado,
            'motivo': 'já existe arquivo com esse nome e conteúdo diferente',
          });
        }
        continue;
      }
      (plano['envios'] as List).add(<String, Object?>{
        'nota': nota,
        'caminho': alvo,
        'conteudo': escreverMarkdownMemoriaRegras(nota),
        'novo': true,
      });
    }
  }

  for (final caminho in porCaminho.keys) {
    if (usados.contains(caminho)) continue;
    final remoto = porCaminho[caminho]!;
    final lido = lerMarkdownMemoriaRegras(remoto['conteudo'], tituloReserva: nomeSemExtensaoMemoriaRegras(caminho));
    final lidoTitulo = lido['titulo']?.toString() ?? '';
    final mesmoTitulo = locaisPorTitulo[chaveTituloMemoriaRegras(lidoTitulo)];
    if (mesmoTitulo != null && (mesmoTitulo['caminho'] == null || mesmoTitulo['caminho'].toString().isEmpty)) {
      (plano['conflitos'] as List).add(<String, Object?>{
        'local': mesmoTitulo,
        'remoto': remoto,
        'motivo': 'nota local com o mesmo título veio de outro caminho',
      });
      continue;
    }
    (plano['recebidas'] as List).add(<String, Object?>{
      'caminho': caminho,
      'nota': notaDeRemotoMemoriaRegras(remoto, quando),
    });
  }

  return plano;
}

String resumoPlanoMemoriaRegras(Map<String, Object?>? plano) {
  if (plano == null) return 'nada a sincronizar';
  final partes = <String>[
    '${(plano['envios'] as List?)?.length ?? 0} enviada(s)',
    '${(plano['recebidas'] as List?)?.length ?? 0} recebida(s)',
    '${plano['iguais'] ?? 0} já igual(is)',
  ];
  final marcar = (plano['marcar'] as List?)?.length ?? 0;
  if (marcar > 0) partes.add('$marcar caminho(s) adotado(s)');
  final conflitos = (plano['conflitos'] as List?)?.length ?? 0;
  if (conflitos > 0) partes.add('$conflitos conflito(s) preservado(s)');
  final ausentes = (plano['ausentesNaPasta'] as List?)?.length ?? 0;
  if (ausentes > 0) partes.add('$ausentes nota(s) só neste PC');
  final dup = (plano['caminhosDuplicados'] as List?)?.length ?? 0;
  if (dup > 0) partes.add('$dup arquivo(s) repetido(s) na pasta');
  return partes.join(', ');
}

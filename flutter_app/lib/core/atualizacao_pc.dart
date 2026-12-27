/// Atualização assinada do PC — Dart puro.
library;

const String appAtualizacaoPc = 'jarvis-nova-pc';
const List<String> canaisAtualizacaoPc = <String>['estavel', 'beta'];

String canonicoAtualizacaoPc(Object? valor) {
  if (valor == null || valor is! Map && valor is! List) {
    if (valor is String) return '"$valor"';
    if (valor is bool) return valor ? 'true' : 'false';
    if (valor is num) return valor.toString();
    return 'null';
  }
  if (valor is List) {
    return '[${valor.map(canonicoAtualizacaoPc).join(',')}]';
  }
  final m = valor as Map;
  final chaves = m.keys.map((e) => e.toString()).toList()..sort();
  return '{${chaves.map((k) => '"$k":${canonicoAtualizacaoPc(m[k])}').join(',')}}';
}

bool versaoValidaAtualizacaoPc(Object? v) {
  return v is String && RegExp(r'^\d+\.\d+\.\d+(?:[-+][0-9A-Za-z.-]+)?$').hasMatch(v.trim());
}

List<int> _pedacosAtualizacaoPc(String v) {
  final base = v.trim().split(RegExp(r'[-+]')).first;
  return base.split('.').map((n) => int.tryParse(n) ?? 0).toList();
}

int compararVersoesAtualizacaoPc(Object? a, Object? b) {
  final pa = _pedacosAtualizacaoPc((a ?? '').toString());
  final pb = _pedacosAtualizacaoPc((b ?? '').toString());
  for (var i = 0; i < 3; i++) {
    final va = i < pa.length ? pa[i] : 0;
    final vb = i < pb.length ? pb[i] : 0;
    if (va != vb) return va > vb ? 1 : -1;
  }
  return 0;
}

Map<String, Object?> validarManifestoAtualizacaoPc(Object? m) {
  final erros = <String>[];
  if (m is! Map) return <String, Object?>{'ok': false, 'erros': <String>['manifesto ausente']};
  final mm = m;
  for (final campo in ['app', 'canal', 'versao', 'arquivo', 'tamanho', 'sha256', 'data']) {
    final v = mm[campo];
    if (v == null || v.toString().isEmpty) erros.add('campo $campo ausente');
  }
  if (mm['app'] != null && mm['app'] != appAtualizacaoPc) erros.add('manifesto é de outro aplicativo: ${mm['app']}');
  if (mm['canal'] != null && !canaisAtualizacaoPc.contains(mm['canal'])) erros.add('canal desconhecido: ${mm['canal']}');
  if (mm['versao'] != null && !versaoValidaAtualizacaoPc(mm['versao'])) erros.add('versão inválida: ${mm['versao']}');
  if (mm['arquivo'] != null && !RegExp(r'\.exe$', caseSensitive: false).hasMatch(mm['arquivo'].toString())) erros.add('o pacote precisa ser um .exe do Windows');
  if (mm['tamanho'] != null) {
    final n = (mm['tamanho'] is num) ? (mm['tamanho'] as num).toInt() : int.tryParse(mm['tamanho'].toString());
    if (n == null || n <= 0) erros.add('tamanho inválido');
  }
  if (mm['sha256'] != null && !RegExp(r'^[0-9a-f]{64}$', caseSensitive: false).hasMatch(mm['sha256'].toString())) erros.add('sha256 inválido');
  if (mm['data'] != null && DateTime.tryParse(mm['data'].toString()) == null) erros.add('data inválida');
  if (mm['notas'] != null && mm['notas'] is! List) erros.add('notas precisam ser uma lista');
  return <String, Object?>{'ok': erros.isEmpty, 'erros': erros};
}

Map<String, Object?> verificarAssinaturaAtualizacaoPc(Object? manifesto, Object? assinaturaB64, Object? chavePublicaPem) {
  // Dart puro sem cripto síncrona Ed25519: recusa honesta.
  if (chavePublicaPem == null || chavePublicaPem.toString().isEmpty) {
    return <String, Object?>{'ok': false, 'motivo': 'sem-chave', 'texto': 'Nenhuma chave pública de atualização está instalada; recusando por segurança.'};
  }
  if (assinaturaB64 == null || assinaturaB64.toString().isEmpty) {
    return <String, Object?>{'ok': false, 'motivo': 'sem-assinatura', 'texto': 'O pacote de atualização não veio com assinatura; recusando.'};
  }
  return <String, Object?>{'ok': false, 'motivo': 'sem-cripto', 'texto': 'Este ambiente não tem criptografia síncrona; a atualização não pode ser conferida aqui.'};
}

Map<String, Object?> verificarAtualizacaoAtualizacaoPc(Map<String, Object?> opcoes) {
  final o = opcoes;
  final m = o['manifesto'];
  final valido = validarManifestoAtualizacaoPc(m);
  if (valido['ok'] != true) {
    final erros = List<String>.from(valido['erros'] as List);
    return <String, Object?>{
      'ok': false,
      'motivo': 'manifesto',
      'texto': 'Manifesto de atualização inválido: ${erros.join('; ')}.',
      'erros': erros,
    };
  }
  final mm = m as Map<String, Object?>;
  final sig = verificarAssinaturaAtualizacaoPc(mm, o['assinatura'], o['chavePublica']);
  if (sig['ok'] != true) {
    return <String, Object?>{'ok': false, 'motivo': sig['motivo'], 'texto': sig['texto']};
  }
  if (o['sha256Arquivo'] == null || o['sha256Arquivo'].toString().isEmpty) {
    return <String, Object?>{'ok': false, 'motivo': 'sem-arquivo', 'texto': 'O arquivo da atualização não foi lido; não dá para confirmar o hash. Recusando.'};
  }
  if (o['sha256Arquivo'].toString().toLowerCase() != mm['sha256'].toString().toLowerCase()) {
    return <String, Object?>{'ok': false, 'motivo': 'hash', 'texto': 'O hash do arquivo não bate com o manifesto: o pacote está corrompido ou foi trocado. Recusando.'};
  }
  if (o['tamanhoArquivo'] != null && (o['tamanhoArquivo'] as num).toInt() != (mm['tamanho'] as num).toInt()) {
    return <String, Object?>{'ok': false, 'motivo': 'tamanho', 'texto': 'O tamanho do arquivo difere do manifesto (${o['tamanhoArquivo']} bytes × ${mm['tamanho']}). Recusando.'};
  }
  final atual = (o['versaoInstalada'] ?? '').toString();
  if (!versaoValidaAtualizacaoPc(atual)) {
    return <String, Object?>{'ok': false, 'motivo': 'versao-instalada', 'texto': 'Não consegui ler a versão instalada; recusando a atualização.'};
  }
  final cmp = compararVersoesAtualizacaoPc(mm['versao'], atual);
  if (cmp <= 0) {
    return <String, Object?>{
      'ok': false,
      'motivo': cmp == 0 ? 'mesma-versao' : 'mais-antiga',
      'texto': cmp == 0
          ? 'O pacote é a mesma versão já instalada ($atual); nada a fazer.'
          : 'O pacote é mais antigo que o instalado (${mm['versao']} × $atual); recusando rebaixamento.',
    };
  }
  if (mm['minima'] != null && compararVersoesAtualizacaoPc(atual, mm['minima']) < 0) {
    return <String, Object?>{
      'ok': false,
      'motivo': 'versao-minima',
      'texto': 'Esta atualização exige pelo menos a ${mm['minima']}; instale a intermediária primeiro.',
    };
  }
  if (o['aceitaCanal'] != null && mm['canal'] != o['aceitaCanal']) {
    return <String, Object?>{'ok': false, 'motivo': 'canal', 'texto': 'O pacote é do canal ${mm['canal']} e você está no ${o['aceitaCanal']}.'};
  }
  return <String, Object?>{
    'ok': true,
    'motivo': 'ok',
    'versao': mm['versao'],
    'canal': mm['canal'],
    'notas': (mm['notas'] is List) ? List<Object?>.from((mm['notas'] as List).take(12)) : <Object?>[],
    'arquivo': mm['arquivo'],
    'tamanho': (mm['tamanho'] as num).toInt(),
    'texto': 'Atualização ${mm['versao']} verificada: assinatura e hash conferem. Pronta para instalar.',
  };
}

Map<String, Object?> planoDeAtualizacaoAtualizacaoPc(Map<String, Object?>? resultado, {String? instaladorAnterior, String? versaoInstalada}) {
  if (resultado == null || resultado['ok'] != true) {
    return <String, Object?>{'aplicar': <String>[], 'reverter': <String>[], 'motivo': 'sem-pacote-verificado'};
  }
  final anterior = instaladorAnterior ?? 'instalador da versão ${versaoInstalada ?? 'atual'}';
  return <String, Object?>{
    'aplicar': <String>[
      'Fechar o J.A.R.V.I.S. Nova antes de rodar o instalador.',
      'Rodar ${resultado['arquivo']} (a assinatura do pacote já foi conferida).',
      'Na primeira abertura, conferir a versão em Ajustes ▸ Sobre: precisa mostrar ${resultado['versao']}.',
      'Testar uma conversa curta e a escuta de ativação antes de considerar concluída.',
    ],
    'reverter': <String>[
      'Desinstalar pela lista de programas do Windows mantendo a pasta de dados do usuário.',
      'Rodar $anterior para voltar à versão anterior.',
      'Conferir em Ajustes ▸ Sobre se a versão voltou e avisar no relatório se algum dado mudou.',
    ],
    'arquivoAnterior': anterior,
  };
}

Map<String, Object?> notasDaVersaoAtualizacaoPc(String? texto, String? versao) {
  final alvo = (versao ?? '').trim();
  if (alvo.isEmpty || texto == null || texto.isEmpty) return <String, Object?>{'ok': false, 'versao': alvo, 'titulo': '', 'notas': <String>[]};
  final linhas = texto.split(RegExp(r'\r?\n'));
  var inicio = -1;
  for (var i = 0; i < linhas.length; i++) {
    final m = RegExp(r'^##\s+(\d+\.\d+\.\d+)').firstMatch(linhas[i].trim());
    if (m != null && m.group(1) == alvo) { inicio = i; break; }
  }
  if (inicio < 0) return <String, Object?>{'ok': false, 'versao': alvo, 'titulo': '', 'notas': <String>[]};
  final titulo = linhas[inicio].replaceFirst(RegExp(r'^##\s+'), '').trim();
  final notas = <String>[];
  for (var j = inicio + 1; j < linhas.length; j++) {
    if (RegExp(r'^##\s+').hasMatch(linhas[j])) break;
    var t = linhas[j].trim();
    if (t.isEmpty || t.startsWith('###')) continue;
    if (t.startsWith('-') || t.startsWith('*')) t = t.substring(1).trim();
    if (t.isNotEmpty) notas.add(t.replaceAll(RegExp(r'\*\*|`'), '').replaceAll(RegExp(r'\s+'), ' '));
    if (notas.length >= 20) break;
  }
  return <String, Object?>{'ok': true, 'versao': alvo, 'titulo': titulo, 'notas': notas};
}

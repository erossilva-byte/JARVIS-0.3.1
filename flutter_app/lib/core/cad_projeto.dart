/// CAD Projeto — Dart puro (IO injetado).
library;

import 'dart:convert';

const Map<String, int> tiposCadProjeto = <String, int>{'caixa': 1, 'esfera': 1, 'cilindro': 1, 'cone': 1, 'plano': 1};
const Map<String, double> escalaMmCadProjeto = <String, double>{'mm': 1, 'cm': 10, 'm': 1000, 'pol': 25.4};
const List<String> unidadesCadProjeto = <String>['mm', 'cm', 'm', 'pol'];

Map<String, Object?>? _nucleoCadProjeto;

void configurarNucleoCadProjeto(Map<String, Object?>? n) { _nucleoCadProjeto = n; }
Map<String, Object?>? nucleoCadProjeto() => _nucleoCadProjeto;

bool _numeroCadProjeto(Object? v) => v is num && v.isFinite;

List<Map<String, Object?>> _objetosCadProjeto(Object? doc) {
  if (doc is Map && doc['objetos'] is List) return (doc['objetos'] as List).whereType<Map>().map((e) => Map<String, Object?>.from(e)).toList();
  return <Map<String, Object?>>[];
}

String slugCadProjeto(Object? nome) {
  var s = (nome ?? 'projeto').toString();
  // NFD-ish accent removal
  const de = 'áàâãäéèêëíìîïóòôõöúùûüçñÁÀÂÃÄÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÇÑ';
  const para = 'aaaaaeeeeiiiiooooouuuucnAAAAAEEEEIIIIOOOOOUUUUCN';
  final b = StringBuffer();
  for (final ch in s.split('')) {
    final i = de.indexOf(ch);
    b.write(i >= 0 ? para[i] : ch);
  }
  s = b.toString().replaceAll(RegExp(r'[^A-Za-z0-9._-]+'), '-').replaceAll(RegExp(r'^-+|-+$'), '');
  if (s.length > 60) s = s.substring(0, 60);
  if (s.isEmpty) s = 'projeto';
  return s;
}

String chaveObjetoCadProjeto(Map<String, Object?>? o) {
  final oo = o ?? <String, Object?>{};
  final pos = oo['posicao'] is List ? oo['posicao'] : <Object?>[0, 0, 0];
  final dim = oo['dimensoes'] is List ? oo['dimensoes'] : <Object?>[];
  return '${oo['tipo']}|${pos.toString()}|${dim.toString()}|${oo['raio']}|${oo['altura']}';
}

List<Map<String, Object?>> problemasCadProjeto(Object? doc, {Map<String, Object?>? nucleo}) {
  final nuc = nucleo ?? _nucleoCadProjeto;
  final lista = <Map<String, Object?>>[];
  void add(String nivel, String codigo, String mensagem, [String objeto = '']) {
    lista.add(<String, Object?>{'nivel': nivel, 'codigo': codigo, 'mensagem': mensagem, 'objeto': objeto});
  }
  if (doc is! Map) { add('critico', 'sem-documento', 'Não há documento para analisar.'); return lista; }
  final obs = _objetosCadProjeto(doc);
  if (obs.isEmpty) add('critico', 'vazio', 'O projeto não tem nenhum objeto.');
  final limite = (nuc != null && nuc['LIMITE_OBJETOS'] is num) ? (nuc['LIMITE_OBJETOS'] as num).toInt() : 1000;
  if (obs.length > limite) add('critico', 'limite', 'Acima de $limite objetos.');
  if (!unidadesCadProjeto.contains((doc['unidades'] ?? '').toString())) add('aviso', 'unidade', 'Unidade ausente ou desconhecida; a exportação assume milímetros.');

  final nomes = <String, bool>{};
  final chaves = <String, String>{};
  for (var i = 0; i < obs.length; i++) {
    final o = obs[i];
    final nome = (o['nome'] ?? 'objeto ${i + 1}').toString();
    if (!tiposCadProjeto.containsKey(o['tipo'])) { add('critico', 'tipo', 'Tipo ausente ou desconhecido em $nome.'); continue; }
    // posicao
    if (o['posicao'] != null) {
      final pos = o['posicao'];
      final ok = pos is List && pos.length == 3 && pos.every(_numeroCadProjeto);
      if (!ok) add('critico', 'posicao', 'Posição inválida em $nome (esperado 3 números).');
    }
    final tipo = o['tipo'].toString();
    if (tipo == 'caixa' || tipo == 'plano') {
      final n = tipo == 'plano' ? 2 : 3;
      final dim = o['dimensoes'];
      var okDim = dim is List && dim.length >= n;
      if (okDim) {
        for (var k = 0; k < n; k++) {
          if (!(_numeroCadProjeto(dim[k]) && (dim[k] as num) > 0)) okDim = false;
        }
      }
      if (!okDim) add('critico', 'dimensoes', 'Dimensões inválidas em $nome (todas precisam ser maiores que zero).');
    }
    if (tipo == 'esfera') {
      if (!(_numeroCadProjeto(o['raio']) && (o['raio'] as num) > 0)) add('critico', 'raio', 'Raio inválido em $nome.');
    }
    if (tipo == 'cilindro' || tipo == 'cone') {
      if (!(_numeroCadProjeto(o['raio']) && (o['raio'] as num) > 0)) add('critico', 'raio', 'Raio inválido em $nome.');
      if (!(_numeroCadProjeto(o['altura']) && (o['altura'] as num) > 0)) add('critico', 'altura', 'Altura inválida em $nome.');
    }
    if (nomes.containsKey(nome)) add('aviso', 'nome-repetido', 'O nome "$nome" aparece mais de uma vez.');
    nomes[nome] = true;
    final k2 = chaveObjetoCadProjeto(o);
    if (chaves.containsKey(k2)) {
      add('aviso', 'duplicado', '"$nome" repete a geometria de "${chaves[k2]}" (sobreposição exata).');
    } else {
      chaves[k2] = nome;
    }
  }

  if (!lista.any((p) => p['nivel'] == 'critico')) {
    // mesh checks only if nucleo provides functions
    final malhaFn = (nuc != null) ? nuc['malha'] : null;
    if (malhaFn is Function) {
      try {
        final m = malhaFn(doc);
        final mm = (m is Map) ? m : <String, Object?>{};
        final tris = (mm['triangulos'] is List) ? (mm['triangulos'] as List) : <Object?>[];
        if (tris.isEmpty) add('critico', 'sem-faces', 'Nenhuma face foi gerada.');
        // manifold/volume/bbox if available
        final manFn = nuc!['manifold'];
        final vaFn = nuc['volumeArea'];
        final bbFn = nuc['caixaMalha'];
        if (manFn is Function) {
          final man = manFn(mm);
          final manm = (man is Map) ? man : <String, Object?>{};
          if (manm['fechada'] != true) add('aviso', 'malha-aberta', 'A malha tem ${manm['arestasAbertas']} aresta(s) aberta(s).');
        }
        if (vaFn is Function) {
          final va = vaFn(mm);
          final vam = (va is Map) ? va : <String, Object?>{};
          final vol = (vam['volume'] is num) ? (vam['volume'] as num).toDouble() : 0.0;
          if (!(vol > 0)) add('critico', 'volume', 'O volume calculado é zero.');
        }
        if (bbFn is Function) {
          final bb = bbFn(mm);
          final bbm = (bb is Map) ? bb : <String, Object?>{};
          final tam = (bbm['tamanho'] is List) ? (bbm['tamanho'] as List) : <Object?>[];
          if (tam.length >= 3) {
            final maior = [tam[0], tam[1], tam[2]].map((e) => (e is num) ? e.toDouble() : 0.0).reduce((a, b) => a > b ? a : b);
            if (maior > 100000) add('aviso', 'escala', 'Maior dimensão com ${maior.round()} unidades.');
            if (maior > 0 && maior < 0.01) add('aviso', 'escala', 'Modelo minúsculo ($maior unidades).');
          }
        }
      } catch (e) {
        add('critico', 'malha', 'Não consegui triangular o modelo: ${e.toString()}');
      }
    }
  }
  return lista;
}

Map<String, Object?> validarCadProjeto(Object? doc, {Map<String, Object?>? nucleo}) {
  final p = problemasCadProjeto(doc, nucleo: nucleo);
  final criticos = p.where((x) => x['nivel'] == 'critico').toList();
  final avisos = p.where((x) => x['nivel'] == 'aviso').toList();
  final res = <String, Object?>{
    'ok': criticos.isEmpty,
    'problemas': p,
    'criticos': criticos,
    'avisos': avisos,
  };
  if (criticos.isEmpty) {
    final nuc = nucleo ?? _nucleoCadProjeto;
    final malhaFn = (nuc != null) ? nuc['malha'] : null;
    if (malhaFn is Function) {
      try {
        final m = malhaFn(doc);
        final mm = (m is Map) ? m : <String, Object?>{};
        final tris = (mm['triangulos'] is List) ? (mm['triangulos'] as List) : <Object?>[];
        final verts = (mm['vertices'] is List) ? (mm['vertices'] as List).length : 0;
        Map<String, Object?>? manm;
        final manFn = nuc!['manifold'];
        if (manFn is Function) {
          final man = manFn(mm);
          manm = (man is Map) ? Map<String, Object?>.from(man) : null;
        }
        Map<String, Object?>? vam;
        final vaFn = nuc['volumeArea'];
        if (vaFn is Function) {
          final va = vaFn(mm);
          vam = (va is Map) ? Map<String, Object?>.from(va) : null;
        }
        Map<String, Object?>? bbm;
        final bbFn = nuc['caixaMalha'];
        if (bbFn is Function) {
          final bb = bbFn(mm);
          bbm = (bb is Map) ? Map<String, Object?>.from(bb) : null;
        }
        res['geometria'] = <String, Object?>{
          'triangulos': tris.length,
          'vertices': verts ~/ 3,
          'volume': vam != null ? (((vam['volume'] as num?)?.toDouble() ?? 0) * 1000).round() / 1000 : 0,
          'area': vam != null ? (((vam['area'] as num?)?.toDouble() ?? 0) * 1000).round() / 1000 : 0,
          'bbox': bbm,
          'fechada': manm?['fechada'] == true,
          'arestasAbertas': manm?['arestasAbertas'] ?? 0,
        };
      } catch (_) {}
    }
    final g = res['geometria'] as Map<String, Object?>?;
    final tri = g?['triangulos'] ?? 0;
    final vol = g?['volume'] ?? 0;
    final unidades = (doc is Map) ? (doc['unidades'] ?? 'mm') : 'mm';
    final nObj = _objetosCadProjeto(doc).length;
    res['resumo'] = 'Projeto válido: $nObj objeto(s), $tri triângulo(s), volume $vol $unidades³.${avisos.isNotEmpty ? ' ${avisos.length} aviso(s).' : ''}';
  } else {
    res['resumo'] = 'Projeto reprovado: ${criticos.length} problema(s) crítico(s) — ${criticos.map((x) => x['mensagem']).join(' ')}';
  }
  return res;
}

Map<String, Object?> repararCadProjeto(Object? doc, {Map<String, Object?>? nucleo}) {
  final antes = problemasCadProjeto(doc, nucleo: nucleo);
  Map<String, Object?> novo;
  try {
    novo = jsonDecode(jsonEncode(doc ?? <String, Object?>{}));
  } catch (e) {
    return <String, Object?>{'ok': false, 'erro': 'O documento não é copiável: ${e.toString()}', 'antes': antes, 'correcoes': <String>[]};
  }
  if (novo['objetos'] is! List) novo['objetos'] = <Object?>[];
  final correcoes = <String>[];
  final objs = (novo['objetos'] as List).whereType<Map>().map((e) => Map<String, Object?>.from(e)).toList();
  final filtered = <Map<String, Object?>>[];
  for (var i = 0; i < objs.length; i++) {
    final o = objs[i];
    if (!tiposCadProjeto.containsKey(o['tipo'])) {
      correcoes.add('Objeto ${i + 1} removido: tipo ausente ou desconhecido.');
      continue;
    }
    filtered.add(o);
  }
  novo['objetos'] = filtered;
  for (final o in filtered) {
    final nome = (o['nome'] ?? 'objeto').toString();
    if (o['posicao'] == null || o['posicao'] is! List || (o['posicao'] as List).length != 3 || !(o['posicao'] as List).every(_numeroCadProjeto)) {
      o['posicao'] = <Object?>[0, 0, 0];
      correcoes.add('$nome: posição inválida trocada por [0,0,0].');
    }
    final tipo = o['tipo'].toString();
    if (tipo == 'caixa' || tipo == 'plano') {
      final n = tipo == 'plano' ? 2 : 3;
      final padrao = tipo == 'plano' ? <Object?>[100, 100] : <Object?>[20, 20, 20];
      if (o['dimensoes'] is! List) {
        o['dimensoes'] = List<Object?>.from(padrao);
        correcoes.add('$nome: dimensões ausentes receberam ${padrao.join('×')}.');
      }
      final dim = o['dimensoes'] as List;
      for (var k = 0; k < n; k++) {
        if (k >= dim.length || !(_numeroCadProjeto(dim[k]) && (dim[k] as num) > 0)) {
          if (k < dim.length) {
            dim[k] = padrao[k < padrao.length ? k : 0];
          } else {
            dim.add(padrao[k < padrao.length ? k : 0]);
          }
          correcoes.add('$nome: dimensão ${k + 1} inválida trocada por ${padrao[k < padrao.length ? k : 0]}.');
        }
      }
      o['dimensoes'] = dim.sublist(0, n);
    }
    if (tipo == 'esfera' && !(_numeroCadProjeto(o['raio']) && (o['raio'] as num) > 0)) {
      o['raio'] = 10;
      correcoes.add('$nome: raio inválido trocado por 10.');
    }
    if (tipo == 'cilindro' || tipo == 'cone') {
      if (!(_numeroCadProjeto(o['raio']) && (o['raio'] as num) > 0)) { o['raio'] = 5; correcoes.add('$nome: raio inválido trocado por 5.'); }
      if (!(_numeroCadProjeto(o['altura']) && (o['altura'] as num) > 0)) { o['altura'] = 20; correcoes.add('$nome: altura inválida trocada por 20.'); }
    }
  }
  if (!unidadesCadProjeto.contains((novo['unidades'] ?? '').toString())) {
    novo['unidades'] = 'mm';
    correcoes.add('Unidade ausente ou desconhecida: assumido milímetros.');
  }
  final vistos = <String, String>{};
  final unicos = <Map<String, Object?>>[];
  for (final o in filtered) {
    final k = chaveObjetoCadProjeto(o);
    final nome = (o['nome'] ?? 'objeto').toString();
    if (vistos.containsKey(k)) {
      correcoes.add('Duplicata de "${vistos[k]}" removida: $nome.');
    } else {
      vistos[k] = nome;
      unicos.add(o);
    }
  }
  novo['objetos'] = unicos;
  if (unicos.isEmpty) {
    return <String, Object?>{'ok': false, 'erro': 'Depois do reparo não sobrou nenhum objeto válido; o original não foi alterado.', 'antes': antes, 'correcoes': correcoes, 'doc': doc};
  }
  // validation via nucleo parse/serializar if available
  final nuc = nucleo ?? _nucleoCadProjeto;
  final parseFn = (nuc != null) ? nuc['parse'] : null;
  final serialFn = (nuc != null) ? nuc['serializar'] : null;
  if (parseFn is Function && serialFn is Function) {
    final texto = serialFn(novo);
    final conf = parseFn(texto);
    if (conf is Map && conf['ok'] != true) {
      return <String, Object?>{'ok': false, 'erro': 'O reparo produziria um arquivo inválido: ${conf['erro']}', 'antes': antes, 'correcoes': correcoes, 'doc': doc};
    }
    final docFinal = (conf is Map) ? conf['doc'] : novo;
    final depois = problemasCadProjeto(docFinal, nucleo: nuc);
    final criticos = depois.where((p) => p['nivel'] == 'critico').toList();
    return <String, Object?>{
      'ok': criticos.isEmpty,
      'doc': docFinal,
      'texto': (serialFn(docFinal)).toString(),
      'antes': antes,
      'depois': depois,
      'correcoes': correcoes,
      'erro': criticos.isNotEmpty ? criticos.map((p) => p['mensagem']).join(' ') : '',
      'resumo': correcoes.isNotEmpty ? '${correcoes.length} correção(ões) aplicada(s). ' : '',
    };
  }
  final depois = problemasCadProjeto(novo, nucleo: nuc);
  final criticos = depois.where((p) => p['nivel'] == 'critico').toList();
  return <String, Object?>{
    'ok': criticos.isEmpty,
    'doc': novo,
    'texto': jsonEncode(novo),
    'antes': antes,
    'depois': depois,
    'correcoes': correcoes,
    'erro': criticos.isNotEmpty ? criticos.map((p) => p['mensagem']).join(' ') : '',
    'resumo': correcoes.isNotEmpty ? '${correcoes.length} correção(ões) aplicada(s). ' : '',
  };
}

String gerarScadCadProjeto(Map<String, Object?>? doc) {
  final fator = escalaMmCadProjeto[(doc?['unidades'] ?? 'mm').toString()] ?? 1.0;
  final nome = (doc?['nome'] ?? 'modelo').toString();
  final unidades = (doc?['unidades'] ?? 'mm').toString();
  final linhas = <String>[
    '// J.A.R.V.I.S. Nova — $nome',
    '// Unidades de origem: $unidades (convertidas para mm no render)',
    '// Edite os parâmetros e recompile no OpenSCAD (PC). O aplicativo não executa o render.',
    '',
    'escala = $fator;',
    '',
    'scale([escala, escala, escala]) {',
    '  union() {',
  ];
  final obs = _objetosCadProjeto(doc);
  for (final o in obs) {
    final p = (o['posicao'] is List && (o['posicao'] as List).length == 3) ? (o['posicao'] as List) : <Object?>[0, 0, 0];
    final onde = 'translate([${p.join(', ')}]) ';
    final tipo = o['tipo'].toString();
    if (tipo == 'caixa') {
      linhas.add('    $onde' 'cube([${(o['dimensoes'] as List)[0]}, ${(o['dimensoes'] as List)[1]}, ${(o['dimensoes'] as List)[2]}], center = true);');
    } else if (tipo == 'plano') linhas.add('    $onde' 'cube([${(o['dimensoes'] as List)[0]}, ${(o['dimensoes'] as List)[1]}, 0.01], center = true);');
    else if (tipo == 'esfera') linhas.add('    $onde' 'sphere(r = ${o['raio']}, \$fn = 48);');
    else if (tipo == 'cilindro') linhas.add('    $onde' 'cylinder(h = ${o['altura']}, r = ${o['raio']}, center = true, \$fn = 48);');
    else if (tipo == 'cone') linhas.add('    $onde' 'cylinder(h = ${o['altura']}, r1 = ${o['raio']}, r2 = 0, center = true, \$fn = 48);');
  }
  linhas.addAll(<String>['  }', '}', '']);
  return linhas.join('\n');
}

// aliases
final slug = slugCadProjeto;
final chaveObjeto = chaveObjetoCadProjeto;
final problemas = problemasCadProjeto;
final validar = validarCadProjeto;
final reparar = repararCadProjeto;
final gerarScad = gerarScadCadProjeto;
final TIPOS = tiposCadProjeto;
final ESCALA_MM = escalaMmCadProjeto;
final UNIDADES = unidadesCadProjeto;
final configurarNucleo = configurarNucleoCadProjeto;
final nucleo = nucleoCadProjeto;

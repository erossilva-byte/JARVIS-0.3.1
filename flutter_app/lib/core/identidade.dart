// ignore_for_file: non_constant_identifier_names, prefer_if_null_operators, prefer_interpolation_to_compose_strings

import 'dart:convert';
import 'dart:math' as math;

const String CHAVE_IDENTIDADE = 'jv_identidade';
const String CHAVE_BIO_IDENTIDADE = 'jv_identidade_bio';
const String CHAVE_CHAVE_IDENTIDADE = 'jv_identidade_chave';
const String CHAVE_CFG_IDENTIDADE = 'jv_identidade_cfg';
const int LIMITE_PERFIS_IDENTIDADE = 80;
const int LIMITE_BYTES_IDENTIDADE = 1024 * 1024;
const int LIMITE_AMOSTRAS_IDENTIDADE = 8;
const int LIMITE_HISTORICO_IDENTIDADE = 40;
const int FOTO_MAX_BYTES_IDENTIDADE = 220 * 1024;

const Map<String, int> CAMPOS_IDENTIDADE = {
  'nome': 60, 'apelido': 40, 'nascimento': 10, 'alturaCm': 3, 'pesoKg': 6, 'idadeBase': 3, 'idadeEm': 10, 'profissao': 60,
  'relacao': 60, 'telefone': 24, 'email': 90, 'endereco': 120, 'cidade': 60,
  'descricao': 500, 'preferencias': 500, 'interesses': 500, 'observacoes': 900, 'contexto': 500,
};

const Map<String, String> ROTULO_IDENTIDADE = {
  'nome': 'Nome', 'apelido': 'Apelido', 'nascimento': 'Nascimento', 'alturaCm': 'Altura', 'pesoKg': 'Peso', 'idadeBase': 'Idade informada',
  'profissao': 'Profissão', 'relacao': 'Relação', 'telefone': 'Telefone', 'email': 'E-mail',
  'endereco': 'Endereço', 'cidade': 'Cidade', 'descricao': 'Descrição',
  'preferencias': 'Preferências', 'interesses': 'Interesses',
  'observacoes': 'Observações', 'contexto': 'Contexto de relacionamento',
};

const Map<String, dynamic> PADRAO_IDENTIDADE = {
  'voz': true, 'rosto': false, 'limiar': 0.78, 'margem': 0.07,
  'falaMin': 1.5, 'snrMin': 10, 'rostoLimiar': 0.88, 'contexto': true, 'confirmar': true,
};

const Map<String, List<num>> LIMITES_IDENTIDADE = {
  'limiar': [0.68, 0.92], 'margem': [0.04, 0.15], 'falaMin': [1, 5],
  'snrMin': [6, 30], 'rostoLimiar': [0.84, 0.96],
};

const Map<String, String> ESTADOS_IDENTIDADE = {
  'IDENTIFICADO': 'identificado', 'NAO_IDENTIFICADO': 'nao-identificado',
  'INCONCLUSIVO': 'inconclusivo', 'DESATIVADO': 'desativado', 'SEM_PERFIL': 'sem-perfil',
};

abstract class IdentidadeStore {
  String? getItem(String key);
  bool setItem(String key, String value);
}

class MemoriaIdentidadeStore implements IdentidadeStore {
  final Map<String, String> _dados = <String, String>{};
  @override
  String? getItem(String key) => _dados[key];
  @override
  bool setItem(String key, String value) {
    _dados[key] = value;
    return true;
  }
}

abstract class IdentidadeCrypto {
  Future<String> cifrar(String texto);
  Future<String> decifrar(Map<String, dynamic> pacote);
}

String limparIdentidade(dynamic txt, int max) {
  var s = txt == null ? '' : txt.toString();
  s = s.replaceAll(RegExp(r'[\u0000-\u0008\u000b\u000c\u000e-\u001f\u007f]'), ' ');
  s = s.replaceAll(RegExp(r'[<>]'), '');
  s = s.replaceAll(RegExp(r'[ \t]+'), ' ');
  s = s.replaceAll(RegExp(r'\n{3,}'), '\n\n');
  s = s.trim();
  if (s.length > max) s = s.substring(0, max);
  return s;
}

String normalizarIdentidade(dynamic txt) {
  var s = txt == null ? '' : txt.toString();
  const acentos = {
    'á': 'a', 'à': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a',
    'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
    'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i',
    'ó': 'o', 'ò': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o',
    'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u',
    'ç': 'c', 'ñ': 'n',
  };
  final buf = StringBuffer();
  for (final ch in s.toLowerCase().split('')) {
    buf.write(acentos[ch] ?? ch);
  }
  s = buf.toString();
  s = s.replaceAll(RegExp(r'[^a-z0-9 ]+'), ' ');
  s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
  return s;
}

int bytesIdentidade(dynamic lista) {
  final t = jsonEncode(lista ?? []);
  return utf8.encode(t).length;
}



String novoIdIdentidade({int? relogioMs}) {
  final r = relogioMs ?? DateTime.now().millisecondsSinceEpoch;
  return 'id_${r.toRadixString(36)}_${(math.Random().nextDouble() * 100000).floor().toRadixString(36)}';
}

// storage helpers
String _lerCruIdentidade(IdentidadeStore? store, String chave) {
  final s = store;
  if (s == null) return '';
  try { return s.getItem(chave) ?? ''; } catch (_) { return ''; }
}

bool _gravarCruIdentidade(IdentidadeStore? store, String chave, String valor) {
  final s = store;
  if (s == null) return false;
  try { return s.setItem(chave, valor); } catch (_) { return false; }
}

List<Map<String, dynamic>> perfisIdentidade(IdentidadeStore? store) {
  final bruto = _lerCruIdentidade(store, CHAVE_IDENTIDADE);
  if (bruto.isEmpty) return <Map<String, dynamic>>[];
  try {
    final j = jsonDecode(bruto);
    if (j is List) {
      return j.where((p) => p is Map && p['id'] is String).cast<Map<String, dynamic>>().toList();
    }
  } catch (_) {}
  return <Map<String, dynamic>>[];
}

bool gravarPerfisIdentidade(IdentidadeStore? store, List<Map<String, dynamic>> lista) {
  final limpos = lista.map((p) {
    final c = Map<String, dynamic>.from(p);
    c.remove('vozes');
    return c;
  }).toList();
  if (bytesIdentidade(limpos) > LIMITE_BYTES_IDENTIDADE) return false;
  return _gravarCruIdentidade(store, CHAVE_IDENTIDADE, jsonEncode(limpos));
}


Map<String, dynamic> limitarConfigIdentidade(Map<String, dynamic>? cfg) {
  final c = Map<String, dynamic>.from(PADRAO_IDENTIDADE);
  if (cfg != null) c.addAll(cfg);
  for (final k in LIMITES_IDENTIDADE.keys) {
    final faixa = LIMITES_IDENTIDADE[k]!;
    var n = c[k];
    var numVal = (n is num) ? n.toDouble() : double.tryParse('$n');
    if (numVal == null || !numVal.isFinite) numVal = (PADRAO_IDENTIDADE[k] as num).toDouble();
    final lo = faixa[0].toDouble();
    final hi = faixa[1].toDouble();
    if (numVal < lo) numVal = lo;
    if (numVal > hi) numVal = hi;
    c[k] = numVal;
  }
  c['voz'] = c['voz'] != false;
  c['rosto'] = c['rosto'] == true;
  c['contexto'] = c['contexto'] != false;
  c['confirmar'] = c['confirmar'] != false;
  return c;
}

Map<String, dynamic> configIdentidade(IdentidadeStore? store) {
  final cfg = Map<String, dynamic>.from(PADRAO_IDENTIDADE);
  final bruto = _lerCruIdentidade(store, CHAVE_CFG_IDENTIDADE);
  if (bruto.isNotEmpty) {
    try {
      final j = jsonDecode(bruto);
      if (j is Map) {
        for (final k in PADRAO_IDENTIDADE.keys) {
          if (j[k] != null) cfg[k] = j[k];
        }
      }
    } catch (_) {}
  }
  return limitarConfigIdentidade(cfg);
}

Map<String, dynamic> salvarConfigIdentidade(IdentidadeStore? store, Map<String, dynamic>? patch) {
  final base = configIdentidade(store);
  if (patch != null) base.addAll(patch);
  final c = limitarConfigIdentidade(base);
  _gravarCruIdentidade(store, CHAVE_CFG_IDENTIDADE, jsonEncode(c));
  return c;
}

bool dataValidaIdentidade(dynamic txt) {
  if (txt is! String) return false;
  final s = txt.trim();
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(s)) return false;
  try {
    final d = DateTime.parse(s);
    // check round-trip
    final iso = '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    return iso == s;
  } catch (_) {
    return false;
  }
}

Map<String, dynamic>? idadeDetalhadaIdentidade(dynamic nascimento, Map<String, dynamic>? perfil, {int? hojeMs}) {
  final hoje = hojeMs != null ? DateTime.fromMillisecondsSinceEpoch(hojeMs, isUtc: true) : DateTime.now().toUtc();
  if (nascimento is String && nascimento.trim().isNotEmpty) {
    if (!dataValidaIdentidade(nascimento)) return null;
    try {
      final nasc = DateTime.parse(nascimento);
      var anos = hoje.year - nasc.year;
      var meses = hoje.month - nasc.month;
      if (hoje.day < nasc.day) meses -= 1;
      if (meses < 0) { anos -= 1; meses += 12; }
      if (anos < 0) return null;
      return {'anos': anos, 'meses': meses, 'totalMeses': anos * 12 + meses, 'aproximada': false};
    } catch (_) { return null; }
  }
  // idadeBase
  final baseRaw = perfil?['idadeBase'];
  final base = (baseRaw is num) ? baseRaw.toInt() : int.tryParse('$baseRaw');
  if (base == null) return null;
  final em = perfil?['idadeEm'];
  if (em is String && em.trim().isNotEmpty) {
    if (!dataValidaIdentidade(em)) return null;
    try {
      final ref = DateTime.parse(em);
      final diffMs = hoje.difference(ref).inMilliseconds;
      final mesesTotal = (diffMs / (1000 * 60 * 60 * 24 * 30.44)).floor();
      final anos = (base + mesesTotal ~/ 12);
      final meses = mesesTotal % 12;
      if (anos < 0) return null;
      return {'anos': anos, 'meses': meses, 'totalMeses': anos * 12 + meses, 'aproximada': true};
    } catch (_) { return null; }
  }
  return {'anos': base, 'meses': 0, 'totalMeses': base * 12, 'aproximada': true};
}



List<Map<String, dynamic>> camposPersonalizadosIdentidade(dynamic lista) {
  if (lista is! List) return <Map<String, dynamic>>[];
  final out = <Map<String, dynamic>>[];
  for (final c in lista.take(12)) {
    if (c is! Map) continue;
    final rotulo = limparIdentidade(c['rotulo'], 40);
    final valor = limparIdentidade(c['valor'], 120);
    if (rotulo.isEmpty || valor.isEmpty) continue;
    out.add({'rotulo': rotulo, 'valor': valor});
  }
  return out;
}

Map<String, dynamic> prepararIdentidade(dynamic dados, Map<String, dynamic>? atual, {int? relogioMs}) {
  final d = (dados is Map) ? dados : <String, dynamic>{};
  final agora = relogioMs ?? DateTime.now().millisecondsSinceEpoch;
  final p = Map<String, dynamic>.from(atual ?? <String, dynamic>{});
  // base fields
  for (final campo in CAMPOS_IDENTIDADE.keys) {
    if (d.containsKey(campo)) {
      final max = CAMPOS_IDENTIDADE[campo]!;
      if (d[campo] == null) {
        p[campo] = null;
      } else if (campo == 'alturaCm' || campo == 'pesoKg' || campo == 'idadeBase') {
        final n = (d[campo] is num) ? d[campo] : num.tryParse('${d[campo]}');
        p[campo] = n;
      } else {
        p[campo] = limparIdentidade(d[campo], max);
      }
    }
  }
  if (d['campos'] != null) p['campos'] = camposPersonalizadosIdentidade(d['campos']);
  if (!p.containsKey('id') || p['id'] == null || (p['id'] as String).isEmpty) {
    p['id'] = novoIdIdentidade(relogioMs: agora);
  }
  if (!p.containsKey('criado') || p['criado'] == null) p['criado'] = agora;
  p['atualizado'] = agora;
  if (p['consentimento'] == null) p['consentimento'] = <String, dynamic>{};
  if (p['vozPronta'] == null) p['vozPronta'] = false;
  if (p['amostras'] == null) p['amostras'] = 0;
  return p;
}

String validarIdentidade(Map<String, dynamic>? p) {
  if (p == null) return 'Perfil inválido.';
  final nome = p['nome'];
  if (nome == null || nome.toString().trim().isEmpty) return 'Nome é obrigatório.';
  if (p['nascimento'] != null && p['nascimento'].toString().trim().isNotEmpty && !dataValidaIdentidade(p['nascimento'])) {
    return 'Data de nascimento inválida (use AAAA-MM-DD).';
  }
  if (p['idadeBase'] != null) {
    final ib = (p['idadeBase'] is num) ? p['idadeBase'] as num : num.tryParse('${p['idadeBase']}');
    if (ib == null || ib < 0 || ib > 129) return 'A idade informada deve ficar entre 0 e 129 anos.';
    if (p['idadeEm'] != null && p['idadeEm'].toString().trim().isNotEmpty && !dataValidaIdentidade(p['idadeEm'])) {
      return 'A data de referência da idade informada é inválida.';
    }
  }
  if (p['email'] != null && p['email'].toString().trim().isNotEmpty) {
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$').hasMatch(p['email'].toString())) return 'E-mail inválido.';
  }
  return '';
}

// CRUD with injected store
Map<String, dynamic>? obterIdentidade(IdentidadeStore? store, dynamic id) {
  final lista = perfisIdentidade(store);
  for (final p in lista) {
    if (p['id'] == id) return p;
  }
  return null;
}

List<Map<String, dynamic>> listarIdentidade(IdentidadeStore? store) {
  final lista = perfisIdentidade(store);
  final copia = List<Map<String, dynamic>>.from(lista);
  copia.sort((a, b) => normalizarIdentidade(a['nome']).compareTo(normalizarIdentidade(b['nome'])));
  return copia;
}

Map<String, dynamic> salvarIdentidade(IdentidadeStore? store, dynamic dados, {int? relogioMs}) {
  final lista = perfisIdentidade(store);
  final atual = (dados is Map && dados['id'] != null) ? obterIdentidade(store, dados['id']) : null;
  if (dados is Map && dados['id'] != null && atual == null) {
    return {'ok': false, 'erro': 'Perfil não encontrado.'};
  }
  final p = prepararIdentidade(dados, atual, relogioMs: relogioMs);
  final erro = validarIdentidade(p);
  if (erro.isNotEmpty) return {'ok': false, 'erro': erro};
  if (atual == null && lista.length >= LIMITE_PERFIS_IDENTIDADE) {
    return {'ok': false, 'erro': 'Limite de $LIMITE_PERFIS_IDENTIDADE perfis. Apague algum antes de criar outro.'};
  }
  final proxima = atual == null
      ? (lista..add(p))
      : lista.map((x) => x['id'] == p['id'] ? p : x).toList();
  if (!gravarPerfisIdentidade(store, proxima)) {
    return {'ok': false, 'erro': 'Não foi possível gravar os perfis neste aparelho (limite de 1 MB).'};
  }
  return {'ok': true, 'perfil': p};
}

Map<String, dynamic> removerIdentidade(IdentidadeStore? store, dynamic id) {
  final lista = perfisIdentidade(store);
  final proxima = lista.where((p) => p['id'] != id).toList();
  if (proxima.length == lista.length) return {'ok': false, 'erro': 'Perfil não encontrado.'};
  if (!gravarPerfisIdentidade(store, proxima)) return {'ok': false, 'erro': 'Não foi possível gravar os perfis.'};
  return {'ok': true};
}

List<Map<String, dynamic>> buscarIdentidade(IdentidadeStore? store, dynamic termo) {
  final t = normalizarIdentidade(termo);
  if (t.isEmpty) return listarIdentidade(store);
  return listarIdentidade(store).where((p) {
    return normalizarIdentidade(p['nome']).contains(t) ||
        normalizarIdentidade(p['apelido']).contains(t) ||
        normalizarIdentidade(p['profissao']).contains(t) ||
        normalizarIdentidade(p['relacao']).contains(t);
  }).toList();
}

Map<String, dynamic> resolverIdentidade(IdentidadeStore? store, dynamic termo) {
  final t = normalizarIdentidade(termo);
  if (t.isEmpty) return {'tipo': 'nenhum', 'candidatos': <dynamic>[]};
  final todos = listarIdentidade(store);
  final exatos = todos.where((p) {
    return normalizarIdentidade(p['nome']) == t || (p['apelido'] != null && normalizarIdentidade(p['apelido']) == t);
  }).toList();
  if (exatos.length == 1) return {'tipo': 'exato', 'perfil': exatos.first, 'candidatos': exatos};
  if (exatos.length > 1) return {'tipo': 'ambiguo', 'candidatos': exatos};
  final parciais = todos.where((p) {
    return normalizarIdentidade(p['nome']).contains(t) || (p['apelido'] != null && normalizarIdentidade(p['apelido']).contains(t));
  }).toList();
  if (parciais.length == 1) return {'tipo': 'unico', 'perfil': parciais.first, 'candidatos': parciais};
  if (parciais.length > 1) return {'tipo': 'ambiguo', 'candidatos': parciais};
  return {'tipo': 'nenhum', 'candidatos': <dynamic>[]};
}

// consentimento
Map<String, dynamic> consentirIdentidade(IdentidadeStore? store, dynamic id, String tipo, dynamic texto, {int? relogioMs}) {
  if (tipo != 'voz' && tipo != 'rosto') return {'ok': false, 'erro': 'Tipo de consentimento desconhecido.'};
  final p = obterIdentidade(store, id);
  if (p == null) return {'ok': false, 'erro': 'Perfil não encontrado.'};
  final agora = relogioMs ?? DateTime.now().millisecondsSinceEpoch;
  p['consentimento'] = p['consentimento'] ?? <String, dynamic>{};
  final cm = (p['consentimento'] as Map<String, dynamic>);
  final finalidade = limparIdentidade(texto ?? (tipo == 'voz' ? 'Comparar a minha voz com este perfil neste aparelho' : 'Comparar a minha fotografia com este perfil neste aparelho'), 160);
  cm[tipo] = {'ok': true, 'em': agora, 'finalidade': finalidade};
  p['atualizado'] = agora;
  final lista = perfisIdentidade(store).map((x) => x['id'] == p['id'] ? p : x).toList();
  if (!gravarPerfisIdentidade(store, lista)) return {'ok': false, 'erro': 'Não foi possível gravar o consentimento.'};
  return {'ok': true, 'perfil': p};
}

Map<String, dynamic> revogarConsentimentoIdentidade(IdentidadeStore? store, dynamic id, String tipo, {IdentidadeCrypto? crypto}) {
  final p = obterIdentidade(store, id);
  if (p == null) return {'ok': false, 'erro': 'Perfil não encontrado.'};
  p['consentimento'] = p['consentimento'] ?? <String, dynamic>{};
  (p['consentimento'] as Map<String, dynamic>)[tipo] = {'ok': false};
  if (tipo == 'voz') {
    p['vozPronta'] = false;
    p['amostras'] = 0;
  }
  if (tipo == 'rosto') p['rosto'] = null;
  p['atualizado'] = DateTime.now().millisecondsSinceEpoch;
  final lista = perfisIdentidade(store).map((x) => x['id'] == p['id'] ? p : x).toList();
  if (!gravarPerfisIdentidade(store, lista)) return {'ok': false, 'erro': 'Não foi possível revogar o consentimento.'};
  return {'ok': true, 'perfil': p};
}

// definirRosto
Map<String, dynamic> definirRostoIdentidade(IdentidadeStore? store, dynamic id, dynamic descritor, {int? relogioMs}) {
  final p = obterIdentidade(store, id);
  if (p == null) return {'ok': false, 'erro': 'Perfil não encontrado.'};
  final cons = p['consentimento'];
  if (cons is! Map || cons['rosto'] is! Map || (cons['rosto'] as Map)['ok'] != true) {
    return {'ok': false, 'erro': 'É preciso autorizar a referência visual antes de criá-la.'};
  }
  final d = (descritor is Map) ? descritor : <String, dynamic>{};
  final dhash = d['dhash']?.toString() ?? '';
  if (!RegExp(r'^[0-9a-f]{16}$').hasMatch(dhash)) return {'ok': false, 'erro': 'Descritor visual inválido.'};
  final agora = relogioMs ?? DateTime.now().millisecondsSinceEpoch;
  p['rosto'] = {'dhash': dhash, 'aspecto': (d['aspecto'] is num) ? d['aspecto'] : 1, 'criado': agora};
  p['atualizado'] = agora;
  final lista = perfisIdentidade(store).map((x) => x['id'] == p['id'] ? p : x).toList();
  if (!gravarPerfisIdentidade(store, lista)) return {'ok': false, 'erro': 'Não foi possível gravar a referência visual.'};
  return {'ok': true, 'perfil': p};
}

// definirFoto
Map<String, dynamic> definirFotoIdentidade(IdentidadeStore? store, dynamic id, dynamic dataUrl, {int? relogioMs}) {
  final p = obterIdentidade(store, id);
  if (p == null) return {'ok': false, 'erro': 'Perfil não encontrado.'};
  if (dataUrl == null || dataUrl.toString().isEmpty) {
    // removerFoto
    p['foto'] = '';
    p['rosto'] = null;
    p['consentimento'] = p['consentimento'] ?? <String, dynamic>{};
    (p['consentimento'] as Map)['rosto'] = {'ok': false};
    p['atualizado'] = relogioMs ?? DateTime.now().millisecondsSinceEpoch;
    final lista = perfisIdentidade(store).map((x) => x['id'] == p['id'] ? p : x).toList();
    if (!gravarPerfisIdentidade(store, lista)) return {'ok': false, 'erro': 'Não foi possível remover a foto.'};
    return {'ok': true, 'perfil': p};
  }
  final s = dataUrl.toString();
  if (!RegExp(r'^data:image\/(jpeg|png|webp);base64,[A-Za-z0-9+/=]+$').hasMatch(s)) {
    return {'ok': false, 'erro': 'Formato de imagem não aceito. Use JPEG, PNG ou WebP.'};
  }
  final idx = s.indexOf(',');
  final aprox = ((s.length - idx - 1) * 3 / 4).ceil();
  if (aprox > FOTO_MAX_BYTES_IDENTIDADE) return {'ok': false, 'erro': 'Foto acima de 220 kB. Reduza o recorte antes de salvar.'};
  final agora = relogioMs ?? DateTime.now().millisecondsSinceEpoch;
  p['foto'] = s;
  p['atualizado'] = agora;
  final lista = perfisIdentidade(store).map((x) => x['id'] == p['id'] ? p : x).toList();
  if (!gravarPerfisIdentidade(store, lista)) return {'ok': false, 'erro': 'Não foi possível gravar a foto.'};
  return {'ok': true, 'perfil': p};
}

// descrever
String descreverIdentidade(Map<String, dynamic>? p) {
  if (p == null) return '';
  final partes = <String>[];
  final dd = idadeDetalhadaIdentidade(p['nascimento'], p);
  if (dd != null) {
    partes.add('${dd['aproximada'] == true ? 'idade aproximada: ' : ''}${dd['anos']} anos${(dd['meses'] as int) > 0 ? ' e ${dd['meses']} meses' : ''}');
  }
  if (p['apelido'] != null && p['apelido'].toString().isNotEmpty) partes.add('também conhecido como ${p['apelido']}');
  if (p['relacao'] != null && p['relacao'].toString().isNotEmpty) partes.add(p['relacao'].toString());
  if (p['profissao'] != null && p['profissao'].toString().isNotEmpty) partes.add(p['profissao'].toString());
  if (p['pesoKg'] != null) partes.add('peso: ${p['pesoKg']} kg');
  if (p['alturaCm'] != null) partes.add('altura: ${p['alturaCm']} cm');
  if (p['cidade'] != null && p['cidade'].toString().isNotEmpty) partes.add('mora em ${p['cidade']}');
  if (p['descricao'] != null && p['descricao'].toString().isNotEmpty) partes.add(p['descricao'].toString());
  if (p['preferencias'] != null && p['preferencias'].toString().isNotEmpty) partes.add('preferências: ${p['preferencias']}');
  if (p['interesses'] != null && p['interesses'].toString().isNotEmpty) partes.add('interesses: ${p['interesses']}');
  if (p['observacoes'] != null && p['observacoes'].toString().isNotEmpty) partes.add('observações: ${p['observacoes']}');
  if (p['contexto'] != null && p['contexto'].toString().isNotEmpty) partes.add('contexto: ${p['contexto']}');
  final campos = p['campos'];
  if (campos is List) {
    for (final c in campos) {
      if (c is Map) partes.add('${c['rotulo']}: ${c['valor']}');
    }
  }
  final nome = (p['nome']?.toString().isNotEmpty ?? false) ? p['nome'].toString() : 'sem nome';
  return '$nome${partes.isNotEmpty ? ' — ${partes.join('. ')}' : '. Nenhuma informação além do nome.'}';
}

// resumo
Map<String, dynamic> resumoIdentidade(IdentidadeStore? store) {
  final lista = listarIdentidade(store);
  final comVoz = lista.where((p) => p['vozPronta'] == true).length;
  final comRosto = lista.where((p) => p['rosto'] != null).length;
  return {'total': lista.length, 'comVoz': comVoz, 'comRosto': comRosto};
}

// avaliarAmostra (pure)
Map<String, dynamic> avaliarAmostraIdentidade(Map<String, dynamic>? analise, Map<String, dynamic>? cfg) {
  final c = cfg ?? configIdentidade(null);
  final problemas = <String>[];
  final q = (analise is Map) ? (analise as Map)['qualidade'] : null;
  // minimal: check falaMin and snrMin if present
  if (q is Map) {
    final falaSeg = (q['falaSeg'] is num) ? (q['falaSeg'] as num).toDouble() : 0.0;
    final snrDb = (q['snrDb'] is num) ? (q['snrDb'] as num).toDouble() : 0.0;
    final falaMin = (c['falaMin'] is num) ? (c['falaMin'] as num).toDouble() : 1.5;
    final snrMin = (c['snrMin'] is num) ? (c['snrMin'] as num).toDouble() : 10.0;
    if (falaSeg < falaMin) problemas.add('Fala muito curta (${falaSeg.toStringAsFixed(1)}s; mínimo ${falaMin.toStringAsFixed(1)}s).');
    if (snrDb < snrMin) problemas.add('Áudio ruidoso (SNR ${snrDb.toStringAsFixed(1)} dB; mínimo ${snrMin.toStringAsFixed(1)} dB).');
  }
  return {'ok': problemas.isEmpty, 'problemas': problemas};
}

// ignore_for_file: curly_braces_in_flow_control_structures, prefer_if_null_operators, prefer_interpolation_to_compose_strings
/// Sincronização de memória e rotinas entre PC e celular — Dart puro.
///
/// Espelho do `sync_pacote.js` da raiz: define o envelope `jarvis-sync/1`,
/// valida o formato, assina com HMAC-SHA256 e confere a assinatura, o prazo e
/// a origem/destino. O transporte (HTTPS do pareamento) e a aplicação das
/// notas/rotinas ficam nas camadas de ambiente.
///
/// O segredo do pareamento nunca vai no payload: só alimenta o HMAC. A
/// verificação checa primeiro a assinatura; só depois valida o conteúdo, o
/// prazo (5 min por padrão), origem/destino esperados e repetição por id.
library;

import 'dart:convert';

import 'licoes_app.dart';

// Alias em maiúsculas (espelho do JS) para facilitar testes de contrato.

// Nomes em camelCase (convenção Dart) — os mesmos valores.
const protocoloSync = 'jarvis-sync/1';
const versaoSync = 1;
const limiteBytesSync = 512 * 1024;
const limiteTextoNotaSync = 200 * 1024;
const maxMemoriaSync = 500;
const maxRotinasSync = 200;
const maxLicoesSync = 200;
const maxPassosSync = 60;
const maxTagsSync = 50;
const maxExtrasSync = 30;
const validadePadraoMsSync = 5 * 60 * 1000;
const toleranciaFuturoMsSync = 60 * 1000;
const tiposPassoSync = <String>['falar', 'abrir_app', 'musica', 'mensagem', 'volume', 'sem_tela'];

const _camposPayload = <String>['protocolo', 'versao', 'id', 'emitidoEm', 'origem', 'destino', 'memoria', 'rotinas', 'licoes'];
const _camposNota = <String>['id', 'titulo', 'texto', 'tema', 'tags', 'importancia', 'criadaEm', 'atualizadaEm', 'usos', 'caminho', 'hashSincronizado', 'extras'];
const _camposRotina = <String>['id', 'nome', 'hora', 'minuto', 'dias', 'passos', 'ativa', 'ultimaEm'];
const _camposPasso = <String>['tipo', 'texto'];
const _camposEnvelope = <String>['protocolo', 'payload', 'assinatura'];

final _idRe = RegExp(r'^[A-Za-z0-9_.:-]{1,80}$');
final _idNotaRe = RegExp(r'^[A-Za-z0-9_.:-]{1,120}$');
final _hexRe = RegExp(r'^[0-9a-f]{64}$');

// ---------- HMAC-SHA256 puro (espelho do administracao.dart) ----------

const _kSha256 = <int>[
  0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1,
  0x923f82a4, 0xab1c5ed5, 0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
  0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786,
  0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
  0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147,
  0x06ca6351, 0x14292967, 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
  0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b,
  0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
  0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a,
  0x5b9cca4f, 0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
  0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
];

int _rotr(int x, int n) => ((x >> n) | (x << (32 - n))) & 0xffffffff;

List<int> _sha256Bytes(List<int> mensagem) {
  const mascara = 0xffffffff;
  final bits = mensagem.length * 8;
  final dados = <int>[...mensagem, 0x80];
  while (dados.length % 64 != 56) {
    dados.add(0);
  }
  for (var i = 7; i >= 0; i--) {
    dados.add((bits >> (i * 8)) & 0xff);
  }
  var h0 = 0x6a09e667, h1 = 0xbb67ae85, h2 = 0x3c6ef372, h3 = 0xa54ff53a;
  var h4 = 0x510e527f, h5 = 0x9b05688c, h6 = 0x1f83d9ab, h7 = 0x5be0cd19;
  for (var bloco = 0; bloco < dados.length; bloco += 64) {
    final w = List<int>.filled(64, 0);
    for (var i = 0; i < 16; i++) {
      final j = bloco + i * 4;
      w[i] = ((dados[j] << 24) | (dados[j + 1] << 16) | (dados[j + 2] << 8) | dados[j + 3]) & mascara;
    }
    for (var i = 16; i < 64; i++) {
      final s0 = _rotr(w[i - 15], 7) ^ _rotr(w[i - 15], 18) ^ (w[i - 15] >> 3);
      final s1 = _rotr(w[i - 2], 17) ^ _rotr(w[i - 2], 19) ^ (w[i - 2] >> 10);
      w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & mascara;
    }
    var a = h0, b = h1, c = h2, d = h3, e = h4, f = h5, g = h6, h = h7;
    for (var i = 0; i < 64; i++) {
      final s1 = _rotr(e, 6) ^ _rotr(e, 11) ^ _rotr(e, 25);
      final ch = (e & f) ^ ((~e & mascara) & g);
      final temp1 = (h + s1 + ch + _kSha256[i] + w[i]) & mascara;
      final s0 = _rotr(a, 2) ^ _rotr(a, 13) ^ _rotr(a, 22);
      final maj = (a & b) ^ (a & c) ^ (b & c);
      final temp2 = (s0 + maj) & mascara;
      h = g; g = f; f = e; e = (d + temp1) & mascara;
      d = c; c = b; b = a; a = (temp1 + temp2) & mascara;
    }
    h0 = (h0 + a) & mascara; h1 = (h1 + b) & mascara;
    h2 = (h2 + c) & mascara; h3 = (h3 + d) & mascara;
    h4 = (h4 + e) & mascara; h5 = (h5 + f) & mascara;
    h6 = (h6 + g) & mascara; h7 = (h7 + h) & mascara;
  }
  final saida = <int>[];
  for (final parte in <int>[h0, h1, h2, h3, h4, h5, h6, h7]) {
    saida..add((parte >> 24) & 0xff)..add((parte >> 16) & 0xff)
        ..add((parte >> 8) & 0xff)..add(parte & 0xff);
  }
  return saida;
}

String _hexDosBytes(List<int> bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

/// SHA-256 do texto em UTF-8, hexadecimal minúsculo (usado por quem confere hash).
String sha256Hex(String mensagem) =>
    _hexDosBytes(_sha256Bytes(utf8.encode(mensagem)));

String hmacSha256Hex(String segredo, String mensagem) {
  if (segredo.isEmpty) throw ArgumentError('Segredo vazio: use a chave do pareamento.');
  List<int> chave = utf8.encode(segredo);
  if (chave.length > 64) chave = _sha256Bytes(chave);
  final bloco = List<int>.filled(64, 0);
  for (var i = 0; i < chave.length; i++) bloco[i] = chave[i];
  final ipad = bloco.map((b) => b ^ 0x36).toList();
  final opad = bloco.map((b) => b ^ 0x5c).toList();
  final interno = _sha256Bytes(<int>[...ipad, ...utf8.encode(mensagem)]);
  return _hexDosBytes(_sha256Bytes(<int>[...opad, ...interno]));
}

// ---------- JSON canônico ----------

Object? _ordenar(Object? valor, int profundidade) {
  if (profundidade > 8) throw ArgumentError('Payload aninhado demais.');
  if (valor == null || valor is String || valor is bool) return valor;
  if (valor is num) {
    if (valor is double && !valor.isFinite) throw ArgumentError('Número inválido no payload.');
    return valor;
  }
  if (valor is List) {
    return valor.map((item) => _ordenar(item, profundidade + 1)).toList();
  }
  if (valor is Map) {
    final saida = <String, Object?>{};
    final chaves = valor.keys.map((k) => k.toString()).toList()..sort();
    for (final chave in chaves) {
      final v = valor[chave];
      if (v != null) saida[chave] = _ordenar(v, profundidade + 1);
    }
    return saida;
  }
  throw ArgumentError('Valor inválido no payload.');
}

String canonizar(Object? valor) => jsonEncode(_ordenar(valor, 0));

// ---------- Validação ----------

String _textoObrigatorio(Object? valor, String campo, int maximo) {
  if (valor is! String) throw ArgumentError('$campo deve ser texto.');
  final t = valor.trim();
  if (t.isEmpty) throw ArgumentError('$campo não pode ficar vazio.');
  if (t.length > maximo) throw ArgumentError('$campo passou do tamanho máximo ($maximo).');
  if (RegExp(r'[\u0000-\u001f\u007f]').hasMatch(t)) throw ArgumentError('$campo contém caractere de controle.');
  return t;
}

String _textoOpcional(Object? valor, String campo, int maximo) {
  if (valor == null) return '';
  if (valor is! String) throw ArgumentError('$campo deve ser texto.');
  final t = valor.trim();
  if (t.length > maximo) throw ArgumentError('$campo passou do tamanho máximo ($maximo).');
  if (RegExp(r'[\u0000-\u001f\u007f]').hasMatch(t)) throw ArgumentError('$campo contém caractere de controle.');
  return t;
}

int _inteiro(Object? valor, String campo, int minimo, int maximo) {
  if (valor is! int || valor < minimo || valor > maximo) {
    throw ArgumentError('$campo deve ser inteiro entre $minimo e $maximo.');
  }
  return valor;
}

int? _tempoMs(Object? valor, String campo, bool obrigatorio) {
  if (valor == null) {
    if (obrigatorio) throw ArgumentError('$campo é obrigatório.');
    return null;
  }
  if (valor is DateTime) {
    final ms = valor.millisecondsSinceEpoch;
    if (!ms.isFinite || ms < 0) throw ArgumentError('$campo inválido.');
    return ms;
  }
  if (valor is num) {
    if (!valor.isFinite || valor < 0) throw ArgumentError('$campo inválido.');
    return valor.round();
  }
  if (valor is String && valor.trim().isNotEmpty) {
    final ms = DateTime.tryParse(valor.trim())?.millisecondsSinceEpoch;
    if (ms == null) throw ArgumentError('$campo inválido.');
    return ms;
  }
  throw ArgumentError('$campo inválido.');
}

String? _isoDeTempo(Object? valor, String campo, bool obrigatorio) {
  final ms = _tempoMs(valor, campo, obrigatorio);
  return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true).toIso8601String();
}

String _normalizarIdNota(Object? valor) {
  if (valor is! String) throw ArgumentError('id da nota deve ser texto.');
  final id = valor.trim();
  if (!_idNotaRe.hasMatch(id)) {
    throw ArgumentError('id da nota inválido: use 1 a 120 caracteres entre letras, números, ponto, dois-pontos, sublinhado ou hífen.');
  }
  return id;
}

String _normalizarIdPayload(Object? valor) {
  if (valor is! String) throw ArgumentError('id do pacote deve ser texto.');
  final id = valor.trim();
  if (!_idRe.hasMatch(id)) throw ArgumentError('id do pacote inválido.');
  return id;
}

String _normalizarCaminhoNota(Object? valor) {
  if (valor == null || valor == '') return '';
  if (valor is! String) throw ArgumentError('caminho da nota deve ser texto.');
  var bruto = valor.trim().replaceAll(r'\', '/');
  if (bruto.isEmpty) return '';
  if (bruto.startsWith('/') || RegExp(r'^[A-Za-z]:').hasMatch(bruto)) {
    throw ArgumentError('Caminho de nota não pode ser absoluto.');
  }
  final partes = bruto.split('/').where((p) => p.isNotEmpty).toList();
  if (partes.isEmpty || partes.any((p) => p == '.' || p == '..')) {
    throw ArgumentError('Caminho de nota inválido.');
  }
  final relativo = partes.join('/');
  if (relativo.length > 240) throw ArgumentError('Caminho de nota passou de 240 caracteres.');
  if (RegExp(r'[\u0000-\u001f\u007f]').hasMatch(relativo)) throw ArgumentError('Caminho de nota contém caractere de controle.');
  if (!relativo.toLowerCase().endsWith('.md')) throw ArgumentError('Nota de memória precisa terminar em .md.');
  return relativo;
}

Map<String, String> _normalizarExtras(Object? valor) {
  if (valor == null) return <String, String>{};
  if (valor is! Map) throw ArgumentError('extras da nota deve ser um objeto de textos.');
  final chaves = valor.keys.map((k) => k.toString()).toList();
  if (chaves.length > maxExtrasSync) throw ArgumentError('extras da nota passou de $maxExtrasSync campos.');
  final saida = <String, String>{};
  final ordenadas = [...chaves]..sort();
  for (final chave in ordenadas) {
    if (chave.isEmpty || chave.length > 40 || RegExp(r'[\u0000-\u001f\u007f:]').hasMatch(chave)) {
      throw ArgumentError('Chave de extra inválida.');
    }
    final v = valor[chave];
    if (v is! String) throw ArgumentError('Extra “$chave” deve ser texto.');
    if (v.length > 500) throw ArgumentError('Extra “$chave” passou de 500 caracteres.');
    saida[chave] = v;
  }
  return saida;
}

Map<String, Object?> _normalizarNota(Object? nota, int indice) {
  if (nota is! Map) throw ArgumentError('nota[$indice] inválido.');
  final m = Map<String, Object?>.from(nota);
  for (final chave in m.keys) {
    if (!_camposNota.contains(chave)) throw ArgumentError('Campo desconhecido em nota[$indice]: “$chave”.');
  }
  final texto = m['texto'];
  if (texto is! String) throw ArgumentError('nota[$indice].texto deve ser texto.');
  if (utf8.encode(texto).length > limiteTextoNotaSync) {
    throw ArgumentError('nota[$indice].texto passou de $limiteTextoNotaSync bytes.');
  }
  final tema = m['tema'] == null ? 'contextos' : _textoObrigatorio(m['tema'], 'nota[$indice].tema', 40);
  final tags = <String>[];
  if (m['tags'] != null) {
    if (m['tags'] is! List) throw ArgumentError('nota[$indice].tags deve ser lista.');
    final lista = m['tags'] as List;
    if (lista.length > maxTagsSync) throw ArgumentError('nota[$indice].tags passou de $maxTagsSync itens.');
    for (final tag in lista) {
      if (tag is! String) throw ArgumentError('Cada tag deve ser texto.');
      final t = tag.trim();
      if (t.isEmpty) continue;
      if (t.length > 60) throw ArgumentError('Tag passou de 60 caracteres.');
      if (!tags.contains(t)) tags.add(t);
    }
  }
  final importancia = m['importancia'] == null ? 1 : _inteiro(m['importancia'], 'nota[$indice].importancia', 0, 3);
  final usos = m['usos'] == null ? 0 : _inteiro(m['usos'], 'nota[$indice].usos', 0, 1000000);
  final caminho = _normalizarCaminhoNota(m['caminho']);
  var hash = _textoOpcional(m['hashSincronizado'], 'nota[$indice].hashSincronizado', 64);
  if (hash.isNotEmpty && !RegExp(r'^[0-9a-fA-F]+$').hasMatch(hash)) throw ArgumentError('Hash de sincronização inválido.');
  return <String, Object?>{
    'id': _normalizarIdNota(m['id']),
    'titulo': _textoObrigatorio(m['titulo'], 'nota[$indice].titulo', 300),
    'texto': texto,
    'tema': tema,
    'tags': tags,
    'importancia': importancia,
    'criadaEm': _tempoMs(m['criadaEm'], 'nota[$indice].criadaEm', false) ?? 0,
    'atualizadaEm': _tempoMs(m['atualizadaEm'], 'nota[$indice].atualizadaEm', false) ?? 0,
    'usos': usos,
    'caminho': caminho,
    'hashSincronizado': hash,
    'extras': _normalizarExtras(m['extras']),
  };
}

Map<String, Object?> _normalizarPasso(Object? passo, int indice) {
  if (passo is! Map) throw ArgumentError('passo[$indice] inválido.');
  final m = Map<String, Object?>.from(passo);
  for (final chave in m.keys) {
    if (!_camposPasso.contains(chave)) throw ArgumentError('Campo desconhecido em passo[$indice]: “$chave”.');
  }
  final tipo = m['tipo'];
  if (tipo is! String || !tiposPassoSync.contains(tipo)) {
    throw ArgumentError('passo[$indice].tipo inválido. Use: ${tiposPassoSync.join(', ')}.');
  }
  return <String, Object?>{
    'tipo': tipo,
    'texto': _textoObrigatorio(m['texto'], 'passo[$indice].texto', 1000),
  };
}

Map<String, Object?> _normalizarRotina(Object? rotina, int indice) {
  if (rotina is! Map) throw ArgumentError('rotina[$indice] inválido.');
  final m = Map<String, Object?>.from(rotina);
  for (final chave in m.keys) {
    if (!_camposRotina.contains(chave)) throw ArgumentError('Campo desconhecido em rotina[$indice]: “$chave”.');
  }
  final id = _inteiro(m['id'], 'rotina[$indice].id', 1, 1000000);
  final nome = _textoObrigatorio(m['nome'], 'rotina[$indice].nome', 120);
  final hora = _inteiro(m['hora'], 'rotina[$indice].hora', 0, 23);
  final minuto = _inteiro(m['minuto'], 'rotina[$indice].minuto', 0, 59);
  final dias = <int>[];
  if (m['dias'] != null) {
    if (m['dias'] is! List) throw ArgumentError('rotina[$indice].dias deve ser lista.');
    final lista = m['dias'] as List;
    if (lista.length > 7) throw ArgumentError('rotina[$indice].dias passou de 7 itens.');
    for (final dia in lista) {
      if (dia is! int || dia < 1 || dia > 7) throw ArgumentError('Dia da rotina deve ser inteiro de 1 (segunda) a 7 (domingo).');
      if (!dias.contains(dia)) dias.add(dia);
    }
    dias.sort();
  }
  final passos = <Map<String, Object?>>[];
  if (m['passos'] != null) {
    if (m['passos'] is! List) throw ArgumentError('rotina[$indice].passos deve ser lista.');
    final lista = m['passos'] as List;
    if (lista.length > maxPassosSync) throw ArgumentError('rotina[$indice].passos passou de $maxPassosSync itens.');
    for (var j = 0; j < lista.length; j++) {
      passos.add(_normalizarPasso(lista[j], indice + 1 + j));
    }
  }
  var ativa = true;
  if (m['ativa'] != null) {
    if (m['ativa'] is! bool) throw ArgumentError('rotina[$indice].ativa deve ser verdadeiro ou falso.');
    ativa = m['ativa'] as bool;
  }
  final ultimaEm = _tempoMs(m['ultimaEm'], 'rotina[$indice].ultimaEm', false);
  return <String, Object?>{
    'id': id,
    'nome': nome,
    'hora': hora,
    'minuto': minuto,
    'dias': dias,
    'passos': passos,
    'ativa': ativa,
    'ultimaEm': ultimaEm,
  };
}

List<Map<String, Object?>> _normalizarLicoesSync(Object? valor) {
  if (valor is! List) throw ArgumentError('licoes deve ser lista.');
  if (valor.length > maxLicoesSync) {
    throw ArgumentError('Pacote passou de $maxLicoesSync lições.');
  }
  final r = carregarLicoesApp(valor, maximo: maxLicoesSync);
  if (!r.ok) throw ArgumentError(r.erro.isEmpty ? 'Lição inválida no pacote.' : r.erro);
  if (r.ignoradas > 0) {
    throw ArgumentError(
        'Lição inválida no pacote: app bloqueado, segredo ou formato incorreto.');
  }
  if (r.duplicadas > 0) throw ArgumentError('Lição repetida no pacote.');
  return r.licoes.map((l) => l.paraMapa()).toList();
}

Map<String, Object?> normalizarPayload(Object? payload) {
  if (payload is! Map) throw ArgumentError('payload inválido.');
  final m = Map<String, Object?>.from(payload);
  for (final chave in m.keys) {
    if (!_camposPayload.contains(chave)) throw ArgumentError('Campo desconhecido em payload: “$chave”.');
  }
  if (m['protocolo'] != protocoloSync) {
    throw ArgumentError('Protocolo de sincronização desconhecido: use $protocoloSync.');
  }
  if (m['versao'] != versaoSync) {
    throw ArgumentError('Versão de sincronização não suportada: use $versaoSync.');
  }
  if (m['memoria'] is! List) throw ArgumentError('memoria deve ser lista.');
  if (m['rotinas'] is! List) throw ArgumentError('rotinas deve ser lista.');
  final memoriaBruta = m['memoria'] as List;
  final rotinasBruta = m['rotinas'] as List;
  if (memoriaBruta.length > maxMemoriaSync) throw ArgumentError('Pacote passou de $maxMemoriaSync notas.');
  if (rotinasBruta.length > maxRotinasSync) throw ArgumentError('Pacote passou de $maxRotinasSync rotinas.');
  final memoria = <Map<String, Object?>>[];
  for (var i = 0; i < memoriaBruta.length; i++) {
    memoria.add(_normalizarNota(memoriaBruta[i], i));
  }
  final rotinas = <Map<String, Object?>>[];
  for (var i = 0; i < rotinasBruta.length; i++) {
    rotinas.add(_normalizarRotina(rotinasBruta[i], i));
  }
  final ids = <String>{};
  for (final n in memoria) {
    if (!ids.add(n['id'] as String)) throw ArgumentError('Nota repetida no pacote: ${n['id']}.');
  }
  final idsR = <int>{};
  for (final r in rotinas) {
    if (!idsR.add(r['id'] as int)) throw ArgumentError('Rotina repetida no pacote: ${r['id']}.');
  }
  final saida = <String, Object?>{
    'protocolo': protocoloSync,
    'versao': versaoSync,
    'id': _normalizarIdPayload(m['id']),
    'emitidoEm': _isoDeTempo(m['emitidoEm'], 'emitidoEm', true),
    'origem': _textoObrigatorio(m['origem'], 'origem', 120),
    'destino': _textoOpcional(m['destino'], 'destino', 120),
    'memoria': memoria,
    'rotinas': rotinas,
  };
  if (m.containsKey('licoes')) {
    saida['licoes'] = _normalizarLicoesSync(m['licoes']);
  }
  if (utf8.encode(canonizar(saida)).length > limiteBytesSync) {
    throw ArgumentError('Pacote passou de $limiteBytesSync bytes.');
  }
  return saida;
}

Map<String, Object?> criarPayload(Map<String, Object?> dados) {
  for (final chave in dados.keys) {
    if (!<String>['id', 'emitidoEm', 'origem', 'destino', 'memoria', 'rotinas', 'licoes'].contains(chave)) {
      throw ArgumentError('Campo desconhecido em dados: “$chave”.');
    }
  }
  final memoria = dados['memoria'] ?? <Object?>[];
  final rotinas = dados['rotinas'] ?? <Object?>[];
  if (memoria is! List) throw ArgumentError('memoria deve ser lista.');
  if (rotinas is! List) throw ArgumentError('rotinas deve ser lista.');
  final montado = <String, Object?>{
    'protocolo': protocoloSync,
    'versao': versaoSync,
    'id': dados['id'] == null ? _novoId() : _normalizarIdPayload(dados['id']),
    'emitidoEm': dados['emitidoEm'] == null ? DateTime.now().toUtc().toIso8601String() : _isoDeTempo(dados['emitidoEm'], 'emitidoEm', true),
    'origem': _textoObrigatorio(dados['origem'], 'origem', 120),
    'destino': _textoOpcional(dados['destino'], 'destino', 120),
    'memoria': memoria,
    'rotinas': rotinas,
  };
  if (dados['licoes'] != null) montado['licoes'] = dados['licoes'];
  return normalizarPayload(montado);
}

String _novoId() {
  final agora = DateTime.now().millisecondsSinceEpoch;
  final rand = (agora * 31 + 7) & 0xffffffff;
  final id = 'sync-${agora.toRadixString(36)}-${rand.toRadixString(36)}';
  return id.length > 80 ? id.substring(0, 80) : id;
}

({bool ok, String codigo, String erro, Map<String, Object?>? payload}) validarPayload(Object? payload) {
  try {
    return (ok: true, codigo: '', erro: '', payload: normalizarPayload(payload));
  } catch (e) {
    return (ok: false, codigo: 'payload', erro: e.toString(), payload: null);
  }
}

String assinarPayload(Map<String, Object?> payload, String segredo) {
  if (segredo.isEmpty) throw ArgumentError('Segredo vazio: use a chave do pareamento.');
  return hmacSha256Hex(segredo, '$protocoloSync\n${canonizar(payload)}');
}

Map<String, Object?> criarPacote(Map<String, Object?> dados, String segredo) {
  final payload = criarPayload(dados);
  return <String, Object?>{
    'protocolo': protocoloSync,
    'payload': payload,
    'assinatura': assinarPayload(payload, segredo),
  };
}

bool _compararSeguro(String a, String b) {
  if (a.length != b.length) return false;
  var diferenca = 0;
  for (var i = 0; i < a.length; i++) {
    diferenca |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
  }
  return diferenca == 0;
}

({bool ok, String codigo, String erro, Map<String, Object?>? payload, Map<String, int>? resumo}) verificarPacote(
  Object? envelope,
  String segredo, {
  String? origem,
  String? destino,
  int? agora,
  int? validadeMs,
  int? toleranciaFuturoMs,
  bool validarTempo = true,
  bool Function(String id)? idUsado,
}) {
  try {
    if (segredo.isEmpty) throw ArgumentError('Segredo vazio: use a chave do pareamento.');
    if (envelope is! Map) throw ArgumentError('envelope inválido.');
    final e = Map<String, Object?>.from(envelope);
    for (final chave in e.keys) {
      if (!_camposEnvelope.contains(chave)) throw ArgumentError('Campo desconhecido em envelope: “$chave”.');
    }
    if (e['protocolo'] != protocoloSync) throw ArgumentError('Protocolo de sincronização desconhecido: use $protocoloSync.');
    final assinatura = (e['assinatura'] is String) ? (e['assinatura'] as String).trim().toLowerCase() : '';
    if (!_hexRe.hasMatch(assinatura)) throw ArgumentError('Assinatura ausente ou malformada.');
    if (e['payload'] is! Map) throw ArgumentError('Payload ausente.');
    final payloadMap = Map<String, Object?>.from(e['payload'] as Map);
    final canonico = canonizar(payloadMap);
    if (utf8.encode(canonico).length > limiteBytesSync) throw ArgumentError('Pacote passou de $limiteBytesSync bytes.');
    final esperada = hmacSha256Hex(segredo, '$protocoloSync\n$canonico');
    if (!_compararSeguro(assinatura, esperada)) throw ArgumentError('Assinatura não confere.');
    final payload = normalizarPayload(payloadMap);

    if (origem != null && payload['origem'] != origem.trim()) throw ArgumentError('Pacote veio de outro aparelho.');
    if (destino != null && payload['destino'] != destino.trim()) throw ArgumentError('Pacote destinado a outro aparelho.');

    if (validarTempo) {
      final agoraMs = agora ?? DateTime.now().millisecondsSinceEpoch;
      final validade = validadeMs ?? validadePadraoMsSync;
      final futuro = toleranciaFuturoMs ?? toleranciaFuturoMsSync;
      final quando = DateTime.parse(payload['emitidoEm'] as String).millisecondsSinceEpoch;
      if (agoraMs - quando > validade) throw ArgumentError('Pacote expirado.');
      if (quando - agoraMs > futuro) throw ArgumentError('Pacote com data no futuro.');
    }

    if (idUsado != null && idUsado(payload['id'] as String)) throw ArgumentError('Pacote já recebido.');

    return (
      ok: true,
      codigo: '',
      erro: '',
      payload: payload,
      resumo: <String, int>{'memoria': (payload['memoria'] as List).length, 'rotinas': (payload['rotinas'] as List).length, 'licoes': ((payload['licoes'] as List?) ?? const []).length},
    );
  } catch (e) {
    return (ok: false, codigo: 'payload', erro: e.toString(), payload: null, resumo: null);
  }
}

// Aliases com nomes do JS (camelCase já usados acima). Expor também funções
// com nomes curtos para testes de contrato.
({bool ok, String codigo, String erro, Map<String, Object?>? payload, Map<String, int>? resumo}) verificarPacoteSync(
  Object? envelope,
  String segredo, {
  String? origem,
  String? destino,
  int? agora,
  int? validadeMs,
  int? toleranciaFuturoMs,
  bool validarTempo = true,
  bool Function(String id)? idUsado,
}) =>
    verificarPacote(envelope, segredo,
        origem: origem,
        destino: destino,
        agora: agora,
        validadeMs: validadeMs,
        toleranciaFuturoMs: toleranciaFuturoMs,
        validarTempo: validarTempo,
        idUsado: idUsado);

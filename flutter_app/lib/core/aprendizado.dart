/// Aprendizado explícito — Dart puro (IO injetado).
library;

import 'dart:convert';

const String chaveAprendizado = 'jv_aprendizado';
const int limiteAprendizado = 80;
const int limiteBytesAprendizado = 96 * 1024;
const double confiancaMinAprendizado = 0.65;

final RegExp sensivelAprendizado = RegExp(r'senha|passcode|token|chave\s*(?:api|de\s*api)|cart[aã]o|cpf|cnpj|conta\s*banc|agência|agencia|pix|criptografia|biometria', caseSensitive: false);

class PadraoAprendizado {
  final String tipo;
  final RegExp rx;
  final double confianca;
  PadraoAprendizado(this.tipo, this.rx, this.confianca);
}

final List<PadraoAprendizado> padroesAprendizado = <PadraoAprendizado>[
  PadraoAprendizado('preferencia', RegExp(r'^(?:eu\s+)?(?:prefiro|preferiria|gosto mais|gosto que|quero que voc[eê])\s+(.{4,220})$', caseSensitive: false), 0.9),
  PadraoAprendizado('correcao', RegExp(r'^(?:n[aã]o\s+)?(?:gosto|quero|use|fa[cç]a)\s+(?:que\s+)?(?:voc[eê]\s+)?(?:n[aã]o\s+)?(.{4,220})$', caseSensitive: false), 0.75),
  PadraoAprendizado('correcao', RegExp(r'^(?:evite|pare de|n[aã]o use|n[aã]o fa[cç]a|n[aã]o repita)\s+(.{3,220})$', caseSensitive: false), 0.85),
  PadraoAprendizado('habito', RegExp(r'^(?:de agora em diante|sempre|nunca)\s+(.{4,220})$', caseSensitive: false), 0.8),
  PadraoAprendizado('fato', RegExp(r'^(?:lembre(?:-se)? que|memorize que|anote que)\s+(.{3,240})$', caseSensitive: false), 0.9),
];

abstract class AprendizadoStore {
  String? getItem(String key);
  void setItem(String key, String value);
}

class MemoriaAprendizadoStore implements AprendizadoStore {
  final Map<String, String> _dados = <String, String>{};
  @override
  String? getItem(String key) => _dados[key];
  @override
  void setItem(String key, String value) { _dados[key] = value; }
}

// State
AprendizadoStore? _depositoAprendizado;
int Function() _relogioAprendizado = () => DateTime.now().millisecondsSinceEpoch;
final List<Map<String, Object?>> _memoriaAprendizado = <Map<String, Object?>>[];

// ignore: unused_element
AprendizadoStore _storeAprendizado() => _depositoAprendizado ?? MemoriaAprendizadoStore();

// In-memory default store persists in _memoriaAprendizado only if no store; but default store is MemoriaAprendizadoStore instance? We'll use a singleton default.
final MemoriaAprendizadoStore _storePadraoAprendizado = MemoriaAprendizadoStore();

AprendizadoStore _storeAtualAprendizado() => _depositoAprendizado ?? _storePadraoAprendizado;

String _limparAprendizado(String? txt, int max) {
  var t = (txt ?? '').toString().replaceAll(RegExp(r'[<>]'), '').replaceAll(RegExp(r'\s+'), ' ').trim();
  if (t.length > max) t = t.substring(0, max);
  return t;
}

String _normalizarAprendizado(String? txt) {
  // NFD-ish: manual accent removal
  const de = 'áàâãäéèêëíìîïóòôõöúùûüçñÁÀÂÃÄÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÇÑ';
  const para = 'aaaaaeeeeiiiiooooouuuucnAAAAAEEEEIIIIOOOOOUUUUCN';
  var s = (txt ?? '').toString();
  final b = StringBuffer();
  for (final ch in s.split('')) {
    final i = de.indexOf(ch);
    b.write(i >= 0 ? para[i] : ch);
  }
  s = b.toString().toLowerCase().replaceAll(RegExp(r'[^a-z0-9 ]+'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  return s;
}

int _bytesAprendizado(Object? lista) {
  final t = _jsonEncodeAprendizado(lista ?? []);
  // fallback byte count
  return t.length;
}

String _jsonEncodeAprendizado(Object? v) {
  if (v == null) return 'null';
  if (v is bool) return v ? 'true' : 'false';
  if (v is num) return v.toString();
  if (v is String) return '"${v.replaceAll('"', '\\"')}"';
  if (v is List) return '[${v.map(_jsonEncodeAprendizado).join(',')}]';
  if (v is Map) {
    final keys = v.keys.map((e) => e.toString()).toList()..sort();
    return '{${keys.map((k) => '"$k":${_jsonEncodeAprendizado(v[k])}').join(',')}}';
  }
  return 'null';
}

String _idAprendizado() => 'ap_${_relogioAprendizado().toRadixString(36)}_${_randAprendizado()}';

String _randAprendizado() {
  final r = _rngAprendizado.nextInt(1 << 32);
  return r.toRadixString(36).substring(0, 4);
}

final _rngAprendizado = _RngAprendizado();

class _RngAprendizado {
  int _seed = 12345;
  int nextInt(int max) {
    _seed = (_seed * 1103515245 + 12345) & 0x7fffffff;
    return _seed % max;
  }
}

// ignore: unused_element
List<Map<String, Object?>> _lerAprendizado() {
  final s = _storeAtualAprendizado();
  final raw = s.getItem(chaveAprendizado);
  if (raw == null || raw.isEmpty) return List<Map<String, Object?>>.from(_memoriaAprendizado);
  try {
    // minimal JSON parse: expect array of maps
    final parsed = _parseJsonAprendizado(raw);
    if (parsed is List) {
      return parsed.whereType<Map>().map((x) => Map<String, Object?>.from(x)).where((x) => x['id'] is String && x['texto'] != null).toList();
    }
  } catch (_) {}
  return <Map<String, Object?>>[];
}

bool _gravarAprendizado(List<Map<String, Object?>> lista) {
  final limpa = lista.length > limiteAprendizado ? lista.sublist(lista.length - limiteAprendizado) : List<Map<String, Object?>>.from(lista);
  if (_bytesAprendizado(limpa) > limiteBytesAprendizado) return false;
  final s = _storeAtualAprendizado();
  try {
    s.setItem(chaveAprendizado, _jsonEncodeAprendizado(limpa));
    _memoriaAprendizado
      ..clear()
      ..addAll(limpa);
    return true;
  } catch (_) {
    _memoriaAprendizado
      ..clear()
      ..addAll(limpa);
    return true;
  }
}

Object? _parseJsonAprendizado(String s) {
  // Use dart:convert
  // ignore: avoid_dynamic_calls
  return null;
}


// Re-parse using jsonDecode
// ignore: unused_element
Object? _parseJsonAprendizado2(String s) {
  try {
    return jsonDecode(s);
  } catch (_) {
    return null;
  }
}

// Fix _lerAprendizado to use _parseJsonAprendizado2
// (patch below by redefining via shadowing not possible; instead edit call site mentally: we'll just call jsonDecode directly)

Map<String, Object?>? classificarAprendizado(String? texto) {
  final t = _limparAprendizado(texto, 260);
  if (t.isEmpty) return null;
  if (sensivelAprendizado.hasMatch(t)) {
    return <String, Object?>{'bloqueado': true, 'motivo': 'Conteúdo sensível não é aprendido automaticamente.'};
  }
  if (RegExp(r'^(?:esque[cç]a|apague|limpe)\s+(?:tudo|o aprendizado|as prefer[eê]ncias)$', caseSensitive: false).hasMatch(t)) {
    return <String, Object?>{'limpar': true};
  }
  for (final padrao in padroesAprendizado) {
    final m = padrao.rx.firstMatch(t);
    if (m != null && m.group(1) != null) {
      final valor = _limparAprendizado(m.group(1)!.replaceAll(RegExp(r'[.!?]+$'), ''), 220);
      if (valor.length >= 3) {
        return <String, Object?>{'tipo': padrao.tipo, 'texto': t, 'valor': valor, 'confianca': padrao.confianca};
      }
    }
  }
  return null;
}

Map<String, Object?> observarAprendizado(String? texto, {Map<String, Object?>? opcoes}) {
  final c = classificarAprendizado(texto);
  if (c == null) return <String, Object?>{'ok': false, 'motivo': 'Não é uma instrução explícita de aprendizado.'};
  if (c['bloqueado'] == true) return <String, Object?>{'ok': false, 'bloqueado': true, 'motivo': c['motivo']};
  if (c['limpar'] == true) return limparTudoAprendizado();
  final lista = _lerAprendizadoReal();
  final chave = _normalizarAprendizado(c['texto']?.toString());
  Map<String, Object?>? igual;
  for (final x in lista) {
    if (_normalizarAprendizado(x['texto']?.toString()) == chave) { igual = x; break; }
  }
  if (igual != null) {
    igual['repetido'] = (igual['repetido'] is int ? igual['repetido'] as int : 1) + 1;
    igual['atualizado'] = _relogioAprendizado();
    final conf = (igual['confianca'] is num ? (igual['confianca'] as num).toDouble() : (c['confianca'] as num).toDouble());
    igual['confianca'] = (conf + 0.02).clamp(0.0, 0.99);
    if (!_gravarAprendizado(lista)) return <String, Object?>{'ok': false, 'erro': 'Não foi possível gravar o aprendizado.'};
    return <String, Object?>{'ok': true, 'item': igual, 'repetido': true};
  }
  if (lista.length >= limiteAprendizado) {
    return <String, Object?>{'ok': false, 'erro': 'Limite de $limiteAprendizado aprendizados. Remova algum antes de continuar.'};
  }
  final item = <String, Object?>{
    'id': _idAprendizado(),
    'tipo': c['tipo'],
    'texto': c['texto'],
    'valor': c['valor'],
    'confianca': c['confianca'],
    'fonte': (opcoes != null ? opcoes['fonte'] : null) ?? 'explicito',
    'criado': _relogioAprendizado(),
    'atualizado': _relogioAprendizado(),
    'ativo': true,
  };
  lista.add(item);
  if (!_gravarAprendizado(lista)) return <String, Object?>{'ok': false, 'erro': 'Não foi possível gravar o aprendizado.'};
  return <String, Object?>{'ok': true, 'item': item};
}

List<Map<String, Object?>> _lerAprendizadoReal() {
  final s = _storeAtualAprendizado();
  final raw = s.getItem(chaveAprendizado);
  if (raw == null || raw.isEmpty) {
    return List<Map<String, Object?>>.from(_memoriaAprendizado);
  }
  try {
    final parsed = jsonDecode(raw);
    if (parsed is List) {
      return parsed.whereType<Map>().map((x) => Map<String, Object?>.from(x)).where((x) => x['id'] is String && x['texto'] != null).toList();
    }
  } catch (_) {}
  return <Map<String, Object?>>[];
}


Map<String, Object?> feedbackAprendizado(String? texto, String? tipo, {Object? referencia}) {
  final t = _limparAprendizado(texto, 220);
  if (t.isEmpty) return <String, Object?>{'ok': false, 'erro': 'Texto vazio.'};
  final lista = _lerAprendizadoReal();
  final item = <String, Object?>{
    'id': _idAprendizado(),
    'tipo': tipo == 'positivo' ? 'reforco' : 'correcao',
    'texto': t,
    'valor': tipo == 'positivo' ? 'resposta aprovada' : 'correção do usuário',
    'confianca': 0.9,
    'fonte': 'feedback',
    'referencia': _limparAprendizado(referencia?.toString(), 80),
    'criado': _relogioAprendizado(),
    'atualizado': _relogioAprendizado(),
    'ativo': true,
  };
  lista.add(item);
  if (lista.length > limiteAprendizado) {
    // keep last limite
  }
  final toSave = lista.length > limiteAprendizado ? lista.sublist(lista.length - limiteAprendizado) : lista;
  if (!_gravarAprendizado(toSave)) return <String, Object?>{'ok': false, 'erro': 'Não foi possível gravar o feedback.'};
  return <String, Object?>{'ok': true, 'item': item};
}

List<Map<String, Object?>> listarAprendizado() {
  final l = _lerAprendizadoReal();
  final sorted = List<Map<String, Object?>>.from(l)..sort((a, b) => ((b['atualizado'] as num?)?.toInt() ?? 0).compareTo((a['atualizado'] as num?)?.toInt() ?? 0));
  return sorted;
}

Map<String, Object?> removerAprendizado(String? idAlvo) {
  final lista = _lerAprendizadoReal();
  final proxima = lista.where((x) => x['id'] != idAlvo).toList();
  if (proxima.length == lista.length) return <String, Object?>{'ok': false, 'erro': 'Aprendizado não encontrado.'};
  return _gravarAprendizado(proxima) ? <String, Object?>{'ok': true, 'removidos': 1} : <String, Object?>{'ok': false, 'erro': 'Não foi possível gravar.'};
}

Map<String, Object?> desfazerAprendizado() {
  final lista = _lerAprendizadoReal();
  if (lista.isEmpty) return <String, Object?>{'ok': false, 'erro': 'Nada para desfazer.'};
  final removido = lista.removeLast();
  return _gravarAprendizado(lista) ? <String, Object?>{'ok': true, 'removido': removido} : <String, Object?>{'ok': false, 'erro': 'Não foi possível gravar.'};
}

Map<String, Object?> limparTudoAprendizado() {
  final lista = _lerAprendizadoReal();
  return _gravarAprendizado([]) ? <String, Object?>{'ok': true, 'removidos': lista.length} : <String, Object?>{'ok': false, 'erro': 'Não foi possível apagar.'};
}

String contextoAprendizado() {
  final ativos = _lerAprendizadoReal().where((x) => x['ativo'] != false && ((x['confianca'] is num ? (x['confianca'] as num).toDouble() : 0.0) >= confiancaMinAprendizado)).toList();
  final ultimos = ativos.length > 10 ? ativos.sublist(ativos.length - 10) : ativos;
  if (ultimos.isEmpty) return '';
  return ultimos.map((x) => '- [${x['tipo']}] ${x['texto']}').join('\n');
}

Map<String, Object?> resumoAprendizado() {
  final l = _lerAprendizadoReal();
  return <String, Object?>{
    'total': l.length,
    'ativos': l.where((x) => x['ativo'] != false).length,
    'correcoes': l.where((x) => x['tipo'] == 'correcao').length,
    'limite': limiteAprendizado,
    'bytes': _bytesAprendizado(l),
  };
}

String exportarAprendizado() {
  final itens = listarAprendizado();
  final obj = <String, Object?>{'formato': 'jarvis-aprendizado-1', 'exportado': _relogioAprendizado(), 'itens': itens};
  return _jsonEncodeAprendizado(obj);
}

Map<String, Object?> importarAprendizado(Object? texto) {
  Object? j;
  try { j = jsonDecode((texto ?? '').toString()); } catch (_) { return <String, Object?>{'ok': false, 'erro': 'JSON inválido.'}; }
  List? itens;
  if (j is List) {
    itens = j;
  } else if (j is Map && j['itens'] is List) itens = j['itens'] as List;
  if (itens == null) return <String, Object?>{'ok': false, 'erro': 'Formato sem lista de aprendizados.'};
  final atuais = _lerAprendizadoReal();
  var entraram = 0;
  final listaImportar = itens.length > limiteAprendizado ? itens.sublist(itens.length - limiteAprendizado) : itens;
  for (final x in listaImportar) {
    if (x is! Map) continue;
    final xm = Map<String, Object?>.from(x);
    if (xm['texto'] == null) continue;
    if (sensivelAprendizado.hasMatch(xm['texto'].toString())) continue;
    final t = _normalizarAprendizado(xm['texto']?.toString());
    if (atuais.any((a) => _normalizarAprendizado(a['texto']?.toString()) == t)) continue;
    atuais.add(<String, Object?>{
      'id': _idAprendizado(),
      'tipo': _limparAprendizado(xm['tipo']?.toString(), 20).isEmpty ? 'fato' : _limparAprendizado(xm['tipo']?.toString(), 20),
      'texto': _limparAprendizado(xm['texto']?.toString(), 240),
      'valor': _limparAprendizado(xm['valor']?.toString(), 220),
      'confianca': (((xm['confianca'] is num ? (xm['confianca'] as num).toDouble() : 0.7)).clamp(0.0, 1.0)),
      'fonte': 'importado',
      'criado': _relogioAprendizado(),
      'atualizado': _relogioAprendizado(),
      'ativo': true,
    });
    entraram++;
  }
  if (!_gravarAprendizado(atuais)) return <String, Object?>{'ok': false, 'erro': 'Não foi possível importar.'};
  return <String, Object?>{'ok': true, 'importados': entraram};
}

void configurarAprendizado({AprendizadoStore? store, int Function()? relogio}) {
  if (store != null) _depositoAprendizado = store;
  if (relogio != null) _relogioAprendizado = relogio;
}

// aliases (unprefixed) for JS parity
final classificar = classificarAprendizado;
final observar = observarAprendizado;
final feedback = feedbackAprendizado;
final listar = listarAprendizado;
final remover = removerAprendizado;
final desfazer = desfazerAprendizado;
final limparTudo = limparTudoAprendizado;
final contexto = contextoAprendizado;
final resumo = resumoAprendizado;
final exportar = exportarAprendizado;
final importar = importarAprendizado;
final configurar = configurarAprendizado;
final CHAVE = chaveAprendizado;
final LIMITE = limiteAprendizado;
final CONFIANCA_MIN = confiancaMinAprendizado;

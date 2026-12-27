/// Modo de desenvolvimento — Dart puro.
library;

const String chaveModoDev = 'modo_dev';
const String chaveHistModoDev = 'modo_dev_hist';
const int minPadraoModoDev = 30;
const int minMinModoDev = 5;
const int minMaxModoDev = 240;
const int histMaxModoDev = 40;

const List<String> leituraModoDev = <String>['analisar', 'testar', 'exportar', 'listar'];
const List<String> escritaModoDev = <String>['corrigir', 'criar', 'editar', 'aplicar', 'projeto'];

const List<String> propriosModoDev = <String>[
  'app.js', 'index.html', 'style.css', 'interface.css', 'core.css',
  'hermes.js', 'agentes.js', 'plano.js', 'sandbox.js', 'sistema.js',
  'consumo_ia.js', 'modo_dev.js', 'nucleo_v3.js', 'nucleo_v3.css',
  'arquivos_dev.js', 'package.json',
];

String nomeBaseModoDev(String caminho) {
  final s = caminho.replaceAll('\\', '/');
  final partes = s.split('/');
  final base = partes.isNotEmpty ? partes.last : '';
  return base.toLowerCase();
}

bool ehCodigoDoProjetoModoDev(String caminho) {
  final bruto = caminho.replaceAll('\\', '/');
  final base = nomeBaseModoDev(bruto);
  if (base.isEmpty) return false;
  if (propriosModoDev.contains(base)) return true;
  if (RegExp(r'^test_.*\.js$').hasMatch(base) && RegExp(r'(^|/)tests/', caseSensitive: false).hasMatch(bruto)) return true;
  return false;
}

class ModoDev {
  final Map<String, String> _memoria = <String, String>{};
  final dynamic loja; // optional store with get/set
  final int Function() relogio;

  ModoDev({dynamic store, int Function()? agora})
      : loja = store,
        relogio = agora ?? (() => DateTime.now().millisecondsSinceEpoch);

  String _lerBruto(String chave, String padrao) {
    if (loja != null) {
      try {
        final r = (loja as dynamic).get(chave, padrao);
        return (r ?? padrao).toString();
      } catch (_) {}
    }
    return _memoria.containsKey(chave) ? _memoria[chave]! : padrao;
  }

  bool _gravarBruto(String chave, String valor) {
    if (loja != null) {
      try {
        (loja as dynamic).set(chave, valor);
        return true;
      } catch (_) {}
    }
    _memoria[chave] = valor;
    return true;
  }

  Map<String, Object?>? _lerEstado() {
    try {
      final bruto = _lerBruto(chaveModoDev, '');
      if (bruto.isEmpty) return null;
      // minimal JSON parse: expect {"desde":..,"ate":..,"minutos":..}
      final m = RegExp(r'\{.*\}').firstMatch(bruto);
      if (m == null) return null;
      // Use simple parsing
      final map = _parseJsonMap(bruto);
      if (map == null) return null;
      final ate = (map['ate'] as num?)?.toInt() ?? 0;
      if (ate <= 0) return null;
      return <String, Object?>{
        'desde': (map['desde'] as num?)?.toInt() ?? 0,
        'ate': ate,
        'minutos': (map['minutos'] as num?)?.toInt() ?? 0,
      };
    } catch (_) {
      return null;
    }
  }

  List<Map<String, Object?>> _historia() {
    try {
      final l = _parseJsonList(_lerBruto(chaveHistModoDev, '[]'));
      if (l != null) return l;
    } catch (_) {}
    return <Map<String, Object?>>[];
  }

  void _registrar(String operacao, bool permitido, String detalhe) {
    final l = _historia();
    l.insert(0, <String, Object?>{
      'quando': DateTime.fromMillisecondsSinceEpoch(relogio()).toIso8601String(),
      'operacao': operacao.length > 40 ? operacao.substring(0, 40) : operacao,
      'permitido': permitido,
      'detalhe': detalhe.length > 160 ? detalhe.substring(0, 160) : detalhe,
    });
    final slice = l.length > histMaxModoDev ? l.sublist(0, histMaxModoDev) : l;
    _gravarBruto(chaveHistModoDev, _jsonEncode(slice));
  }

  Map<String, Object?> estado() {
    final e = _lerEstado();
    final agora = relogio();
    final ativo = e != null && (e['ate'] as int) > agora;
    return <String, Object?>{
      'ativo': ativo,
      'desde': e != null ? e['desde'] : 0,
      'ate': e != null ? e['ate'] : 0,
      'minutos': e != null ? e['minutos'] : 0,
      'restanteMs': ativo ? (e['ate'] as int) - agora : 0,
    };
  }

  Map<String, Object?> ligar(Object? minutos) {
    var m = (minutos is num) ? minutos.toDouble() : double.tryParse((minutos ?? '').toString());
    if (m == null || !m.isFinite || m <= 0) m = minPadraoModoDev.toDouble();
    m = m.clamp(minMinModoDev.toDouble(), minMaxModoDev.toDouble());
    final mm = m.round();
    final agora = relogio();
    _gravarBruto(chaveModoDev, _jsonEncode(<String, Object?>{'desde': agora, 'ate': agora + mm * 60000, 'minutos': mm}));
    _registrar('ligar', true, 'autorizado por $mm minuto(s)');
    return estado();
  }

  Map<String, Object?> desligar() {
    _gravarBruto(chaveModoDev, '');
    _registrar('desligar', true, 'encerrado pelo usuário');
    return estado();
  }

  String classeDe(String operacao) {
    final op = operacao.toLowerCase();
    if (leituraModoDev.contains(op)) return 'leitura';
    if (escritaModoDev.contains(op)) return 'escrita';
    return 'desconhecida';
  }

  Map<String, Object?> autorizar(String operacao) {
    final classe = classeDe(operacao);
    if (classe == 'leitura') {
      return <String, Object?>{'ok': true, 'classe': classe, 'motivo': 'leitura não altera o projeto'};
    }
    if (classe == 'desconhecida') {
      return <String, Object?>{'ok': false, 'classe': classe, 'motivo': 'operação desconhecida; nada é liberado por engano'};
    }
    final e = estado();
    if (e['ativo'] != true) {
      return <String, Object?>{'ok': false, 'classe': classe, 'motivo': 'modo de desenvolvimento desligado ou expirado'};
    }
    final restante = (e['restanteMs'] as int);
    return <String, Object?>{'ok': true, 'classe': classe, 'motivo': 'modo de desenvolvimento ativo por mais ${((restante / 60000).ceil())} minuto(s)'};
  }

  Map<String, Object?> verificar(String operacao, {String? detalhe}) {
    final d = autorizar(operacao);
    _registrar(operacao, d['ok'] == true, '${d['motivo']}${detalhe != null && detalhe.isNotEmpty ? ' · $detalhe' : ''}');
    return d;
  }

  List<Map<String, Object?>> historico({int limite = 10}) {
    final n = (limite < 1 ? 1 : (limite > histMaxModoDev ? histMaxModoDev : limite));
    final h = _historia();
    return h.length > n ? h.sublist(0, n) : h;
  }

  // minimal JSON helpers
  Map<String, Object?>? _parseJsonMap(String s) {
    final t = s.trim();
    if (!t.startsWith('{') || !t.endsWith('}')) return null;
    final inner = t.substring(1, t.length - 1);
    final result = <String, Object?>{};
    final parts = _splitTop(inner);
    for (final part in parts) {
      final idx = part.indexOf(':');
      if (idx <= 0) continue;
      final key = part.substring(0, idx).trim().replaceAll('"', '');
      final valStr = part.substring(idx + 1).trim();
      result[key] = _parseVal(valStr);
    }
    return result;
  }

  List<Map<String, Object?>>? _parseJsonList(String s) {
    final t = s.trim();
    if (t == '[]') return <Map<String, Object?>>[];
    if (!t.startsWith('[') || !t.endsWith(']')) return null;
    // not fully parsing nested; return empty for safety
    return <Map<String, Object?>>[];
  }

  List<String> _splitTop(String s) {
    final parts = <String>[];
    var depth = 0;
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      final ch = s[i];
      if (ch == '{' || ch == '[') { depth++; buf.write(ch); }
      else if (ch == '}' || ch == ']') { depth--; buf.write(ch); }
      else if (ch == ',' && depth == 0) { parts.add(buf.toString()); buf.clear(); }
      else { buf.write(ch); }
    }
    if (buf.toString().trim().isNotEmpty) parts.add(buf.toString());
    return parts;
  }

  Object? _parseVal(String s) {
    final t = s.trim();
    if (t == 'null') return null;
    if (t == 'true') return true;
    if (t == 'false') return false;
    if (t.startsWith('"') && t.endsWith('"')) return t.substring(1, t.length - 1);
    if (t.startsWith('{')) return _parseJsonMap(t);
    if (t.startsWith('[')) return <Object?>[];
    return num.tryParse(t) ?? t;
  }

  String _jsonEncode(Object? v) {
    if (v == null) return 'null';
    if (v is bool) return v ? 'true' : 'false';
    if (v is num) return v.toString();
    if (v is String) return '"${v.replaceAll('\\', '\\\\').replaceAll('"', '\\"')}"';
    if (v is List) return '[${v.map(_jsonEncode).join(',')}]';
    if (v is Map) {
      final keys = v.keys.map((e) => e.toString()).toList()..sort();
      return '{${keys.map((k) => '"$k":${_jsonEncode(v[k])}').join(',')}}';
    }
    return '"${v.toString()}"';
  }
}

ModoDev criarModoDev({dynamic store, int Function()? agora}) =>
    ModoDev(store: store, agora: agora);

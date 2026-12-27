/// Segurança de ferramentas — Dart puro.
library;

Map<String, Object?>? analisarIpSegurancaFerramentas(Object? host) {
  final h = (host ?? '').toString().toLowerCase().replaceAll(RegExp(r'^\[|\]$'), '');
  final m = RegExp(r'^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$').firstMatch(h);
  if (m != null) {
    final p = <int>[int.parse(m.group(1)!), int.parse(m.group(2)!), int.parse(m.group(3)!), int.parse(m.group(4)!)];
    if (p.any((n) => n > 255)) return null;
    final texto = p.join('.');
    bool privado() {
      final a = p[0], b = p[1];
      if (a == 0 || a == 10 || a == 127) return true;
      if (a == 100 && b >= 64 && b <= 127) return true;
      if (a == 169 && b == 254) return true;
      if (a == 172 && b >= 16 && b <= 31) return true;
      if (a == 192 && b == 168) return true;
      if (a == 198 && (b == 18 || b == 19)) return true;
      if (a >= 224) return true;
      return false;
    }

    return <String, Object?>{
      'ip': texto,
      'privado': privado(),
      'metadados': texto == '169.254.169.254',
    };
  }
  if (h.contains(':')) {
    final v6 = h;
    // IPv4 mapeado
    final map = RegExp(r'(?:^|:)(?:\:ffff\:)?(\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3})$').firstMatch(v6);
    if (map != null) {
      return analisarIpSegurancaFerramentas(map.group(1));
    }
    final mapHex = RegExp(r'^(?:::ffff:|0:0:0:0:0:ffff:)([0-9a-f]{1,4}):([0-9a-f]{1,4})$').firstMatch(v6);
    if (mapHex != null) {
      final hi = int.parse(mapHex.group(1)!, radix: 16);
      final lo = int.parse(mapHex.group(2)!, radix: 16);
      return analisarIpSegurancaFerramentas('${(hi >> 8) & 255}.${hi & 255}.${(lo >> 8) & 255}.${lo & 255}');
    }
    final loop = RegExp(r'^(?:0*:){7}0*1$').hasMatch(v6) || v6 == '::1' || v6 == '0:0:0:0:0:0:0:1';
    final naoEspec = v6 == '::' || RegExp(r'^(?:0*:){7}0*$').hasMatch(v6);
    final local = RegExp(r'^f[cd][0-9a-f]{0,2}:').hasMatch(v6) || RegExp(r'^fe[89ab][0-9a-f]?:').hasMatch(v6);
    final meta = v6 == 'fd00:ec2::254';
    return <String, Object?>{
      'ip': v6,
      'privado': loop || naoEspec || local,
      'metadados': meta,
    };
  }
  return null;
}

bool ehIpPrivadoSegurancaFerramentas(Object? host) {
  final r = analisarIpSegurancaFerramentas(host);
  return r != null && r['privado'] == true;
}

Map<String, Object?> urlSeguraSegurancaFerramentas(Object? url, {bool permitirPrivados = false}) {
  final texto = (url ?? '').toString().trim();
  if (texto.isEmpty) return <String, Object?>{'ok': false, 'motivo': 'URL vazia'};
  if (texto.length > 2048) return <String, Object?>{'ok': false, 'motivo': 'URL grande demais'};
  Uri? u;
  try {
    u = Uri.parse(texto);
  } catch (_) {
    u = null;
  }
  if (u == null || u.host.isEmpty && u.scheme.isEmpty) {
    // Uri.parse pode não lançar; validar esquema
  }
  if (u == null || (u.scheme != 'http' && u.scheme != 'https')) {
    final proto = u?.scheme ?? '';
    if (proto.isEmpty) return <String, Object?>{'ok': false, 'motivo': 'URL inválida'};
    return <String, Object?>{'ok': false, 'motivo': 'protocolo não permitido: $proto:'};
  }
  if (u.userInfo.isNotEmpty) return <String, Object?>{'ok': false, 'motivo': 'credenciais na URL'};
  final host = u.host.toLowerCase().replaceAll(RegExp(r'^\[|\]$'), '');
  if (host.isEmpty) return <String, Object?>{'ok': false, 'motivo': 'URL sem host'};
  if (host == 'metadata.google.internal' ||
      host == 'metadata' ||
      RegExp(r'\.metadata\.google\.internal$').hasMatch(host)) {
    return <String, Object?>{'ok': false, 'motivo': 'endereço de metadados de nuvem', 'host': host};
  }
  final ip = analisarIpSegurancaFerramentas(host);
  if (ip != null) {
    if (ip['metadados'] == true) {
      return <String, Object?>{'ok': false, 'motivo': 'endereço de metadados de nuvem', 'host': host};
    }
    if (ip['privado'] == true && !permitirPrivados) {
      return <String, Object?>{'ok': false, 'motivo': 'endereço privado ou local', 'host': host};
    }
    return <String, Object?>{'ok': true, 'motivo': '', 'host': host};
  }
  if (!permitirPrivados && (host == 'localhost' || RegExp(r'\.localhost$').hasMatch(host))) {
    return <String, Object?>{'ok': false, 'motivo': 'endereço local', 'host': host};
  }
  return <String, Object?>{'ok': true, 'motivo': '', 'host': host};
}

class LimitadorTaxaSegurancaFerramentas {
  LimitadorTaxaSegurancaFerramentas({int capacidade = 20, int janelaMs = 60000, int Function()? agora})
      : capacidade = capacidade > 0 ? capacidade : 20,
        janelaMs = janelaMs > 0 ? janelaMs : 60000,
        _agora = agora ?? (() => DateTime.now().millisecondsSinceEpoch) {
    _taxaPorMs = this.capacidade / this.janelaMs;
  }
  final int capacidade;
  final int janelaMs;
  final int Function() _agora;
  late final double _taxaPorMs;
  final Map<String, Map<String, Object?>> _baldes = <String, Map<String, Object?>>{};

  Map<String, Object?> _balde(String chave) {
    final agora = _agora();
    var b = _baldes[chave];
    if (b == null) {
      b = <String, Object?>{'fichas': capacidade.toDouble(), 'ultimo': agora};
      _baldes[chave] = b;
    }
    final decorrido = agora - (b['ultimo'] as int);
    final atual = (b['fichas'] as double) + (decorrido > 0 ? decorrido * _taxaPorMs : 0);
    b['fichas'] = atual > capacidade ? capacidade.toDouble() : atual;
    b['ultimo'] = agora;
    return b;
  }

  bool permite(String chave) {
    final b = _balde(chave);
    final fichas = b['fichas'] as double;
    if (fichas >= 1) {
      b['fichas'] = fichas - 1;
      return true;
    }
    return false;
  }

  int restante(String chave) {
    final b = _balde(chave);
    return (b['fichas'] as double).floor();
  }

  void resetar([String? chave]) {
    if (chave == null) {
      _baldes.clear();
    } else {
      _baldes.remove(chave);
    }
  }

  Map<String, Object?> config() => <String, Object?>{'capacidade': capacidade, 'janelaMs': janelaMs};
}

LimitadorTaxaSegurancaFerramentas criarLimitadorTaxaSegurancaFerramentas({int capacidade = 20, int janelaMs = 60000, int Function()? agora}) {
  return LimitadorTaxaSegurancaFerramentas(capacidade: capacidade, janelaMs: janelaMs, agora: agora);
}

class GuardaCicloSegurancaFerramentas {
  GuardaCicloSegurancaFerramentas({int maxRepeticoes = 2, int janelaMs = 120000, int Function()? agora})
      : maxRepeticoes = maxRepeticoes > 0 ? maxRepeticoes : 2,
        janelaMs = janelaMs > 0 ? janelaMs : 120000,
        _agora = agora ?? (() => DateTime.now().millisecondsSinceEpoch);
  final int maxRepeticoes;
  final int janelaMs;
  final int Function() _agora;
  final Map<String, Map<String, Object?>> _vistos = <String, Map<String, Object?>>{};

  String _assinatura(String nome, Object? args) {
    String texto;
    try {
      texto = _jsonEncodeSimples(args ?? <String, Object?>{});
    } catch (_) {
      texto = (args ?? '').toString();
    }
    // tenta ordenar chaves
    try {
      final dec = _jsonDecodeSimples(texto);
      if (dec is Map && dec is! List) {
        final keys = dec.keys.map((e) => e.toString()).toList()..sort();
        final arr = keys.map((k) => [k, dec[k]]).toList();
        texto = _jsonEncodeSimples(arr);
      }
    } catch (_) {}
    return '$nome:$texto';
  }

  Map<String, Object?> verificar(String nome, Object? args) {
    final agora = _agora();
    final chave = _assinatura(nome, args);
    var registro = _vistos[chave];
    if (registro == null || agora - (registro['desde'] as int) > janelaMs) {
      registro = <String, Object?>{'desde': agora, 'vezes': 0};
      _vistos[chave] = registro;
    }
    registro['vezes'] = (registro['vezes'] as int) + 1;
    if ((registro['vezes'] as int) > maxRepeticoes) {
      return <String, Object?>{
        'ok': false,
        'repeticao': registro['vezes'],
        'motivo': 'a mesma chamada já se repetiu $maxRepeticoes vez(es) na janela',
      };
    }
    return <String, Object?>{'ok': true, 'repeticao': registro['vezes'], 'motivo': ''};
  }

  void resetar() => _vistos.clear();

  Map<String, Object?> config() => <String, Object?>{'maxRepeticoes': maxRepeticoes, 'janelaMs': janelaMs};
}

GuardaCicloSegurancaFerramentas criarGuardaCicloSegurancaFerramentas({int maxRepeticoes = 2, int janelaMs = 120000, int Function()? agora}) {
  return GuardaCicloSegurancaFerramentas(maxRepeticoes: maxRepeticoes, janelaMs: janelaMs, agora: agora);
}

String _jsonEncodeSimples(Object? v) {
  if (v == null) return 'null';
  if (v is bool) return v ? 'true' : 'false';
  if (v is num) return v.toString();
  if (v is String) {
    return '"${v.replaceAll(r'\', r'\\').replaceAll('"', r'\"')}"';
  }
  if (v is List) {
    return '[${v.map(_jsonEncodeSimples).join(',')}]';
  }
  if (v is Map) {
    final keys = v.keys.map((e) => e.toString()).toList()..sort();
    final parts = keys.map((k) => '"$k":${_jsonEncodeSimples(v[k])}').toList();
    return '{${parts.join(',')}}';
  }
  return '"${v.toString()}"';
}

Object? _jsonDecodeSimples(String s) {
  // decodificador mínimo para objetos simples
  try {
    // Usa RegExp para extrair pares chave:valor de primeiro nível
    final trimmed = s.trim();
    if (trimmed.startsWith('{') && trimmed.endsWith('}')) {
      final inner = trimmed.substring(1, trimmed.length - 1);
      final result = <String, Object?>{};
      // split por vírgula de primeiro nível (sem aninhamento profundo)
      final parts = _splitTopLevel(inner);
      for (final part in parts) {
        final idx = part.indexOf(':');
        if (idx <= 0) continue;
        final key = part.substring(0, idx).trim().replaceAll('"', '');
        final valStr = part.substring(idx + 1).trim();
        result[key] = _parseValorSimples(valStr);
      }
      return result;
    }
    if (trimmed.startsWith('[') && trimmed.endsWith(']')) {
      return <Object?>[];
    }
  } catch (_) {}
  return null;
}

List<String> _splitTopLevel(String s) {
  final parts = <String>[];
  var depth = 0;
  var buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    final ch = s[i];
    if (ch == '{' || ch == '[') {
      depth++;
      buf.write(ch);
    } else if (ch == '}' || ch == ']') {
      depth--;
      buf.write(ch);
    } else if (ch == ',' && depth == 0) {
      parts.add(buf.toString());
      buf = StringBuffer();
    } else {
      buf.write(ch);
    }
  }
  if (buf.toString().trim().isNotEmpty) parts.add(buf.toString());
  return parts;
}

Object? _parseValorSimples(String s) {
  final t = s.trim();
  if (t == 'null') return null;
  if (t == 'true') return true;
  if (t == 'false') return false;
  if (t.startsWith('"') && t.endsWith('"')) {
    return t.substring(1, t.length - 1);
  }
  final n = num.tryParse(t);
  if (n != null) return n;
  return t;
}

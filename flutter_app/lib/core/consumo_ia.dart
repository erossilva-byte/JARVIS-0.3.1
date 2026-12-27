/// Consumo de tokens por provedor — Dart puro.
library;

Map<String, Object?>? lerUsoConsumoIA(Object? u) {
  if (u is! Map) return null;
  final m = Map<String, Object?>.from(u);
  int? inteiro(Object? v) {
    if (v is num) {
      final n = v.toDouble();
      if (!n.isFinite || n < 0) return null;
      return n.round();
    }
    final p = int.tryParse(v?.toString() ?? '');
    if (p == null || p < 0) return null;
    return p;
  }

  int? prompt = inteiro(m['prompt_tokens']);
  prompt ??= inteiro(m['input_tokens']);
  int? completion = inteiro(m['completion_tokens']);
  completion ??= inteiro(m['output_tokens']);
  int? total = inteiro(m['total_tokens']);
  if (total == null && (prompt != null || completion != null)) {
    total = (prompt ?? 0) + (completion ?? 0);
  }
  if (prompt == null && completion == null && total == null) return null;
  return <String, Object?>{'prompt': prompt, 'completion': completion, 'total': total};
}

Map<String, Object?> novoConsumoIA() => <String, Object?>{
      'chamadas': 0,
      'informados': 0,
      'prompt': 0,
      'completion': 0,
      'total': 0,
    };

Map<String, Object?> somarConsumoIA(Map<String, Object?>? estado, Object? id, Object? uso) {
  Map<String, Object?> base;
  if (estado != null) {
    base = Map<String, Object?>.from(estado);
  } else {
    base = <String, Object?>{};
  }
  final antesRaw = base[id] is Map ? Map<String, Object?>.from(base[id] as Map) : novoConsumoIA();
  final antes = <String, Object?>{
    'chamadas': (antesRaw['chamadas'] is num) ? (antesRaw['chamadas'] as num).toInt() : 0,
    'informados': (antesRaw['informados'] is num) ? (antesRaw['informados'] as num).toInt() : 0,
    'prompt': (antesRaw['prompt'] is num) ? (antesRaw['prompt'] as num).toInt() : 0,
    'completion': (antesRaw['completion'] is num) ? (antesRaw['completion'] as num).toInt() : 0,
    'total': (antesRaw['total'] is num) ? (antesRaw['total'] as num).toInt() : 0,
  };
  final agora = <String, Object?>{
    'chamadas': (antes['chamadas'] as int) + 1,
    'informados': antes['informados'],
    'prompt': antes['prompt'],
    'completion': antes['completion'],
    'total': antes['total'],
  };
  final u = lerUsoConsumoIA(uso);
  if (u != null) {
    agora['informados'] = (agora['informados'] as int) + 1;
    agora['prompt'] = (agora['prompt'] as int) + ((u['prompt'] is num) ? (u['prompt'] as num).toInt() : 0);
    agora['completion'] = (agora['completion'] as int) + ((u['completion'] is num) ? (u['completion'] as num).toInt() : 0);
    agora['total'] = (agora['total'] as int) + ((u['total'] is num) ? (u['total'] as num).toInt() : 0);
  }
  base[id.toString()] = agora;
  return base;
}

String _milharConsumoIA(int n) {
  final s = n.toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
    buf.write(s[i]);
  }
  return buf.toString();
}

String resumoConsumoIA(Map<String, Object?>? estado, Object? id, Object? nome) {
  final c = (estado != null && estado[id.toString()] is Map) ? Map<String, Object?>.from(estado[id.toString()] as Map) : null;
  final rotulo = (nome ?? id)?.toString() ?? '';
  if (c == null || (c['chamadas'] is num && (c['chamadas'] as num).toInt() == 0)) {
    return '$rotulo: nenhuma chamada registrada.';
  }
  final chamadas = (c['chamadas'] is num) ? (c['chamadas'] as num).toInt() : 0;
  final informados = (c['informados'] is num) ? (c['informados'] as num).toInt() : 0;
  final total = (c['total'] is num) ? (c['total'] as num).toInt() : 0;
  final prompt = (c['prompt'] is num) ? (c['prompt'] as num).toInt() : 0;
  final completion = (c['completion'] is num) ? (c['completion'] as num).toInt() : 0;
  if (informados == 0) {
    return '$rotulo: $chamadas chamada(s); o provedor não informou o consumo.';
  }
  var txt = '$rotulo: $chamadas chamada(s), ${_milharConsumoIA(total)} tokens informados';
  if (prompt != 0 || completion != 0) {
    txt += ' (${_milharConsumoIA(prompt)} de entrada, ${_milharConsumoIA(completion)} de saída)';
  }
  if (informados < chamadas) {
    txt += '; ${chamadas - informados} chamada(s) sem consumo informado';
  }
  return '$txt.';
}

List<String> linhasConsumoIA(Map<String, Object?>? estado, List<Object?>? provedores) {
  final lista = provedores ?? <Object?>[];
  final out = <String>[];
  for (final p in lista) {
    if (p is! Map) continue;
    final pm = Map<String, Object?>.from(p);
    final id = pm['id'];
    final c = (estado != null && estado[id.toString()] is Map) ? (estado[id.toString()] as Map<String, Object?>) : null;
    final chamadas = (c != null && c['chamadas'] is num) ? (c['chamadas'] as num).toInt() : 0;
    if (chamadas > 0) {
      out.add(resumoConsumoIA(estado, id, pm['nome']));
    }
  }
  if (out.isEmpty) {
    return <String>['Nenhuma chamada de IA registrada ainda; o consumo aparece aqui quando houver.'];
  }
  return out;
}

Map<String, Object?> totalConsumoIA(Map<String, Object?>? estado) {
  final t = novoConsumoIA();
  if (estado != null) {
    for (final k in estado.keys) {
      final c = estado[k];
      if (c is! Map) continue;
      final cm = Map<String, Object?>.from(c);
      t['chamadas'] = (t['chamadas'] as int) + ((cm['chamadas'] is num) ? (cm['chamadas'] as num).toInt() : 0);
      t['informados'] = (t['informados'] as int) + ((cm['informados'] is num) ? (cm['informados'] as num).toInt() : 0);
      t['prompt'] = (t['prompt'] as int) + ((cm['prompt'] is num) ? (cm['prompt'] as num).toInt() : 0);
      t['completion'] = (t['completion'] as int) + ((cm['completion'] is num) ? (cm['completion'] as num).toInt() : 0);
      t['total'] = (t['total'] as int) + ((cm['total'] is num) ? (cm['total'] as num).toInt() : 0);
    }
  }
  return t;
}

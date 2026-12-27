/// Capacidades — Dart puro (sondagem de ambiente).
library;

Map<String, Object?> _ambienteCapacidades(Object? env) {
  if (env is Map) {
    if (env.containsKey('window') || env.containsKey('navigator')) {
      final win = env['window'] ?? <String, Object?>{};
      final nav = env['navigator'] ?? (win is Map ? win['navigator'] : null) ?? <String, Object?>{};
      return <String, Object?>{'win': win, 'nav': nav};
    }
    return <String, Object?>{'win': env, 'nav': env['navigator'] ?? <String, Object?>{}};
  }
  return <String, Object?>{'win': <String, Object?>{}, 'nav': <String, Object?>{}};
}

bool _funcaoCapacidades(Object? v) => v is Function;
bool _objetoCapacidades(Object? v) => v != null && (v is Map || v is Function);

const List<Map<String, Object?>> defsCapacidades = <Map<String, Object?>>[
  {'id': 'microfone', 'rotulo': 'Microfone', 'falta': 'getUserMedia não disponível'},
  {'id': 'gravador', 'rotulo': 'Gravador de áudio', 'falta': 'MediaRecorder não disponível'},
  {'id': 'audioContext', 'rotulo': 'Processamento de áudio', 'falta': 'AudioContext não disponível'},
  {'id': 'fala', 'rotulo': 'Síntese de voz', 'falta': 'speechSynthesis não disponível'},
  {'id': 'reconhecimento', 'rotulo': 'Reconhecimento de voz', 'falta': 'SpeechRecognition não disponível'},
  {'id': 'tela', 'rotulo': 'Captura de tela', 'falta': 'getDisplayMedia não disponível'},
  {'id': 'compartilhar', 'rotulo': 'Compartilhamento', 'falta': 'navigator.share não disponível'},
  {'id': 'clipboard', 'rotulo': 'Área de transferência', 'falta': 'navigator.clipboard não disponível'},
  {'id': 'armazenamento', 'rotulo': 'Armazenamento local', 'falta': 'localStorage bloqueado ou ausente'},
  {'id': 'armazenamentoEstimativa', 'rotulo': 'Estimativa de armazenamento', 'falta': 'navigator.storage.estimate não disponível'},
  {'id': 'rede', 'rotulo': 'Estado da rede', 'falta': 'navigator.onLine não disponível'},
  {'id': 'notificacao', 'rotulo': 'Notificações', 'falta': 'Notification não disponível'},
  {'id': 'vibrar', 'rotulo': 'Vibração', 'falta': 'navigator.vibrate não disponível'},
  {'id': 'wakelock', 'rotulo': 'Manter tela ligada', 'falta': 'navigator.wakeLock não disponível'},
  {'id': 'camera', 'rotulo': 'Câmera', 'falta': 'getUserMedia não disponível'},
  {'id': 'geolocalizacao', 'rotulo': 'Localização', 'falta': 'navigator.geolocation não disponível'},
];

Map<String, String> get rotulosCapacidades {
  final m = <String, String>{};
  for (final d in defsCapacidades) {
    m[d['id'] as String] = d['rotulo'] as String;
  }
  return m;
}

bool _okCapacidades(String id, Map<String, Object?> a) {
  final win = a['win'] is Map ? a['win'] as Map : <String, Object?>{};
  final nav = a['nav'] is Map ? a['nav'] as Map : <String, Object?>{};
  final mediaDevices = nav['mediaDevices'];
  final md = mediaDevices is Map ? mediaDevices : <String, Object?>{};
  switch (id) {
    case 'microfone':
      return md['getUserMedia'] != null && _funcaoCapacidades(md['getUserMedia']);
    case 'gravador':
      return _funcaoCapacidades(win['MediaRecorder']);
    case 'audioContext':
      return _funcaoCapacidades(win['AudioContext']) || _funcaoCapacidades(win['webkitAudioContext']);
    case 'fala':
      return win['speechSynthesis'] != null && _funcaoCapacidades(win['SpeechSynthesisUtterance']);
    case 'reconhecimento':
      return _funcaoCapacidades(win['SpeechRecognition']) || _funcaoCapacidades(win['webkitSpeechRecognition']);
    case 'tela':
      return md['getDisplayMedia'] != null && _funcaoCapacidades(md['getDisplayMedia']);
    case 'compartilhar':
      return _funcaoCapacidades(nav['share']);
    case 'clipboard':
      final cb = nav['clipboard'];
      return cb is Map && _funcaoCapacidades(cb['writeText']);
    case 'armazenamento':
      final ls = win['localStorage'];
      return ls is Map && _funcaoCapacidades(ls['setItem']) && _funcaoCapacidades(ls['getItem']);
    case 'armazenamentoEstimativa':
      final st = nav['storage'];
      return st is Map && _funcaoCapacidades(st['estimate']);
    case 'rede':
      return nav['onLine'] is bool;
    case 'notificacao':
      return _funcaoCapacidades(win['Notification']);
    case 'vibrar':
      return _funcaoCapacidades(nav['vibrate']);
    case 'wakelock':
      final wl = nav['wakeLock'];
      return wl is Map && _funcaoCapacidades(wl['request']);
    case 'camera':
      return md['getUserMedia'] != null && _funcaoCapacidades(md['getUserMedia']);
    case 'geolocalizacao':
      final geo = nav['geolocation'];
      return _objetoCapacidades(geo) && (geo is Map ? _funcaoCapacidades(geo['getCurrentPosition']) : false);
    default:
      return false;
  }
}

const Map<String, String> _faltaCapacidades = <String, String>{
  'microfone': 'getUserMedia não disponível',
  'gravador': 'MediaRecorder não disponível',
  'audioContext': 'AudioContext não disponível',
  'fala': 'speechSynthesis não disponível',
  'reconhecimento': 'SpeechRecognition não disponível',
  'tela': 'getDisplayMedia não disponível',
  'compartilhar': 'navigator.share não disponível',
  'clipboard': 'navigator.clipboard não disponível',
  'armazenamento': 'localStorage bloqueado ou ausente',
  'armazenamentoEstimativa': 'navigator.storage.estimate não disponível',
  'rede': 'navigator.onLine não disponível',
  'notificacao': 'Notification não disponível',
  'vibrar': 'navigator.vibrate não disponível',
  'wakelock': 'navigator.wakeLock não disponível',
  'camera': 'getUserMedia não disponível',
  'geolocalizacao': 'navigator.geolocation não disponível',
};

Map<String, Object?> sondarCapacidades(Object? env) {
  final a = _ambienteCapacidades(env);
  final capacidades = <String, Map<String, Object?>>{};
  final itens = <Map<String, Object?>>[];
  final disponiveis = <String>[];
  final faltando = <String>[];
  for (final d in defsCapacidades) {
    final id = d['id'] as String;
    final rotulo = d['rotulo'] as String;
    bool ok = false;
    try { ok = _okCapacidades(id, a); } catch (_) { ok = false; }
    final motivo = ok ? '' : _faltaCapacidades[id]!;
    capacidades[id] = <String, Object?>{'ok': ok, 'rotulo': rotulo, 'motivo': motivo};
    itens.add(<String, Object?>{'id': id, 'ok': ok, 'rotulo': rotulo, 'motivo': motivo});
    if (ok) {
      disponiveis.add(id);
    } else {
      faltando.add(id);
    }
  }
  bool online = false;
  try {
    final nav = a['nav'];
    if (nav is Map && nav['onLine'] == true) online = true;
  } catch (_) { online = false; }
  return <String, Object?>{
    'capacidades': capacidades,
    'itens': itens,
    'disponiveis': disponiveis,
    'faltando': faltando,
    'online': online,
  };
}

Map<String, Object?>? infoCapacidades(Map<String, Object?>? sondagem, String id) {
  if (sondagem == null) return null;
  final caps = sondagem['capacidades'];
  if (caps is Map) {
    final v = caps[id];
    if (v is Map) return Map<String, Object?>.from(v);
  }
  return null;
}

bool podeCapacidades(Map<String, Object?>? sondagem, String id) {
  final c = infoCapacidades(sondagem, id);
  return c != null && c['ok'] == true;
}

String motivoCapacidades(Map<String, Object?>? sondagem, String id) {
  final c = infoCapacidades(sondagem, id);
  if (c == null) return 'capacidade desconhecida';
  return c['ok'] == true ? '' : (c['motivo'] ?? '').toString();
}

List<String> _listaIdsCapacidades(Object? ids) {
  if (ids is List) return ids.map((e) => e.toString()).toList();
  if (ids == null) return <String>[];
  return <String>[ids.toString()];
}

Map<String, Object?> exigirCapacidades(Map<String, Object?>? sondagem, Object? ids) {
  final lista = _listaIdsCapacidades(ids);
  final faltando = <String>[];
  final motivos = <String, String>{};
  for (final id in lista) {
    if (!podeCapacidades(sondagem, id)) {
      faltando.add(id);
      motivos[id] = motivoCapacidades(sondagem, id);
    }
  }
  return <String, Object?>{'ok': faltando.isEmpty, 'faltando': faltando, 'motivos': motivos};
}

String mensagemCapacidades(Map<String, Object?>? sondagem, Object? ids, Object? textoOk) {
  final r = exigirCapacidades(sondagem, ids);
  if (r['ok'] == true) return (textoOk ?? '').toString();
  final faltando = r['faltando'] as List<String>;
  final motivos = r['motivos'] as Map<String, String>;
  final partes = faltando.map((id) {
    final rotulo = rotulosCapacidades[id] ?? id;
    return '$rotulo (${motivos[id] ?? 'indisponível'})';
  }).toList();
  return 'Indisponível neste aparelho: falta ${partes.join('; ')}.';
}

List<Map<String, Object?>> listarCapacidades(Map<String, Object?>? sondagem) {
  if (sondagem == null || sondagem['itens'] is! List) return <Map<String, Object?>>[];
  return (sondagem['itens'] as List).map((x) {
    if (x is Map) return Map<String, Object?>.from(x);
    return <String, Object?>{};
  }).toList();
}

String textoResumoCapacidades(Map<String, Object?>? sondagem) {
  final itens = listarCapacidades(sondagem);
  final ok = itens.where((x) => x['ok'] == true).map((x) => x['rotulo']).toList();
  final falta = itens.where((x) => x['ok'] != true).map((x) => '${x['rotulo']} (${x['motivo']})').toList();
  return 'Recursos disponíveis: ${ok.isEmpty ? 'nenhum' : ok.join(', ')}. Indisponíveis: ${falta.isEmpty ? 'nenhum' : falta.join(', ')}.';
}

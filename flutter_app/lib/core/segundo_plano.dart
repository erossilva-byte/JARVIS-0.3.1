/// "Por que parou?" do segundo plano — Dart puro.
library;

String _textoErroSegundoPlano(Object? v) {
  final s = (v ?? '').toString().trim();
  return s.length > 160 ? '${s.substring(0, 157)}…' : s;
}

Map<String, Object?> explicarSegundoPlano(Map<String, Object?>? d, Object? agora) {
  final x = d ?? <String, Object?>{};
  var t = 0;
  if (agora is num) {
    t = agora.toInt();
  } else {
    final p = int.tryParse(agora?.toString() ?? '');
    if (p != null) t = p;
  }
  if (t <= 0) t = DateTime.now().millisecondsSinceEpoch;
  var ultimoEvento = 0;
  final ue = x['ultimoEvento'];
  if (ue is num) {
    ultimoEvento = ue.toInt();
  } else {
    final p = int.tryParse(ue?.toString() ?? '');
    if (p != null) ultimoEvento = p;
  }
  final desdeUltimoEventoMs = ultimoEvento > 0 ? (t - ultimoEvento).clamp(0, 1 << 62) : 0;

  if (x['escutando'] == true) {
    return <String, Object?>{
      'ativa': true,
      'codigo': 'ativa',
      'titulo': 'A escuta está ativa agora',
      'detalhe': 'Detector: ${x['detector'] ?? 'não informado'}.',
      'causas': <Object?>[],
      'ultimoErro': _textoErroSegundoPlano(x['ultimoErro']),
      'ultimoEvento': ultimoEvento,
      'desdeUltimoEventoMs': desdeUltimoEventoMs,
    };
  }

  final causas = <Map<String, Object?>>[];
  void add(String codigo, String texto) {
    causas.add(<String, Object?>{'codigo': codigo, 'texto': texto});
  }

  if (x['desejada'] == false) {
    add('desligada', 'A escuta está desligada por escolha — o botão "Desligar escuta" encerra o serviço e nada volta sozinho.');
  }
  if (x['pausadoManual'] == true) {
    add('pausado', 'A escuta está pausada pelo botão Pausar da notificação — toque em Retomar para voltar.');
  }
  final bloqueioPerfil = _textoErroSegundoPlano(x['bloqueioPerfil']);
  if (bloqueioPerfil.isNotEmpty) {
    add('perfil', 'Perfil de energia: $bloqueioPerfil');
  }
  final bloqueioBateria = _textoErroSegundoPlano(x['bloqueioBateria']);
  if (bloqueioBateria.isNotEmpty) {
    add('bateria-baixa', 'Redução para poupar bateria: $bloqueioBateria');
  }
  final bloqueioMic = _textoErroSegundoPlano(x['bloqueioMicrofone']);
  if (bloqueioMic.isNotEmpty) {
    add('microfone-ocupado', 'Outro app está usando o microfone: $bloqueioMic');
  }
  final pausaFone = x['pausaFoneSegundos'];
  if (pausaFone is num && pausaFone.toInt() > 0) {
    add('fone', 'O fone foi desconectado e a escuta está em pausa curta; ela volta sozinha em alguns segundos.');
  }
  if (x['mic'] == false) {
    add('microfone', 'A permissão de microfone está negada. Sem ela o serviço não consegue ouvir.');
  }
  if (x['notificacoes'] == false) {
    add('notificacoes', 'As notificações estão bloqueadas. O Android encerra serviço em primeiro plano que não pode mostrar a notificação.');
  }
  if (x['bateriaLivre'] == false) {
    add('bateria', 'A otimização de bateria está ativa: o sistema pode congelar o serviço com a tela apagada.');
  }
  if (x['servico'] == false) {
    add('servico', 'O serviço em primeiro plano não está rodando neste momento.');
  }
  final ultimoErro = _textoErroSegundoPlano(x['ultimoErro']);
  if (ultimoErro.isNotEmpty) {
    add('erro', 'Último erro registrado pelo detector: $ultimoErro');
  }

  final titulo = causas.isNotEmpty
      ? 'A escuta não está ativa: ${causas[0]['texto']}'
      : 'A escuta não está ativa e o diagnóstico não registra o motivo.';
  final detalhe = causas.length > 1
      ? 'Também encontrei: ${causas.sublist(1).map((c) => c['texto']).join(' ')}'
      : (causas.isNotEmpty ? '' : 'Verifique permissões, bateria e o serviço; se continuar, reinicie a escuta e olhe o registro.');

  return <String, Object?>{
    'ativa': false,
    'codigo': causas.isNotEmpty ? causas[0]['codigo'] : 'sem-causa',
    'titulo': titulo,
    'detalhe': detalhe,
    'causas': causas,
    'ultimoErro': ultimoErro,
    'ultimoEvento': ultimoEvento,
    'desdeUltimoEventoMs': desdeUltimoEventoMs,
  };
}

Map<String, Object?> microfoneSegundoPlano(Map<String, Object?>? d) {
  final x = d ?? <String, Object?>{};
  final ocupado = _textoErroSegundoPlano(x['bloqueioMicrofone']);
  if (ocupado.isNotEmpty) {
    return <String, Object?>{
      'ocupado': true,
      'nivel': 'erro',
      'texto': 'Microfone em uso: $ocupado A escuta fica pausada até o outro app liberar.',
    };
  }
  final pausaFone = x['pausaFoneSegundos'];
  if (pausaFone is num && pausaFone.toInt() > 0) {
    return <String, Object?>{
      'ocupado': false,
      'nivel': 'aviso',
      'texto': 'Fone desconectado: pausa curta de ${pausaFone.toInt()} s antes de voltar a ouvir.',
    };
  }
  if (x['escutando'] == true) {
    return <String, Object?>{'ocupado': false, 'nivel': 'ok', 'texto': 'Microfone livre — a escuta está ativa agora.'};
  }
  if (x['servico'] == false) {
    return <String, Object?>{'ocupado': false, 'nivel': 'aviso', 'texto': 'Microfone livre, mas o serviço de escuta não está rodando.'};
  }
  return <String, Object?>{'ocupado': false, 'nivel': 'aviso', 'texto': 'Microfone livre; a escuta não está ativa neste momento.'};
}

String fraseSegundoPlano(Map<String, Object?>? resultado) {
  final r = resultado ?? <String, Object?>{};
  final partes = <String>[];
  final titulo = r['titulo'];
  if (titulo is String && titulo.isNotEmpty) partes.add(titulo);
  final detalhe = r['detalhe'];
  if (detalhe is String && detalhe.isNotEmpty) partes.add(detalhe);
  final ultimoEvento = r['ultimoEvento'];
  if (ultimoEvento is num && ultimoEvento.toInt() > 0) {
    final min = ((r['desdeUltimoEventoMs'] is num) ? (r['desdeUltimoEventoMs'] as num).toInt() : 0) ~/ 60000;
    partes.add('Último evento há ${min < 1 ? 'menos de 1 minuto' : '$min minuto(s)'}.');
  }
  return partes.where((p) => p.isNotEmpty).join(' ');
}

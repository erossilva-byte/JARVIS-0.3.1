/// Perfil de energia da escuta — Dart puro.
library;

const List<Map<String, String>> perfisEnergia = <Map<String, String>>[
  {'id': 'sempre', 'rotulo': 'Sempre ouvindo', 'dica': 'O detector fica ligado enquanto você permitir, com a tela apagada ou não.'},
  {'id': 'carregando', 'rotulo': 'Somente carregando', 'dica': 'A escuta só roda com o carregador conectado; na bateria ela fica parada.'},
  {'id': 'horario', 'rotulo': 'Horários definidos', 'dica': 'A escuta roda apenas dentro da janela escolhida. Fora dela, o detector não inicia.'},
  {'id': 'desligado', 'rotulo': 'Desligado', 'dica': 'O serviço não abre o microfone. É diferente de desligar a escuta: o perfil pode ser trocado a qualquer momento.'},
];

const List<int> limitesBateriaEnergia = <int>[10, 15, 20];

String rotuloPerfilEnergia(Object? perfil) {
  final p = (perfil ?? '').toString().trim().toLowerCase();
  for (final e in perfisEnergia) {
    if (e['id'] == p) return e['rotulo']!;
  }
  return 'Sempre ouvindo';
}

String normalizarPerfilEnergia(Object? v) {
  final p = (v ?? '').toString().trim().toLowerCase();
  for (final e in perfisEnergia) {
    if (e['id'] == p) return p;
  }
  return 'sempre';
}

int normalizarLimiteEnergia(Object? v) {
  final n = num.tryParse((v ?? '').toString());
  if (n != null && limitesBateriaEnergia.contains(n.toInt())) return n.toInt();
  return 15;
}

int? minutosDeHoraEnergia(Object? txt) {
  final m = RegExp(r'^\s*(\d{1,2}):(\d{2})\s*$').firstMatch((txt ?? '').toString());
  if (m == null) return null;
  final h = int.tryParse(m.group(1)!);
  final min = int.tryParse(m.group(2)!);
  if (h == null || min == null) return null;
  if (h < 0 || h > 23 || min < 0 || min > 59) return null;
  return h * 60 + min;
}

String horaDeMinutosEnergia(Object? min) {
  var n = (min is num) ? min.round() : int.tryParse((min ?? '').toString()) ?? 0;
  if (n.isNaN) n = 0;
  n = n.clamp(0, 1439);
  final h = n ~/ 60;
  final m = n % 60;
  return '${h < 10 ? '0' : ''}$h:${m < 10 ? '0' : ''}$m';
}

Map<String, Object?> montarPedidoEnergia(Map<String, Object?> entrada) {
  final x = entrada;
  final perfil = normalizarPerfilEnergia(x['perfil']);
  int? limite;
  final rawLimite = x['limite'];
  if (rawLimite != null && rawLimite.toString().trim().isNotEmpty) {
    limite = normalizarLimiteEnergia(rawLimite);
  }
  if (perfil != 'horario') {
    final somente = <String, Object?>{'perfil': perfil};
    if (limite != null) somente['limiteBateria'] = limite;
    return {'ok': true, 'args': somente};
  }
  final inicio = minutosDeHoraEnergia(x['inicio']);
  final fim = minutosDeHoraEnergia(x['fim']);
  if (inicio == null || fim == null) {
    return {'ok': false, 'erro': 'Use horários no formato HH:MM (por exemplo 07:00 e 23:00).'};
  }
  if (inicio == fim) {
    return {'ok': false, 'erro': 'Início e fim iguais não definem uma janela. Use horários diferentes (a janela pode atravessar a meia-noite).'};
  }
  final pedido = <String, Object?>{'perfil': perfil, 'inicio': inicio, 'fim': fim};
  if (limite != null) pedido['limiteBateria'] = limite;
  return {'ok': true, 'args': pedido};
}

String resumoEnergia(Map<String, Object?> estado) {
  final e = estado;
  if (e['perfil'] == null) return 'O serviço não informou o perfil de energia.';
  final partes = <String>['Perfil: ${rotuloPerfilEnergia(e['perfil'])}.'];
  if (e['limiteBateria'] != null) {
    partes.add('Limite de redução: ${normalizarLimiteEnergia(e['limiteBateria'])}% de bateria.');
  }
  if (e['perfil'] == 'horario') {
    partes.add('Janela ${horaDeMinutosEnergia(e['horarioInicio'])}–${horaDeMinutosEnergia(e['horarioFim'])}.');
  }
  if (e['pausadoManual'] == true) {
    partes.add('Escuta pausada por você: o botão Retomar da notificação volta a ouvir.');
  } else if (e['bloqueioBateria'] != null) {
    partes.add('Redução para poupar bateria: ${e['bloqueioBateria']} A escuta volta sozinha ao carregar ou sair da economia.');
  } else if (e['bloqueio'] != null) {
    partes.add('Agora: ${e['bloqueio']}');
  } else {
    partes.add('A escuta pode rodar agora.');
  }
  return partes.join(' ');
}

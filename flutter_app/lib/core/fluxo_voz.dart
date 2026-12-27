/// Orquestrador do fluxo de voz/STT — Dart puro.
///
/// Máquina de estados de uma interação por voz: ocioso → ouvindo →
/// transcrevendo → pensando → falando → ocioso, com erro e cancelado.
/// Decide transições, retry com backoff, timeout, cancelamento e quando é
/// seguro falar (microfone fechado, texto não vazio, voz disponível).
/// Não abre microfone nem fala: só decide e transiciona. Sem Flutter.
library;

const estadosFluxoVoz = <String>[
  'ocioso', 'ouvindo', 'transcrevendo', 'pensando', 'falando', 'erro', 'cancelado'
];
const backoffBaseFluxoVoz = 500;
const backoffFatorFluxoVoz = 2;
const backoffTetoFluxoVoz = 8000;
const maxHistoricoFluxoVoz = 50;

class TransicaoFluxoVoz {
  const TransicaoFluxoVoz({
    required this.de,
    required this.para,
    required this.quando,
    this.motivo = '',
  });
  final String de;
  final String para;
  final int quando;
  final String motivo;
}

class FluxoVoz {
  String estado = 'ocioso';
  final List<TransicaoFluxoVoz> historico = <TransicaoFluxoVoz>[];
  int tentativas = 0;
  int? inicioMs;
  String canceladoMotivo = '';
  String transcricao = '';
  String resposta = '';
}

FluxoVoz criarFluxoVoz() => FluxoVoz();

int _agoraFluxo(Map<String, Object?> opts) {
  final v = opts['agora'];
  if (v is int) return v;
  if (v is num) return v.toInt();
  return DateTime.now().millisecondsSinceEpoch;
}

String _strFluxo(Object? v) => v == null ? '' : v.toString().trim();

Map<String, Object?> _transicionarFluxo(
  FluxoVoz fluxo, String para, int agora, String motivo) {
  final de = fluxo.estado;
  if (de == para) {
    return <String, Object?>{'ok': true, 'estado': para, 'mudou': false};
  }
  fluxo.estado = para;
  if (fluxo.historico.length >= maxHistoricoFluxoVoz) {
    fluxo.historico.removeAt(0);
  }
  fluxo.historico.add(TransicaoFluxoVoz(de: de, para: para, quando: agora, motivo: motivo));
  return <String, Object?>{'ok': true, 'estado': para, 'mudou': true};
}

Map<String, Object?> iniciarFluxoVoz(FluxoVoz fluxo, [Map<String, Object?>? opts]) {
  final o = opts ?? <String, Object?>{};
  if (fluxo.estado != 'ocioso' && fluxo.estado != 'erro' && fluxo.estado != 'cancelado') {
    return <String, Object?>{'ok': false, 'motivo': 'estado-invalido', 'estado': fluxo.estado};
  }
  if (fluxo.estado == 'erro' || fluxo.estado == 'cancelado') {
    fluxo.estado = 'ocioso';
  }
  final agora = _agoraFluxo(o);
  fluxo.inicioMs = agora;
  fluxo.tentativas = 0;
  fluxo.canceladoMotivo = '';
  fluxo.transcricao = '';
  fluxo.resposta = '';
  return _transicionarFluxo(fluxo, 'ouvindo', agora, 'iniciar');
}

Map<String, Object?> detectarFalaFluxoVoz(FluxoVoz fluxo, [Map<String, Object?>? opts]) {
  final o = opts ?? <String, Object?>{};
  if (fluxo.estado != 'ouvindo') {
    return <String, Object?>{'ok': false, 'motivo': 'estado-invalido', 'estado': fluxo.estado};
  }
  final agora = _agoraFluxo(o);
  final texto = _strFluxo(o['texto']);
  if (texto.isEmpty) {
    return <String, Object?>{'ok': true, 'estado': fluxo.estado, 'aguardando': true};
  }
  return _transicionarFluxo(fluxo, 'transcrevendo', agora, 'fala-detectada');
}

Map<String, Object?> transcreverFluxoVoz(FluxoVoz fluxo, [Map<String, Object?>? opts]) {
  final o = opts ?? <String, Object?>{};
  if (fluxo.estado != 'transcrevendo') {
    return <String, Object?>{'ok': false, 'motivo': 'estado-invalido', 'estado': fluxo.estado};
  }
  final agora = _agoraFluxo(o);
  final ok = o['ok'] != false && o['erro'] == null;
  if (!ok) {
    fluxo.tentativas = fluxo.tentativas + 1;
    return _transicionarFluxo(fluxo, 'erro', agora, 'stt-falhou: ${o['erro'] ?? ''}');
  }
  final texto = _strFluxo(o['texto']);
  if (texto.isEmpty) {
    fluxo.tentativas = fluxo.tentativas + 1;
    return _transicionarFluxo(fluxo, 'erro', agora, 'transcricao-vazia');
  }
  fluxo.transcricao = texto;
  return _transicionarFluxo(fluxo, 'pensando', agora, 'transcricao-pronta');
}

Map<String, Object?> pensarFluxoVoz(FluxoVoz fluxo, [Map<String, Object?>? opts]) {
  final o = opts ?? <String, Object?>{};
  if (fluxo.estado != 'pensando') {
    return <String, Object?>{'ok': false, 'motivo': 'estado-invalido', 'estado': fluxo.estado};
  }
  final agora = _agoraFluxo(o);
  final ok = o['ok'] != false && o['erro'] == null;
  if (!ok) {
    fluxo.tentativas = fluxo.tentativas + 1;
    return _transicionarFluxo(fluxo, 'erro', agora, 'ia-falhou: ${o['erro'] ?? ''}');
  }
  final resposta = _strFluxo(o['resposta']);
  if (resposta.isEmpty) {
    return _transicionarFluxo(fluxo, 'ocioso', agora, 'sem-resposta');
  }
  fluxo.resposta = resposta;
  return _transicionarFluxo(fluxo, 'falando', agora, 'resposta-pronta');
}

Map<String, Object?> falarFluxoVoz(FluxoVoz fluxo, [Map<String, Object?>? opts]) {
  final o = opts ?? <String, Object?>{};
  if (fluxo.estado != 'falando') {
    return <String, Object?>{'ok': false, 'motivo': 'estado-invalido', 'estado': fluxo.estado};
  }
  final agora = _agoraFluxo(o);
  if (o['interrompido'] == true) {
    fluxo.canceladoMotivo = (o['motivo'] ?? 'interrompido').toString();
    return _transicionarFluxo(fluxo, 'cancelado', agora, 'interrompido');
  }
  final ok = o['ok'] != false && o['erro'] == null;
  if (!ok) {
    fluxo.tentativas = fluxo.tentativas + 1;
    return _transicionarFluxo(fluxo, 'erro', agora, 'tts-falhou: ${o['erro'] ?? ''}');
  }
  return _transicionarFluxo(fluxo, 'ocioso', agora, 'fala-concluida');
}

Map<String, Object?> cancelarFluxoVoz(FluxoVoz fluxo, [Map<String, Object?>? opts]) {
  final o = opts ?? <String, Object?>{};
  final agora = _agoraFluxo(o);
  final motivo = (o['motivo'] ?? 'cancelado-pelo-usuario').toString();
  if (fluxo.estado == 'ocioso') {
    return <String, Object?>{'ok': true, 'estado': 'ocioso', 'mudou': false};
  }
  fluxo.canceladoMotivo = motivo;
  return _transicionarFluxo(fluxo, 'cancelado', agora, motivo);
}

Map<String, Object?> recuperarFluxoVoz(FluxoVoz fluxo, [Map<String, Object?>? opts]) {
  final o = opts ?? <String, Object?>{};
  final agora = _agoraFluxo(o);
  if (fluxo.estado == 'ocioso') {
    return <String, Object?>{'ok': true, 'estado': 'ocioso', 'mudou': false};
  }
  return _transicionarFluxo(fluxo, 'ocioso', agora, 'recuperado');
}

Map<String, Object?> podeFalarFluxoVoz(FluxoVoz fluxo, [Map<String, Object?>? opts]) {
  final o = opts ?? <String, Object?>{};
  final texto = _strFluxo(o['texto']);
  if (texto.isEmpty) return <String, Object?>{'pode': false, 'motivo': 'texto-vazio'};
  if (o['microfoneAberto'] == true) {
    return <String, Object?>{'pode': false, 'motivo': 'microfone-aberto'};
  }
  final pol = o['politicaVoz'];
  if (pol is Map && pol['rota'] == 'nenhuma') {
    return <String, Object?>{'pode': false, 'motivo': 'sem-voz-disponivel'};
  }
  return <String, Object?>{'pode': true, 'motivo': ''};
}

Map<String, Object?> retryFluxoVoz(FluxoVoz fluxo, [Map<String, Object?>? opts]) {
  final o = opts ?? <String, Object?>{};
  final maxTentativas = (o['maxTentativas'] is num) ? (o['maxTentativas'] as num).toInt() : 3;
  final tentativa = fluxo.tentativas;
  if (tentativa >= maxTentativas) {
    return <String, Object?>{
      'podeRetentar': false,
      'tentativa': tentativa,
      'atrasoMs': 0,
      'motivo': 'limite-de-tentativas'
    };
  }
  final atraso = (backoffBaseFluxoVoz * _pow(backoffFatorFluxoVoz, tentativa))
      .clamp(0, backoffTetoFluxoVoz)
      .toInt();
  return <String, Object?>{
    'podeRetentar': true,
    'tentativa': tentativa + 1,
    'atrasoMs': atraso,
    'motivo': ''
  };
}

int _pow(int base, int exp) {
  var r = 1;
  for (var i = 0; i < exp; i++) {
    r *= base;
  }
  return r;
}

Map<String, Object?> timeoutFluxoVoz(FluxoVoz fluxo, [Map<String, Object?>? opts]) {
  final o = opts ?? <String, Object?>{};
  final limiteMs = (o['limiteMs'] is num) ? (o['limiteMs'] as num).toInt() : 30000;
  final agora = _agoraFluxo(o);
  if (fluxo.inicioMs == null) {
    return <String, Object?>{'expirado': false, 'restanteMs': limiteMs, 'decorridoMs': 0};
  }
  final decorrido = agora - fluxo.inicioMs!;
  final restante = limiteMs - decorrido;
  return <String, Object?>{
    'expirado': restante <= 0,
    'restanteMs': restante > 0 ? restante : 0,
    'decorridoMs': decorrido,
  };
}

Map<String, Object?> resumoFluxoVoz(FluxoVoz fluxo) {
  final agora = DateTime.now().millisecondsSinceEpoch;
  final duracao = fluxo.inicioMs != null ? agora - fluxo.inicioMs! : 0;
  return <String, Object?>{
    'estado': fluxo.estado,
    'tentativas': fluxo.tentativas,
    'duracaoMs': duracao,
    'canceladoMotivo': fluxo.canceladoMotivo,
    'totalTransicoes': fluxo.historico.length,
  };
}

List<TransicaoFluxoVoz> historicoFluxoVoz(FluxoVoz fluxo) {
  return List<TransicaoFluxoVoz>.from(fluxo.historico);
}
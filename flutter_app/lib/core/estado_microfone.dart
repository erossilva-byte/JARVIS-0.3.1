/// Máquina de estado do microfone — Dart puro.
library;

const estadosEstadoMicrofone = <String>['ocioso', 'ouvindo', 'processando', 'falando', 'erro'];
const eventosEstadoMicrofone = <String>[
  'iniciar', 'fala_detectada', 'silencio', 'resposta_pronta', 'fala_iniciada',
  'fala_terminou', 'erro', 'resetar', 'pausar', 'retomar'
];

const transicoesEstadoMicrofone = <String, Map<String, String>>{
  'ocioso': <String, String>{'iniciar': 'ouvindo', 'erro': 'erro', 'resetar': 'ocioso'},
  'ouvindo': <String, String>{'fala_detectada': 'processando', 'silencio': 'ouvindo', 'pausar': 'ocioso', 'erro': 'erro', 'resetar': 'ocioso'},
  'processando': <String, String>{'resposta_pronta': 'falando', 'silencio': 'ouvindo', 'erro': 'erro', 'resetar': 'ocioso'},
  'falando': <String, String>{'fala_iniciada': 'falando', 'fala_terminou': 'ouvindo', 'pausar': 'ocioso', 'erro': 'erro', 'resetar': 'ocioso'},
  'erro': <String, String>{'resetar': 'ocioso', 'iniciar': 'ouvindo'},
};

class EntradaHistoricoEstadoMicrofone {
  EntradaHistoricoEstadoMicrofone({
    required this.de,
    required this.evento,
    required this.para,
    this.detalhe,
    required this.em,
  });
  final String de;
  final String evento;
  final String para;
  final Object? detalhe;
  final int em;
}

class MaquinaEstadoMicrofone {
  MaquinaEstadoMicrofone({String? inicial}) {
    estado = inicial ?? 'ocioso';
  }
  late String estado;
  final List<EntradaHistoricoEstadoMicrofone> _historico = <EntradaHistoricoEstadoMicrofone>[];
  final List<void Function(EntradaHistoricoEstadoMicrofone)> _listeners = <void Function(EntradaHistoricoEstadoMicrofone)>[];

  String get estadoAtual => estado;

  List<EntradaHistoricoEstadoMicrofone> historico() => List<EntradaHistoricoEstadoMicrofone>.from(_historico);

  bool podeTransitar(String evento) {
    final t = transicoesEstadoMicrofone[estado];
    return t != null && t.containsKey(evento);
  }

  Map<String, Object?> transitar(String evento, [Object? detalhe]) {
    if (!podeTransitar(evento)) {
      return <String, Object?>{'ok': false, 'estado': estado, 'motivo': 'transicao invalida: $evento em $estado'};
    }
    final anterior = estado;
    estado = transicoesEstadoMicrofone[estado]![evento]!;
    final entrada = EntradaHistoricoEstadoMicrofone(
      de: anterior,
      evento: evento,
      para: estado,
      detalhe: detalhe,
      em: DateTime.now().millisecondsSinceEpoch,
    );
    _historico.add(entrada);
    for (final fn in _listeners) {
      try {
        fn(entrada);
      } catch (_) {}
    }
    return <String, Object?>{'ok': true, 'anterior': anterior, 'estado': estado};
  }

  void aoMudar(void Function(EntradaHistoricoEstadoMicrofone) fn) {
    _listeners.add(fn);
  }

  void resetar() {
    estado = 'ocioso';
    _historico.clear();
  }
}

MaquinaEstadoMicrofone criarMaquinaEstadoMicrofone({String? inicial}) {
  return MaquinaEstadoMicrofone(inicial: inicial);
}

bool estadoValidoEstadoMicrofone(Object? e) => estadosEstadoMicrofone.contains(e);
bool eventoValidoEstadoMicrofone(Object? e) => eventosEstadoMicrofone.contains(e);

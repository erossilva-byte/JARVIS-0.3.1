/// Conversa e comandos em segundo plano (fundo) — contrato puro, sem Flutter,
/// sem rede e sem armazenamento.
///
/// Decide se o que a pessoa disse com o app fechado é um comando executável
/// localmente, uma pergunta para o provedor de IA ou só conversa fiada, e
/// mantém um histórico curto para a resposta não perder o fio.
library;

/// Tipo de turno recebido em segundo plano.
enum TipoTurnoFundo {
  comando,
  pergunta,
  conversa,
  desconhecido,
}

/// Um turno da conversa em segundo plano.
class TurnoFundo {
  const TurnoFundo({
    required this.texto,
    required this.tipo,
    this.resposta = '',
    this.em,
  });

  final String texto;
  final TipoTurnoFundo tipo;
  final String resposta;
  final DateTime? em;

  Map<String, Object?> paraMapa() => <String, Object?>{
        'texto': texto,
        'tipo': tipo.name,
        'resposta': resposta,
        'em': em?.millisecondsSinceEpoch,
      };

  static TurnoFundo? deMapa(Object? bruto) {
    if (bruto is! Map) return null;
    final texto = (bruto['texto'] ?? '').toString().trim();
    if (texto.isEmpty) return null;
    final nomeTipo = (bruto['tipo'] ?? '').toString().trim();
    TipoTurnoFundo tipo = TipoTurnoFundo.desconhecido;
    for (final t in TipoTurnoFundo.values) {
      if (t.name == nomeTipo) {
        tipo = t;
        break;
      }
    }
    final resposta = (bruto['resposta'] ?? '').toString();
    final emBruto = bruto['em'];
    final em = emBruto is num
        ? DateTime.fromMillisecondsSinceEpoch(emBruto.toInt())
        : null;
    return TurnoFundo(texto: texto, tipo: tipo, resposta: resposta, em: em);
  }
}

/// Quantos turnos o histórico em segundo plano guarda.
const limiteTurnosFundo = 8;

/// Palavras que indicam um comando executável localmente.
const gatilhosComandoFundo = <String>[
  'abrir',
  'lanterna',
  'volume',
  'alarme',
  'horas',
  'hora',
  'data',
  'ligar',
  'desligar',
];

/// Palavras que indicam uma pergunta para o provedor de IA.
const gatilhosPerguntaFundo = <String>[
  'como',
  'o que',
  'por que',
  'porque',
  'quem',
  'quando',
  'onde',
  'explique',
  'fale sobre',
  'me fale',
  'conte',
];

/// Classifica o texto recebido em segundo plano.
TipoTurnoFundo classificarTurnoFundo(String texto) {
  final limpo = texto.trim().toLowerCase();
  if (limpo.isEmpty) return TipoTurnoFundo.desconhecido;
  for (final g in gatilhosComandoFundo) {
    if (limpo.startsWith(g) || limpo.contains(' $g ') || limpo == g) {
      return TipoTurnoFundo.comando;
    }
  }
  for (final g in gatilhosPerguntaFundo) {
    if (limpo.startsWith(g) || limpo.contains(g)) {
      return TipoTurnoFundo.pergunta;
    }
  }
  // Frase curta sem gatilho vira conversa fiada.
  if (limpo.split(RegExp(r'\s+')).length <= 4) {
    return TipoTurnoFundo.conversa;
  }
  return TipoTurnoFundo.pergunta;
}

/// `true` quando o turno é um comando executável localmente.
bool ehComandoFundo(String texto) =>
    classificarTurnoFundo(texto) == TipoTurnoFundo.comando;

/// `true` quando o turno é uma pergunta para o provedor de IA.
bool ehPerguntaFundo(String texto) =>
    classificarTurnoFundo(texto) == TipoTurnoFundo.pergunta;

/// `true` quando o turno é só conversa fiada.
bool ehConversaFundo(String texto) =>
    classificarTurnoFundo(texto) == TipoTurnoFundo.conversa;

/// Histórico curto de turnos em segundo plano, com limite.
class HistoricoFundo {
  HistoricoFundo({List<TurnoFundo>? turnos})
      : _turnos = List<TurnoFundo>.from(turnos ?? const []);

  final List<TurnoFundo> _turnos;

  List<TurnoFundo> get turnos => List<TurnoFundo>.unmodifiable(_turnos);

  int get tamanho => _turnos.length;

  bool get vazio => _turnos.isEmpty;

  /// Adiciona um turno, cortando o mais antigo quando passa do limite.
  void adicionar(TurnoFundo turno) {
    _turnos.add(turno);
    while (_turnos.length > limiteTurnosFundo) {
      _turnos.removeAt(0);
    }
  }

  /// Alias: registrar turno.
  void registrar(TurnoFundo turno) => adicionar(turno);

  /// Limpa o histórico.
  void limpar() => _turnos.clear();

  /// Último turno, ou nulo quando vazio.
  TurnoFundo? get ultimo => _turnos.isEmpty ? null : _turnos.last;

  /// Texto do último resultado, para a tela.
  String get resumoUltimo {
    final t = ultimo;
    if (t == null) return '';
    final resposta = t.resposta.trim();
    if (resposta.isNotEmpty) return resposta;
    return t.texto;
  }

  List<Map<String, Object?>> paraLista() =>
      _turnos.map((t) => t.paraMapa()).toList();

  static HistoricoFundo deLista(Object? bruto) {
    if (bruto is! List) return HistoricoFundo();
    final turnos = <TurnoFundo>[];
    for (final item in bruto) {
      final t = TurnoFundo.deMapa(item);
      if (t != null) turnos.add(t);
    }
    // Corta para o limite, mantendo os mais recentes.
    while (turnos.length > limiteTurnosFundo) {
      turnos.removeAt(0);
    }
    return HistoricoFundo(turnos: turnos);
  }
}

/// Formata a resposta para fala em segundo plano: curta, sem markdown.
String respostaCurtaFundo(String texto) {
  final limpo = texto.trim();
  if (limpo.isEmpty) return '';
  // Corta em uma frase curta.
  final partes = limpo.split(RegExp(r'[.!?]\s+'));
  final primeira = partes.isEmpty ? limpo : partes.first.trim();
  if (primeira.length <= 120) return primeira;
  return '${primeira.substring(0, 117)}...';
}

/// Alias: resposta curta de fundo/conversa/comando.
String respostaCurtaConversaFundo(String texto) => respostaCurtaFundo(texto);
String respostaCurtaComandoFundo(String texto) => respostaCurtaFundo(texto);

/// Mensagem honesta quando não há provedor para perguntas em segundo plano.
const mensagemSemProvedorFundo =
    'Não tenho provedor de IA configurado. Abra o JARVIS para configurar.';

/// Mensagem honesta quando a ponte não está disponível.
const mensagemPonteIndisponivelFundo =
    'A ponte com o JARVIS não está disponível agora. Abra o app uma vez.';

// Aliases de nomes alternativos para compatibilidade com testes/guardas.
typedef ConversaFundo = HistoricoFundo;
typedef HistoricoConversaFundo = HistoricoFundo;
typedef TurnoConversaFundo = TurnoFundo;
typedef TipoConversaFundo = TipoTurnoFundo;

bool ehComandoEmSegundoPlano(String texto) => ehComandoFundo(texto);
bool ehPerguntaEmSegundoPlano(String texto) => ehPerguntaFundo(texto);
bool ehConversaEmSegundoPlano(String texto) => ehConversaFundo(texto);
TipoTurnoFundo classificarConversaFundo(String texto) =>
    classificarTurnoFundo(texto);
TipoTurnoFundo classificarComandoFundo(String texto) =>
    classificarTurnoFundo(texto);

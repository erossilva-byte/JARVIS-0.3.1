/// Cursor de mão (fase P5) — lógica pura, sem Flutter, sem câmera, sem detector
/// real e sem toque sintético.
///
/// Define a lógica do cursor de mão (posição, clique e arrasto), o mapeamento
/// gesto → ação do cursor e os limites honestos. A execução real depende de
/// serviço de acessibilidade (dispatchGesture) e de detecção de mãos
/// (MediaPipe Hands), que não estão disponíveis neste ambiente.
///
/// Paridade: `cursor_mao.js` (PC/web) repete os mesmos ids, nomes, descrições,
/// textos e regras. `tests/test_p5_cursor_mao.py` confere.
library;

class AcaoCursorMao {
  const AcaoCursorMao(this.id, this.nome, this.descricao);

  final String id;
  final String nome;
  final String descricao;
}

class EstadoCursorMao {
  const EstadoCursorMao({
    required this.x,
    required this.y,
    required this.visivel,
    required this.arrastando,
    required this.inicioArrastoX,
    required this.inicioArrastoY,
    required this.alvo,
    required this.ultimoGesto,
    required this.ultimaAcao,
    required this.feedback,
    required this.largura,
    required this.altura,
  });

  final int x;
  final int y;
  final bool visivel;
  final bool arrastando;
  final int? inicioArrastoX;
  final int? inicioArrastoY;
  final String alvo;
  final String? ultimoGesto;
  final String? ultimaAcao;
  final String feedback;
  final int largura;
  final int altura;

  EstadoCursorMao copiarCom({
    int? x,
    int? y,
    bool? visivel,
    bool? arrastando,
    int? inicioArrastoX,
    int? inicioArrastoY,
    String? alvo,
    String? ultimoGesto,
    String? ultimaAcao,
    String? feedback,
    int? largura,
    int? altura,
  }) =>
      EstadoCursorMao(
        x: x ?? this.x,
        y: y ?? this.y,
        visivel: visivel ?? this.visivel,
        arrastando: arrastando ?? this.arrastando,
        inicioArrastoX: inicioArrastoX ?? this.inicioArrastoX,
        inicioArrastoY: inicioArrastoY ?? this.inicioArrastoY,
        alvo: alvo ?? this.alvo,
        ultimoGesto: ultimoGesto ?? this.ultimoGesto,
        ultimaAcao: ultimaAcao ?? this.ultimaAcao,
        feedback: feedback ?? this.feedback,
        largura: largura ?? this.largura,
        altura: altura ?? this.altura,
      );
}

class ResultadoCursorMao {
  const ResultadoCursorMao({
    required this.ok,
    required this.estado,
    required this.acao,
    required this.motivo,
    required this.feedback,
  });

  final bool ok;
  final EstadoCursorMao estado;
  final AcaoCursorMao? acao;
  final String motivo;
  final String feedback;
}

class GestoCursorMapeado {
  const GestoCursorMapeado(this.gesto, this.acao, this.dx, this.dy);

  final String gesto;
  final AcaoCursorMao acao;
  final int dx;
  final int dy;
}

const int larguraPadraoCursorMao = 1920;
const int alturaPadraoCursorMao = 1080;
const int passoMoverCursorMao = 40;

const String textoSemModeloCursorMao =
    'Detecção de mãos requer modelo que não está instalado.';
const String textoSemAcessibilidadeCursorMao =
    'Toque por coordenada requer serviço de acessibilidade (dispatchGesture), que não está disponível neste ambiente.';
const String textoCursorAtivadoCursorMao =
    'Cursor de mão pronto. Detecção de mãos requer modelo que não está instalado. Toque por coordenada requer serviço de acessibilidade (dispatchGesture), que não está disponível neste ambiente.';
const String textoCursorInativoCursorMao = 'Cursor de mão desligado.';
const String textoCoordenadaInvalidaCursorMao = 'Coordenada fora da área visível.';
const String textoGestoDesconhecidoCursorMao = 'Gesto não reconhecido para o cursor.';
const String textoPedidoDesconhecidoCursorMao =
    'Não entendi o pedido do cursor de mão.';

const List<AcaoCursorMao> acoesCursorMao = <AcaoCursorMao>[
  AcaoCursorMao('mover', 'Mover', 'Move o cursor para a posição indicada.'),
  AcaoCursorMao('clicar', 'Clique', 'Clica na posição atual do cursor.'),
  AcaoCursorMao('arrastar', 'Arrastar',
      'Arrasta do ponto inicial até o ponto final.'),
  AcaoCursorMao('tocar', 'Toque por coordenada',
      'Toca na coordenada indicada (requer dispatchGesture).'),
  AcaoCursorMao('zoom', 'Zoom', 'Aproxima ou afasta o conteúdo (pinça).'),
];

const List<String> limitesCursorMao = <String>[
  'O controle real do celular com a mão requer serviço de acessibilidade (dispatchGesture) e detecção de mãos (MediaPipe), que não estão disponíveis neste ambiente.',
  'O módulo define apenas a lógica de posição, clique e arrasto; a execução real depende do ambiente.',
  'Nenhuma imagem é gravada nem enviada.',
  'Não confundir com “Gestos e modo noturno”: virar o celular para calar a voz é outro recurso.',
];

int _limitarCursor(int valor, int min, int max) {
  if (valor < min) return min;
  if (valor > max) return max;
  return valor;
}

EstadoCursorMao estadoInicialCursorMao(
        {int largura = larguraPadraoCursorMao,
        int altura = alturaPadraoCursorMao}) =>
    EstadoCursorMao(
      x: (largura > 0 ? largura : larguraPadraoCursorMao) ~/ 2,
      y: (altura > 0 ? altura : alturaPadraoCursorMao) ~/ 2,
      visivel: false,
      arrastando: false,
      inicioArrastoX: null,
      inicioArrastoY: null,
      alvo: '',
      ultimoGesto: null,
      ultimaAcao: null,
      feedback: textoCursorInativoCursorMao,
      largura: largura > 0 ? largura : larguraPadraoCursorMao,
      altura: altura > 0 ? altura : alturaPadraoCursorMao,
    );

bool _dentroDosLimites(EstadoCursorMao estado, int x, int y) {
  if (x < 0 || y < 0) return false;
  if (x > estado.largura || y > estado.altura) return false;
  return true;
}

AcaoCursorMao? _acharAcaoCursor(String id) {
  for (final a in acoesCursorMao) {
    if (a.id == id) return a;
  }
  return null;
}

ResultadoCursorMao moverCursorMao(EstadoCursorMao estado, int x, int y) {
  if (!_dentroDosLimites(estado, x, y)) {
    return ResultadoCursorMao(
      ok: false,
      estado: estado,
      acao: null,
      motivo: 'fora-dos-limites',
      feedback: textoCoordenadaInvalidaCursorMao,
    );
  }
  final nx = _limitarCursor(x, 0, estado.largura);
  final ny = _limitarCursor(y, 0, estado.altura);
  final acao = _acharAcaoCursor('mover');
  final novo = EstadoCursorMao(
    x: nx,
    y: ny,
    visivel: true,
    arrastando: estado.arrastando,
    inicioArrastoX: estado.inicioArrastoX,
    inicioArrastoY: estado.inicioArrastoY,
    alvo: estado.alvo,
    ultimoGesto: estado.ultimoGesto,
    ultimaAcao: 'mover',
    feedback: 'Cursor em $nx, $ny.',
    largura: estado.largura,
    altura: estado.altura,
  );
  return ResultadoCursorMao(
    ok: true,
    estado: novo,
    acao: acao,
    motivo: '',
    feedback: novo.feedback,
  );
}

ResultadoCursorMao clicarCursorMao(EstadoCursorMao estado,
    {int? x, int? y}) {
  final cx = x ?? estado.x;
  final cy = y ?? estado.y;
  if (!_dentroDosLimites(estado, cx, cy)) {
    return ResultadoCursorMao(
      ok: false,
      estado: estado,
      acao: null,
      motivo: 'fora-dos-limites',
      feedback: textoCoordenadaInvalidaCursorMao,
    );
  }
  final nx = _limitarCursor(cx, 0, estado.largura);
  final ny = _limitarCursor(cy, 0, estado.altura);
  final acao = _acharAcaoCursor('clicar');
  final novo = EstadoCursorMao(
    x: nx,
    y: ny,
    visivel: true,
    arrastando: false,
    inicioArrastoX: null,
    inicioArrastoY: null,
    alvo: estado.alvo,
    ultimoGesto: estado.ultimoGesto,
    ultimaAcao: 'clicar',
    feedback: 'Clique em $nx, $ny.',
    largura: estado.largura,
    altura: estado.altura,
  );
  return ResultadoCursorMao(
    ok: true,
    estado: novo,
    acao: acao,
    motivo: '',
    feedback: novo.feedback,
  );
}

ResultadoCursorMao iniciarArrastoCursorMao(EstadoCursorMao estado,
    {int? x, int? y}) {
  final cx = x ?? estado.x;
  final cy = y ?? estado.y;
  if (!_dentroDosLimites(estado, cx, cy)) {
    return ResultadoCursorMao(
      ok: false,
      estado: estado,
      acao: null,
      motivo: 'fora-dos-limites',
      feedback: textoCoordenadaInvalidaCursorMao,
    );
  }
  final nx = _limitarCursor(cx, 0, estado.largura);
  final ny = _limitarCursor(cy, 0, estado.altura);
  final acao = _acharAcaoCursor('arrastar');
  final novo = EstadoCursorMao(
    x: nx,
    y: ny,
    visivel: true,
    arrastando: true,
    inicioArrastoX: nx,
    inicioArrastoY: ny,
    alvo: estado.alvo,
    ultimoGesto: estado.ultimoGesto,
    ultimaAcao: 'arrastar',
    feedback: 'Arrasto iniciado em $nx, $ny.',
    largura: estado.largura,
    altura: estado.altura,
  );
  return ResultadoCursorMao(
    ok: true,
    estado: novo,
    acao: acao,
    motivo: 'inicio',
    feedback: novo.feedback,
  );
}

ResultadoCursorMao soltarArrastoCursorMao(EstadoCursorMao estado,
    {int? x, int? y}) {
  if (!estado.arrastando) {
    return ResultadoCursorMao(
      ok: false,
      estado: estado,
      acao: null,
      motivo: 'nao-arrastando',
      feedback: 'Nenhum arrasto em andamento.',
    );
  }
  final cx = x ?? estado.x;
  final cy = y ?? estado.y;
  if (!_dentroDosLimites(estado, cx, cy)) {
    return ResultadoCursorMao(
      ok: false,
      estado: estado,
      acao: null,
      motivo: 'fora-dos-limites',
      feedback: textoCoordenadaInvalidaCursorMao,
    );
  }
  final nx = _limitarCursor(cx, 0, estado.largura);
  final ny = _limitarCursor(cy, 0, estado.altura);
  final inicio = '${estado.inicioArrastoX ?? estado.x}, ${estado.inicioArrastoY ?? estado.y}';
  final acao = _acharAcaoCursor('arrastar');
  final novo = EstadoCursorMao(
    x: nx,
    y: ny,
    visivel: true,
    arrastando: false,
    inicioArrastoX: null,
    inicioArrastoY: null,
    alvo: estado.alvo,
    ultimoGesto: estado.ultimoGesto,
    ultimaAcao: 'arrastar',
    feedback: 'Arrasto de $inicio até $nx, $ny.',
    largura: estado.largura,
    altura: estado.altura,
  );
  return ResultadoCursorMao(
    ok: true,
    estado: novo,
    acao: acao,
    motivo: 'fim',
    feedback: novo.feedback,
  );
}

ResultadoCursorMao tocarCoordenadaCursorMao(
    EstadoCursorMao estado, int x, int y) {
  if (!_dentroDosLimites(estado, x, y)) {
    return ResultadoCursorMao(
      ok: false,
      estado: estado,
      acao: null,
      motivo: 'fora-dos-limites',
      feedback: textoCoordenadaInvalidaCursorMao,
    );
  }
  final nx = _limitarCursor(x, 0, estado.largura);
  final ny = _limitarCursor(y, 0, estado.altura);
  final acao = _acharAcaoCursor('tocar');
  final novo = EstadoCursorMao(
    x: nx,
    y: ny,
    visivel: true,
    arrastando: false,
    inicioArrastoX: null,
    inicioArrastoY: null,
    alvo: estado.alvo,
    ultimoGesto: estado.ultimoGesto,
    ultimaAcao: 'tocar',
    feedback:
        'Toque por coordenada em $nx, $ny. $textoSemAcessibilidadeCursorMao',
    largura: estado.largura,
    altura: estado.altura,
  );
  return ResultadoCursorMao(
    ok: true,
    estado: novo,
    acao: acao,
    motivo: 'coordenada',
    feedback: novo.feedback,
  );
}

EstadoCursorMao definirAlvoCursorMao(EstadoCursorMao estado, String alvo) {
  return EstadoCursorMao(
    x: estado.x,
    y: estado.y,
    visivel: estado.visivel,
    arrastando: estado.arrastando,
    inicioArrastoX: estado.inicioArrastoX,
    inicioArrastoY: estado.inicioArrastoY,
    alvo: alvo,
    ultimoGesto: estado.ultimoGesto,
    ultimaAcao: estado.ultimaAcao,
    feedback: estado.feedback,
    largura: estado.largura,
    altura: estado.altura,
  );
}

GestoCursorMapeado? gestoParaAcaoCursorMao(String id) {
  const mapa = <String, Map<String, Object>>{
    'pinca': <String, Object>{'gesto': 'pinca', 'acao': 'zoom', 'dx': 0, 'dy': 0},
    'dois_toques': <String, Object>{
      'gesto': 'dois_toques',
      'acao': 'clicar',
      'dx': 0,
      'dy': 0
    },
    'direita': <String, Object>{
      'gesto': 'direita',
      'acao': 'mover',
      'dx': 40,
      'dy': 0
    },
    'esquerda': <String, Object>{
      'gesto': 'esquerda',
      'acao': 'mover',
      'dx': -40,
      'dy': 0
    },
  };
  final m = mapa[id];
  if (m == null) return null;
  final acao = _acharAcaoCursor(m['acao'] as String);
  if (acao == null) return null;
  return GestoCursorMapeado(
    m['gesto'] as String,
    acao,
    m['dx'] as int,
    m['dy'] as int,
  );
}

ResultadoCursorMao aplicarGestoCursorMao(
    EstadoCursorMao estado, String gestoId) {
  final atual = estado;
  final mapa = gestoParaAcaoCursorMao(gestoId);
  if (mapa == null) {
    return ResultadoCursorMao(
      ok: false,
      estado: atual,
      acao: null,
      motivo: 'gesto-desconhecido',
      feedback: textoGestoDesconhecidoCursorMao,
    );
  }
  if (mapa.acao.id == 'mover') {
    final r = moverCursorMao(atual, atual.x + mapa.dx, atual.y + mapa.dy);
    final novo = r.estado.copiarCom(
      ultimoGesto: mapa.gesto,
      ultimaAcao: 'mover',
    );
    return ResultadoCursorMao(
      ok: r.ok,
      estado: novo,
      acao: mapa.acao,
      motivo: r.motivo,
      feedback: r.feedback,
    );
  }
  if (mapa.acao.id == 'clicar') {
    final rc = clicarCursorMao(atual, x: atual.x, y: atual.y);
    final novo = rc.estado.copiarCom(
      ultimoGesto: mapa.gesto,
      ultimaAcao: 'clicar',
    );
    return ResultadoCursorMao(
      ok: rc.ok,
      estado: novo,
      acao: mapa.acao,
      motivo: rc.motivo,
      feedback: rc.feedback,
    );
  }
  if (mapa.acao.id == 'zoom') {
    final novo = EstadoCursorMao(
      x: atual.x,
      y: atual.y,
      visivel: atual.visivel,
      arrastando: atual.arrastando,
      inicioArrastoX: atual.inicioArrastoX,
      inicioArrastoY: atual.inicioArrastoY,
      alvo: atual.alvo,
      ultimoGesto: mapa.gesto,
      ultimaAcao: 'zoom',
      feedback: 'Gesto: pinça. Aproxima ou afasta o conteúdo.',
      largura: atual.largura,
      altura: atual.altura,
    );
    return ResultadoCursorMao(
      ok: true,
      estado: novo,
      acao: mapa.acao,
      motivo: '',
      feedback: novo.feedback,
    );
  }
  return ResultadoCursorMao(
    ok: false,
    estado: atual,
    acao: mapa.acao,
    motivo: 'nao-implementado',
    feedback: textoPedidoDesconhecidoCursorMao,
  );
}

String feedbackCursorMao(EstadoCursorMao estado) =>
    estado.feedback.isNotEmpty ? estado.feedback : textoCursorInativoCursorMao;

bool integrarGestosCursorMao() => true;

String _semAcentoCursor(String texto) {
  const de = 'áàâãäéèêëíìîïóòôõöúùûüç';
  const para = 'aaaaaeeeeiiiiooooouuuuc';
  final saida = StringBuffer();
  for (final rune in texto.toLowerCase().runes) {
    final caractere = String.fromCharCode(rune);
    final indice = de.indexOf(caractere);
    saida.write(indice < 0 ? caractere : para[indice]);
  }
  return saida.toString();
}

String? pedidoVozCursorMao(String texto) {
  final n = _semAcentoCursor(texto)
      .replaceAll(RegExp(r'[^a-z0-9 ]+'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim()
      .replaceFirst(
          RegExp(
              r'^(?:jarvis|jarves|jervis|gervis|garvis|charvis|jarbis|jarvez|jarvs|jarvi)\s+'),
          '');
  if (n.isEmpty) return null;
  if (RegExp(
          r'^(?:(?:ativar|ative|ligar|liga|iniciar|inicia|abrir|abre) (?:o )?(?:modo )?(?:cursor de mao|cursor)|modo cursor de mao|cursor de mao|modo cursor)$')
      .hasMatch(n)) {
    return 'ativar';
  }
  if (RegExp(
          r'^(?:desativar|desative|desligar|desliga|sair do|parar|para|encerrar|encerra) (?:o )?(?:modo )?(?:cursor de mao|cursor)$')
      .hasMatch(n)) {
    return 'desativar';
  }
  if (RegExp(
          r'^(?:estado|status|como (?:esta|ta)) (?:do |dos )?(?:o )?(?:modo )?(?:cursor de mao|cursor)$')
      .hasMatch(n)) {
    return 'estado';
  }
  return null;
}

String textoEstadoCursorMao(EstadoCursorMao estado) {
  if (!estado.visivel) return textoCursorInativoCursorMao;
  return 'Cursor de mão em ${estado.x}, ${estado.y}. $textoSemModeloCursorMao';
}

class RespostaCursorMao {
  const RespostaCursorMao({
    required this.ok,
    required this.estado,
    required this.fala,
    required this.feedback,
    required this.registro,
  });

  final bool ok;
  final EstadoCursorMao estado;
  final String fala;
  final String feedback;
  final String registro;
}

RespostaCursorMao executarPedidoVozCursorMao(
    EstadoCursorMao estado, String pedido, int agoraMs) {
  if (pedido == 'ativar') {
    final ligado = estadoInicialCursorMao(
      largura: estado.largura,
      altura: estado.altura,
    ).copiarCom(visivel: true, feedback: textoCursorAtivadoCursorMao);
    return RespostaCursorMao(
      ok: true,
      estado: ligado,
      fala: textoCursorAtivadoCursorMao,
      feedback: textoCursorAtivadoCursorMao,
      registro: 'cursor de mao: modo ativado',
    );
  }
  if (pedido == 'desativar') {
    final desligado = estadoInicialCursorMao(
      largura: estado.largura,
      altura: estado.altura,
    ).copiarCom(visivel: false, feedback: textoCursorInativoCursorMao);
    return RespostaCursorMao(
      ok: true,
      estado: desligado,
      fala: textoCursorInativoCursorMao,
      feedback: textoCursorInativoCursorMao,
      registro: 'cursor de mao: modo desativado',
    );
  }
  if (pedido == 'estado') {
    final fala = textoEstadoCursorMao(estado);
    return RespostaCursorMao(
      ok: true,
      estado: estado,
      fala: fala,
      feedback: fala,
      registro: 'cursor de mao: ${estado.visivel ? 'ligado' : 'desligado'}',
    );
  }
  return RespostaCursorMao(
    ok: false,
    estado: estado,
    fala: textoPedidoDesconhecidoCursorMao,
    feedback: textoPedidoDesconhecidoCursorMao,
    registro: 'cursor de mao: pedido nao reconhecido',
  );
}

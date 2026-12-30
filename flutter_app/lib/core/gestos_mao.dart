/// Gestos de mão (fase P4) — lógica pura, sem Flutter, sem câmera e sem
/// detector real.
///
/// Define os 4 gestos (pinça, mão direita, mão esquerda e dois toques), as 4
/// ações associadas (zoom, avançar, voltar e clique), o mapeamento gesto →
/// ação e o modo gestos de mão (ativar, desativar, timeout de 5 minutos e
/// feedback visual em texto).
///
/// A detecção real de mãos (MediaPipe Hands) não está instalada: este módulo
/// não acessa a câmera, não grava imagem e diz isso com todas as letras.
///
/// Paridade: `gestos_mao.js` (PC/web) repete os mesmos ids, nomes, descrições,
/// textos e regras. `tests/test_p4_gestos_mao.py` confere.
library;

class GestoMao {
  const GestoMao(this.id, this.nome, this.acao, this.descricao);

  final String id;
  final String nome;

  /// Id da ação associada (ver [acoesGestosMao]).
  final String acao;
  final String descricao;
}

class AcaoGestoMao {
  const AcaoGestoMao(this.id, this.nome, this.descricao);

  final String id;
  final String nome;
  final String descricao;
}

class GestoMapeado {
  const GestoMapeado(this.gesto, this.acao);

  final GestoMao gesto;
  final AcaoGestoMao acao;
}

const List<GestoMao> gestosMao = <GestoMao>[
  GestoMao('pinca', 'Pinça', 'zoom',
      'Junta o polegar e o indicador para aproximar ou afastar o conteúdo.'),
  GestoMao('direita', 'Mão direita', 'avancar',
      'Mão direita aberta e virada para o lado: avança para o próximo item ou tela.'),
  GestoMao('esquerda', 'Mão esquerda', 'voltar',
      'Mão esquerda aberta e virada para o lado: volta para o item ou tela anterior.'),
  GestoMao('dois_toques', 'Dois toques', 'clique',
      'Dois toques rápidos com o indicador no ar: confirma o clique no alvo em foco.'),
];

const List<AcaoGestoMao> acoesGestosMao = <AcaoGestoMao>[
  AcaoGestoMao('zoom', 'Zoom', 'Aproxima ou afasta o conteúdo.'),
  AcaoGestoMao('avancar', 'Avançar', 'Avança para o próximo item ou tela.'),
  AcaoGestoMao('voltar', 'Voltar', 'Volta para o item ou tela anterior.'),
  AcaoGestoMao('clique', 'Clique', 'Confirma o alvo em foco.'),
];

const int tempoLimiteGestosMaoMs = 300000; // 5 minutos
const String textoModeloAusenteGestosMao =
    'Detecção de mãos requer modelo que não está instalado.';
const String textoModoAtivadoGestosMao =
    'Modo gestos de mão ativado. Detecção de mãos requer modelo que não está instalado. '
    'Gestos: pinça para zoom, mão direita para avançar, mão esquerda para voltar e dois toques para clique. '
    'O modo desliga sozinho em 5 minutos.';
const String textoModoDesativadoGestosMao = 'Modo gestos de mão desativado.';
const String textoModoExpiradoGestosMao =
    'Modo gestos de mão desligado sozinho depois de 5 minutos.';
const String textoGestoDesconhecidoGestosMao = 'Gesto não reconhecido.';
const String textoModoInativoGestosMao = 'Modo gestos de mão desligado.';
const String textoPedidoDesconhecidoGestosMao =
    'Não entendi o pedido de gestos de mão.';

const List<String> limitesGestosMao = <String>[
  'A detecção real de mãos (MediaPipe Hands) não está disponível: o modo gestos de mão só define e mapeia os gestos, sem acessar a câmera.',
  'O modo gestos de mão desliga sozinho depois de 5 minutos.',
  'Nenhuma imagem é gravada nem enviada.',
  'Não confundir com “Gestos e modo noturno”: virar o celular para calar a voz é outro recurso.',
];

class EstadoGestosMao {
  const EstadoGestosMao({
    required this.ativo,
    required this.iniciadoEm,
    required this.ultimoGesto,
    required this.ultimaAcao,
    required this.feedback,
    required this.motivo,
  });

  final bool ativo;

  /// Momento da ativação, em milissegundos desde 1970; nulo quando desligado.
  final int? iniciadoEm;
  final String? ultimoGesto;
  final String? ultimaAcao;
  final String feedback;
  final String motivo;

  EstadoGestosMao copiarCom({
    bool? ativo,
    int? iniciadoEm,
    String? ultimoGesto,
    String? ultimaAcao,
    String? feedback,
    String? motivo,
  }) =>
      EstadoGestosMao(
        ativo: ativo ?? this.ativo,
        iniciadoEm: iniciadoEm ?? this.iniciadoEm,
        ultimoGesto: ultimoGesto ?? this.ultimoGesto,
        ultimaAcao: ultimaAcao ?? this.ultimaAcao,
        feedback: feedback ?? this.feedback,
        motivo: motivo ?? this.motivo,
      );
}

class ResultadoGestoMao {
  const ResultadoGestoMao({
    required this.ok,
    required this.estado,
    required this.gesto,
    required this.acao,
    required this.motivo,
    required this.feedback,
  });

  final bool ok;
  final EstadoGestosMao estado;
  final GestoMao? gesto;
  final AcaoGestoMao? acao;
  final String motivo;
  final String feedback;
}

class RespostaGestosMao {
  const RespostaGestosMao({
    required this.ok,
    required this.estado,
    required this.fala,
    required this.feedback,
    required this.registro,
  });

  final bool ok;
  final EstadoGestosMao estado;
  final String fala;
  final String feedback;
  final String registro;
}

EstadoGestosMao estadoInicialGestosMao() => const EstadoGestosMao(
      ativo: false,
      iniciadoEm: null,
      ultimoGesto: null,
      ultimaAcao: null,
      feedback: '',
      motivo: '',
    );

int _tempoLimite(int timeoutMs) =>
    timeoutMs > 0 ? timeoutMs : tempoLimiteGestosMaoMs;

int tempoRestanteGestosMao(EstadoGestosMao estado, int agoraMs,
    {int timeoutMs = tempoLimiteGestosMaoMs}) {
  if (!estado.ativo || estado.iniciadoEm == null) return 0;
  final limite = _tempoLimite(timeoutMs);
  final passou = (agoraMs - estado.iniciadoEm!) < 0
      ? 0
      : (agoraMs - estado.iniciadoEm!);
  return passou >= limite ? 0 : limite - passou;
}

EstadoGestosMao ativarModoGestosMao(EstadoGestosMao estado, int agoraMs,
    {int timeoutMs = tempoLimiteGestosMaoMs}) {
  final inicio = agoraMs < 0 ? 0 : agoraMs;
  return EstadoGestosMao(
    ativo: true,
    iniciadoEm: inicio,
    ultimoGesto: null,
    ultimaAcao: null,
    feedback: textoModoAtivadoGestosMao,
    motivo: 'ativado',
  );
}

EstadoGestosMao desativarModoGestosMao(EstadoGestosMao estado,
    [String motivo = 'desativado']) {
  return EstadoGestosMao(
    ativo: false,
    iniciadoEm: null,
    ultimoGesto: null,
    ultimaAcao: null,
    feedback: textoModoDesativadoGestosMao,
    motivo: motivo.isEmpty ? 'desativado' : motivo,
  );
}

EstadoGestosMao expirarGestosMao(EstadoGestosMao estado, int agoraMs,
    {int timeoutMs = tempoLimiteGestosMaoMs}) {
  if (!estado.ativo) return estado;
  if (tempoRestanteGestosMao(estado, agoraMs, timeoutMs: timeoutMs) > 0) {
    return estado;
  }
  return const EstadoGestosMao(
    ativo: false,
    iniciadoEm: null,
    ultimoGesto: null,
    ultimaAcao: null,
    feedback: textoModoExpiradoGestosMao,
    motivo: 'tempo',
  );
}

GestoMao? _acharGesto(String id) {
  for (final g in gestosMao) {
    if (g.id == id) return g;
  }
  return null;
}

AcaoGestoMao? _acharAcao(String id) {
  for (final a in acoesGestosMao) {
    if (a.id == id) return a;
  }
  return null;
}

GestoMapeado? mapearGestoGestosMao(String id) {
  final gesto = _acharGesto(id);
  if (gesto == null) return null;
  final acao = _acharAcao(gesto.acao);
  if (acao == null) return null;
  return GestoMapeado(gesto, acao);
}

ResultadoGestoMao reconhecerGestoGestosMao(
    EstadoGestosMao estado, String id, int agoraMs,
    {int timeoutMs = tempoLimiteGestosMaoMs}) {
  final atual = expirarGestosMao(estado, agoraMs, timeoutMs: timeoutMs);
  if (!atual.ativo) {
    final expirou = atual.motivo == 'tempo';
    return ResultadoGestoMao(
      ok: false,
      estado: atual,
      gesto: null,
      acao: null,
      motivo: expirou ? 'tempo' : 'inativo',
      feedback: expirou ? atual.feedback : textoModoInativoGestosMao,
    );
  }
  final mapa = mapearGestoGestosMao(id);
  if (mapa == null) {
    return ResultadoGestoMao(
      ok: false,
      estado: atual,
      gesto: null,
      acao: null,
      motivo: 'gesto-desconhecido',
      feedback: textoGestoDesconhecidoGestosMao,
    );
  }
  final feedback = 'Gesto: ${mapa.gesto.nome}. ${mapa.acao.descricao}';
  final novo = EstadoGestosMao(
    ativo: true,
    iniciadoEm: atual.iniciadoEm,
    ultimoGesto: mapa.gesto.id,
    ultimaAcao: mapa.acao.id,
    feedback: feedback,
    motivo: '',
  );
  return ResultadoGestoMao(
    ok: true,
    estado: novo,
    gesto: mapa.gesto,
    acao: mapa.acao,
    motivo: '',
    feedback: feedback,
  );
}

String feedbackGestosMao(EstadoGestosMao estado) =>
    estado.feedback.isNotEmpty ? estado.feedback : textoModoInativoGestosMao;

String _semAcento(String texto) {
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

String _normalizar(String texto) => _semAcento(texto)
    .replaceAll(RegExp(r'[^a-z0-9 ]+'), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

String? pedidoVozGestosMao(String texto) {
  final n = _normalizar(texto).replaceFirst(
      RegExp(r'^(?:jarvis|jarves|jervis|gervis|garvis|charvis|jarbis|jarvez|jarvs|jarvi)\s+'),
      '');
  if (n.isEmpty) return null;
  if (RegExp(
          r'^(?:desativar|desative|desligar|desliga|sair do|parar|para|encerrar|encerra) (?:o )?(?:modo )?gestos de mao$')
      .hasMatch(n)) {
    return 'desativar';
  }
  if (RegExp(
          r'^(?:(?:ativar|ative|ligar|liga|iniciar|inicia|entrar no|abrir|abre) (?:o )?(?:modo )?gestos de mao|modo gestos de mao|gestos de mao)$')
      .hasMatch(n)) {
    return 'ativar';
  }
  if (RegExp(
          r'^(?:estado|status|como (?:esta|ta)) (?:do |dos )?(?:o )?(?:modo )?gestos de mao$')
      .hasMatch(n)) {
    return 'estado';
  }
  return null;
}

String textoEstadoGestosMao(EstadoGestosMao estado, int agoraMs,
    {int timeoutMs = tempoLimiteGestosMaoMs}) {
  final atual = expirarGestosMao(estado, agoraMs, timeoutMs: timeoutMs);
  if (!atual.ativo) {
    return atual.motivo == 'tempo'
        ? textoModoExpiradoGestosMao
        : textoModoDesativadoGestosMao;
  }
  final restante = tempoRestanteGestosMao(atual, agoraMs, timeoutMs: timeoutMs);
  final minutos = (restante / 60000).ceil() < 1 ? 1 : (restante / 60000).ceil();
  final tempo =
      minutos == 1 ? '1 minuto restante' : '$minutos minutos restantes';
  return 'Modo gestos de mão ligado, com $tempo. $textoModeloAusenteGestosMao';
}

RespostaGestosMao executarPedidoVozGestosMao(
    EstadoGestosMao estado, String pedido, int agoraMs,
    {int timeoutMs = tempoLimiteGestosMaoMs}) {
  if (pedido == 'ativar') {
    final ligado = ativarModoGestosMao(estado, agoraMs, timeoutMs: timeoutMs);
    return RespostaGestosMao(
      ok: true,
      estado: ligado,
      fala: textoModoAtivadoGestosMao,
      feedback: textoModoAtivadoGestosMao,
      registro: 'gestos de mao: modo ativado',
    );
  }
  if (pedido == 'desativar') {
    final desligado = desativarModoGestosMao(estado, 'desativado');
    return RespostaGestosMao(
      ok: true,
      estado: desligado,
      fala: textoModoDesativadoGestosMao,
      feedback: textoModoDesativadoGestosMao,
      registro: 'gestos de mao: modo desativado',
    );
  }
  if (pedido == 'estado') {
    final atual = expirarGestosMao(estado, agoraMs, timeoutMs: timeoutMs);
    final fala = textoEstadoGestosMao(atual, agoraMs, timeoutMs: timeoutMs);
    return RespostaGestosMao(
      ok: true,
      estado: atual,
      fala: fala,
      feedback: fala,
      registro: 'gestos de mao: ${atual.ativo ? 'ligado' : 'desligado'}',
    );
  }
  return RespostaGestosMao(
    ok: false,
    estado: estado,
    fala: textoPedidoDesconhecidoGestosMao,
    feedback: textoPedidoDesconhecidoGestosMao,
    registro: 'gestos de mao: pedido nao reconhecido',
  );
}

/// HUD do JARVIS — a pílula fixa por cima dos outros apps.
///
/// Dart puro (sem Flutter, sem Android): aqui ficam **quais** são os 13 botões,
/// o que cada um faz, o texto que a pílula mostra e as opções de personalização
/// (posição, tamanho, opacidade, relógio, animações e botões visíveis). A
/// janela em si é do `android/JarvisHud.kt`, e quem executa as ações que
/// dependem do app é `services/hud_service.dart`.
///
/// A lista é fechada de propósito: o HUD não é um menu para descobrir comandos,
/// é o punhado de coisas que a pessoa faz sem abrir o app. Os mesmos nomes e a
/// mesma ordem estão no Kotlin — o teste `hud_paridade_test.dart` falha se as
/// duas listas divergirem.
library;

/// Uma ação da pílula.
class AcaoDoHud {
  const AcaoDoHud(this.chave, this.rotulo, this.dica, {this.noAparelho = false});

  /// Identificador estável: vai no canal e no Kotlin, nunca traduzir.
  final String chave;

  /// Texto do botão.
  final String rotulo;

  /// O que ele faz, em uma frase (para a dica e o resumo falado).
  final String dica;

  /// Verdadeiro quando o próprio Android resolve, sem passar pelo Flutter.
  ///
  /// Volume, toque, início, voltar e fechar não podem depender de um motor
  /// Flutter respondendo para funcionar.
  final bool noAparelho;
}

/// As 13 ações, na ordem em que aparecem no HUD.
const acoesDoHud = <AcaoDoHud>[
  AcaoDoHud('falar', 'Falar', 'abrir o JARVIS para falar', noAparelho: true),
  AcaoDoHud('pararFala', 'Calar', 'parar a fala agora'),
  AcaoDoHud('lerTela', 'Tela', 'ler a tela e dizer o que tem'),
  AcaoDoHud('musica', 'Música', 'pausar ou retomar a música'),
  AcaoDoHud('proxima', 'Próxima', 'pular para a próxima música'),
  AcaoDoHud('anterior', 'Anterior', 'voltar para a música anterior'),
  AcaoDoHud('lanterna', 'Lanterna', 'ligar ou desligar a lanterna'),
  AcaoDoHud('mudo', 'Mudo', 'silenciar o toque do aparelho', noAparelho: true),
  AcaoDoHud('volumeMais', 'Volume +', 'aumentar o volume', noAparelho: true),
  AcaoDoHud('volumeMenos', 'Volume −', 'abaixar o volume', noAparelho: true),
  AcaoDoHud('inicio', 'Início', 'ir para a tela inicial', noAparelho: true),
  AcaoDoHud('voltar', 'Voltar', 'voltar uma tela', noAparelho: true),
  AcaoDoHud('fechar', 'Fechar', 'fechar a pílula', noAparelho: true),
];

/// A ação com essa chave, ou `null`.
AcaoDoHud? acaoDoHud(String chave) {
  final limpo = chave.trim();
  for (final acao in acoesDoHud) {
    if (acao.chave == limpo) return acao;
  }
  return null;
}

/// Onde a pílula fica na tela.
enum PosicaoHud { topoEsquerda, topoCentro, topoDireita, baseEsquerda, baseDireita }

extension PosicaoHudDados on PosicaoHud {
  String get rotulo => switch (this) {
        PosicaoHud.topoEsquerda => 'Topo esquerda',
        PosicaoHud.topoCentro => 'Topo centro',
        PosicaoHud.topoDireita => 'Topo direita',
        PosicaoHud.baseEsquerda => 'Base esquerda',
        PosicaoHud.baseDireita => 'Base direita',
      };
}

PosicaoHud posicaoHudDe(String? nome) {
  for (final posicao in PosicaoHud.values) {
    if (posicao.name == nome) return posicao;
  }
  return PosicaoHud.topoEsquerda;
}

/// Personalização do HUD — os mesmos campos que o Kotlin lê das preferências.
class ConfigHud {
  const ConfigHud({
    this.posicao = PosicaoHud.topoEsquerda,
    this.escala = escalaPadrao,
    this.opacidade = opacidadePadrao,
    this.mostrarHora = true,
    this.animacoes = true,
    this.botoes = const <String>{},
  });

  static const double escalaPadrao = 1.0;
  static const double escalaMin = 0.8;
  static const double escalaMax = 1.5;
  static const double opacidadePadrao = 1.0;
  static const double opacidadeMin = 0.35;
  static const double opacidadeMax = 1.0;

  final PosicaoHud posicao;

  /// Multiplicador do tamanho da pílula (0,8 a 1,5).
  final double escala;

  /// Opacidade da pílula (0,35 a 1,0).
  final double opacidade;

  /// Mostrar o relógio na pílula.
  final bool mostrarHora;

  /// Animações de abrir/fechar o painel e do pulso quando há música.
  final bool animacoes;

  /// Chaves ligadas; vazio significa "todas". Chave desconhecida é descartada.
  final Set<String> botoes;

  /// Chaves realmente visíveis, na mesma ordem de [acoesDoHud].
  List<String> get botoesEfetivos {
    final validos = <String>[];
    for (final acao in acoesDoHud) {
      if (botoes.contains(acao.chave)) validos.add(acao.chave);
    }
    // Sem nenhum botão válido, vale a lista inteira: o HUD não pode abrir vazio.
    if (validos.isEmpty) return [for (final acao in acoesDoHud) acao.chave];
    return validos;
  }

  ConfigHud copyWith({
    PosicaoHud? posicao,
    double? escala,
    double? opacidade,
    bool? mostrarHora,
    bool? animacoes,
    Set<String>? botoes,
  }) =>
      ConfigHud(
        posicao: posicao ?? this.posicao,
        escala: escala ?? this.escala,
        opacidade: opacidade ?? this.opacidade,
        mostrarHora: mostrarHora ?? this.mostrarHora,
        animacoes: animacoes ?? this.animacoes,
        botoes: botoes ?? this.botoes,
      );

  /// Corta valores fora da faixa e descarta botão desconhecido.
  ConfigHud normalizada() {
    final limpos = <String>{
      for (final acao in acoesDoHud)
        if (botoes.contains(acao.chave)) acao.chave,
    };
    double limitar(double valor, double minimo, double maximo) {
      if (!valor.isFinite) return minimo;
      if (valor < minimo) return minimo;
      if (valor > maximo) return maximo;
      return valor;
    }

    return ConfigHud(
      posicao: posicao,
      escala: limitar(escala, escalaMin, escalaMax),
      opacidade: limitar(opacidade, opacidadeMin, opacidadeMax),
      mostrarHora: mostrarHora,
      animacoes: animacoes,
      botoes: limpos,
    );
  }

  Map<String, Object> paraMapa() => {
        'posicao': posicao.name,
        'escala': normalizada().escala,
        'opacidade': normalizada().opacidade,
        'mostrarHora': mostrarHora,
        'animacoes': animacoes,
        'botoes': normalizada().botoesEfetivos,
      };

  static ConfigHud deMapa(Object? dados) {
    if (dados is! Map) return const ConfigHud();
    final botoes = <String>{};
    final bruto = dados['botoes'];
    if (bruto is List) {
      for (final item in bruto) {
        final chave = item.toString().trim();
        if (acaoDoHud(chave) != null) botoes.add(chave);
      }
    } else if (bruto is String) {
      for (final chave in bruto.split(',')) {
        final limpo = chave.trim();
        if (acaoDoHud(limpo) != null) botoes.add(limpo);
      }
    }
    double numero(Object? valor, double padrao) =>
        valor is num ? valor.toDouble() : padrao;
    return ConfigHud(
      posicao: posicaoHudDe(dados['posicao']?.toString()),
      escala: numero(dados['escala'], escalaPadrao),
      opacidade: numero(dados['opacidade'], opacidadePadrao),
      mostrarHora: dados['mostrarHora'] != false,
      animacoes: dados['animacoes'] != false,
      botoes: botoes,
    ).normalizada();
  }
}

/// O que a pílula está mostrando agora.
class EstadoDoHud {
  const EstadoDoHud({
    this.ativo = false,
    this.permissao = false,
    this.hora = '',
    this.mudo = false,
    this.faixa = '',
    this.tocando = false,
    this.motivo = '',
    this.voz = '',
  });

  final bool ativo;

  /// “Exibir sobre outros apps” autorizado.
  final bool permissao;

  /// Relógio do aparelho, `HH:mm`.
  final String hora;

  /// Toque silenciado ou vibrando.
  final bool mudo;

  /// Título da música em reprodução; vazio quando não há sessão.
  final String faixa;

  final bool tocando;

  /// `sem_permissao`, `falhou` ou vazio.
  final String motivo;

  /// Estado falado do JARVIS: `ouvindo`, `falando`, `pensando` ou vazio.
  final String voz;

  static EstadoDoHud deMapa(Object? dados) {
    if (dados is! Map) return const EstadoDoHud(motivo: 'sem_resposta');
    return EstadoDoHud(
      ativo: dados['ativo'] == true,
      permissao: dados['permissao'] == true,
      hora: (dados['hora'] ?? '').toString(),
      mudo: dados['mudo'] == true,
      faixa: (dados['faixa'] ?? '').toString().trim(),
      tocando: dados['tocando'] == true,
      motivo: (dados['motivo'] ?? '').toString(),
      voz: (dados['voz'] ?? '').toString(),
    );
  }
}

/// A linha da pílula: hora, silêncio e música, sem inventar nada.
///
/// Música pausada aparece mesmo assim, com o sinal de pausa antes do título —
/// esconder o que está carregado faria a pílula parecer errada. Com [config],
/// a hora só entra se estiver ligada.
String hudEmLinha(EstadoDoHud estado, {ConfigHud? config}) {
  final mostrarHora = config?.mostrarHora ?? true;
  final partes = <String>[];
  if (mostrarHora && estado.hora.trim().isNotEmpty) {
    partes.add(estado.hora.trim());
  }
  if (estado.mudo) partes.add('mudo');
  switch (estado.voz) {
    case 'ouvindo':
      partes.add('ouvindo');
    case 'falando':
      partes.add('falando');
    case 'pensando':
      partes.add('pensando');
  }
  final faixa = estado.faixa.trim();
  if (faixa.isNotEmpty) {
    partes.add(estado.tocando ? faixa : '⏸ $faixa');
  } else if (partes.isEmpty || partes.length == 1) {
    partes.add('sem música');
  }
  return partes.join(' · ');
}

/// O rótulo do botão de música muda com o que está tocando.
String rotuloDaMusica({required bool tocando}) => tocando ? 'Pausar' : 'Tocar';

/// Confere o contrato sozinho: lista vazia significa que está tudo no lugar.
List<String> problemasDoHud() {
  final problemas = <String>[];
  if (acoesDoHud.length != 13) {
    problemas.add('o HUD precisa ter exatamente 13 ações, tem ${acoesDoHud.length}');
  }
  final chaves = <String>{};
  for (final acao in acoesDoHud) {
    if (!RegExp(r'^[a-zA-Z]+$').hasMatch(acao.chave)) {
      problemas.add('a chave "${acao.chave}" precisa ser só letras');
    }
    if (!chaves.add(acao.chave)) {
      problemas.add('a chave "${acao.chave}" está repetida');
    }
    if (acao.rotulo.trim().isEmpty || acao.dica.trim().isEmpty) {
      problemas.add('a ação "${acao.chave}" está sem rótulo ou sem dica');
    }
  }
  if (acoesDoHud.where((a) => a.noAparelho).length < 5) {
    problemas.add('volume, toque, início, voltar e fechar precisam ser do aparelho');
  }
  if (acaoDoHud('inicio') == null || acaoDoHud('fechar') == null) {
    problemas.add('o HUD precisa de início e de fechar');
  }
  if (acaoDoHud('lanterna') == null) {
    problemas.add('o HUD precisa da ação de lanterna');
  }
  final vazio = hudEmLinha(const EstadoDoHud());
  if (!vazio.contains('sem música')) {
    problemas.add('a pílula vazia precisa dizer que não há música');
  }
  if (!hudEmLinha(const EstadoDoHud(mudo: true, hora: '14:32'))
      .contains('14:32 · mudo')) {
    problemas.add('a pílula precisa juntar hora e silêncio');
  }
  final semHora = hudEmLinha(const EstadoDoHud(hora: '14:32'),
      config: const ConfigHud(mostrarHora: false));
  if (semHora.contains('14:32')) {
    problemas.add('a opção de esconder a hora não vale na linha');
  }
  final config = const ConfigHud(
    posicao: PosicaoHud.baseDireita,
    escala: 9,
    opacidade: 0,
    botoes: {'falar', 'naoExiste'},
  ).normalizada();
  if (config.escala != ConfigHud.escalaMax ||
      config.opacidade != ConfigHud.opacidadeMin) {
    problemas.add('a configuração do HUD não corta valores fora da faixa');
  }
  if (config.botoesEfetivos.join(',') != 'falar') {
    problemas.add('a configuração do HUD não descarta botão desconhecido');
  }
  final redondo = ConfigHud.deMapa(const ConfigHud(
    posicao: PosicaoHud.topoCentro,
    escala: 1.2,
    opacidade: .7,
    mostrarHora: false,
    animacoes: false,
    botoes: {'musica', 'lanterna'},
  ).paraMapa());
  if (redondo.posicao != PosicaoHud.topoCentro ||
      redondo.escala != 1.2 ||
      redondo.mostrarHora ||
      redondo.animacoes ||
      redondo.botoesEfetivos.join(',') != 'musica,lanterna') {
    problemas.add('a configuração do HUD não sobrevive à ida e volta');
  }
  return problemas;
}

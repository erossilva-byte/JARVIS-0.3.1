/// Ilha dinâmica do JARVIS — a pílula do topo da tela, por cima dos apps.
///
/// Dart puro (sem Flutter, sem Android): aqui ficam as opções de
/// personalização (posição, tamanho, borda azul, opacidade, conteúdo, ritmo do
/// recolhimento) e o estado que a ilha mostra (hora, música, voz e a última
/// notificação). A janela em si é do `android/JarvisIlha.kt`; quem conversa
/// com ela é `services/ilha_service.dart`.
library;

/// Onde a ilha fica na tela: topo, base ou laterais.
enum PosicaoIlha {
  topoCentro,
  topoEsquerda,
  topoDireita,
  baseCentro,
  baseEsquerda,
  baseDireita,
  lateralEsquerda,
  lateralDireita,
}

extension PosicaoIlhaDados on PosicaoIlha {
  String get rotulo => switch (this) {
        PosicaoIlha.topoCentro => 'Topo centro',
        PosicaoIlha.topoEsquerda => 'Topo esquerda',
        PosicaoIlha.topoDireita => 'Topo direita',
        PosicaoIlha.baseCentro => 'Base centro',
        PosicaoIlha.baseEsquerda => 'Base esquerda',
        PosicaoIlha.baseDireita => 'Base direita',
        PosicaoIlha.lateralEsquerda => 'Lateral esquerda',
        PosicaoIlha.lateralDireita => 'Lateral direita',
      };
}

/// Ações rápidas padrão da ilha, na ordem em que aparecem.
const acoesPadraoIlha = <String>['lanterna', 'musica', 'microfone', 'jarvis'];

String rotuloAcaoIlha(String acao) => switch (acao) {
      'lanterna' => 'Lanterna',
      'musica' => 'Música (Spotify)',
      'microfone' => 'Microfone (mudo / desmute)',
      'jarvis' => 'Abrir JARVIS',
      _ => acao,
    };

/// Quais ações rápidas aparecem na página de ações da ilha.
List<String> acoesDaIlha(ConfigIlha config) {
  if (!config.mostrarAcoes) return const <String>[];
  return [
    if (config.acaoLanterna) 'lanterna',
    if (config.acaoMusica) 'musica',
    if (config.acaoMicrofone) 'microfone',
    if (config.acaoJarvis) 'jarvis',
  ];
}

PosicaoIlha posicaoIlhaDe(String? nome) {
  for (final posicao in PosicaoIlha.values) {
    if (posicao.name == nome) return posicao;
  }
  return PosicaoIlha.topoCentro;
}

/// Personalização da ilha — os mesmos campos que o Kotlin lê do canal.
class ConfigIlha {
  const ConfigIlha({
    this.posicao = PosicaoIlha.topoCentro,
    this.largura = larguraPadrao,
    this.altura = alturaPadrao,
    this.alturaExpandida = alturaExpandidaPadrao,
    this.raio = raioPadrao,
    this.opacidade = opacidadePadrao,
    this.bordaEspessura = bordaEspessuraPadrao,
    this.brilhoBorda = brilhoBordaPadrao,
    this.mostrarHora = true,
    this.mostrarMidia = true,
    this.mostrarNotificacoes = true,
    this.mostrarVoz = true,
    this.animacoes = true,
    this.pulsarComMusica = true,
    this.expandirAoTocar = true,
    this.autoRecolher = autoRecolherPadrao,
    this.seguirPersona = true,
    this.movel = true,
    this.mostrarAcoes = true,
    this.acaoLanterna = true,
    this.acaoMusica = true,
    this.acaoMicrofone = true,
    this.acaoJarvis = true,
  });

  static const double larguraPadrao = 220;
  static const double larguraMin = 160;
  static const double larguraMax = 360;
  static const double alturaPadrao = 40;
  static const double alturaMin = 32;
  static const double alturaMax = 64;
  static const double alturaExpandidaPadrao = 150;
  static const double alturaExpandidaMin = 110;
  static const double alturaExpandidaMax = 240;
  static const double raioPadrao = 20;
  static const double raioMin = 0;
  static const double raioMax = 32;
  static const double opacidadePadrao = 0.92;
  static const double opacidadeMin = 0.35;
  static const double opacidadeMax = 1.0;
  static const double bordaEspessuraPadrao = 1.6;
  static const double bordaEspessuraMin = 0;
  static const double bordaEspessuraMax = 5;
  static const double brilhoBordaPadrao = 0.8;
  static const double brilhoBordaMin = 0;
  static const double brilhoBordaMax = 1.0;
  static const double autoRecolherPadrao = 6;
  static const double autoRecolherMin = 2;
  static const double autoRecolherMax = 20;

  final PosicaoIlha posicao;

  /// Largura da ilha em dp (160 a 360).
  final double largura;

  /// Altura recolhida em dp (32 a 64).
  final double altura;

  /// Altura aberta em dp (110 a 240), com música, notificação ou terminal.
  final double alturaExpandida;

  /// Raio dos cantos em dp (0 a 32).
  final double raio;

  /// Opacidade do fundo (0,35 a 1,0).
  final double opacidade;

  /// Espessura da borda azul em dp (0 a 5).
  final double bordaEspessura;

  /// Intensidade do brilho da borda (0 a 1).
  final double brilhoBorda;

  /// Mostrar o relógio na página própria e na forma recolhida sem música.
  final bool mostrarHora;

  /// Mostrar a música que está tocando, com controles de tocar, pausar e pular.
  final bool mostrarMidia;

  /// Mostrar a última notificação recebida.
  final bool mostrarNotificacoes;

  /// Mostrar o estado da voz do JARVIS (ouvindo, pensando, falando).
  final bool mostrarVoz;

  /// Animações de abrir, fechar, pulsar e o brilho da borda.
  final bool animacoes;

  /// Pulsar de leve enquanto há música tocando.
  final bool pulsarComMusica;

  /// Um toque abre a ilha; desligado, só notificação e voz abrem sozinhas.
  final bool expandirAoTocar;

  /// Segundos até a ilha se recolher sozinha depois de aberta (2 a 20).
  final double autoRecolher;

  /// `true`: azul no JARVIS e vermelho no ULTRON, como o resto do app.
  /// `false`: azul fixo, mesmo com o ULTRON ativo.
  final bool seguirPersona;

  /// `true`: dá para arrastar a ilha para qualquer lugar da tela.
  /// `false`: ela fica presa na posição escolhida.
  final bool movel;

  /// Mostra a página de ações rápidas (lanterna, música e JARVIS).
  final bool mostrarAcoes;

  /// Ação rápida: liga e desliga a lanterna.
  final bool acaoLanterna;

  /// Ação rápida: abre o Spotify e manda tocar a música.
  final bool acaoMusica;

  /// Ação rápida: liga e desliga o mudo do microfone. Com o mudo ligado o
  /// JARVIS só volta a ouvir quando a pessoa desmutar.
  final bool acaoMicrofone;

  /// Ação rápida: abre o app do JARVIS.
  final bool acaoJarvis;

  ConfigIlha copyWith({
    PosicaoIlha? posicao,
    double? largura,
    double? altura,
    double? alturaExpandida,
    double? raio,
    double? opacidade,
    double? bordaEspessura,
    double? brilhoBorda,
    bool? mostrarHora,
    bool? mostrarMidia,
    bool? mostrarNotificacoes,
    bool? mostrarVoz,
    bool? animacoes,
    bool? pulsarComMusica,
    bool? expandirAoTocar,
    double? autoRecolher,
    bool? seguirPersona,
    bool? movel,
    bool? mostrarAcoes,
    bool? acaoLanterna,
    bool? acaoMusica,
    bool? acaoMicrofone,
    bool? acaoJarvis,
  }) =>
      ConfigIlha(
        posicao: posicao ?? this.posicao,
        largura: largura ?? this.largura,
        altura: altura ?? this.altura,
        alturaExpandida: alturaExpandida ?? this.alturaExpandida,
        raio: raio ?? this.raio,
        opacidade: opacidade ?? this.opacidade,
        bordaEspessura: bordaEspessura ?? this.bordaEspessura,
        brilhoBorda: brilhoBorda ?? this.brilhoBorda,
        mostrarHora: mostrarHora ?? this.mostrarHora,
        mostrarMidia: mostrarMidia ?? this.mostrarMidia,
        mostrarNotificacoes: mostrarNotificacoes ?? this.mostrarNotificacoes,
        mostrarVoz: mostrarVoz ?? this.mostrarVoz,
        animacoes: animacoes ?? this.animacoes,
        pulsarComMusica: pulsarComMusica ?? this.pulsarComMusica,
        expandirAoTocar: expandirAoTocar ?? this.expandirAoTocar,
        autoRecolher: autoRecolher ?? this.autoRecolher,
        seguirPersona: seguirPersona ?? this.seguirPersona,
        movel: movel ?? this.movel,
        mostrarAcoes: mostrarAcoes ?? this.mostrarAcoes,
        acaoLanterna: acaoLanterna ?? this.acaoLanterna,
        acaoMusica: acaoMusica ?? this.acaoMusica,
        acaoMicrofone: acaoMicrofone ?? this.acaoMicrofone,
        acaoJarvis: acaoJarvis ?? this.acaoJarvis,
      );

  /// Corta valores fora da faixa e mantém a altura aberta maior que a recolhida.
  ConfigIlha normalizada() {
    double limitar(double valor, double minimo, double maximo) {
      if (!valor.isFinite) return minimo;
      if (valor < minimo) return minimo;
      if (valor > maximo) return maximo;
      return valor;
    }

    final alturaLimpa = limitar(altura, alturaMin, alturaMax);
    final abertaLimpa = limitar(alturaExpandida, alturaExpandidaMin,
            alturaExpandidaMax) <
        alturaLimpa + 40
        ? limitar(alturaLimpa + 40, alturaExpandidaMin, alturaExpandidaMax)
        : limitar(alturaExpandida, alturaExpandidaMin, alturaExpandidaMax);
    return ConfigIlha(
      posicao: posicao,
      largura: limitar(largura, larguraMin, larguraMax),
      altura: alturaLimpa,
      alturaExpandida: abertaLimpa,
      raio: limitar(raio, raioMin, raioMax),
      opacidade: limitar(opacidade, opacidadeMin, opacidadeMax),
      bordaEspessura:
          limitar(bordaEspessura, bordaEspessuraMin, bordaEspessuraMax),
      brilhoBorda: limitar(brilhoBorda, brilhoBordaMin, brilhoBordaMax),
      mostrarHora: mostrarHora,
      mostrarMidia: mostrarMidia,
      mostrarNotificacoes: mostrarNotificacoes,
      mostrarVoz: mostrarVoz,
      animacoes: animacoes,
      pulsarComMusica: pulsarComMusica,
      expandirAoTocar: expandirAoTocar,
      autoRecolher: limitar(autoRecolher, autoRecolherMin, autoRecolherMax),
      seguirPersona: seguirPersona,
      movel: movel,
      mostrarAcoes: mostrarAcoes,
      acaoLanterna: acaoLanterna,
      acaoMusica: acaoMusica,
      acaoMicrofone: acaoMicrofone,
      acaoJarvis: acaoJarvis,
    );
  }

  Map<String, Object> paraMapa() {
    final limpa = normalizada();
    return {
      'posicao': limpa.posicao.name,
      'largura': limpa.largura,
      'altura': limpa.altura,
      'alturaExpandida': limpa.alturaExpandida,
      'raio': limpa.raio,
      'opacidade': limpa.opacidade,
      'bordaEspessura': limpa.bordaEspessura,
      'brilhoBorda': limpa.brilhoBorda,
      'mostrarHora': limpa.mostrarHora,
      'mostrarMidia': limpa.mostrarMidia,
      'mostrarNotificacoes': limpa.mostrarNotificacoes,
      'mostrarVoz': limpa.mostrarVoz,
      'animacoes': limpa.animacoes,
      'pulsarComMusica': limpa.pulsarComMusica,
      'expandirAoTocar': limpa.expandirAoTocar,
      'autoRecolher': limpa.autoRecolher,
      'seguirPersona': limpa.seguirPersona,
      'movel': limpa.movel,
      'mostrarAcoes': limpa.mostrarAcoes,
      'acaoLanterna': limpa.acaoLanterna,
      'acaoMusica': limpa.acaoMusica,
      'acaoMicrofone': limpa.acaoMicrofone,
      'acaoJarvis': limpa.acaoJarvis,
    };
  }

  static ConfigIlha deMapa(Object? dados) {
    if (dados is! Map) return const ConfigIlha();
    double numero(String chave, double padrao) {
      final valor = dados[chave];
      return valor is num ? valor.toDouble() : padrao;
    }

    bool ligado(String chave, bool padrao) {
      final valor = dados[chave];
      return valor is bool ? valor : padrao;
    }

    return ConfigIlha(
      posicao: posicaoIlhaDe(dados['posicao']?.toString()),
      largura: numero('largura', larguraPadrao),
      altura: numero('altura', alturaPadrao),
      alturaExpandida: numero('alturaExpandida', alturaExpandidaPadrao),
      raio: numero('raio', raioPadrao),
      opacidade: numero('opacidade', opacidadePadrao),
      bordaEspessura: numero('bordaEspessura', bordaEspessuraPadrao),
      brilhoBorda: numero('brilhoBorda', brilhoBordaPadrao),
      mostrarHora: ligado('mostrarHora', true),
      mostrarMidia: ligado('mostrarMidia', true),
      mostrarNotificacoes: ligado('mostrarNotificacoes', true),
      mostrarVoz: ligado('mostrarVoz', true),
      animacoes: ligado('animacoes', true),
      pulsarComMusica: ligado('pulsarComMusica', true),
      expandirAoTocar: ligado('expandirAoTocar', true),
      autoRecolher: numero('autoRecolher', autoRecolherPadrao),
      seguirPersona: ligado('seguirPersona', true),
      movel: ligado('movel', true),
      mostrarAcoes: ligado('mostrarAcoes', true),
      acaoLanterna: ligado('acaoLanterna', true),
      acaoMusica: ligado('acaoMusica', true),
      acaoMicrofone: ligado('acaoMicrofone', true),
      acaoJarvis: ligado('acaoJarvis', true),
    ).normalizada();
  }
}

/// Páginas que a ilha aberta pode mostrar, na ordem do gesto de deslizar.
List<String> paginasDaIlha(ConfigIlha config) {
  final paginas = <String>[];
  if (acoesDaIlha(config).isNotEmpty) paginas.add('acoes');
  if (config.mostrarMidia) paginas.add('midia');
  if (config.mostrarNotificacoes) paginas.add('notificacao');
  if (config.mostrarHora) paginas.add('relogio');
  // Sem nenhum conteúdo ligado a ilha continua útil: mostra o relógio.
  if (paginas.isEmpty) paginas.add('relogio');
  return paginas;
}

/// O que a ilha está mostrando agora.
class EstadoDaIlha {
  const EstadoDaIlha({
    this.ativo = false,
    this.permissao = false,
    this.hora = '',
    this.faixa = '',
    this.artista = '',
    this.tocando = false,
    this.voz = '',
    this.notificacaoApp = '',
    this.notificacaoTitulo = '',
    this.notificacaoTexto = '',
    this.glitch = 0,
    this.reparando = false,
    this.lanterna = false,
    this.mudo = false,
    this.motivo = '',
  });

  final bool ativo;

  /// “Exibir sobre outros apps” autorizado.
  final bool permissao;

  /// Relógio do aparelho, `HH:mm`.
  final String hora;

  /// Título da música em reprodução; vazio quando não há sessão.
  final String faixa;
  final String artista;
  final bool tocando;

  /// Estado falado do JARVIS: `ouvindo`, `falando`, `pensando` ou vazio.
  final String voz;

  /// Última notificação recebida (app, título e texto).
  final String notificacaoApp;
  final String notificacaoTitulo;
  final String notificacaoTexto;

  /// 0 normal, 1 e 2 glitches do ULTRON, 3 invasão dominando.
  final int glitch;

  /// Terminal de reparo aberto na ilha.
  final bool reparando;

  /// A lanterna está acesa pela ação rápida da ilha.
  final bool lanterna;

  /// O microfone está mudo; o JARVIS não escuta até a pessoa desmutar.
  final bool mudo;

  /// `sem_permissao`, `falhou`, `sem_contexto` ou vazio.
  final String motivo;

  static EstadoDaIlha deMapa(Object? dados) {
    if (dados is! Map) return const EstadoDaIlha(motivo: 'sem_resposta');
    int inteiro(String chave) {
      final valor = dados[chave];
      return valor is num ? valor.toInt() : 0;
    }

    return EstadoDaIlha(
      ativo: dados['ativo'] == true,
      permissao: dados['permissao'] == true,
      hora: (dados['hora'] ?? '').toString(),
      faixa: (dados['faixa'] ?? '').toString().trim(),
      artista: (dados['artista'] ?? '').toString().trim(),
      tocando: dados['tocando'] == true,
      voz: (dados['voz'] ?? '').toString(),
      notificacaoApp: (dados['notificacaoApp'] ?? '').toString().trim(),
      notificacaoTitulo: (dados['notificacaoTitulo'] ?? '').toString(),
      notificacaoTexto: (dados['notificacaoTexto'] ?? '').toString(),
      glitch: inteiro('glitch').clamp(0, 3).toInt(),
      reparando: dados['reparando'] == true,
      lanterna: dados['lanterna'] == true,
      mudo: dados['mudo'] == true,
      motivo: (dados['motivo'] ?? '').toString(),
    );
  }
}

/// Confere o contrato sozinho: lista vazia significa que está tudo no lugar.
List<String> problemasDaIlha() {
  final problemas = <String>[];
  final padrao = const ConfigIlha().normalizada();
  for (final pagina in ['midia', 'notificacao', 'relogio']) {
    if (!paginasDaIlha(padrao).contains(pagina)) {
      problemas.add('a ilha padrão precisa da página $pagina');
    }
  }
  final semConteudo = const ConfigIlha(
    mostrarHora: false,
    mostrarMidia: false,
    mostrarNotificacoes: false,
    mostrarAcoes: false,
  );
  if (paginasDaIlha(semConteudo).join(',') != 'relogio') {
    problemas.add('a ilha sem conteúdo precisa cair no relógio');
  }
  if (paginasDaIlha(padrao).first != 'acoes') {
    problemas.add('a ilha padrão precisa abrir nas ações rápidas');
  }
  if (acoesDaIlha(padrao).join(',') != 'lanterna,musica,microfone,jarvis') {
    problemas.add('as ações rápidas padrão mudaram');
  }
  if (acoesDaIlha(const ConfigIlha(movel: false)).isEmpty) {
    problemas.add('a opção de ilha fixa não pode apagar as ações');
  }
  if (acoesDaIlha(const ConfigIlha(mostrarAcoes: false)).isNotEmpty) {
    problemas.add('desligar as ações precisa esconder a página');
  }
  for (final posicao in PosicaoIlha.values) {
    final teste = ConfigIlha.deMapa(
        const ConfigIlha(posicao: PosicaoIlha.lateralDireita).copyWith(
      posicao: posicao,
    ).paraMapa());
    if (teste.posicao != posicao) {
      problemas.add('a posição ${posicao.name} não sobrevive à ida e volta');
    }
  }
  for (final posicao in ['baseCentro', 'baseDireita', 'lateralEsquerda']) {
    if (posicaoIlhaDe(posicao).name != posicao) {
      problemas.add('a posição $posicao não é reconhecida');
    }
  }
  final fora = const ConfigIlha(
    largura: 9999,
    altura: 1,
    alturaExpandida: 10,
    raio: -5,
    opacidade: 9,
    bordaEspessura: 99,
    brilhoBorda: 9,
    autoRecolher: 0,
  ).normalizada();
  if (fora.largura != ConfigIlha.larguraMax ||
      fora.altura != ConfigIlha.alturaMin ||
      fora.alturaExpandida != ConfigIlha.alturaExpandidaMin ||
      fora.raio != ConfigIlha.raioMin ||
      fora.opacidade != ConfigIlha.opacidadeMax ||
      fora.bordaEspessura != ConfigIlha.bordaEspessuraMax ||
      fora.brilhoBorda != ConfigIlha.brilhoBordaMax ||
      fora.autoRecolher != ConfigIlha.autoRecolherMin) {
    problemas.add('a configuração da ilha não corta valores fora da faixa');
  }
  if (fora.alturaExpandida <= fora.altura) {
    problemas.add('a ilha aberta precisa ser maior que a recolhida');
  }
  final redonda = ConfigIlha.deMapa(const ConfigIlha(
    posicao: PosicaoIlha.topoDireita,
    largura: 300,
    altura: 48,
    alturaExpandida: 190,
    raio: 12,
    opacidade: 0.7,
    bordaEspessura: 2.5,
    brilhoBorda: 0.4,
    mostrarMidia: false,
    mostrarNotificacoes: false,
    animacoes: false,
    pulsarComMusica: false,
    expandirAoTocar: false,
    autoRecolher: 9,
    seguirPersona: false,
    movel: false,
    mostrarAcoes: false,
    acaoLanterna: false,
    acaoMusica: false,
    acaoMicrofone: false,
    acaoJarvis: false,
  ).paraMapa());
  if (redonda.posicao != PosicaoIlha.topoDireita ||
      redonda.largura != 300 ||
      redonda.altura != 48 ||
      redonda.alturaExpandida != 190 ||
      redonda.raio != 12 ||
      redonda.opacidade != 0.7 ||
      redonda.bordaEspessura != 2.5 ||
      redonda.brilhoBorda != 0.4 ||
      redonda.mostrarMidia ||
      redonda.mostrarNotificacoes ||
      redonda.animacoes ||
      redonda.pulsarComMusica ||
      redonda.expandirAoTocar ||
      redonda.autoRecolher != 9 ||
      redonda.seguirPersona ||
      redonda.movel ||
      redonda.mostrarAcoes ||
      redonda.acaoLanterna ||
      redonda.acaoMusica ||
      redonda.acaoMicrofone ||
      redonda.acaoJarvis) {
    problemas.add('a configuração da ilha não sobrevive à ida e volta');
  }
  final estado = EstadoDaIlha.deMapa({
    'ativo': true,
    'permissao': true,
    'hora': '14:32',
    'faixa': 'Back in Black',
    'artista': 'AC/DC',
    'tocando': true,
    'voz': 'ouvindo',
    'notificacaoApp': 'WhatsApp',
    'notificacaoTitulo': 'Ana',
    'notificacaoTexto': 'Chego em 10 min',
    'glitch': 2,
    'reparando': true,
    'lanterna': true,
    'mudo': true,
  });
  if (!estado.ativo ||
      estado.faixa != 'Back in Black' ||
      estado.glitch != 2 ||
      !estado.reparando ||
      !estado.lanterna ||
      !estado.mudo ||
      estado.notificacaoTitulo != 'Ana') {
    problemas.add('o estado da ilha não sobrevive à ida e volta');
  }
  return problemas;
}

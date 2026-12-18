/// A ilha do topo — a pílula preta do print (Fase 4 do roteiro).
///
/// O JARVIS já tem o núcleo flutuante (a bolha 3D que anda sozinha). A ilha é
/// outra coisa: uma faixa fina no alto da tela, sempre no mesmo lugar, que
/// **mostra** o que o JARVIS está fazendo e **controla** o aparelho sem abrir o
/// app. O modelo do print é uma pílula com hora, ícone do app, onda de áudio e
/// bateria; para o JARVIS ela carrega também o estado da escuta e a cor do modo
/// (azul no JARVIS, vermelho no ULTRON).
///
/// Este arquivo é Dart puro, sem Flutter e sem Android, para poder ser testado
/// sem emulador. Quem desenha a pílula é `JarvisIlha.kt`; quem conversa com ele
/// é `services/ilha_service.dart`. A regra de **o que** aparece e **quando**
/// esconder mora aqui, num lugar só, para o teste e o aparelho não divergirem.
///
/// Honestidade embutida:
/// - bateria desconhecida é `?`, nunca `0%`;
/// - música só mostra título e progresso quando o player informou os dois;
/// - a pílula não vira atalho falso: cada botão diz o que faz no estado atual.
library;
import 'texto_vivo.dart';

/// Quem está no comando — a persona muda a cor de tudo.
enum ModoDaIlha {
  jarvis('JARVIS', 0xFF3E8FBF),

  /// Vermelho seco do ULTRON (Fase 5 troca a persona de verdade).
  ultron('ULTRON', 0xFFD92332);

  const ModoDaIlha(this.rotulo, this.cor);

  final String rotulo;

  /// Cor ARGB do modo; a pílula inteira (borda, ponto e texto) usa esta cor.
  final int cor;

  static ModoDaIlha? porNome(String? nome) {
    if (nome == null) return null;
    final limpo = nome.trim().toLowerCase();
    for (final modo in ModoDaIlha.values) {
      if (modo.name == limpo) return modo;
    }
    return null;
  }
}

/// Estado da escuta e da conversa do JARVIS.
enum EstadoDoJarvis {
  /// Palavra de ativação armada: ponto verde pulsando.
  esperando,

  /// O microfone está captando o pedido.
  ouvindo,

  /// Esperando a resposta (provedor ou raciocínio).
  pensando,

  /// Falando agora.
  falando,

  /// Escuta pausada pelo gesto ou pelo botão.
  pausado,

  /// Alguma coisa falhou: a pílula mostra o motivo em vez de fingir normalidade.
  erro;

  static EstadoDoJarvis? porNome(String? nome) {
    if (nome == null) return null;
    final limpo = nome.trim().toLowerCase();
    for (final estado in EstadoDoJarvis.values) {
      if (estado.name == limpo) return estado;
    }
    return null;
  }

  /// Cor do ponto de estado (independente do modo).
  int get cor {
    switch (this) {
      case EstadoDoJarvis.esperando:
      case EstadoDoJarvis.ouvindo:
        return 0xFF2ED47A;
      case EstadoDoJarvis.pensando:
        return 0xFF9E92FF;
      case EstadoDoJarvis.falando:
        return 0xFFFFC478;
      case EstadoDoJarvis.pausado:
        return 0xFF8A9AA5;
      case EstadoDoJarvis.erro:
        return 0xFFFF5A5F;
    }
  }

  /// Só a escuta armada e a captura pulsam; o resto fica parado.
  bool get pulsa =>
      this == EstadoDoJarvis.esperando || this == EstadoDoJarvis.ouvindo;

  /// Linha curta para o painel expandido.
  String get texto {
    switch (this) {
      case EstadoDoJarvis.esperando:
        return 'ouvindo a palavra de ativação';
      case EstadoDoJarvis.ouvindo:
        return 'ouvindo você';
      case EstadoDoJarvis.pensando:
        return 'pensando na resposta';
      case EstadoDoJarvis.falando:
        return 'falando';
      case EstadoDoJarvis.pausado:
        return 'escuta pausada';
      case EstadoDoJarvis.erro:
        return 'algo falhou';
    }
  }
}

/// Estado do áudio do aparelho e do JARVIS.
enum EstadoDeAudio {
  /// Nada tocando e ninguém falando.
  silencio,

  /// O JARVIS está falando (voz externa ou do aparelho).
  falando,

  /// O microfone está aberto para o pedido.
  ouvindo,

  /// Música ou outro player tocando no aparelho.
  tocando;

  static EstadoDeAudio? porNome(String? nome) {
    if (nome == null) return null;
    final limpo = nome.trim().toLowerCase();
    for (final estado in EstadoDeAudio.values) {
      if (estado.name == limpo) return estado;
    }
    return null;
  }

  String get texto {
    switch (this) {
      case EstadoDeAudio.silencio:
        return 'quieto';
      case EstadoDeAudio.falando:
        return 'falando';
      case EstadoDeAudio.ouvindo:
        return 'ouvindo';
      case EstadoDeAudio.tocando:
        return 'tocando música';
    }
  }
}

/// Faixa tocando, quando o player informou título e tempo.
class FaixaNaIlha {
  const FaixaNaIlha({
    required this.titulo,
    this.artista = '',
    this.posicao = Duration.zero,
    this.duracao = Duration.zero,
  });

  final String titulo;
  final String artista;
  final Duration posicao;
  final Duration duracao;

  bool get valida => titulo.trim().isNotEmpty;

  /// Fração da barra de progresso, sempre entre 0 e 1.
  ///
  /// Sem duração informada a barra fica em 0 em vez de inventar um andamento.
  double get fracao {
    if (duracao.inMilliseconds <= 0) return 0;
    final valor = posicao.inMilliseconds / duracao.inMilliseconds;
    if (valor.isNaN) return 0;
    return valor.clamp(0.0, 1.0).toDouble();
  }

  /// Linha do painel: `3:12 / 4:05`, ou vazio quando não há duração.
  String get tempo {
    if (duracao.inMilliseconds <= 0) return formatarDuracao(posicao);
    return '${formatarDuracao(posicao)} / ${formatarDuracao(duracao)}';
  }

  /// Título com o artista, do jeito que cabe na pílula.
  String get descricao {
    final nome = titulo.trim();
    final quem = artista.trim();
    if (quem.isEmpty) return nome;
    return '$nome — $quem';
  }

  static FaixaNaIlha? deMapa(Object? dados) {
    if (dados is! Map) return null;
    final titulo = '${dados['titulo'] ?? ''}'.trim();
    if (titulo.isEmpty) return null;
    final posicao = dados['posicaoMs'];
    final duracao = dados['duracaoMs'];
    return FaixaNaIlha(
      titulo: titulo,
      artista: '${dados['artista'] ?? ''}',
      posicao: posicao is num
          ? Duration(milliseconds: posicao.toInt().clamp(0, 86400000))
          : Duration.zero,
      duracao: duracao is num
          ? Duration(milliseconds: duracao.toInt().clamp(0, 86400000))
          : Duration.zero,
    );
  }

  Map<String, Object?> paraMapa() => {
        'titulo': titulo,
        'artista': artista,
        'posicaoMs': posicao.inMilliseconds,
        'duracaoMs': duracao.inMilliseconds,
      };
}

/// Tudo o que a pílula mostra num instante.
class RetratoDaIlha {
  const RetratoDaIlha({
    required this.momento,
    this.modo = ModoDaIlha.jarvis,
    this.jarvis = EstadoDoJarvis.esperando,
    this.audio = EstadoDeAudio.silencio,
    this.faixa,
    this.bateria,
    this.carregando = false,
    this.telaBloqueada = false,
    this.modoDiscreto = false,
    this.appEmFoco = '',
    this.microfoneEmUso = false,
    this.cameraEmUso = false,
    this.lanternaAcesa = false,
    this.musicaTocando = false,
    this.mudo = false,
    this.proximoAlarme = '',
    this.ultimosComandos = const [],
    this.usoDoDia = '',
  });

  final DateTime momento;
  final ModoDaIlha modo;
  final EstadoDoJarvis jarvis;
  final EstadoDeAudio audio;
  final FaixaNaIlha? faixa;

  /// Porcentagem de 0 a 100, ou `null` quando o Android não informou.
  final int? bateria;
  final bool carregando;

  /// A tela de bloqueio está na frente: a pílula não desenha.
  final bool telaBloqueada;

  /// Modo discrição: aparece, mas em cinza.
  final bool modoDiscreto;

  /// Pacote do app em foco, quando o app sabe (a pílula usa a lista de esconder).
  final String appEmFoco;

  final bool microfoneEmUso;
  final bool cameraEmUso;

  /// Estado da lanterna, do player e do mudo — muda o rótulo dos botões.
  final bool lanternaAcesa;
  final bool musicaTocando;
  final bool mudo;

  /// Linha do próximo alarme já formatada (`alarme 07:30 (em 2 h 10 min)`);
  /// vazia quando o Android não informou (bloco 199).
  final String proximoAlarme;

  /// Linhas dos 3 últimos comandos (bloco 200); vazia sem leitura do histórico.
  final List<String> ultimosComandos;

  /// Linha do uso de tokens de IA do dia (bloco 203); vazia sem respostas hoje.
  final String usoDoDia;

  String get hora => formatarHora(momento);

  String get dataCurta => formatarDataCurta(momento);

  String get linhaDoTempo => '$hora · $dataCurta';

  /// Estado de áudio como aparece na pílula: a faixa manda quando existe.
  String get audioTexto {
    if (audio == EstadoDeAudio.tocando) {
      final atual = faixa;
      return atual != null && atual.valida ? atual.descricao : 'tocando';
    }
    return audio.texto;
  }

  /// Bateria honesta: `?` quando o Android não respondeu.
  String get bateriaTexto {
    final valor = bateria;
    if (valor == null) return '?';
    final presa = valor.clamp(0, 100);
    return carregando ? '$presa% ⚡' : '$presa%';
  }

  /// Cor da pílula, já considerando o modo discrição.
  int get cor {
    if (modoDiscreto) return 0xFF8A9AA5;
    return modo.cor;
  }

  int get corDoEstado => jarvis.cor;

  bool get pontoPulsando => jarvis.pulsa && !modoDiscreto;

  /// Indicador de privacidade: microfone ou câmera em uso por outro app.
  bool get privacidadeEmUso => microfoneEmUso || cameraEmUso;

  /// Texto do indicador de privacidade, ou vazio quando ninguém está usando.
  String get privacidadeTexto {
    if (microfoneEmUso && cameraEmUso) return 'microfone e câmera em uso';
    if (microfoneEmUso) return 'microfone em uso';
    if (cameraEmUso) return 'câmera em uso';
    return '';
  }

  VisibilidadeDaIlha get visibilidade => RegrasDaIlha.avaliar(
        telaBloqueada: telaBloqueada,
        modoDiscreto: modoDiscreto,
        appEmFoco: appEmFoco,
      );

  /// Os quatro botões, com o rótulo do toque no estado atual.
  List<BotaoDaIlha> get botoes => BotaoDaIlha.lista(
        lanternaAcesa: lanternaAcesa,
        musicaTocando: musicaTocando,
        mudo: mudo,
      );

  /// Linhas do painel expandido, na ordem em que aparecem.
  List<String> get linhasDoPainel {
    final linhas = <String>[
      linhaDoTempo,
      jarvis.texto,
      audioTexto,
      'bateria $bateriaTexto',
    ];
    final privacidade = privacidadeTexto;
    if (privacidade.isNotEmpty) linhas.add(privacidade);
    final alarme = proximoAlarme.trim();
    if (alarme.isNotEmpty) linhas.add(alarme);
    for (final comando in ultimosComandos) {
      if (comando.trim().isNotEmpty) linhas.add(comando);
    }
    final uso = usoDoDia.trim();
    if (uso.isNotEmpty) linhas.add(uso);
    return linhas;
  }

  Map<String, Object?> paraMapa() {
    final visivel = visibilidade;
    final atual = faixa;
    return {
      'modo': modo.name,
      'rotuloModo': modo.rotulo,
      'corModo': cor,
      'jarvis': jarvis.name,
      'estadoTexto': jarvis.texto,
      'corEstado': corDoEstado,
      'pulsa': pontoPulsando,
      'audio': audio.name,
      'audioTexto': audioTexto,
      'hora': hora,
      'data': dataCurta,
      'bateria': bateria ?? -1,
      'bateriaTexto': bateriaTexto,
      'carregando': carregando,
      'tituloFaixa': atual != null && atual.valida ? atual.descricao : '',
      'tempoDaFaixa': atual != null && atual.valida ? atual.tempo : '',
      'fracaoFaixa': atual != null && atual.valida ? atual.fracao : 0.0,
      'privacidade': privacidadeTexto,
      'proximoAlarme': proximoAlarme,
      'ultimosComandos': ultimosComandos,
      'usoDoDia': usoDoDia,
      'visivel': visivel.visivel,
      'motivo': visivel.motivo,
      'discreto': modoDiscreto,
      'telaBloqueada': telaBloqueada,
      'botoes': [
        for (final botao in botoes)
          {
            'acao': botao.acao.name,
            'rotulo': botao.rotulo,
            'ligado': botao.ligado,
          },
      ],
    };
  }

  static RetratoDaIlha deMapa(Object? dados) {
    final mapa = dados is Map ? dados : const <Object?, Object?>{};
    final bateria = mapa['bateria'];
    return RetratoDaIlha(
      momento: DateTime.now(),
      modo: ModoDaIlha.porNome('${mapa['modo'] ?? ''}') ?? ModoDaIlha.jarvis,
      jarvis:
          EstadoDoJarvis.porNome('${mapa['jarvis'] ?? ''}') ??
              EstadoDoJarvis.esperando,
      audio: EstadoDeAudio.porNome('${mapa['audio'] ?? ''}') ??
          EstadoDeAudio.silencio,
      faixa: FaixaNaIlha.deMapa(mapa['faixa']),
      bateria: bateria is num && bateria >= 0 ? bateria.toInt() : null,
      carregando: mapa['carregando'] == true,
      telaBloqueada: mapa['telaBloqueada'] == true,
      modoDiscreto: mapa['discreto'] == true,
      appEmFoco: '${mapa['appEmFoco'] ?? ''}',
      microfoneEmUso: mapa['microfoneEmUso'] == true,
      cameraEmUso: mapa['cameraEmUso'] == true,
      proximoAlarme: '${mapa['proximoAlarme'] ?? ''}',
      ultimosComandos: _listaDeComandos(mapa['ultimosComandos']),
      usoDoDia: '${mapa['usoDoDia'] ?? ''}',
    );
  }
}

/// O que a pílula pode fazer sem abrir o app.
enum AcaoDaIlha {
  lanterna,
  musica,
  silencio,
  falarAgora;

  static AcaoDaIlha? porId(String? id) {
    if (id == null) return null;
    final limpo = id.trim();
    for (final acao in AcaoDaIlha.values) {
      if (acao.name == limpo) return acao;
    }
    return null;
  }

  /// Ordem fixa dos quatro botões (a mesma do desenho e dos testes).
  static const List<AcaoDaIlha> ordem = [
    AcaoDaIlha.lanterna,
    AcaoDaIlha.musica,
    AcaoDaIlha.silencio,
    AcaoDaIlha.falarAgora,
  ];
}

/// Um botão da pílula, com o rótulo do que **este toque** vai fazer.
class BotaoDaIlha {
  const BotaoDaIlha({
    required this.acao,
    required this.rotulo,
    required this.dica,
    this.ligado = false,
  });

  final AcaoDaIlha acao;
  final String rotulo;
  final String dica;

  /// O estado atual já está ligado (lanterna acesa, música tocando, mudo).
  final bool ligado;

  /// Os quatro botões, com rótulo que descreve a ação do toque.
  ///
  /// Nada de "Lanterna" genérico: com a lanterna acesa o rótulo é "apagar".
  /// É a diferença entre um controle e um enfeite.
  static List<BotaoDaIlha> lista({
    required bool lanternaAcesa,
    required bool musicaTocando,
    required bool mudo,
  }) =>
      [
        BotaoDaIlha(
          acao: AcaoDaIlha.lanterna,
          rotulo: lanternaAcesa ? 'apagar lanterna' : 'acender lanterna',
          dica: 'liga ou desliga a lanterna do aparelho',
          ligado: lanternaAcesa,
        ),
        BotaoDaIlha(
          acao: AcaoDaIlha.musica,
          rotulo: musicaTocando ? 'pausar música' : 'tocar música',
          dica: 'pausa ou retoma o player que está tocando',
          ligado: musicaTocando,
        ),
        BotaoDaIlha(
          acao: AcaoDaIlha.silencio,
          rotulo: mudo ? 'desmutar' : 'silenciar',
          dica: mudo
              ? 'o volume volta em 50%, porque o Android não devolve o volume anterior'
              : 'zera o volume da mídia até você desmutar',
          ligado: mudo,
        ),
        BotaoDaIlha(
          acao: AcaoDaIlha.falarAgora,
          rotulo: 'falar agora',
          dica: comPersona('abre o microfone do JARVIS sem passar pela tela'),
        ),
      ];

  /// Frase que o executor de voz já entende para esta ação no estado atual.
  ///
  /// O botão não inventa um caminho paralelo: ele fala a mesma frase que a
  /// pessoa falaria. `falar agora` não é comando de voz — abre o microfone.
  static String? frase({
    required AcaoDaIlha acao,
    required bool lanternaAcesa,
    required bool musicaTocando,
    required bool mudo,
  }) {
    switch (acao) {
      case AcaoDaIlha.lanterna:
        return lanternaAcesa ? 'desliga a lanterna' : 'liga a lanterna';
      case AcaoDaIlha.musica:
        return musicaTocando ? 'pausa a música' : 'continua o som';
      case AcaoDaIlha.silencio:
        // Sem volume anterior no Android, desmutar volta em 50% (dito na dica).
        return mudo ? 'volume em 50' : 'silencia';
      case AcaoDaIlha.falarAgora:
        return null;
    }
  }
}

/// Gestos lidos na pílula.
enum GestoDaIlha {
  /// Toque simples: abre o painel.
  expandir,

  /// Toque duplo: fala agora.
  falarAgora,

  /// Arrasto lateral: muda a posição.
  mover,

  /// Arrasto para cima: pausa a escuta.
  pausarEscuta,

  /// Deslize rápido: próxima música.
  proximaFaixa,

  /// Nada aconteceu (toque curto demais para contar).
  nada,
}

/// Leitor de gestos — só números, sem Android.
class GestosDaIlha {
  const GestosDaIlha._();

  /// Abaixo disto o dedo não saiu do lugar.
  static const double limiarDoToque = 10;

  /// Arrasto lateral mínimo para mover a pílula.
  static const double limiarLateral = 16;

  /// Arrasto vertical mínimo para pausar a escuta.
  static const double limiarVertical = 24;

  /// Deslize rápido precisa disto na horizontal.
  static const double limiarDoDeslize = 96;

  /// E disto no relógio: senão é arrasto, não deslize.
  static const int prazoDoDeslizeMs = 320;

  /// Depois deste tempo, um segundo toque já é outro toque simples.
  static const Duration prazoDoToqueDuplo = Duration(milliseconds: 280);

  /// Arrasto com o dedo: decide entre mover, pausar e pular faixa.
  ///
  /// A ordem importa. Deslize rápido horizontal vence o arrasto lateral
  /// (mesmo eixo), senão "próxima música" nunca aconteceria.
  static GestoDaIlha deArrasto({
    required double dx,
    required double dy,
    required int duracaoMs,
  }) {
    final horizontal = dx.abs();
    final vertical = dy.abs();
    if (horizontal < limiarDoToque && vertical < limiarDoToque) {
      return GestoDaIlha.nada;
    }
    if (horizontal >= limiarDoDeslize &&
        horizontal > vertical &&
        duracaoMs <= prazoDoDeslizeMs) {
      return GestoDaIlha.proximaFaixa;
    }
    if (vertical >= limiarVertical && vertical > horizontal) {
      return dy < 0 ? GestoDaIlha.pausarEscuta : GestoDaIlha.expandir;
    }
    if (horizontal >= limiarLateral && horizontal >= vertical) {
      return GestoDaIlha.mover;
    }
    return GestoDaIlha.nada;
  }

  /// Toque: simples expande, duplo fala.
  static GestoDaIlha deToque({required bool duplo}) =>
      duplo ? GestoDaIlha.falarAgora : GestoDaIlha.expandir;
}

/// Resultado da regra de convivência: aparece, some, ou aparece em cinza.
class VisibilidadeDaIlha {
  const VisibilidadeDaIlha({
    required this.visivel,
    this.motivo = '',
    this.discreta = false,
  });

  final bool visivel;
  final String motivo;
  final bool discreta;
}

/// Regras de convivência com outros apps, tela de bloqueio e discrição.
class RegrasDaIlha {
  const RegrasDaIlha._();

  /// Apps em que a pílula some: vídeo em tela cheia e jogo.
  ///
  /// A lista é curta de propósito. Esconder em tudo seria o mesmo que nunca
  /// aparecer; e a lista não é uma autorização — é só onde o desenho atrapalha.
  static const List<String> appsQueEscondem = [
    'com.google.android.youtube',
    'com.google.android.apps.youtube.music',
    'com.netflix.mediaclient',
    'com.amazon.avod.thirdpartyclient',
    'com.disney.disneyplus',
    'com.instagram.android',
    'com.zhiliaoapp.musically',
    'tv.twitch.android.app',
    'com.miHoYo.Yuanshen',
    'com.miHoYo.hkrpg',
    'com.tencent.ig',
    'com.supercell.clashofclans',
    'com.dts.freefireth',
  ];

  static const String motivoTelaBloqueada = 'tela_bloqueada';
  static const String motivoVideoOuJogo = 'video_ou_jogo';

  /// Decide se a pílula desenha agora.
  ///
  /// - tela de bloqueio: nunca (nem senha, nem padrão, nem biometria);
  /// - app de vídeo/jogo da lista: some, para não cobrir controles;
  /// - modo discrição: desenha, mas sem cor e sem pulso.
  static VisibilidadeDaIlha avaliar({
    required bool telaBloqueada,
    required bool modoDiscreto,
    required String appEmFoco,
  }) {
    if (telaBloqueada) {
      return const VisibilidadeDaIlha(
        visivel: false,
        motivo: motivoTelaBloqueada,
      );
    }
    if (escondePara(appEmFoco)) {
      return const VisibilidadeDaIlha(
        visivel: false,
        motivo: motivoVideoOuJogo,
      );
    }
    return VisibilidadeDaIlha(
      visivel: true,
      motivo: '',
      discreta: modoDiscreto,
    );
  }

  /// O pacote está na lista (aceita `pacote/atividade` e `pacote:processo`).
  static bool escondePara(String pacote) {
    final limpo = pacote.trim();
    if (limpo.isEmpty) return false;
    for (final alvo in appsQueEscondem) {
      if (limpo == alvo ||
          limpo.startsWith('$alvo/') ||
          limpo.startsWith('$alvo:')) {
        return true;
      }
    }
    return false;
  }
}

/// O único caminho de desligar — a pílula não briga com o núcleo flutuante.
///
/// A pílula, o interruptor do app e o menu do núcleo chamam o mesmo
/// `JarvisIlha.parar()`. Não existe um segundo "desligar" que esqueça a janela
/// aberta; é o que evita duas sobreposições disputando o topo da tela.
class DesligamentoDaIlha {
  const DesligamentoDaIlha._();

  /// Nome do método nativo de desligar (canal `com.jarvis.nova/ilha`).
  static const String metodo = 'parar';

  /// Quem pode pedir o desligamento, todos pelo mesmo caminho.
  static const List<String> origens = ['pílula', 'app', 'núcleo'];

  /// Aviso mostrado quando o desligamento é pedido de um lugar inesperado.
  static const String aviso =
      'A pílula e o núcleo desligam pelo mesmo comando; nada fica pela metade.';
}

/// Estado devolvido pelo Android ao ligar, atualizar ou desligar a pílula.
class EstadoDaIlhaNoAparelho {
  const EstadoDaIlhaNoAparelho({
    this.ativo = false,
    this.permissao = false,
    this.visivel = false,
    this.discreta = false,
    this.expandida = false,
    this.motivo = '',
    this.iniciado = false,
  });

  final bool ativo;
  final bool permissao;
  final bool visivel;
  final bool discreta;
  final bool expandida;

  /// Motivo da recusa (`sem_permissao`, `tela_bloqueada`, `falhou`).
  final String motivo;
  final bool iniciado;

  bool get semPermissao => !permissao;

  /// Frase para a tela explicar por que a pílula não subiu.
  String get explicacao {
    switch (motivo) {
      case 'sem_permissao':
        return 'Falta autorizar “Exibir sobre outros apps” para a pílula aparecer.';
      case 'tela_bloqueada':
        return 'A tela está bloqueada; a pílula só aparece com o aparelho desbloqueado.';
      case 'falhou':
        return 'O Android recusou desenhar a pílula agora.';
      default:
        return ativo ? 'Pílula no topo da tela.' : 'Pílula desligada.';
    }
  }

  static EstadoDaIlhaNoAparelho deMapa(Object? dados) {
    if (dados is! Map) return const EstadoDaIlhaNoAparelho();
    return EstadoDaIlhaNoAparelho(
      ativo: dados['ativo'] == true,
      permissao: dados['permissao'] == true,
      visivel: dados['visivel'] == true,
      discreta: dados['discreta'] == true,
      expandida: dados['expandida'] == true,
      motivo: '${dados['motivo'] ?? ''}',
      iniciado: dados['iniciado'] == true,
    );
  }

  Map<String, Object?> paraMapa() => {
        'ativo': ativo,
        'permissao': permissao,
        'visivel': visivel,
        'discreta': discreta,
        'expandida': expandida,
        'motivo': motivo,
        'iniciado': iniciado,
      };
}

/// Lê a lista de linhas dos últimos comandos sem deixar entrar vazio ou nulo.
List<String> _listaDeComandos(Object? bruto) {
  if (bruto is! List) return const [];
  final linhas = <String>[];
  for (final item in bruto) {
    if (item == null) continue;
    final texto = item.toString().trim();
    if (texto.isNotEmpty) linhas.add(texto);
  }
  return linhas;
}

/// Duas casas para hora e minuto.
String doisDigitos(int valor) => valor.toString().padLeft(2, '0');

/// `14:32`, no fuso do aparelho.
String formatarHora(DateTime momento) =>
    '${doisDigitos(momento.hour)}:${doisDigitos(momento.minute)}';

const List<String> _diasDaSemana = [
  'seg',
  'ter',
  'qua',
  'qui',
  'sex',
  'sáb',
  'dom',
];

const List<String> _meses = [
  'jan',
  'fev',
  'mar',
  'abr',
  'mai',
  'jun',
  'jul',
  'ago',
  'set',
  'out',
  'nov',
  'dez',
];

/// `ter, 8 dez` — curta o bastante para caber na pílula.
String formatarDataCurta(DateTime momento) {
  final dia = _diasDaSemana[(momento.weekday - 1).clamp(0, 6)];
  final mes = _meses[(momento.month - 1).clamp(0, 11)];
  return '$dia, ${momento.day} $mes';
}

/// `3:07` ou `1:02:03`, sem zero à esquerda nos minutos.
String formatarDuracao(Duration duracao) {
  final total = duracao.inSeconds.clamp(0, 359999);
  final horas = total ~/ 3600;
  final minutos = (total % 3600) ~/ 60;
  final segundos = total % 60;
  if (horas > 0) {
    return '$horas:${doisDigitos(minutos)}:${doisDigitos(segundos)}';
  }
  return '$minutos:${doisDigitos(segundos)}';
}

/// Dicionário único de intenções — a fonte de verdade dos verbos do JARVIS.
///
/// Antes deste arquivo, cada módulo decidia sozinho o que era comando, com a
/// sua própria lista de verbos: "disque para a Bia" só era ligação porque
/// `comandos_android.dart` tinha "disque"; "disca pra Bia" virava conversa
/// porque ninguém tinha "disca". Aqui existe uma tabela só, com as formas que
/// o reconhecimento de voz devolve de verdade, e uma ordem de prioridade
/// explícita — porque "liga a lanterna" e "liga para a Ana" começam igual.
///
/// Este arquivo é Dart puro: sem Flutter, sem Android, sem rede. Quem executa
/// a intenção continua sendo o executor de cada módulo; o léxico só decide
/// *o que foi pedido* e *qual é o argumento*.
///
/// Regras que valem para toda intenção nova:
/// 1. entra na tabela com pelo menos oito formas (o pedido do operador);
/// 2. entra na ordem de prioridade, no lugar certo em relação às vizinhas;
/// 3. ganha caso na tabela de `tool/lexico_test.dart`;
/// 4. se for de risco ≥ 2, o `risco` acompanha a intenção.
library;

/// O que foi pedido, sem dizer ainda como o aparelho faz.
enum Intencao {
  /// Ligar para alguém (disca e completa a chamada).
  ligar,

  /// Encerrar a chamada em curso.
  encerrarLigacao,

  /// Escrever e enviar mensagem por app de mensagem.
  mensagem,

  /// Responder pela notificação (RemoteInput).
  responderNotificacao,

  /// Tocar música ou faixa.
  musicaTocar,

  /// Pausar / interromper a música.
  musicaPausar,

  /// Retomar / continuar a música.
  musicaContinuar,

  /// Próxima faixa.
  musicaProxima,

  /// Faixa anterior.
  musicaAnterior,

  /// Traçar rota e começar a navegação.
  rota,

  /// Abrir app do aparelho.
  abrirApp,

  /// Lanterna (luz do celular).
  lanterna,

  /// Volume de mídia.
  volume,

  /// Alarme ou despertador.
  alarme,

  /// Tocar um elemento da tela lida.
  tocarElemento,

  /// Digitar num campo da tela.
  digitar,

  /// Rolar a tela.
  rolarTela,

  /// Ler a tela em voz alta.
  lerTela,

  /// Parar tudo (fala, automação, música).
  parar,
}

/// Nome curto para histórico e tela; nunca é frase de fala.
String rotuloDaIntencao(Intencao intencao) => switch (intencao) {
      Intencao.ligar => 'ligar',
      Intencao.encerrarLigacao => 'encerrar a ligação',
      Intencao.mensagem => 'enviar mensagem',
      Intencao.responderNotificacao => 'responder a notificação',
      Intencao.musicaTocar => 'tocar música',
      Intencao.musicaPausar => 'pausar a música',
      Intencao.musicaContinuar => 'continuar a música',
      Intencao.musicaProxima => 'próxima faixa',
      Intencao.musicaAnterior => 'faixa anterior',
      Intencao.rota => 'traçar rota',
      Intencao.abrirApp => 'abrir app',
      Intencao.lanterna => 'lanterna',
      Intencao.volume => 'volume',
      Intencao.alarme => 'alarme',
      Intencao.tocarElemento => 'tocar na tela',
      Intencao.digitar => 'digitar',
      Intencao.rolarTela => 'rolar a tela',
      Intencao.lerTela => 'ler a tela',
      Intencao.parar => 'parar',
    };

/// Risco da intenção, na mesma escala das ações do aparelho:
/// 0 informa, 1 muda algo reversível, 2 mexe em outra pessoa, 3 é irreversível.
int riscoDaIntencao(Intencao intencao) => switch (intencao) {
      Intencao.ligar => 2,
      Intencao.encerrarLigacao => 1,
      Intencao.mensagem => 2,
      Intencao.responderNotificacao => 2,
      Intencao.musicaTocar => 1,
      Intencao.musicaPausar => 1,
      Intencao.musicaContinuar => 1,
      Intencao.musicaProxima => 1,
      Intencao.musicaAnterior => 1,
      Intencao.rota => 1,
      Intencao.abrirApp => 0,
      Intencao.lanterna => 0,
      Intencao.volume => 0,
      Intencao.alarme => 1,
      Intencao.tocarElemento => 2,
      Intencao.digitar => 1,
      Intencao.rolarTela => 0,
      Intencao.lerTela => 0,
      Intencao.parar => 0,
    };

class Lexico {
  const Lexico._();

  /// Remove acento e caixa, preservando o resto do texto.
  ///
  /// É a mesma conta que os módulos já faziam cada um no seu arquivo; agora
  /// existe num lugar só.
  static String semAcento(String texto) {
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

  /// Texto comparável: sem acento, sem espaço duplicado.
  static String limpar(String texto) =>
      semAcento(texto).replaceAll(RegExp(r'\s+'), ' ').trim();

  /// Texto de pedido: igual a [limpar], sem a pontuação final.
  static String limparPedido(String texto) => limpar(texto)
      .replaceAll(RegExp(r'[?!.]+$'), '')
      .trim();

  /// Contrações e erros comuns do reconhecedor, já sem acento.
  ///
  /// "pra" e "pro" são a forma falada de "para" em quase todo pedido; sem
  /// expandir, "toca pra mim" e "liga pro meu pai" nunca casariam com o verbo.
  /// O dicionário não inventa sinônimo: só desfaz o que a fala contrai.
  static final Map<RegExp, String> _contracoes = {
    RegExp(r'\bpra\b'): 'para',
    RegExp(r'\bpro\b'): 'para',
    RegExp(r'\bpras\b'): 'para as',
    RegExp(r'\bpros\b'): 'para os',
    RegExp(r'\bdiska\b'): 'disque',
    RegExp(r'\bdisk\b'): 'disque',
    RegExp(r'\bdisca\b'): 'disque',
    RegExp(r'\bpesquiza\b'): 'pesquisa',
    RegExp(r'\bmusga\b'): 'musica',
  };

  /// Normalização completa usada pelo reconhecedor de intenções.
  static String normalizarFala(String texto) {
    var limpo = limparPedido(texto);
    for (final entrada in _contracoes.entries) {
      limpo = limpo.replaceAll(entrada.key, entrada.value);
    }
    return limpo.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// Formas aceitas por intenção, já normalizadas.
  ///
  /// A ordem da lista não é a ordem de prioridade: quem decide entre "liga a
  /// lanterna" e "liga para a Ana" é [ordemDePrioridade].
  static const Map<Intencao, List<String>> verbos = {
    Intencao.encerrarLigacao: [
      'desliga a ligacao',
      'desligar a ligacao',
      'desligue a ligacao',
      'encerra a ligacao',
      'encerrar a ligacao',
      'encerra a chamada',
      'encerrar a chamada',
      'termina a ligacao',
      'terminar a ligacao',
      'desliga a chamada',
      'corta a ligacao',
      'para a ligacao',
      'desliga o telefone',
      'encerra a call',
    ],
    Intencao.musicaPausar: [
      'pausa a musica',
      'pause a musica',
      'pausar a musica',
      'para a musica',
      'parar a musica',
      'pare a musica',
      'interrompe a musica',
      'interromper a musica',
      'interrompa a musica',
      'interrompa',
      'interrompe',
      'silencia a musica',
      'silenciar a musica',
      'pausa o som',
      'pause o som',
      'pausa o spotify',
      'pausa',
      'pause',
      'pausar',
      'mutar a musica',
      'para o som',
    ],
    Intencao.musicaProxima: [
      'proxima musica',
      'proxima faixa',
      'proximo som',
      'pula a musica',
      'pular a musica',
      'pula essa',
      'passa a musica',
      'passar a musica',
      'avanca a musica',
      'avancar a musica',
      'proxima',
      'proximo',
      'pula',
      'pular',
      'avanca',
      'avance',
      'outra musica',
    ],
    Intencao.musicaAnterior: [
      'musica anterior',
      'faixa anterior',
      'volta a musica',
      'voltar a musica',
      'volta uma musica',
      'volta a faixa',
      'anterior',
      'retrocede',
      'retroceder',
      'volta para o comeco',
      'volta para o comeco da musica',
      'despausa o anterior',
      'volta a anterior',
    ],
    Intencao.musicaContinuar: [
      'continua a musica',
      'continue a musica',
      'continuar a musica',
      'retoma a musica',
      'retome a musica',
      'retomar a musica',
      'retoma o som',
      'continua o som',
      'continue o som',
      'volta a tocar',
      'voltar a tocar',
      'segue a musica',
      'seguir a musica',
      'despausa',
      'despause',
      'despausar',
      'retoma',
      'retome',
      'retomar',
      'da play',
      'dar play',
      'toca de novo',
      'continua a tocar',
    ],
    Intencao.tocarElemento: [
      'toca em',
      'tocar em',
      'toque em',
      'toque no',
      'toque na',
      'clica em',
      'clica no',
      'clicar em',
      'clique em',
      'aperta o',
      'apertar o',
      'aperte o',
      'apertar',
    ],
    Intencao.lerTela: [
      'le a tela',
      'ler a tela',
      'leia a tela',
      'descreve a tela',
      'descrever a tela',
      'o que tem na tela',
      'o que esta na tela',
      'o que posso tocar',
      'quais botoes',
      'le pra mim',
      'le a tela pra mim',
      'o que aparece aqui',
      'le a tela atual',
      'le para mim',
      'le a tela para mim',
      'mostra a tela',
      'mostre a tela',
      'le o que esta na tela',
    ],
    Intencao.mensagem: [
      'manda uma mensagem',
      'mande uma mensagem',
      'mandar uma mensagem',
      'manda mensagem',
      'mande mensagem',
      'envia uma mensagem',
      'envie uma mensagem',
      'enviar mensagem',
      'envia mensagem',
      'escreve para',
      'escreva para',
      'escrever para',
      'manda um zap',
      'manda um whatsapp',
      'manda no whatsapp',
      'mensagem para',
      'manda',
      'mande',
      'envia',
      'envie',
    ],
    Intencao.responderNotificacao: [
      'responde a notificacao',
      'responder a notificacao',
      'responde a mensagem',
      'responder a mensagem',
      'responde aquela mensagem',
      'responde a ultima',
      'responder a ultima',
      'responde no whatsapp',
      'responde ela',
      'responde pra ela',
    ],
    Intencao.ligar: [
      'ligar para',
      'ligue para',
      'liga para',
      'ligar a cobrar',
      'disque para',
      'discar para',
      'disque',
      'discar',
      'telefonar para',
      'telefone para',
      'chama a',
      'chama o',
      'chamar a',
      'chamar o',
      'faz uma chamada para',
      'chamada para',
      'ligar no celular',
      'liga no celular',
    ],
    Intencao.rota: [
      'rota para',
      'rota ate',
      'faca a rota',
      'fazer a rota',
      'traca a rota',
      'tracar a rota',
      'navega para',
      'navegar para',
      'navegue para',
      'navega ate',
      'navegar ate',
      'navegue ate',
      'me leva',
      'leva me',
      'leva me para',
      'como chego',
      'caminho ate',
      'caminho para',
      'ir ate',
      'vai ate',
      'trajeto ate',
      'abre a rota ate',
    ],
    Intencao.lanterna: [
      'lanterna',
      'ligar a lanterna',
      'liga a lanterna',
      'ligue a lanterna',
      'acende a lanterna',
      'acender a lanterna',
      'desliga a lanterna',
      'apaga a lanterna',
      'luz do celular',
      'luz do telefone',
      'flash',
      'pisca a lanterna',
    ],
    Intencao.volume: [
      'volume',
      'aumenta o volume',
      'aumentar o volume',
      'sobe o volume',
      'diminui o volume',
      'diminuir o volume',
      'abaixa o volume',
      'baixa o volume',
      'silencia',
      'silenciar',
      'mudo',
      'mutar',
      'silencio',
      'volume no maximo',
      'volume no minimo',
    ],
    Intencao.alarme: [
      'alarme',
      'despertador',
      'me acorda',
      'acorda me',
      'alarme para',
      'cria um alarme',
      'criar um alarme',
      'coloca um alarme',
      'poe um alarme',
      'marca um alarme',
      'lembrete',
      'me lembra',
    ],
    Intencao.abrirApp: [
      'abre',
      'abra',
      'abrir',
      'abri',
      'abram',
      'iniciar',
      'inicie',
      'executar',
      'execute',
      'entrar em',
      'entra em',
      'entre em',
      'vai para',
      'va para',
      'mostra',
      'mostre',
      'exibe',
      'exiba',
      'abre o app',
    ],
    Intencao.digitar: [
      'digita',
      'digite',
      'digitar',
      'escreve',
      'escreva',
      'escrever',
      'preenche',
      'preencha',
      'preencher',
      'cola o texto',
      'colar o texto',
      'digita o texto',
    ],
    Intencao.rolarTela: [
      'rola a tela',
      'rolar a tela',
      'role a tela',
      'rola para baixo',
      'rola para cima',
      'desce a tela',
      'desca a tela',
      'sobe a tela',
      'suba a tela',
      'passa para baixo',
      'passa para cima',
      'rola',
      'role',
      'desce',
      'sobe',
    ],
    Intencao.parar: [
      'para tudo',
      'parar tudo',
      'pare tudo',
      'cancela',
      'cancele',
      'cancelar',
      'chega',
      'para a automacao',
      'parar a automacao',
      'parar automacao',
      'cancela a automacao',
      'para com isso',
      'aborta',
    ],
    Intencao.musicaTocar: [
      'toca',
      'tocar',
      'toque',
      'coloca',
      'coloque',
      'bota',
      'reproduz',
      'reproduzir',
      'poe',
      'quero ouvir',
      'ouvir',
      'toca a musica',
      'coloca a musica',
      'toca no spotify',
      'coloca no spotify',
      'toca a faixa',
    ],
  };

  /// Exemplo curto de cada intenção, usado no mapa da voz (Fase 2).
  ///
  /// O catálogo de "o que você faz por voz" nasce desta tabela, não de uma
  /// lista paralela: intenção nova sem exemplo aparece como pendência no teste
  /// de `tool/entendimento_test.dart`.
  static const Map<Intencao, String> exemplo = {
    Intencao.ligar: 'liga para a Ana',
    Intencao.encerrarLigacao: 'desliga a ligação',
    Intencao.mensagem:
        'manda mensagem para a Ana no WhatsApp dizendo que chego às 9',
    Intencao.responderNotificacao: 'responde a notificação da Ana',
    Intencao.musicaTocar: 'toca Legião Urbana no Spotify',
    Intencao.musicaPausar: 'pausa a música',
    Intencao.musicaContinuar: 'continua a música',
    Intencao.musicaProxima: 'próxima música',
    Intencao.musicaAnterior: 'volta para a música anterior',
    Intencao.rota: 'me leva até o mercado municipal',
    Intencao.abrirApp: 'abre o WhatsApp',
    Intencao.lanterna: 'liga a lanterna',
    Intencao.volume: 'aumenta o volume',
    Intencao.alarme: 'me acorda às 7',
    Intencao.tocarElemento: 'toca em Enviar',
    Intencao.digitar: 'digita boa noite',
    Intencao.rolarTela: 'rola a tela para baixo',
    Intencao.lerTela: 'lê a tela',
    Intencao.parar: 'para tudo',
  };

  static String exemploDe(Intencao intencao) => exemplo[intencao] ?? '';

  /// Quem vence quando a mesma frase casa com duas intenções.
  ///
  /// A regra é: o pedido mais específico primeiro. "Para a música" é pausar,
  /// não parar tudo; "toca em Enviar" é toque na tela, não música; "desliga a
  /// ligação" é encerrar, não lanterna.
  static const List<Intencao> ordemDePrioridade = [
    Intencao.encerrarLigacao,
    Intencao.musicaPausar,
    Intencao.musicaProxima,
    Intencao.musicaAnterior,
    Intencao.musicaContinuar,
    Intencao.tocarElemento,
    Intencao.lerTela,
    Intencao.responderNotificacao,
    Intencao.mensagem,
    Intencao.ligar,
    Intencao.rota,
    Intencao.lanterna,
    Intencao.volume,
    Intencao.alarme,
    Intencao.digitar,
    Intencao.rolarTela,
    Intencao.musicaTocar,
    Intencao.abrirApp,
    Intencao.parar,
  ];

  /// Quantas formas o dicionário aceita hoje.
  static int get totalDeFormas =>
      verbos.values.fold(0, (total, lista) => total + lista.length);

  /// Formas de uma intenção, na ordem em que aparecem na tabela.
  static List<String> formasDe(Intencao intencao) =>
      verbos[intencao] ?? const <String>[];

  /// Intenções que já têm verbo registrado, na ordem de prioridade.
  static List<Intencao> get intencoesComVerbo => [
        for (final intencao in ordemDePrioridade)
          if (formasDe(intencao).isNotEmpty) intencao,
      ];
}

/// Palavras que o reconhecedor devolve fora da forma da tabela (Fase 2).
///
/// A tabela do léxico guarda frases inteiras ("retoma a musica"), então a
/// conjugação que o reconhecimento entrega — "retomei", "continuo", "disquei"
/// — não casava. Aqui cada palavra é levada para a forma que a tabela tem,
/// numa segunda passada: quem já casava na primeira não muda de resultado.
///
/// Regra: o alvo do mapa precisa existir em [Lexico.verbos]; palavra que só
/// muda de sentido ("para" → "parar") fica de fora.
class VariantesFoneticas {
  const VariantesFoneticas._();

  static const Map<String, String> palavras = {
    // Discar / ligar.
    'disque': 'disque',
    'disquei': 'disque',
    'discar': 'disque',
    'disk': 'disque',
    'disco': 'disque',
    'liguei': 'liga',
    'ligo': 'liga',
    'chamei': 'chama',
    'chamo': 'chama',
    'telefona': 'telefone',
    'telefonei': 'telefone',
    'telefonou': 'telefone',
    // Música.
    'pausar': 'pausa',
    'pausei': 'pausa',
    'pauso': 'pausa',
    'pauses': 'pausa',
    'retomei': 'retoma',
    'retomo': 'retoma',
    'continuo': 'continua',
    'continue': 'continua',
    'continua': 'continua',
    'toka': 'toca',
    'toke': 'toca',
    'tocarei': 'toca',
    'colokei': 'coloca',
    'coloke': 'coloca',
    'coloquei': 'coloca',
    'bote': 'poe',
    'bota': 'poe',
    'aumentei': 'aumenta',
    'abaixei': 'abaixa',
    // Mensagem.
    'mandei': 'manda',
    'mando': 'manda',
    'enviei': 'envia',
    'envio': 'envia',
    'escrevi': 'escreve',
    'escrevo': 'escreve',
    // Abrir, tocar na tela, ler, rolar, digitar.
    'abri': 'abre',
    'abro': 'abre',
    'toquei': 'toca',
    'cliquei': 'clica',
    'clico': 'clica',
    'digitei': 'digita',
    'digito': 'digita',
    'rolei': 'rola',
    'rolo': 'rola',
    'li': 'le',
    'leia': 'le',
    'leio': 'le',
    'mostro': 'mostra',
    'mostrei': 'mostra',
    // Aparelho.
    'desliguei': 'desliga',
    'desligo': 'desliga',
    'acendo': 'acende',
    'acendi': 'acende',
  };

  /// Quantas variantes o mapa cobre hoje.
  static int get total => palavras.length;

  /// Devolve o texto com cada palavra na forma da tabela do léxico.
  static String canonizar(String texto) {
    if (texto.isEmpty) return texto;
    final saida = <String>[];
    for (final parte in texto.split(RegExp(r'\s+'))) {
      if (parte.isEmpty) continue;
      // Pontuação no fim da palavra não atrapalha o mapa.
      final achado = RegExp(r'^([A-Za-z0-9]+)([^A-Za-z0-9]*)$').firstMatch(parte);
      if (achado == null) {
        saida.add(parte);
        continue;
      }
      final palavra = achado.group(1)!.toLowerCase();
      final resto = achado.group(2)!;
      saida.add('${palavras[palavra] ?? palavra}$resto');
    }
    return saida.join(' ');
  }
}

/// O que o léxico reconheceu numa frase.
class Reconhecimento {
  const Reconhecimento({
    required this.intencao,
    required this.forma,
    this.argumento = '',
  });

  final Intencao intencao;

  /// A forma que casou, já normalizada ("disque para").
  final String forma;

  /// O que sobra depois do verbo, sem conectores ("bia").
  final String argumento;

  int get risco => riscoDaIntencao(intencao);
  String get rotulo => rotuloDaIntencao(intencao);

  @override
  String toString() => argumento.isEmpty
      ? '$rotulo (pela forma "$forma")'
      : '$rotulo "$argumento" (pela forma "$forma")';
}

class ReconhecedorDeIntencao {
  const ReconhecedorDeIntencao._();

  /// Pergunta sobre o assunto não é ordem: "como ligo a lanterna?" é conversa.
  ///
  /// "Como chego" é a exceção: é pedido de rota, não curiosidade.
  static final _pergunta = RegExp(
      r'^(como|por que|porque|quando|quem|onde|sera)\b');

  static final _comoChego = RegExp(r'^como\s+(chego|faco para chegar|ir)\b');

  /// Conectores que sobram entre o verbo e o argumento.
  static final _conectores = RegExp(
      r'^(?:para|para a|para o|para as|para os|a|o|as|os|no|na|nos|nas|em|'
      r'ate|com|de|da|do|das|dos|meu|minha|seu|sua|um|uma|uns|umas|que|'
      r'dizendo|falando|diz|fala|por favor|agora)\b\s*');

  static final _limpezaFinal = RegExp(r'\s+(?:por favor|agora|ja)$');

  /// Devolve `null` quando a frase não é um pedido conhecido — e a conversa
  /// segue o caminho normal, sem o léxico opinar.
  static Reconhecimento? reconhecer(String texto) {
    final limpo = Lexico.normalizarFala(texto);
    final direto = _reconhecer(limpo);
    if (direto != null) return direto;
    // Segunda passada da Fase 2: o reconhecedor devolve conjugações que a
    // tabela não guarda ("retomei", "disquei", "mandei"). Canonizar as
    // palavras e tentar de novo é aditivo — quem já casava não muda.
    final canonico = VariantesFoneticas.canonizar(limpo);
    if (canonico == limpo) return null;
    return _reconhecer(canonico);
  }

  static Reconhecimento? _reconhecer(String limpo) {
    if (limpo.isEmpty) return null;
    if (_pergunta.hasMatch(limpo) && !_comoChego.hasMatch(limpo)) return null;

    for (final intencao in Lexico.ordemDePrioridade) {
      for (final forma in Lexico.formasDe(intencao)) {
        final achado = _primeiraOcorrencia(limpo, forma);
        if (achado == null) continue;
        // "chama o WhatsApp" é abrir app, não ligar para o WhatsApp.
        if (intencao == Intencao.ligar && _ehApp(achado.resto)) continue;
        return Reconhecimento(
          intencao: intencao,
          forma: forma,
          argumento: _argumento(achado.resto),
        );
      }
    }
    return null;
  }

  /// Nome de app depois de um verbo de ligação não é pessoa para chamar.
  static bool _ehApp(String resto) {
    final alvo = _argumento(resto);
    if (alvo.isEmpty) return false;
    const apps = {
      'whatsapp',
      'whats',
      'zap',
      'telegram',
      'instagram',
      'insta',
      'youtube',
      'spotify',
      'gmail',
      'maps',
      'waze',
      'uber',
      'ifood',
      'discord',
      'facebook',
      'messenger',
      'camera',
      'galeria',
    };
    final primeira = alvo.split(' ').first;
    return apps.contains(primeira);
  }

  /// Primeira ocorrência de [forma] como palavra inteira.
  static _Ocorrencia? _primeiraOcorrencia(String frase, String forma) {
    final padrao = RegExp(
      '(?<![a-z0-9])${RegExp.escape(forma)}(?![a-z0-9])',
    );
    final achado = padrao.firstMatch(frase);
    if (achado == null) return null;
    return _Ocorrencia(resto: frase.substring(achado.end));
  }

  /// Tira conectores, pontuação e sobra até um pedaço com sentido.
  static String _argumento(String resto) {
    var texto = resto
        .replaceAll(RegExp(r'[.!?,;:]+$'), '')
        .replaceAll(RegExp(r'^[,;:\-\u2013\u2014]+'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    var anterior = '';
    while (texto != anterior) {
      anterior = texto;
      texto = texto.replaceFirst(_conectores, '').trim();
    }
    texto = texto.replaceFirst(_limpezaFinal, '').trim();
    if (texto.length > 80) return '';
    return texto;
  }
}

class _Ocorrencia {
  const _Ocorrencia({required this.resto});
  final String resto;
}

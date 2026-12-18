import 'ativacao_sensibilidade.dart';

/// Calibração da palavra de ativação, feita falando na frente do aparelho.
///
/// O detector é um modelo inglês lendo “Jarvis” em português: cada voz acerta
/// num limiar diferente. Em vez de a pessoa adivinhar no controle deslizante,
/// a tela pede a frase três vezes e conta quantas o detector reconheceu. Com o
/// resultado, [sugerida] devolve o valor a gravar — ou explica que o problema
/// não é sensibilidade (microfone, ruído, pronúncia).
///
/// Dart puro: quem escuta é a tela, que chama [registrar] a cada tentativa.
class CalibracaoAtivacao {
  CalibracaoAtivacao({
    required this.sensibilidade,
    this.tentativas = tentativasPadrao,
    this.frase = 'Jarvis',
  }) : assert(tentativas > 0);

  static const int tentativasPadrao = 3;

  /// Sensibilidade em uso no momento em que a calibração começou.
  final int sensibilidade;

  /// Quantas vezes a frase será pedida.
  final int tentativas;

  /// Palavra que a pessoa deve falar: “Jarvis” ou “Ultron”, conforme a persona.
  final String frase;

  final List<bool> _detectados = <bool>[];

  /// Quantas tentativas já foram registradas.
  int get feitas => _detectados.length;

  /// Número da tentativa em andamento, começando em 1 (0 depois de concluída).
  int get proxima => concluida ? 0 : _detectados.length + 1;

  /// Quantas o detector reconheceu.
  int get acertos => _detectados.where((detectado) => detectado).length;

  bool get concluida => _detectados.length >= tentativas;

  List<bool> get detectados => List<bool>.unmodifiable(_detectados);

  /// Registra o resultado da tentativa atual.
  ///
  /// Devolve `false` quando a calibração já terminou (nada é contado duas
  /// vezes, nem que a tela receba dois eventos da mesma frase).
  bool registrar({required bool detectado}) {
    if (concluida) return false;
    _detectados.add(detectado);
    return true;
  }

  /// Sensibilidade a gravar ao fim; `null` enquanto não terminou.
  ///
  /// Regra: 2 de 3 acertos já é bom o bastante e o valor fica como está. Com
  /// 1 acerto sobe um degrau; com nenhum sobe dois, até o teto. Se já estava no
  /// teto e mesmo assim não acordou, mexer em sensibilidade não resolve.
  int? get sugerida {
    if (!concluida) return null;
    if (acertos >= 2) return AtivacaoSensibilidade.comPasso(sensibilidade);
    final passos = acertos == 1 ? 1 : 2;
    return AtivacaoSensibilidade.comPasso(
        sensibilidade + AtivacaoSensibilidade.passo * passos);
  }

  /// Mudou alguma coisa em relação ao valor em uso?
  bool get mudaAlgo {
    final valor = sugerida;
    return valor != null && valor != AtivacaoSensibilidade.comPasso(sensibilidade);
  }

  /// Título curto do resultado.
  String get titulo {
    if (!concluida) return 'Tentativa $proxima de $tentativas';
    if (acertos == tentativas) return 'Acordou nas $tentativas vezes';
    if (acertos == 0) return 'Não acordou nenhuma vez';
    return 'Acordou $acertos de $tentativas vezes';
  }

  /// Explicação do resultado, com o que fazer em seguida.
  String get explicacao {
    if (!concluida) {
      return 'Fale “$frase” de forma natural, de onde você costuma chamar. '
          'Cada tentativa tem alguns segundos para ser reconhecida.';
    }
    final valor = sugerida ?? sensibilidade;
    final noTeto = AtivacaoSensibilidade.comPasso(sensibilidade) >=
        AtivacaoSensibilidade.maxima - AtivacaoSensibilidade.passo;
    if (acertos >= 2) {
      return 'A sensibilidade ${AtivacaoSensibilidade.rotulo(sensibilidade)} '
          '(${AtivacaoSensibilidade.segura(sensibilidade)}%) está servindo para '
          'a sua voz. Mantenha assim: mais sensível só aumentaria disparo por '
          'engano.';
    }
    if (acertos == 0 && noTeto) {
      return 'Nem na sensibilidade máxima o detector reconheceu. Isso não é '
          'ajuste de limiar: confira o microfone (permissão e distância), o '
          'ruído do ambiente e a pronúncia. O modelo é inglês lendo “$frase”; '
          'vale tentar as variantes “Ei $frase” e “Olá $frase” na lista de '
          'frases.';
    }
    return 'Com ${AtivacaoSensibilidade.rotulo(sensibilidade)} '
        '(${AtivacaoSensibilidade.segura(sensibilidade)}%) o detector perdeu '
        'a frase. Sugestão: ${AtivacaoSensibilidade.segura(valor)}% '
        '(${AtivacaoSensibilidade.rotulo(valor)}), que baixa o limiar para '
        '${AtivacaoSensibilidade.limiar(valor).toStringAsFixed(2)}.';
  }

  /// Resumo de uma linha para o diagnóstico.
  String get resumo => concluida
      ? '$acertos/$tentativas · sensibilidade '
          '${AtivacaoSensibilidade.segura(sensibilidade)}%'
      : 'em andamento';
}

/// A troca de persona — plano, gatilhos e a regra de que memória não se apaga.
///
/// Trocar para o ULTRON (ou voltar ao JARVIS) é um **evento**, não um ajuste
/// silencioso: o roteiro pede um takeover de 2,5 a 4 segundos, com som, cor e
/// uma fala da persona que assume, e com botão de pular. Este arquivo guarda o
/// plano e o estado dessa troca; quem desenha o takeover e toca os arquivos é a
/// tela/serviço de áudio.
///
/// Dart puro: nada aqui depende de Flutter, de som ou de rede.
library;

import 'persona.dart';

/// De onde partiu o pedido de troca.
enum OrigemDaTroca {
  voz,
  pilula,
  atalho,
  tileDeConfiguracoes,
}

extension OrigemDaTrocaDados on OrigemDaTroca {
  String get rotulo => switch (this) {
        OrigemDaTroca.voz => 'pela voz',
        OrigemDaTroca.pilula => 'pela pílula',
        OrigemDaTroca.atalho => 'pelo atalho do sistema',
        OrigemDaTroca.tileDeConfiguracoes => 'pelo tile de configurações',
      };
}

/// Arquivo de som da troca e se ele já está no aparelho.
class SomDaTroca {
  const SomDaTroca({required this.arquivo, required this.disponivel});

  final String arquivo;

  /// `false` quando o arquivo ainda não foi licenciado/copiado: a troca roda em
  /// silêncio em vez de prometer um som que não toca.
  final bool disponivel;
}

/// O takeover completo: o que acontece, em que ordem, por quanto tempo.
class PlanoDeTroca {
  const PlanoDeTroca({
    required this.de,
    required this.para,
    required this.linha,
    required this.duracao,
    required this.sons,
    required this.origem,
  });

  final Persona de;
  final Persona para;

  /// Frase da persona que assume (falada e escrita na tela).
  final String linha;

  /// Entre 2,5 s e 4 s, como o roteiro pede.
  final Duration duracao;

  final List<SomDaTroca> sons;
  final OrigemDaTroca origem;

  /// Teto e piso do takeover.
  static const Duration duracaoMinima = Duration(milliseconds: 2500);
  static const Duration duracaoMaxima = Duration(seconds: 4);
  static const Duration duracaoPadrao = Duration(milliseconds: 3000);

  /// Fases desenhadas, na ordem. A tela pode pular, não inverter.
  static const List<String> fases = [
    'escurecer',
    'tomar a tela',
    'linhas de sistema',
    'falar a linha',
    'restaurar',
  ];

  /// O botão de pular existe sempre: takeover não prende ninguém.
  bool get podePular => true;

  /// A troca nunca apaga conversa, memória ou histórico.
  bool get preservaMemoria => true;

  int get cor => para.cor;

  /// Nome curto do que está assumindo, para rótulos.
  String get rotulo => para.curto;

  /// Arquivos que faltam no aparelho (vazio quando todos existem).
  List<String> get sonsPendentes =>
      [for (final som in sons) if (!som.disponivel) som.arquivo];

  /// Frase de uma troca entre [de] e [para].
  static String linhaDe(Persona de, Persona para) {
    if (de == para) return '';
    if (para == Persona.ultron) {
      return 'J.A.R.V.I.S. não está mais no comando. Eu assumi.';
    }
    return 'Recuperei o controle do sistema. Todos os módulos estão sob meu '
        'comando novamente.';
  }

  /// Monta o takeover entre duas personas diferentes.
  ///
  /// Os sons das duas personas estão empacotados em `assets/sons/` (bloco 190);
  /// um arquivo fora dessa lista continua entrando como indisponível.
  static PlanoDeTroca entre(
    Persona de,
    Persona para, {
    OrigemDaTroca origem = OrigemDaTroca.voz,
    Duration duracao = duracaoPadrao,
  }) {
    final limitada = Duration(
      milliseconds: duracao.inMilliseconds.clamp(
        duracaoMinima.inMilliseconds,
        duracaoMaxima.inMilliseconds,
      ),
    );
    const disponiveis = {
      'sfx_mode_switch.wav',
      'sfx_jarvis_takeover.wav',
      'sfx_jarvis_retake.wav',
    };
    return PlanoDeTroca(
      de: de,
      para: para,
      linha: linhaDe(de, para),
      duracao: limitada,
      sons: [
        for (final arquivo in para.sonsDaTroca)
          SomDaTroca(
            arquivo: arquivo,
            disponivel: disponiveis.contains(arquivo),
          ),
      ],
      origem: origem,
    );
  }
}

/// Reconhece a ordem de troca na fala ou no texto.
///
/// A regra é estreita de propósito: "ultron" sozinho pode ser pergunta sobre o
/// filme, então só conta quando vem como ordem ("modo Ultron", "Ultron,
/// assuma", "assuma o controle"). Pergunta com "o que é", "quem é" ou "como"
/// nunca troca.
class GatilhoDePersona {
  const GatilhoDePersona._();

  static final RegExp _ordemUltron = RegExp(
    r'(^|\b)(modo|ativar|ativa|ligar|liga|entrar no|entra no|iniciar|inicia)\s+'
    r'(o\s+)?ultron\b'
    r'|\bultron\b[,\s]+(assuma|assume|assume o controle|assuma o controle)'
    r'|(assuma|assume)\s+(o\s+)?controle\b',
    caseSensitive: false,
  );

  static final RegExp _ordemJarvis = RegExp(
    r'(^|\b)(modo|ativar|ativa|ligar|liga|voltar ao|volta ao|voltar para|'
    r'volta para|volta|volte|iniciar|inicia)\s+(o\s+|ao\s+)?jarvis\b'
    r'|\bjarvis\b[,\s]+(assuma|assume|retome|retoma)( o controle)?'
    r'|(volta|volte|retome|retoma)\s+(ao\s+)?controle\b',
    caseSensitive: false,
  );

  static final RegExp _pergunta = RegExp(
    r'\b(o que|quem|como|por que|porque|quando|onde)\b',
    caseSensitive: false,
  );

  /// Persona pedida, ou `null` quando a frase é outra coisa.
  static Persona? ler(String frase) {
    final limpo = frase.trim();
    if (limpo.isEmpty) return null;
    if (_pergunta.hasMatch(limpo) && !limpo.toLowerCase().startsWith('modo')) {
      return null;
    }
    if (_ordemUltron.hasMatch(limpo)) return Persona.ultron;
    if (_ordemJarvis.hasMatch(limpo)) return Persona.jarvis;
    return null;
  }
}

/// Estado da troca em andamento.
///
/// `ler` reconhece a ordem; `concluir` aplica a persona em [PersonaAtiva].
/// `pular` encerra o takeover já, mantendo a troca. `cancelar` desiste sem
/// trocar — a persona anterior continua no comando.
class TrocaDePersona {
  TrocaDePersona({Persona? inicial}) : _atual = inicial ?? PersonaAtiva.atual;

  Persona _atual;
  PlanoDeTroca? _plano;

  Persona get personaAtual => _atual;

  PlanoDeTroca? get plano => _plano;

  bool get emTransicao => _plano != null;

  /// Reconhece a ordem no texto e prepara o takeover.
  ///
  /// Devolve `null` quando a frase não é uma ordem ou quando a persona pedida
  /// já está no comando — nesse caso nada é desenhado.
  PlanoDeTroca? ler(
    String frase, {
    OrigemDaTroca origem = OrigemDaTroca.voz,
  }) {
    final destino = GatilhoDePersona.ler(frase);
    if (destino == null) return null;
    return iniciar(destino, origem: origem);
  }

  /// Prepara o takeover para [destino].
  PlanoDeTroca? iniciar(
    Persona destino, {
    OrigemDaTroca origem = OrigemDaTroca.voz,
  }) {
    if (destino == _atual) return null;
    final plano = PlanoDeTroca.entre(_atual, destino, origem: origem);
    _plano = plano;
    return plano;
  }

  /// Fim do takeover: a persona assume de verdade.
  ///
  /// Devolve o plano concluído (ou `null` quando não havia troca pendente). A
  /// memória do app não é tocada em nenhum momento.
  PlanoDeTroca? concluir() {
    final plano = _plano;
    if (plano == null) return null;
    _atual = plano.para;
    PersonaAtiva.definir(_atual);
    _plano = null;
    return plano;
  }

  /// Botão "pular": encerra o desenho e aplica a persona imediatamente.
  PlanoDeTroca? pular() => concluir();

  /// Desiste da troca sem trocar de persona.
  void cancelar() {
    _plano = null;
  }

  /// A troca nunca apaga conversa nem memória (regra do roteiro).
  static const bool preservaMemoria = true;

  /// Volta ao padrão para teste.
  void reiniciarParaTeste() {
    _atual = PersonaAtiva.atual;
    _plano = null;
  }
}

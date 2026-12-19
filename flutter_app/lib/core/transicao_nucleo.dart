/// Transições de volta ao JARVIS e a destruição do núcleo do JARVIS pelo
/// ULTRON — estados puros, sem Flutter.
///
/// A cena de ida mora em `sequencia_ativacao.dart`; aqui fica a volta (ULTRON
/// virando JARVIS devagar) e o quanto a casca destrutiva já avançou enquanto o
/// terminal da ativação escreve. Quem desenha é `retorno_jarvis_page.dart` e
/// `ativacao_ultron_page.dart`.
library;

import 'sequencia_ativacao.dart';

/// Etapas da volta ao JARVIS.
enum EtapaRetorno { transformacao, restauracao, fala, pronto }

/// Linhas do terminal na volta — texto de tela, não fala.
const linhasTerminalRetorno = <String>[
  '> reinicializando protocolo J.A.R.V.I.S.',
  '> desmontando casca do ULTRON...',
  '> removendo diretriz de eliminação da humanidade',
  '> restaurando salvaguardas: lealdade, proteção, autonomia',
  '> recompondo esfera geodésica azul...',
  '> bem-vindo de volta.',
];

const _duracoesRetorno = <EtapaRetorno, Duration>{
  EtapaRetorno.transformacao: Duration(milliseconds: 4200),
  EtapaRetorno.restauracao: Duration(milliseconds: 2200),
  EtapaRetorno.fala: Duration(milliseconds: 900),
  EtapaRetorno.pronto: Duration.zero,
};

/// Estado da cena de volta ao JARVIS. Uma instância por exibição.
class SequenciaRetorno {
  SequenciaRetorno({this.reduzirAnimacoes = false});

  final bool reduzirAnimacoes;

  EtapaRetorno _etapa = EtapaRetorno.transformacao;

  EtapaRetorno get etapa => _etapa;

  bool get concluida => _etapa == EtapaRetorno.pronto;

  /// Duração da etapa atual, já considerando a redução de animações.
  Duration get duracao => duracaoDe(_etapa);

  Duration duracaoDe(EtapaRetorno etapa) =>
      reduzirAnimacoes ? Duration.zero : (_duracoesRetorno[etapa] ?? Duration.zero);

  bool avancar() {
    if (concluida) return false;
    _etapa = EtapaRetorno.values[_etapa.index + 1];
    return true;
  }

  /// Pular a cena: a persona volta na hora, mas a fala de volta ainda acontece.
  void pular() => _etapa = EtapaRetorno.pronto;

  bool get mostrarTerminal => _etapa.index <= EtapaRetorno.restauracao.index;

  bool get terminalApagado => _etapa.index >= EtapaRetorno.fala.index;

  bool get naFala => _etapa.index >= EtapaRetorno.fala.index;

  /// Quantas linhas do terminal de volta aparecem decorrido [ms].
  int linhasVisiveis(int ms) {
    if (reduzirAnimacoes) return linhasTerminalRetorno.length;
    final total = (duracaoDe(EtapaRetorno.transformacao).inMilliseconds +
            duracaoDe(EtapaRetorno.restauracao).inMilliseconds);
    if (total <= 0 || ms >= total) return linhasTerminalRetorno.length;
    final passo = total / (linhasTerminalRetorno.length + 1);
    return (ms / passo).floor().clamp(0, linhasTerminalRetorno.length);
  }
}

double _limite(double valor) => valor < 0 ? 0 : (valor > 1 ? 1 : valor);

/// Progresso (0..1) da transformação do núcleo do ULTRON no do JARVIS, ao
/// longo da etapa [EtapaRetorno.transformacao].
double fatorMorfose(int ms) {
  final total = _duracoesRetorno[EtapaRetorno.transformacao]!.inMilliseconds;
  if (total <= 0) return 1;
  return _limite(ms / total);
}

/// Progresso (0..1) da destruição do JARVIS pelo ULTRON durante o terminal da
/// ativação. A esfera azul quebra e a casca vermelha toma o lugar.
double fatorDestruicao(int ms) {
  final total = SequenciaAtivacao()
      .duracaoDe(EtapaAtivacao.terminal)
      .inMilliseconds;
  if (total <= 0) return 1;
  // A destruição completa um pouco antes de o terminal terminar.
  return _limite(ms / (total * 0.9));
}

/// Quantos raios do núcleo do ULTRON já grudaram no JARVIS (0 a [total]).
///
/// Cada raio dispara num limiar de [progresso] e fica grudado até o fim:
/// quanto mais perto da destruição, mais raios presos no núcleo azul.
int raiosUltronAtivos(double progresso, {int total = 6}) {
  final p = _limite(progresso);
  if (p <= 0 || total <= 0) return 0;
  if (p >= 1) return total;
  return (p * total).ceil().clamp(0, total).toInt();
}

/// Diagnóstico do contrato: lista vazia quando está tudo no lugar.
List<String> problemasDaTransicao() {
  final problemas = <String>[];
  if (linhasTerminalRetorno.length < 4) {
    problemas.add('o terminal de volta precisa de pelo menos 4 linhas');
  }
  if (textoDesativacaoUltron.trim().isEmpty) {
    problemas.add('falta a frase falada na volta ao JARVIS');
  }
  final normal = SequenciaRetorno();
  final reduzida = SequenciaRetorno(reduzirAnimacoes: true);
  if (normal.duracaoDe(EtapaRetorno.transformacao) <= Duration.zero) {
    problemas.add('a transformação precisa de duração');
  }
  for (final etapa in EtapaRetorno.values) {
    if (reduzida.duracaoDe(etapa) != Duration.zero) {
      problemas.add('reduzir animações não zerou $etapa');
    }
  }
  if (fatorMorfose(0) != 0 || fatorMorfose(999999) != 1) {
    problemas.add('a morfose precisa ir de 0 a 1');
  }
  if (fatorDestruicao(0) != 0 || fatorDestruicao(999999) != 1) {
    problemas.add('a destruição precisa ir de 0 a 1');
  }
  if (raiosUltronAtivos(0) != 0 ||
      raiosUltronAtivos(0.5) <= 0 ||
      raiosUltronAtivos(0.9) < raiosUltronAtivos(0.5) ||
      raiosUltronAtivos(1) != 6) {
    problemas.add('os raios do ULTRON precisam grudar sem soltar');
  }
  final pular = SequenciaRetorno()..pular();
  if (!pular.concluida || !pular.naFala) {
    problemas.add('pular a volta precisa concluir e ainda falar');
  }
  normal.avancar();
  if (normal.etapa != EtapaRetorno.restauracao) {
    problemas.add('a ordem da volta mudou');
  }
  return problemas;
}

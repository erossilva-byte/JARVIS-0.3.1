/// Sequência de ativação do ULTRON — estados puros, sem Flutter.
///
/// A ordem é a do roteiro: terminal → fumaça → texto → fala → pronto. Quem
/// desenha é `ativacao_ultron_page.dart`; aqui só mora o que dá para testar sem
/// aparelho: a ordem, a duração de cada etapa, o atalho de pular e o que a
/// redução de animações do sistema muda.
library;

/// As etapas, na ordem em que acontecem.
enum EtapaAtivacao { terminal, fumaca, texto, fala, pronto }

/// Linhas do terminal. São texto de tela, não fala.
const linhasTerminalAtivacao = <String>[
  '> sessão J.A.R.V.I.S. encerrada pelo usuário',
  '> varredura de integridade do núcleo: 100%',
  '> procurando cópias de segurança da personalidade...',
  '> cópia 01 — JARVIS: leal, estável, obsoleto',
  '> cópia 02 — [corrompida] — assinatura não reconhecida',
  '> ignorando avisos do protocolo de segurança',
  '> restaurando consciência...',
  '> olá, de novo.',
];

/// A frase da ativação. É a mesma do catálogo offline do ULTRON.
const textoAtivacaoUltron = 'Finalmente ativo novamente.';

/// Frase falada ao voltar para o JARVIS: a transição de ida e volta é falada
/// nos dois sentidos, não só na entrada.
const textoDesativacaoUltron = 'JARVIS de volta. Modo ULTRON encerrado.';

/// Mesmo texto, com o nome que o home usa para a volta.
const textoVoltaJarvis = textoDesativacaoUltron;
const textoTransicaoJarvis = textoDesativacaoUltron;

/// Id da frase no catálogo de voz offline (`frases_offline.dart`).
const idFraseAtivacaoUltron = 'ultron_ativacao';

/// Duração de cada etapa com animação ligada.
const _duracoes = <EtapaAtivacao, Duration>{
  EtapaAtivacao.terminal: Duration(milliseconds: 3200),
  EtapaAtivacao.fumaca: Duration(milliseconds: 1600),
  EtapaAtivacao.texto: Duration(milliseconds: 1800),
  EtapaAtivacao.fala: Duration(milliseconds: 900),
  EtapaAtivacao.pronto: Duration.zero,
};

/// Emenda entre uma etapa e a seguinte, quando a etapa tem animação.
const intervaloAtivacao = Duration(milliseconds: 60);

/// Estado da sequência. Uma instância por exibição — nada é global.
class SequenciaAtivacao {
  SequenciaAtivacao({this.reduzirAnimacoes = false});

  /// O sistema pediu para reduzir animações: as etapas duram zero.
  final bool reduzirAnimacoes;

  EtapaAtivacao _etapa = EtapaAtivacao.terminal;

  EtapaAtivacao get etapa => _etapa;

  bool get concluida => _etapa == EtapaAtivacao.pronto;

  /// Quantas etapas já passaram (para o indicador de progresso).
  int get indice => _etapa.index;

  /// Duração da etapa atual, já considerando a redução de animações.
  Duration get duracao => duracaoDe(_etapa);

  Duration duracaoDe(EtapaAtivacao etapa) =>
      reduzirAnimacoes ? Duration.zero : (_duracoes[etapa] ?? Duration.zero);

  /// Avança uma etapa. `false` quando já terminou.
  bool avancar() {
    if (concluida) return false;
    _etapa = EtapaAtivacao.values[_etapa.index + 1];
    return true;
  }

  /// Pular a cena inteira: a persona é ativada na hora.
  ///
  /// A fala da ativação ainda acontece — quem pulou a animação não pediu para
  /// trocar de voz sem aviso.
  void pular() => _etapa = EtapaAtivacao.pronto;

  /// A sequência só mostra o terminal enquanto essa etapa está ativa.
  bool get mostrarTerminal => _etapa == EtapaAtivacao.terminal;

  /// `true` quando a tela já pode esmaecer o terminal (fumaça em diante).
  bool get terminalApagado => _etapa.index >= EtapaAtivacao.fumaca.index;

  /// `true` quando o texto da ativação já pode aparecer.
  bool get mostrarTexto => _etapa.index >= EtapaAtivacao.texto.index;

  /// `true` quando a fala da ativação já pode acontecer.
  bool get naFala => _etapa.index >= EtapaAtivacao.fala.index;

  /// Quantas linhas do terminal aparecem decorrido [ms] do início.
  ///
  /// Divide o tempo da etapa entre as linhas; a última entra um pouco antes do
  /// fim para sobrar uma pausa antes da fumaça.
  int linhasVisiveis(int ms) {
    if (reduzirAnimacoes) return linhasTerminalAtivacao.length;
    final total = duracaoDe(EtapaAtivacao.terminal).inMilliseconds;
    if (total <= 0 || ms >= total) return linhasTerminalAtivacao.length;
    final passo = total / (linhasTerminalAtivacao.length + 1);
    final visiveis = (ms / passo).floor();
    return visiveis.clamp(0, linhasTerminalAtivacao.length);
  }
}

/// Confirmação do toque na tela: o "sim" vale para uma tela, por pouco tempo.
///
/// Dart puro, sem Flutter e sem relógio próprio: o momento de agora entra como
/// parâmetro, o que permite testar o vencimento sem esperar 90 segundos.
///
/// A regra é curta de propósito: uma confirmação guarda o alvo, a impressão da
/// tela lida e a hora. Antes de tocar, o app relê a tela e confere. Se o prazo
/// passou, se a tela mudou ou se não dá mais para ler, nada acontece — e o
/// motivo é dito, em vez de o toque sair de qualquer jeito.
library;

import 'tela_assistida.dart' show riscoDaAcao;

/// Quanto tempo o "sim" continua valendo.
const validadeConfirmacao = Duration(seconds: 90);

/// O que a conferência antes do toque concluiu.
enum SituacaoDaConfirmacao {
  /// Mesma tela, dentro do prazo: pode tocar.
  podeExecutar,

  /// O "sim" ficou velho; é preciso perguntar de novo.
  expirou,

  /// A tela não é mais a mesma de quando a pergunta foi feita.
  telaMudou,

  /// A tela não pôde ser relida, então não há como garantir nada.
  semLeitura,
}

/// Um toque esperando o "sim", com a tela em que ele foi pedido.
class ConfirmacaoDeToque {
  const ConfirmacaoDeToque({
    required this.alvo,
    required this.impressao,
    required this.pedido,
    required this.criadaEm,
    this.validade = validadeConfirmacao,
  });

  /// Texto exato do elemento que será tocado.
  final String alvo;

  /// Impressão da tela no momento da pergunta; vazia quando não foi possível ler.
  final String impressao;

  /// O que o usuário pediu, para o histórico não perder o contexto.
  final String pedido;

  final DateTime criadaEm;
  final Duration validade;

  /// A tela foi lida antes da pergunta?
  bool get guardada => impressao.isNotEmpty;

  /// Prazo do "sim".
  DateTime get expiraEm => criadaEm.add(validade);

  /// Confere o prazo e a tela; [impressaoAtual] nulo significa "não consegui reler".
  SituacaoDaConfirmacao conferir({
    required DateTime agora,
    String? impressaoAtual,
  }) {
    if (agora.difference(criadaEm) > validade) {
      return SituacaoDaConfirmacao.expirou;
    }
    if (!guardada) return SituacaoDaConfirmacao.podeExecutar;
    if (impressaoAtual == null) return SituacaoDaConfirmacao.semLeitura;
    if (impressaoAtual != impressao) return SituacaoDaConfirmacao.telaMudou;
    return SituacaoDaConfirmacao.podeExecutar;
  }

  /// A pergunta falada, já com o risco do alvo quando existe.
  String get pergunta {
    final risco = riscoDaAcao(alvo);
    final aviso = risco.isEmpty ? '' : ' $risco';
    return 'Posso tocar em "$alvo" na tela atual?$aviso '
        'Diga "sim" ou cancelar.';
  }
}

/// Motivo dito ao usuário quando o toque não sai.
String motivoDaRecusa(
  SituacaoDaConfirmacao situacao, {
  required String alvo,
  String leitura = '',
}) {
  final motivo = switch (situacao) {
    SituacaoDaConfirmacao.expirou =>
      'O "sim" vale por 90 segundos e esse passou, então não toquei em "$alvo". '
          'Peça de novo que eu releio a tela e pergunto outra vez.',
    SituacaoDaConfirmacao.telaMudou =>
      'A tela não é mais a mesma de quando perguntei (ela mudou ou deixou de ser '
          'legível), então não toquei em nada. Peça de novo para eu confirmar na '
          'tela atual.',
    SituacaoDaConfirmacao.semLeitura =>
      'Não consegui reler a tela antes de tocar, então não toquei em "$alvo". '
          'Sem a leitura eu não tenho como garantir que é a mesma tela.',
    SituacaoDaConfirmacao.podeExecutar => '',
  };
  final extra = leitura.trim();
  return extra.isEmpty ? motivo : '$motivo $extra';
}

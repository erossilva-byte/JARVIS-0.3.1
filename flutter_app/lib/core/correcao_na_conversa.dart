/// Negação e correção na conversa — bloco 207 (Fase 2, item 5 do roteiro).
///
/// `entendimento.dart` já sabia ler “não, cancela”, “errado, era pra Ana” e
/// “de novo”, mas ninguém chamava essa leitura: a conversa mandava tudo para o
/// provedor. Aqui a leitura ganha uma porta segura:
///
/// - só frases curtas de cancelamento (“não, cancela”, “deixa pra lá”) viram
///   correção; “cancela a música” continua sendo o comando de parar a música;
/// - “de novo” só vale como pedido puro de repetição; “toca de novo” continua
///   sendo o comando de música;
/// - “errado, era pra Ana” / “era pra Ana” / “quis dizer Ana” só vale quando a
///   frase **começa** pelo marcador de correção, e devolve o nome novo.
///
/// Sem toque pendente, cancelar não finge que cancelou algo: a frase diz que
/// não há nada pendente. Dart puro, sem Flutter.
library;

import 'entendimento.dart';
import 'lexico.dart';

/// O que fazer com a correção lida.
enum AcaoDaCorrecao {
  /// Havia um toque esperando o “sim”: cancela sem tocar em nada.
  cancelarPendente,

  /// Não havia nada pendente para cancelar.
  nadaParaCancelar,

  /// Repetir a última resposta do JARVIS.
  repetirResposta,

  /// O usuário disse o destino certo; pedir o pedido de novo com esse nome.
  corrigirDestino,
}

/// Correção reconhecida pela conversa.
class CorrecaoDaConversa {
  const CorrecaoDaConversa(this.acao, {this.alvo = ''});

  final AcaoDaCorrecao acao;

  /// Nome novo, normalizado, quando [acao] é [AcaoDaCorrecao.corrigirDestino].
  final String alvo;

  /// Frase falada e escrita na conversa. [ultimaResposta] entra na repetição.
  String frase({String? ultimaResposta}) => switch (acao) {
        AcaoDaCorrecao.cancelarPendente => 'Cancelado: não faço nada.',
        AcaoDaCorrecao.nadaParaCancelar =>
          'Não há nada pendente para cancelar.',
        AcaoDaCorrecao.repetirResposta =>
          (ultimaResposta == null || ultimaResposta.trim().isEmpty)
              ? 'Ainda não falei nada para repetir.'
              : ultimaResposta,
        AcaoDaCorrecao.corrigirDestino =>
          'Entendi: era para $alvo. Diga o pedido de novo com esse nome.',
      };
}

final _cancelarCurto = RegExp(
  r'^(?:nao[, ]+)?(?:cancela|cancelar|cancela isso|cancelar isso|'
  r'deixa(?: para)? la|deixa|esquece(?: isso)?|aborta|abortar|'
  r'nao quero|pare)$',
);

final _repeticaoPura = RegExp(
  r'^(?:jarvis[, ]+)?(?:de novo|repete|repete isso|repete de novo|'
  r'repetir|repita|fala de novo|outra vez)$',
);

final _correcaoDeDestino = RegExp(
  r'^(?:errado[, ]+)?(?:era (?:para|pro)|quis dizer|o certo (?:e|era)|'
  r'na verdade (?:e|era)) .+$',
);

/// Lê [texto] como correção da conversa, ou devolve `null` para a frase seguir
/// o caminho normal (comandos, telas, aparelho e provedor).
///
/// [temPendente] diz se há um toque esperando o “sim”.
CorrecaoDaConversa? lerCorrecaoDaConversa(
  String texto, {
  required bool temPendente,
}) {
  final limpo = Lexico.normalizarFala(texto);
  if (limpo.isEmpty) return null;
  final correcao = lerCorrecao(texto);
  if (correcao == null) return null;

  switch (correcao.tipo) {
    case TipoDeCorrecao.cancelar:
      if (!_cancelarCurto.hasMatch(limpo)) return null;
      return CorrecaoDaConversa(temPendente
          ? AcaoDaCorrecao.cancelarPendente
          : AcaoDaCorrecao.nadaParaCancelar);
    case TipoDeCorrecao.repetir:
      if (!_repeticaoPura.hasMatch(limpo)) return null;
      return const CorrecaoDaConversa(AcaoDaCorrecao.repetirResposta);
    case TipoDeCorrecao.corrigirDestino:
      if (!_correcaoDeDestino.hasMatch(limpo)) return null;
      final alvo = correcao.alvo.trim();
      if (alvo.isEmpty) return null;
      // “era pra mim” não diz para quem: não é correção de destino.
      if (const {'mim', 'mim mesmo', 'mim mesma', 'voce', 'ti', 'isso'}
          .contains(alvo)) {
        return null;
      }
      return CorrecaoDaConversa(
        AcaoDaCorrecao.corrigirDestino,
        alvo: alvo,
      );
  }
}

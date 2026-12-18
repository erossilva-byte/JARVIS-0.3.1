/// Ligação quando a permissão de telefone é negada (roteiro, Fase 1, item 4.2).
///
/// O roteiro pede: “Se `CALL_PHONE` negada: cair para `ACTION_DIAL` avisando
/// que só abriu o discador (nunca fingir que ligou).” Quem pede a permissão,
/// abre o discador e devolve a resposta é o Android (`JarvisAparelho`). Aqui
/// só se lê a situação que ele devolveu e se monta a frase — sem inventar
/// chamada.
///
/// Dart puro: sem Flutter, sem Android e sem relógio.
library;

import 'aparelho.dart' show ResultadoAparelho;
import 'texto_vivo.dart';

/// O que o Android fez com o pedido de ligação.
enum SituacaoDaLigacao {
  /// O Android discou (`ACTION_CALL`).
  discou,

  /// A permissão de telefone foi negada; só o discador foi aberto.
  discador,

  /// A permissão de telefone foi negada e o discador não abriu.
  discadorIndisponivel,

  /// O Android não ligou e explicou o motivo (contato, chip, erro).
  recusaDoAndroid,

  /// O Android informou uma situação desconhecida.
  desconhecida,
}

/// Lê a situação da resposta do Android, sem inventar o que não veio.
///
/// Sem `situacao`, um `ok` verdadeiro vale como discou: no Android antigo o
/// `ok` de "ligar" só saía depois do `ACTION_CALL`. Com `ok` falso, a frase
/// devolve a mensagem do próprio Android.
SituacaoDaLigacao situacaoDaLigacao(ResultadoAparelho resultado) {
  final bruto = resultado.detalhes['situacao'];
  final chave = bruto is String ? bruto.trim().toLowerCase() : '';
  return switch (chave) {
    'discou' => SituacaoDaLigacao.discou,
    'discador' => SituacaoDaLigacao.discador,
    'sem_discador' => SituacaoDaLigacao.discadorIndisponivel,
    'recusada' => SituacaoDaLigacao.recusaDoAndroid,
    '' => resultado.ok
        ? SituacaoDaLigacao.discou
        : SituacaoDaLigacao.recusaDoAndroid,
    _ => SituacaoDaLigacao.desconhecida,
  };
}

/// Só é verdadeiro quando o Android discou de verdade.
bool ligacaoConfirmada(SituacaoDaLigacao situacao) =>
    situacao == SituacaoDaLigacao.discou;

/// Frase curta da situação, sem ponto no fim, para entrar no meio do relato.
String explicacaoDaLigacao(SituacaoDaLigacao situacao) => switch (situacao) {
      SituacaoDaLigacao.discou => 'o Android confirmou a discagem',
      SituacaoDaLigacao.discador =>
        'a permissão de telefone foi negada; só abri o discador',
      SituacaoDaLigacao.discadorIndisponivel =>
        'a permissão de telefone foi negada e o discador não abriu',
      SituacaoDaLigacao.recusaDoAndroid =>
        'o Android não ligou e não explicou o motivo',
      SituacaoDaLigacao.desconhecida =>
        'o Android não confirmou a ligação',
    };

/// Dica de uma frase quando falta toque ou autorização; vazia quando a
/// ligação já está confirmada.
String dicaParaLigar(SituacaoDaLigacao situacao) => switch (situacao) {
      SituacaoDaLigacao.discador =>
        comPersona('Toque em ligar no discador, ou autorize a permissão de telefone ' 'do JARVIS para eu ligar sozinho.'),
      SituacaoDaLigacao.discadorIndisponivel =>
        comPersona('Autorize a permissão de telefone do JARVIS em Ajustes › Apps › ' 'JARVIS Nova › Permissões.'),
      SituacaoDaLigacao.desconhecida =>
        'Confira o discador do aparelho.',
      _ => '',
    };

/// Frase completa dita ao usuário sobre a ligação pedida.
///
/// [mensagem] é a resposta do Android. Quando ele recusou com motivo próprio
/// (contato não achado, chip inexistente, erro), a frase devolve exatamente o
/// que ele respondeu; quando discou, é a mensagem dele se vier, senão a frase
/// curta do núcleo.
String relatarLigacao({
  required SituacaoDaLigacao situacao,
  required String destino,
  String mensagem = '',
}) {
  final alvo = destino.trim().isEmpty ? 'o contato' : destino.trim();
  final dita = mensagem.trim();
  if (situacao == SituacaoDaLigacao.recusaDoAndroid) {
    return dita.isEmpty ? 'Não consegui ligar para $alvo.' : dita;
  }
  final explicacao = explicacaoDaLigacao(situacao);
  final dica = dicaParaLigar(situacao);
  final corpo = switch (situacao) {
    SituacaoDaLigacao.discou =>
      dita.isEmpty ? 'Discando para $alvo.' : dita,
    SituacaoDaLigacao.discador =>
      'A permissão de telefone foi negada, então não liguei para $alvo. '
          'Abri o discador; toque em ligar para completar.',
    SituacaoDaLigacao.discadorIndisponivel =>
      'A permissão de telefone foi negada e não consegui abrir o discador '
          'para $alvo.',
    _ => 'Não liguei para $alvo: $explicacao.',
  };
  return dica.isEmpty ? corpo : '$corpo $dica';
}

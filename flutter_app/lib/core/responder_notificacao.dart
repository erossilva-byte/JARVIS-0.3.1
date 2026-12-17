/// Responder pela última notificação — bloco 204 (Fase 4 do roteiro).
///
/// O roteiro lista, entre as sugestões extras da pílula, “responder última
/// notificação (abre RemoteInput)”. O Android já tem o caminho de resposta
/// direta (`JarvisNotificacaoListener.responder`, que usa a notificação
/// respondível mais recente quando a chave vem vazia) e a tela do aparelho já
/// tem o diálogo de resposta; faltavam o botão na pílula e a frase de voz
/// “responde a última dizendo que…”, que o léxico já reconhecia mas ninguém
/// executava.
///
/// Aqui fica a regra, em Dart puro: qual pedido é de responder a notificação,
/// qual app foi citado, qual texto vai na resposta e o relato honesto conforme
/// exista ou não notificação com campo de resposta. Sem texto, o pedido não
/// vira resposta: a frase pede o texto em vez de mandar ao provedor.
///
/// Dart puro: quem fala com o Android é `services/tarefas_da_voz.dart` e
/// `services/acoes_da_pilula_service.dart`.
library;

import 'aparelho.dart';

/// Frase dita quando falta o texto da resposta.
const String faltaTextoParaResponder =
    'Diga o texto da resposta. Por exemplo: “responde a última dizendo que já vou”.';

/// Frase dita quando nenhuma notificação aceita resposta direta agora.
const String semNotificacaoParaResponder =
    'Nenhuma notificação aceita resposta direta agora. '
    'Abra o aplicativo para responder.';

/// Frase dita quando não deu para ler as notificações do aparelho.
const String falhaAoLerNotificacoes =
    'Não consegui ler as notificações agora.';

class PedidoRespostaNotificacao {
  const PedidoRespostaNotificacao({
    required this.texto,
    this.app,
  });

  /// Texto que vai no campo de resposta; vazio quando a pessoa não disse.
  final String texto;

  /// App de mensagem citado no pedido, se houver.
  final AppMensagem? app;

  /// Pacote do app citado; vazio vale a notificação respondível mais recente
  /// de qualquer aplicativo.
  String get pacote => app?.pacote ?? '';

  bool get pronto => texto.trim().isNotEmpty;

  String get resumo {
    final alvo = app?.nome;
    final base = alvo == null
        ? 'responder a última notificação'
        : 'responder a notificação do $alvo';
    if (!pronto) return base;
    return '$base: "$texto"';
  }
}

/// Relato do toque “Responder” da pílula, conforme a notificação encontrada.
String relatoDaRespostaNaPilula(NotificacaoAparelho? alvo) {
  if (alvo == null) return semNotificacaoParaResponder;
  return 'Abri o aparelho para responder a notificação do ${alvo.app}.';
}

const _de = 'áàâãäéèêëíìîïóòôõöúùûüç';
const _para = 'aaaaaeeeeiiiiooooouuuuc';

String _normalizar(String texto) {
  final saida = StringBuffer();
  for (final rune in texto.toLowerCase().runes) {
    final caractere = String.fromCharCode(rune);
    final indice = _de.indexOf(caractere);
    saida.write(indice < 0 ? caractere : _para[indice]);
  }
  return saida.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

final _verbo = RegExp(
  r'\b(responde|responder|responda)\b',
  caseSensitive: false,
);

final _pedeNotificacao = RegExp(
  r'\b(notificacao|ultima|mensagem|ela|aquela)\b',
);

final _pergunta = RegExp(r'^(como|por que|porque|quando|quem|onde|qual|o que)\b');

final _marcador = RegExp(
  r'\b(?:dizendo(?:\s+que)?|falando(?:\s+que)?|respondendo(?:\s+que)?|'
  r'com\s+o\s+texto|texto|que)\b|:',
  caseSensitive: false,
);

/// Interpreta “responde a última dizendo que já vou” e variações.
///
/// Devolve `null` quando o texto não é pedido de responder a notificação —
/// inclusive perguntas (“como respondo a notificação?”) e frases sem o verbo
/// responder. Quando é o pedido mas falta o texto, devolve o pedido vazio
/// ([PedidoRespostaNotificacao.pronto] falso) para o executor pedir o texto.
PedidoRespostaNotificacao? interpretarRespostaNotificacao(String texto) {
  final original = texto.trim();
  if (original.isEmpty) return null;
  final limpo = _normalizar(original);
  if (_pergunta.hasMatch(limpo)) return null;
  final verbo = _verbo.firstMatch(limpo);
  if (verbo == null) return null;
  // Precisa falar de notificação, última mensagem ou “ela”: “responde para a
  // Ana” não é resposta direta pela notificação.
  if (!_pedeNotificacao.hasMatch(limpo.substring(verbo.end))) return null;

  final achado = _marcador.firstMatch(original.substring(verbo.end));
  var corpo = achado == null
      ? ''
      : original.substring(verbo.end + achado.end);
  corpo = corpo.replaceFirst(RegExp(r'^[:,\-–—\s]+'), '').trim();
  corpo = corpo.replaceFirst(RegExp(r'^que\s+', caseSensitive: false), '').trim();
  corpo = corpo.replaceAll(RegExp(r'[\s.!?,;]+$'), '').trim();

  return PedidoRespostaNotificacao(
    texto: corpo,
    app: appMensagemCitado(original),
  );
}

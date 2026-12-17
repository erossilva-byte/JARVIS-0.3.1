/// Silêncio temporizado pela pílula do topo — bloco 198 (Fase 4 do roteiro).
///
/// O roteiro lista, entre as sugestões extras da pílula, “silenciar por 15/30/60
/// min”. O botão de silêncio comum zera o volume até você desmutar; sem um prazo
/// o aparelho fica mudo até alguém lembrar, e a pílula não tinha como oferecer o
/// temporizado.
///
/// Aqui mora a regra, em Dart puro:
/// - as três opções que a pílula oferece (15, 30 e 60 minutos);
/// - a frase que cada botão vira, igual à que a pessoa falaria
///   (“silencia por 15 minutos”), para passar pelo mesmo interpretador;
/// - a leitura do pedido falado/escrito, inclusive em horas (“silencia por 1
///   hora” vira 60 minutos), com negação e “silencia a música” de fora;
/// - o estado do silêncio (minutos, início, fim e quanto falta).
///
/// Quem zera e restaura o volume é o Android (`JarvisComandos.volume`), que
/// recebe `duracaoMinutos`. Nada aqui promete que o som volta se o aparelho
/// matar o app nesse meio-tempo — isso é limite declarado do bloco.
library;

import 'lexico.dart';

/// As opções de tempo que a pílula mostra no painel.
const List<int> opcoesDeSilencioMin = [15, 30, 60];

/// Rótulo curto de uma opção: `15 min`, `30 min`, `1 h`.
String rotuloDoSilencio(int minutos) {
  if (minutos >= 60 && minutos % 60 == 0) return '${minutos ~/ 60} h';
  return '$minutos min';
}

/// Frase que o botão da pílula manda ao executor, igual à fala da pessoa.
String pedidoDeSilencioTemporizado(int minutos) =>
    'silencia por $minutos minutos';

/// Quantos minutos de silêncio o pedido quer, ou `null` quando não é temporizado.
///
/// Aceita “silencia/silenciar/silencie/mudo/mutar” seguido de um número com
/// unidade (min, minuto(s), h, hora(s)). Negação (“não silencia por 15 minutos”)
/// e valores fora de 1 minuto a 24 horas ficam de fora; “silencia a música” não
/// tem número e não é silêncio temporizado — continua sendo pausa da música.
int? minutosDeSilencioDoPedido(String texto) {
  final limpo = Lexico.limpar(texto);
  if (limpo.isEmpty) return null;
  if (RegExp(r'^(?:nao|nunca)\b').hasMatch(limpo)) return null;
  // “silencia a música por 3 minutos” é pausa da música, não mudo do aparelho.
  if (RegExp(r'\bmusica\b').hasMatch(limpo)) return null;
  final achado = RegExp(
    r'\b(?:silencia|silenciar|silencie|mudo|mutar)\b.*?'
    r'\b(\d{1,3})\s*(min|minuto|minutos|h|hora|horas)\b',
  ).firstMatch(limpo);
  if (achado == null) return null;
  final valor = int.parse(achado.group(1)!);
  final unidade = achado.group(2)!;
  final minutos = unidade.startsWith('h') ? valor * 60 : valor;
  if (minutos <= 0 || minutos > 1440) return null;
  return minutos;
}

/// Um silêncio com prazo: quando começou, quanto dura e quando acaba.
class SilencioTemporizado {
  const SilencioTemporizado({required this.minutos, required this.inicio});

  /// Duração pedida, em minutos (sempre maior que zero).
  final int minutos;

  /// Momento em que o volume foi zerado.
  final DateTime inicio;

  /// Momento em que o som deve voltar.
  DateTime get fim => inicio.add(Duration(minutes: minutos));

  /// Rótulo curto para o painel (`15 min`, `1 h`).
  String get rotulo => rotuloDoSilencio(minutos);

  /// Ainda está no prazo?
  bool estaAtivo(DateTime agora) => agora.isBefore(fim);

  /// Quanto falta até o som voltar; zero quando já acabou.
  Duration restante(DateTime agora) {
    final falta = fim.difference(agora);
    return falta.isNegative ? Duration.zero : falta;
  }

  /// Monta o silêncio a partir do pedido, ou `null` quando não é temporizado.
  static SilencioTemporizado? dePedido(
    String texto, {
    required DateTime agora,
  }) {
    final minutos = minutosDeSilencioDoPedido(texto);
    if (minutos == null) return null;
    return SilencioTemporizado(minutos: minutos, inicio: agora);
  }

  Map<String, Object?> paraMapa() => {
        'minutos': minutos,
        'inicioMs': inicio.millisecondsSinceEpoch,
        'fimMs': fim.millisecondsSinceEpoch,
      };

  static SilencioTemporizado? deMapa(Object? dados) {
    if (dados is! Map) return null;
    final minutos = dados['minutos'];
    final inicio = dados['inicioMs'];
    if (minutos is! num || inicio is! num) return null;
    final duracao = minutos.toInt();
    if (duracao <= 0) return null;
    return SilencioTemporizado(
      minutos: duracao,
      inicio: DateTime.fromMillisecondsSinceEpoch(inicio.toInt()),
    );
  }
}

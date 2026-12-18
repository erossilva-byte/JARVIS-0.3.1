/// A confirmação sonora da palavra de ativação — Fase 6.
///
/// O roteiro pede uma confirmação **distinta por conjunto**, para a pessoa saber
/// qual assistente acordou antes de falar. Sem isso, o mesmo bipe serve para os
/// dois modos e o ouvido não distingue JARVIS de ULTRON.
///
/// O desenho:
/// - JARVIS: dois bipes curtos e agudos (o tom educado de sempre);
/// - ULTRON: um único toque curto e grave (seco, sem repetição).
///
/// O Android toca os tons com `ToneGenerator`, que não aceita frequência livre:
/// o núcleo guarda o **desenho** (quantos toques, duração e pausa) e o serviço
/// escolhe o tom do sistema que combina — dois bipes no JARVIS, um alerta curto
/// no ULTRON. Nada aqui promete um som que o aparelho não tem.
///
/// Dart puro: testável sem emulador.
library;

import 'persona.dart';

/// Um toque do desenho.
class TomDaConfirmacao {
  const TomDaConfirmacao({
    required this.perfil,
    required this.duracaoMs,
    required this.pausaDepoisMs,
  });

  /// `beep` (curto e agudo) ou `alerta` (curto e grave).
  final String perfil;
  final int duracaoMs;

  /// Silêncio depois deste toque, antes do próximo.
  final int pausaDepoisMs;

  bool get valido => duracaoMs > 0 && pausaDepoisMs >= 0;
}

/// Desenho da confirmação de cada persona.
class ConfirmacaoDaAtivacao {
  const ConfirmacaoDaAtivacao._();

  /// Dois bipes: o JARVIS avisa duas vezes, sem pressa.
  static const List<TomDaConfirmacao> jarvis = [
    TomDaConfirmacao(perfil: 'beep', duracaoMs: 70, pausaDepoisMs: 80),
    TomDaConfirmacao(perfil: 'beep', duracaoMs: 70, pausaDepoisMs: 0),
  ];

  /// Um alerta curto: o ULTRON não repete.
  static const List<TomDaConfirmacao> ultron = [
    TomDaConfirmacao(perfil: 'alerta', duracaoMs: 110, pausaDepoisMs: 0),
  ];

  /// Desenho da persona em vigor.
  static List<TomDaConfirmacao> de(Persona persona) =>
      persona == Persona.ultron ? ultron : jarvis;

  /// Duração total do desenho, em milissegundos.
  static int duracaoTotal(Persona persona) {
    var total = 0;
    for (final tom in de(persona)) {
      total += tom.duracaoMs + tom.pausaDepoisMs;
    }
    return total;
  }

  /// Quantos toques a persona faz.
  static int toques(Persona persona) => de(persona).length;

  /// Os dois desenhos são diferentes? É o que a Fase 6 exige.
  static bool distintas() {
    if (jarvis.length != ultron.length) return true;
    for (var i = 0; i < jarvis.length; i++) {
      if (jarvis[i].perfil != ultron[i].perfil) return true;
      if (jarvis[i].duracaoMs != ultron[i].duracaoMs) return true;
      if (jarvis[i].pausaDepoisMs != ultron[i].pausaDepoisMs) return true;
    }
    return false;
  }

  /// Frase curta para a tela de ativação e o contrato.
  static String descricao(Persona persona) {
    if (persona == Persona.ultron) {
      return 'ULTRON: um toque curto e grave, sem repetição.';
    }
    return 'JARVIS: dois bipes curtos, com uma pausa entre eles.';
  }

  /// O desenho cabe num tempo razoável para não atrasar a escuta?
  ///
  /// Acima de 400 ms a confirmação atrapalharia o microfone que já vai abrir.
  static bool cabeNoTempo(Persona persona) => duracaoTotal(persona) <= 400;
}

/// Detector híbrido — Fase 3 (combina KWS + ASR pt-BR).
///
/// Regras puras de combinação: o KWS é o gatilho principal (rápido, barato);
/// o ASR pt-BR confirma a grafia e reduz falso positivo. O resultado final
/// só acorda quando os dois concordam (ou quando o KWS é forte o suficiente
/// sozinho). Nunca acorda por voz insegura.
///
/// Dart puro, testável sem emulador.
library;

import 'grafias_ultron.dart' show GrafiasUltron;

enum ResultadoDetector {
  acordar,
  ignorar,
  confirmarComAsr,
}

class DetectorHibrido {
  const DetectorHibrido._();

  /// Limiar mínimo de confiança do KWS para acordar sozinho (sem ASR).
  static const double limiarKwsSozinho = 0.85;

  /// KWS confiável (≥ limiar) → acorda; caso contrário pede confirmação ASR.
  static ResultadoDetector porKws(double confiancaKws) {
    if (confiancaKws.isNaN || confiancaKws.isInfinite) return ResultadoDetector.ignorar;
    if (confiancaKws >= limiarKwsSozinho) return ResultadoDetector.acordar;
    if (confiancaKws >= 0.5) return ResultadoDetector.confirmarComAsr;
    return ResultadoDetector.ignorar;
  }

  /// Combina KWS e ASR: acorda só se o ASR confirma a grafia do ULTRON.
  static ResultadoDetector combinar({
    required double confiancaKws,
    required String? grafiaAsr,
  }) {
    final decisaoKws = porKws(confiancaKws);
    if (decisaoKws == ResultadoDetector.acordar) return ResultadoDetector.acordar;
    if (decisaoKws == ResultadoDetector.ignorar) return ResultadoDetector.ignorar;
    // KWS pede confirmação: ASR precisa confirmar a grafia.
    if (grafiaAsr != null && GrafiasUltron.aceita(grafiaAsr)) {
      return ResultadoDetector.acordar;
    }
    return ResultadoDetector.ignorar;
  }

  /// Texto de log curto.
  static String resumo(ResultadoDetector r) {
    switch (r) {
      case ResultadoDetector.acordar:
        return 'acordar';
      case ResultadoDetector.ignorar:
        return 'ignorar';
      case ResultadoDetector.confirmarComAsr:
        return 'confirmar com ASR';
    }
  }
}

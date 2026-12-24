/// Refinamentos do locutor — Fase 3 (qualidade, limiar mínimo, fallback PIN).
///
/// A Fase 2 definiu a comparação de voz. A Fase 3 adiciona:
/// - verificação de qualidade mínima do áudio antes de cadastrar/comparar;
/// - limiar mínimo não pode ser baixado abaixo de um piso (evita aceitar
///   qualquer voz);
/// - fallback para PIN quando a voz não confirma (nunca acorda por voz
///   insegura).
///
/// Dart puro, testável sem emulador.
library;

import 'locutor.dart' show RegraLocutor;

class LocutorFase3 {
  const LocutorFase3._();

  /// Duração mínima de áudio aceita (ms). Abaixo disso, inconclusivo.
  static const int duracaoMinimaMs = 800;

  /// Energia mínima (RMS) para considerar que há voz e não só silêncio.
  static const double energiaMinima = 0.01;

  /// Piso absoluto do limiar: nem com controle o usuário pode ir abaixo disso.
  static const double limiarPiso = 0.50;

  /// Texto do fallback para PIN.
  static const String textoFallbackPin =
      'A voz não confirmou quem fala. Digite o PIN para acordar o assistente.';

  /// O áudio tem qualidade suficiente para cadastrar/comparar?
  static bool audioQualidadeOk({
    required int duracaoMs,
    required double energiaRms,
  }) {
    if (duracaoMs < duracaoMinimaMs) return false;
    if (energiaRms.isNaN || energiaRms.isInfinite) return false;
    if (energiaRms < energiaMinima) return false;
    return true;
  }

  /// Limiar final: piso + faixa segura da Fase 2, arredondado ao passo.
  static double limiarFinal(double valor) {
    final comPiso = valor < limiarPiso ? limiarPiso : valor;
    return RegraLocutor.limiarComPasso(comPiso);
  }

  /// Decisão final com qualidade e fallback para PIN.
  static ResultadoLocutorFinal decidir({
    required bool audioOk,
    required double? similaridade,
    double limiar = RegraLocutor.limiarPadrao,
  }) {
    if (!audioOk) {
      return ResultadoLocutorFinal.inconclusivoPedirPin;
    }
    final seguro = limiarFinal(limiar);
    final sim = similaridade;
    if (sim == null || sim.isNaN) {
      return ResultadoLocutorFinal.inconclusivoPedirPin;
    }
    if (sim >= seguro) return ResultadoLocutorFinal.compativel;
    return ResultadoLocutorFinal.inconclusivoPedirPin;
  }
}

/// Resultado final do locutor na Fase 3.
enum ResultadoLocutorFinal {
  compativel,
  inconclusivoPedirPin,
}

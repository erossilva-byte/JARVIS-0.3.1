/// Portão de energia por RMS adaptativo — Fase 2, bloco 2D.
///
/// Espelho em Dart puro do `PortaoDeEnergia` de `JarvisPortaoVoz.kt`: decide se
/// um bloco PCM 16 bits tem fala, acompanhando devagar o piso de ruído do
/// ambiente. Sem histerese o portão ficaria piscando no fim de cada sílaba.
///
/// Não abre microfone nem usa Flutter: dá para testar com blocos sintéticos
/// (silêncio, fala, silêncio). A regra é a mesma do Kotlin.
library;

import 'dart:math' as math;

class PortaoDeEnergia {
  PortaoDeEnergia({this.taxa = 16000});

  /// Piso inicial de ruído (0.006 ≈ -44 dBFS).
  static const double ruidoInicial = 0.006;

  /// Piso mínimo; silêncio digital absoluto não deixa o limiar em zero.
  static const double ruidoMinimo = 0.004;

  /// Acima de 3x o ruído ambiente, conta como fala.
  static const double fatorAbertura = 3.0;

  /// Com o portão aberto, basta passar de 1,8x o ruído.
  static const double fatorFechamento = 1.8;

  /// Teto do piso aprendido: ambiente muito barulhento não vira surdo.
  static const double ruidoMaximo = 0.04;

  /// Suavização do piso de ruído (só no silêncio).
  static const double alfaRuido = 0.05;

  final int taxa;

  /// Verdadeiro quando o último bloco manteve o portão aberto.
  bool abriu = false;

  /// Silêncio seguido, em milissegundos, desde o último bloco com fala.
  int silencioMs = 0;

  /// Piso de ruído aprendido até agora.
  double ruido = ruidoInicial;

  /// Portão fechado?
  bool get fechou => !abriu;

  /// Processa um bloco PCM 16 bits (mono, na taxa do construtor).
  ///
  /// Devolve true quando o bloco conta como fala. Não aloca por bloco: só soma
  /// quadrados e atualiza o estado.
  bool temFala(List<int> bloco) {
    if (bloco.isEmpty || taxa <= 0) return false;
    var soma = 0.0;
    for (final amostra in bloco) {
      final x = amostra / 32768.0;
      soma += x * x;
    }
    final rms = math.sqrt(soma / bloco.length).toDouble();
    final quadroMs = math.max(1, bloco.length * 1000 ~/ taxa);
    final limiarAbre = math.max(ruidoMinimo, ruido * fatorAbertura);
    final limiarFecha = math.max(ruidoMinimo * 0.8, ruido * fatorFechamento);
    if (rms >= limiarAbre || (abriu && rms >= limiarFecha)) {
      abriu = true;
      silencioMs = 0;
      return true;
    }
    silencioMs += quadroMs;
    abriu = false;
    ruido = math.min(ruidoMaximo, ruido * (1 - alfaRuido) + rms * alfaRuido);
    if (ruido < ruidoMinimo) ruido = ruidoMinimo;
    return false;
  }

  /// Volta ao estado inicial depois de um trecho descartado ou avaliado.
  void reiniciar() {
    abriu = false;
    silencioMs = 0;
    ruido = ruidoInicial;
  }
}

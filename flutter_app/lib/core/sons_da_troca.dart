/// Sons do takeover entre personas — Fase 5.4 do roteiro.
///
/// O JARVIS e o ULTRON têm sons próprios; os três arquivos ficam em
/// `assets/sons/`, empacotados no APK. Aqui mora só a regra: quais arquivos
/// existem e em que ordem tocar (a troca de modo primeiro, o som da persona
/// depois). Um nome fora da lista nunca vai para o Android.
///
/// Dart puro: nada aqui depende de Flutter, de som ou de rede.
library;

import 'troca_persona.dart';

/// Sons disponíveis no aparelho.
class SonsDaTroca {
  const SonsDaTroca._();

  /// Troca de modo, curta e igual para as duas personas.
  static const String trocaDeModo = 'sfx_mode_switch.wav';

  /// Entrada do ULTRON.
  static const String tomaDeControle = 'sfx_jarvis_takeover.wav';

  /// Retomada do JARVIS.
  static const String retomada = 'sfx_jarvis_retake.wav';

  /// Lista fechada do que está empacotado.
  static const List<String> disponiveis = [
    trocaDeModo,
    tomaDeControle,
    retomada,
  ];

  /// `true` quando o arquivo está empacotado e pode ser tocado.
  static bool arquivoDisponivel(String arquivo) =>
      disponiveis.contains(arquivo);

  /// Arquivos do plano que existem, na ordem de toque.
  ///
  /// A troca de modo toca primeiro para marcar o evento; o som próprio da
  /// persona completa. Sons marcados como indisponíveis no plano não entram.
  static List<String> emOrdem(PlanoDeTroca plano) {
    final prontos = [
      for (final som in plano.sons)
        if (som.disponivel && arquivoDisponivel(som.arquivo)) som.arquivo,
    ];
    if (prontos.length < 2) return prontos;
    final troca = prontos.where((a) => a == trocaDeModo).toList();
    final proprio = prontos.where((a) => a != trocaDeModo).toList();
    return [...troca, ...proprio];
  }
}

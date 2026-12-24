/// Grafias do ULTRON para o detector híbrido — Fase 2, bloco 2D.
///
/// Lista única inspirada no OpenUltron e adaptada ao pt-BR. O texto que o
/// reconhecimento local devolve é normalizado (sem acento, minúsculas, espaços
/// colapsados) e comparado com estas grafias: igualdade exata ou distância de
/// edição até 1 só em alvo com 5 letras ou mais. "Jarvis" e palavras que o KWS
/// estrito já rejeita ("ultravioleta", "elétrico", "elétron") ficam de fora.
///
/// Espelho em Kotlin: `object GrafiasUltron` em `JarvisDetectorHibrido.kt`.
/// Dart puro, testável sem emulador.
library;

import 'hotword_por_modo.dart' show distanciaAteUm;
import 'hotword_portugues.dart';

class GrafiasUltron {
  const GrafiasUltron._();

  /// Grafias aceitas (já normalizadas pela função [normalizar] na comparação).
  static const List<String> grafias = <String>[
    'ultron',
    'ultrons',
    'ultran',
    'ultrin',
    'altron',
    'alltron',
    'utron',
    'ul tron',
    'ultra on',
    'ultraon',
    'ultrão',
    'outron',
    'autron',
    // pt-BR (Fase 3): grafias que o ASR local pt-BR pode devolver.
    'ultrô',
    'ultrom',
    'ultro',
  ];

  /// Termos que nunca podem acordar o ULTRON pelo caminho híbrido.
  static const List<String> rejeitadas = <String>[
    'jarvis',
    'ultravioleta',
    'ultravioletas',
    'elétrico',
    'elétricos',
    'elétrica',
    'elétricas',
    'elétron',
    'elétrons',
  ];

  /// Minúsculas, sem acento, só letras e espaços simples.
  static String normalizar(String texto) {
    final semAcento = HotwordPortugues.semAcento(texto.trim().toLowerCase());
    return semAcento
        .replaceAll(RegExp(r'[^a-z\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static bool _reservada(String normalizado) {
    if (normalizado.isEmpty) return false;
    if (normalizado == 'jarvis') return true;
    if (normalizado.startsWith('ultraviolet')) return true;
    if (normalizado.startsWith('eletric')) return true;
    if (normalizado == 'eletron' || normalizado == 'eletrons') return true;
    return false;
  }

  /// Devolve a grafia que casou (ex.: `ultron`) ou `null`.
  ///
  /// Compara o texto inteiro, cada palavra e pares de palavras com a lista;
  /// depois tenta distância de edição até 1 nos alvos com 5 letras ou mais.
  /// Qualquer palavra reservada rejeita a frase inteira.
  static String? grafiaDe(String texto) {
    final normalizado = normalizar(texto);
    if (normalizado.isEmpty || _reservada(normalizado)) return null;
    final tokens = normalizado.split(' ');
    if (tokens.any(_reservada)) return null;

    final candidatos = <String>{normalizado};
    for (var i = 0; i < tokens.length; i++) {
      candidatos.add(tokens[i]);
      if (i + 1 < tokens.length) candidatos.add('${tokens[i]} ${tokens[i + 1]}');
    }

    for (final alvo in grafias) {
      final alvoNormal = normalizar(alvo);
      final alvoJunto = alvoNormal.replaceAll(' ', '');
      for (final candidato in candidatos) {
        final junto = candidato.replaceAll(' ', '');
        if (candidato == alvoNormal || junto == alvoJunto) return alvo;
      }
    }
    for (final alvo in grafias) {
      final alvoJunto = normalizar(alvo).replaceAll(' ', '');
      if (alvoJunto.length < 5) continue;
      for (final candidato in candidatos) {
        final junto = candidato.replaceAll(' ', '');
        if (junto.isEmpty || junto.length > 12) continue;
        if (distanciaAteUm(junto, alvoJunto)) return alvo;
      }
    }
    return null;
  }

  /// Verdadeiro quando o texto transcrito pode acordar o ULTRON.
  static bool aceita(String texto) => grafiaDe(texto) != null;
}

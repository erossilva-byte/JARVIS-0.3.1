/// Continuidade da resposta longa — Fase 7 do roteiro.
///
/// O roteiro pede o `ResponseContinuityService` do ULTRON: não perder a
/// resposta quando o app vai para o segundo plano. No JARVIS a resposta já fica
/// escrita na conversa; o que se perde é a **fala**: quando o plano de fala
/// corta o texto no limite ([recortarParaFala]), o resto nunca é lido.
///
/// Aqui ficam as regras do resto pendente:
///
/// - **de onde parou** — o trecho já falado é localizado no texto completo; sem
///   certeza de onde ele está, nada é guardado;
/// - **validade** — 20 minutos; passado isso, o resto não interessa mais;
/// - **partes** — o restante é dividido em trechos curtos, para a voz do
///   aparelho não cortar de novo;
/// - **sem invenção** — texto, falado e hora vêm do que aconteceu.
///
/// Dart puro: testável sem aparelho.
library;

/// O resto de uma resposta que ficou só na tela.
class RespostaPendente {
  const RespostaPendente({
    required this.texto,
    required this.falado,
    required this.quando,
    this.origem = 'voz',
  });

  /// Resposta inteira, como apareceu na conversa.
  final String texto;

  /// Trecho que a voz realmente falou.
  final String falado;

  /// Quando a fala foi cortada.
  final DateTime quando;

  /// De onde veio a resposta (`voz`, `digitado`, `rotina`…).
  final String origem;

  /// O que ainda falta falar.
  String get restante {
    final posicao = texto.lastIndexOf(falado.trimRight());
    if (posicao < 0) return '';
    return texto.substring(posicao + falado.trimRight().length).trim();
  }

  bool get pendente => restante.trim().isNotEmpty;

  /// Primeira linha do restante, para a tela e o resumo.
  String get amostra {
    final resto = restante;
    if (resto.isEmpty) return '';
    final corte = resto.indexOf(RegExp(r'[.!?\n]'));
    final linha = corte < 0 ? resto : resto.substring(0, corte + 1);
    final limpa = linha.replaceAll(RegExp(r'\s+'), ' ').trim();
    return limpa.length <= 120 ? limpa : '${limpa.substring(0, 117)}…';
  }

  /// O mesmo pendente com mais um trecho falado.
  RespostaPendente comMaisFalado(String trecho) => RespostaPendente(
        texto: texto,
        falado: '$falado $trecho'.trim(),
        quando: quando,
        origem: origem,
      );

  Map<String, Object?> paraJson() => {
        'texto': texto,
        'falado': falado,
        'quando': quando.toIso8601String(),
        'origem': origem,
      };

  /// Lê o pendente; sem texto, falado ou hora legível, devolve `null`.
  static RespostaPendente? deJson(Object? dados) {
    if (dados is! Map) return null;
    final texto = dados['texto'];
    final falado = dados['falado'];
    final quando = dados['quando'];
    if (texto is! String || texto.trim().isEmpty) return null;
    if (falado is! String || falado.trim().isEmpty) return null;
    final hora = quando is String ? DateTime.tryParse(quando) : null;
    if (hora == null) return null;
    final origem = dados['origem'];
    return RespostaPendente(
      texto: texto,
      falado: falado,
      quando: hora,
      origem: origem is String && origem.trim().isNotEmpty ? origem : 'voz',
    );
  }
}

class ContinuidadeDaResposta {
  const ContinuidadeDaResposta._();

  /// Depois disso, o resto da fala não vale mais.
  static const Duration validade = Duration(minutes: 20);

  /// Tamanho de cada trecho ao retomar: curto o bastante para o plano de fala
  /// economico não cortar de novo.
  static const int limiteDaParte = 300;

  /// Monta o pendente a partir da resposta inteira e do trecho que a voz falou.
  ///
  /// `null` quando nada ficou de fora, quando nada foi falado ou quando o
  /// trecho falado não é encontrado no texto — nesse caso o app não sabe de
  /// onde continuar e não inventa.
  static RespostaPendente? deFala({
    required String texto,
    required String falado,
    DateTime? agora,
    String origem = 'voz',
  }) {
    final total = texto.trim();
    final limpo = falado.replaceAll(RegExp(r'…+\s*$'), '').trimRight();
    if (total.isEmpty || limpo.isEmpty) return null;
    final posicao = total.lastIndexOf(limpo);
    if (posicao < 0) return null;
    final resto = total.substring(posicao + limpo.length).trim();
    if (resto.isEmpty) return null;
    return RespostaPendente(
      texto: total,
      falado: limpo,
      quando: agora ?? DateTime.now(),
      origem: origem,
    );
  }

  /// O pendente ainda vale?
  static bool viva(RespostaPendente pendente, {DateTime? agora}) {
    final quando = agora ?? DateTime.now();
    if (!pendente.pendente) return false;
    return quando.difference(pendente.quando) <= validade;
  }

  /// Divide o texto em partes de até [limite] caracteres, cortando em pausa.
  static List<String> emPartes(String texto, {int limite = limiteDaParte}) {
    final total = texto.trim();
    if (total.isEmpty) return const [];
    final tamanho = limite < 60 ? 60 : limite;
    final partes = <String>[];
    var resto = total;
    while (resto.length > tamanho) {
      var corte = -1;
      for (final pausa in const ['. ', '! ', '? ', '; ', ', ', '\n']) {
        final achado = resto.lastIndexOf(pausa, tamanho);
        if (achado > corte) corte = achado + 1;
      }
      if (corte < tamanho ~/ 3) {
        // Sem pausa: corta no último espaço antes do limite.
        final espaco = resto.lastIndexOf(' ', tamanho);
        corte = espaco > tamanho ~/ 3 ? espaco : tamanho;
      }
      partes.add(resto.substring(0, corte).trim());
      resto = resto.substring(corte).trim();
    }
    if (resto.isNotEmpty) partes.add(resto);
    return partes;
  }

  /// As partes que ainda faltam falar do pendente.
  static List<String> partesPendentes(RespostaPendente pendente,
          {int limite = limiteDaParte}) =>
      emPartes(pendente.restante, limite: limite);

  /// Resumo de uma linha: “interrompida há 3 min · 4 partes · voz”.
  static String resumo(RespostaPendente pendente, {DateTime? agora}) {
    final quando = agora ?? DateTime.now();
    final minutos = quando.difference(pendente.quando).inMinutes;
    final idade = minutos < 1
        ? 'agora há pouco'
        : minutos < 60
            ? 'há $minutos min'
            : 'há ${minutos ~/ 60} h';
    final partes = partesPendentes(pendente).length;
    return 'interrompida $idade · $partes parte(s) · ${pendente.origem}';
  }
}

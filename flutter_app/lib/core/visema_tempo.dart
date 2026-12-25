/// Linha do tempo de visemas sincronizada com a fala, em Dart puro.
///
/// Converte um texto em uma sequência de visemas (um por caractere) e expõe
/// o visema atual para um instante `t` em segundos. Sem Flutter e sem áudio:
/// quem toca o som usa este índice para animar a boca do avatar.
library;

import 'avatar_facial.dart';

/// Um trecho da fala: visema + duração em segundos.
class TrechoVisema {
  const TrechoVisema(this.visema, this.duracao);

  final Visema visema;
  final double duracao;

  Map<String, Object?> paraMapa() => <String, Object?>{
        'visema': visema.name,
        'duracao': duracao,
      };
}

/// Linha do tempo de visemas.
class LinhaDoTempoVisema {
  LinhaDoTempoVisema(List<TrechoVisema> trechos)
      : _trechos = List.unmodifiable(trechos);

  final List<TrechoVisema> _trechos;

  List<TrechoVisema> get trechos => _trechos;

  double get duracaoTotal =>
      _trechos.fold<double>(0, (s, t) => s + t.duracao);

  /// Visema no instante `t` (segundos). Fora do intervalo devolve silêncio.
  Visema visemaNoTempo(double t) {
    if (_trechos.isEmpty || t < 0) return Visema.silencio;
    var acumulado = 0.0;
    for (final trecho in _trechos) {
      acumulado += trecho.duracao;
      if (t < acumulado) return trecho.visema;
    }
    return Visema.silencio;
  }

  /// Blend shapes no instante `t`.
  BlendShapesFacial blendNoTempo(double t) =>
      blendShapesDeVisema(visemaNoTempo(t));

  /// Abertura da boca no instante `t`.
  double aberturaNoTempo(double t) => aberturaDeVisema(visemaNoTempo(t));

  Map<String, Object?> paraMapa() => <String, Object?>{
        'trechos': _trechos.map((t) => t.paraMapa()).toList(),
      };

  static LinhaDoTempoVisema? deMapa(Object? bruto) {
    if (bruto is! Map) return null;
    final lista = bruto['trechos'];
    if (lista is! List) return null;
    final trechos = <TrechoVisema>[];
    for (final item in lista) {
      if (item is! Map) continue;
      Visema? v;
      for (final val in Visema.values) {
        if (val.name == item['visema']?.toString()) {
          v = val;
          break;
        }
      }
      if (v == null) continue;
      final d = item['duracao'];
      trechos.add(TrechoVisema(
        v,
        d is num ? d.toDouble() : 0.1,
      ));
    }
    return LinhaDoTempoVisema(trechos);
  }
}

/// Constrói uma linha do tempo a partir de texto e duração por caractere.
LinhaDoTempoVisema linhaDoTempoDeTexto(
  String texto, {
  double segundosPorCaractere = 0.08,
}) {
  final visemas = visemasDeTexto(texto);
  final trechos = visemas
      .map((v) => TrechoVisema(v, segundosPorCaractere))
      .toList();
  if (trechos.isEmpty) {
    trechos.add(const TrechoVisema(Visema.silencio, 0.1));
  }
  return LinhaDoTempoVisema(trechos);
}

/// Aliases.
LinhaDoTempoVisema linha(String t, {double segundosPorCaractere = 0.08}) =>
    linhaDoTempoDeTexto(t, segundosPorCaractere: segundosPorCaractere);
Visema visemaAtual(LinhaDoTempoVisema l, double t) => l.visemaNoTempo(t);
double aberturaAtual(LinhaDoTempoVisema l, double t) => l.aberturaNoTempo(t);
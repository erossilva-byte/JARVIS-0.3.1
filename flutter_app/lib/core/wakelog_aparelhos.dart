/// O diário da palavra de ativação por aparelho — Fase 7 do roteiro.
///
/// O roteiro pede um `WakeLog` e o teste da palavra de ativação **em dois
/// aparelhos**, para medir a taxa de erro de verdade. O registro de disparos do
/// bloco 157 já guarda os últimos 20 acordares; o que faltava era saber **de
/// qual aparelho** veio cada tentativa e comparar os dois lado a lado.
///
/// Este arquivo lê a medição do bloco 162 — que agora carrega o nome do
/// aparelho — e responde:
///
/// - quantas tentativas e quantos acertos cada aparelho tem;
/// - a taxa de cada um, com uma casa decimal;
/// - qual dos dois acordou mais, com a diferença em pontos e a exigência de
///   amostra mínima ([minimoPorAparelho]) antes de declarar qualquer coisa.
///
/// Honestidade: a comparação é manual. Quem diz se o detector acordou é a
/// pessoa, e o nome do aparelho é digitado por ela. O app não inventa taxa nem
/// escolhe vencedor com amostra curta.
///
/// Dart puro, testável sem emulador.
library;

import 'medicao_ativacao.dart';
import 'persona.dart';

/// O resultado de um aparelho, já somado.
class AparelhoMedido {
  const AparelhoMedido({
    required this.aparelho,
    required this.tentativas,
    required this.acertos,
  });

  /// Nome legível do aparelho (“Moto G do João”).
  final String aparelho;

  final int tentativas;
  final int acertos;

  /// Já tem amostra suficiente para entrar na comparação?
  bool get temAmostra => tentativas >= WakelogDeAparelhos.minimoPorAparelho;

  /// Acertos dividido por tentativas; `null` quando não houve tentativa.
  double? get taxa => tentativas == 0 ? null : acertos / tentativas;

  /// `86.0%` ou `—` quando não há tentativa.
  String get porcentagem {
    final valor = taxa;
    if (valor == null) return '—';
    return '${(valor * 100).toStringAsFixed(1)}%';
  }

  /// `Moto G: 43 de 50 (86.0%)`.
  String get resumo => '$aparelho: $acertos de $tentativas ($porcentagem)';
}

/// As regras da comparação, sem armazenamento.
class WakelogDeAparelhos {
  const WakelogDeAparelhos._();

  /// Amostra mínima por aparelho antes de comparar.
  ///
  /// Com menos que isto a taxa balança demais: 1 acerto em 2 falas vira 50% e
  /// não diz nada. Vinte é o piso; o alvo do aceite continua sendo 50.
  static const int minimoPorAparelho = 20;

  /// Nome usado quando a tentativa não foi marcada com aparelho.
  static const String semNome = 'sem nome';

  /// Tamanho máximo do nome, para a linha não virar parágrafo.
  static const int limiteDoNome = 40;

  /// Limpa espaços e corta o excesso; vazio vira [semNome].
  static String normalizar(String bruto) {
    final limpo = bruto.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (limpo.isEmpty) return semNome;
    if (limpo.length <= limiteDoNome) return limpo;
    return limpo.substring(0, limiteDoNome).trim();
  }

  /// Agrupa as tentativas da persona por aparelho, na ordem em que aparecem.
  static List<AparelhoMedido> medir(
    Iterable<FalaMedida> falas,
    Persona persona,
  ) {
    final ordem = <String>[];
    final tentativas = <String, int>{};
    final acertos = <String, int>{};
    for (final fala in falas) {
      if (fala.persona != persona) continue;
      final nome = normalizar(fala.aparelho);
      if (!tentativas.containsKey(nome)) {
        ordem.add(nome);
        tentativas[nome] = 0;
        acertos[nome] = 0;
      }
      tentativas[nome] = tentativas[nome]! + 1;
      if (fala.acordou) acertos[nome] = acertos[nome]! + 1;
    }
    return [
      for (final nome in ordem)
        AparelhoMedido(
          aparelho: nome,
          tentativas: tentativas[nome]!,
          acertos: acertos[nome]!,
        ),
    ];
  }

  /// O aparelho que acordou mais, entre os **dois primeiros** medidos.
  ///
  /// Devolve `null` quando falta um aparelho, quando algum está com amostra
  /// curta, ou quando a taxa empata. Mais que dois aparelhos ficam de fora até
  /// virarem o primeiro par — comparar três de uma vez só confunde o relato.
  static AparelhoMedido? vencedor(List<AparelhoMedido> medidas) {
    final dois = medidas.take(2).toList(growable: false);
    if (dois.length < 2) return null;
    final a = dois[0];
    final b = dois[1];
    if (!a.temAmostra || !b.temAmostra) return null;
    if (a.taxa == b.taxa) return null;
    return a.taxa! > b.taxa! ? a : b;
  }

  /// Frase da comparação para a tela.
  ///
  /// Sem tentativa, com um aparelho só, com amostra curta ou com empate, a
  /// frase diz o que falta em vez de escolher um vencedor no escuro.
  static String comparacao(
    Iterable<FalaMedida> falas,
    Persona persona,
  ) {
    final medidas = medir(falas, persona);
    if (medidas.isEmpty) {
      return 'Sem tentativas do ${persona.curto}. O teste em dois aparelhos '
          'começa no cartão de medição acima.';
    }
    if (medidas.length == 1) {
      return 'Só um aparelho medido — ${medidas.first.resumo}. Repita as '
          'tentativas no segundo aparelho, no mesmo ambiente.';
    }
    final a = medidas[0];
    final b = medidas[1];
    final base = '${a.resumo} · ${b.resumo}';
    if (!a.temAmostra || !b.temAmostra) {
      return '$base · amostra curta: o mínimo é $minimoPorAparelho falas por '
          'aparelho, ainda não dá para comparar.';
    }
    final melhor = vencedor(medidas);
    if (melhor == null) return '$base · empate na taxa de acerto.';
    final outro = identical(melhor, a) ? b : a;
    final diferenca = ((melhor.taxa! - outro.taxa!) * 100).abs();
    return '$base · ${melhor.aparelho} acordou mais, diferença de '
        '${diferenca.toStringAsFixed(1)} pontos.';
  }
}

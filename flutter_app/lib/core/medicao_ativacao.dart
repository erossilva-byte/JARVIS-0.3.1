/// A medição de acerto da palavra de ativação — Fase 6.
///
/// O aceite da fase pede **50 falas por modo**, com TV ligada, e a taxa de falso
/// negativo por conjunto. O app não pode ouvir a pessoa por conta própria e
/// saber que ela falou: quem sabe é quem tentou. Por isso a medição é manual e
/// honesta — a pessoa toca "acordou" ou "não acordou" depois de cada tentativa.
///
/// O que este núcleo calcula:
/// - quantas tentativas cada modo tem, até o alvo de 50;
/// - a taxa de acerto (acordou / tentativas) com uma casa decimal;
/// - quanto falta para fechar a medição.
///
/// O que ele **não** mede: falso positivo. Para isso seria preciso contar
/// disparos sem ninguém falar, e o registro de disparos do bloco 157 já guarda
/// esses casos para leitura à mão.
///
/// Dart puro: testável sem emulador.
library;

import 'persona.dart';

/// Uma tentativa de acordar o assistente.
class FalaMedida {
  const FalaMedida({
    required this.persona,
    required this.acordou,
    required this.quando,
    this.aparelho = '',
  });

  final Persona persona;

  /// Nome do aparelho em que a tentativa foi feita (bloco 167).
  ///
  /// Vazio quer dizer que ninguém nomeou o aparelho; a comparação trata esse
  /// caso como “sem nome”, nunca como um segundo celular inventado.
  final String aparelho;

  /// O detector acordou nesta tentativa?
  final bool acordou;

  /// Hora local da tentativa.
  final DateTime quando;

  Map<String, Object?> paraJson() => {
        'persona': persona.name,
        'acordou': acordou,
        'quando': quando.toIso8601String(),
        'aparelho': aparelho,
      };

  /// Devolve `null` quando o registro está corrompido; quem lê descarta.
  static FalaMedida? deJson(Map<String, Object?> dados) {
    final nome = dados['persona'];
    final acordou = dados['acordou'];
    final quando = dados['quando'];
    if (nome is! String || acordou is! bool || quando is! String) return null;
    final persona = Persona.values.where((p) => p.name == nome).firstOrNull;
    final hora = DateTime.tryParse(quando);
    if (persona == null || hora == null) return null;
    final aparelho = dados['aparelho'];
    return FalaMedida(
      persona: persona,
      acordou: acordou,
      quando: hora,
      aparelho: aparelho is String ? aparelho.trim() : '',
    );
  }
}

/// As tentativas dos dois modos.
class MedicaoDaAtivacao {
  const MedicaoDaAtivacao(this.falas);

  static const MedicaoDaAtivacao vazia = MedicaoDaAtivacao([]);

  /// Alvo do aceite da fase: 50 falas por modo.
  static const int alvo = 50;

  /// Teto de segurança: mais que isto vira ruído no armazenamento.
  static const int limite = 200;

  final List<FalaMedida> falas;

  int get total => falas.length;

  int totalDe(Persona persona) =>
      falas.where((f) => f.persona == persona).length;

  int acertosDe(Persona persona) =>
      falas.where((f) => f.persona == persona && f.acordou).length;

  /// Acertos dividido por tentativas; `null` quando ainda não houve tentativa.
  ///
  /// O `null` é de propósito: 0% e "sem medição" não são a mesma coisa.
  double? taxaDe(Persona persona) {
    final tentativas = totalDe(persona);
    if (tentativas == 0) return null;
    return acertosDe(persona) / tentativas;
  }

  /// A medição da persona chegou ao alvo?
  bool completaDe(Persona persona) => totalDe(persona) >= alvo;

  /// Quanto falta para o alvo (nunca negativo).
  int faltamDe(Persona persona) {
    final falta = alvo - totalDe(persona);
    return falta < 0 ? 0 : falta;
  }

  /// Nova medição com a tentativa no fim; as mais velhas caem no teto.
  MedicaoDaAtivacao comFala(FalaMedida fala) {
    final novas = [...falas, fala];
    final inicio = novas.length > limite ? novas.length - limite : 0;
    return MedicaoDaAtivacao(novas.sublist(inicio));
  }

  /// Taxa em porcentagem com uma casa, ou `—` quando não há tentativa.
  String porcentagemDe(Persona persona) {
    final taxa = taxaDe(persona);
    if (taxa == null) return '—';
    return '${(taxa * 100).toStringAsFixed(1)}%';
  }

  /// Frase curta para a tela.
  String resumoDe(Persona persona) {
    final tentativas = totalDe(persona);
    final acertos = acertosDe(persona);
    if (tentativas == 0) {
      return 'Sem tentativas ainda. Alvo: $alvo falas com a TV ligada.';
    }
    final base = '$tentativas de $alvo tentativas · $acertos acerto(s) · '
        '${porcentagemDe(persona)}';
    return completaDe(persona) ? '$base · medição completa' : base;
  }
}

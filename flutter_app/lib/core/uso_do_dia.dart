/// Uso de tokens de IA do dia — bloco 203 (Fase 4 do roteiro).
///
/// O painel da pílula mostra quantas respostas de IA saíram hoje e quantos
/// tokens os provedores informaram. Nada é estimado: quando o provedor não
/// manda o bloco `usage`, a chamada entra na contagem de respostas e os tokens
/// ficam “não informados”. O dia é o do relógio local: ao virar a data, a
/// contagem começa do zero.
///
/// Dart puro: quem grava é `services/uso_do_dia_store.dart`; quem chama é
/// `services/provider_service.dart`.
library;

/// Chave do dia local no formato `AAAA-MM-DD`.
String chaveDoDia(DateTime quando) =>
    '${quando.year.toString().padLeft(4, '0')}-'
    '${quando.month.toString().padLeft(2, '0')}-'
    '${quando.day.toString().padLeft(2, '0')}';

/// Inteiro com separador de milhar pt-BR (`1234` → `1.234`).
String formatarInteiro(int valor) {
  final negativo = valor < 0;
  final digitos = valor.abs().toString();
  final partes = <String>[];
  var fim = digitos.length;
  while (fim > 0) {
    final inicio = fim - 3 < 0 ? 0 : fim - 3;
    partes.insert(0, digitos.substring(inicio, fim));
    fim = inicio;
  }
  return '${negativo ? '-' : ''}${partes.join('.')}';
}

/// Contagem de uso de IA de um dia.
class UsoDoDia {
  const UsoDoDia({
    required this.dia,
    this.chamadas = 0,
    this.tokensEntrada = 0,
    this.tokensSaida = 0,
  });

  /// Dia local da contagem (`AAAA-MM-DD`).
  final String dia;

  /// Respostas de IA concluídas hoje (com ou sem tokens informados).
  final int chamadas;

  /// Tokens de entrada informados pelos provedores (`prompt_tokens`).
  final int tokensEntrada;

  /// Tokens de saída informados pelos provedores (`completion_tokens`).
  final int tokensSaida;

  int get tokensTotal => tokensEntrada + tokensSaida;

  bool get vazio => chamadas == 0 && tokensTotal == 0;

  static UsoDoDia deHoje(DateTime agora) => UsoDoDia(dia: chaveDoDia(agora));

  /// Soma uma resposta concluída; ao virar o dia, a contagem recomeça.
  ///
  /// Valores negativos contam como zero. A chamada conta mesmo sem tokens:
  /// é a diferença entre “não usou” e “usou, mas o provedor não informou”.
  UsoDoDia registrar({
    int entrada = 0,
    int saida = 0,
    required DateTime agora,
  }) {
    final hoje = chaveDoDia(agora);
    final base = dia == hoje ? this : UsoDoDia.deHoje(agora);
    return UsoDoDia(
      dia: hoje,
      chamadas: base.chamadas + 1,
      tokensEntrada: base.tokensEntrada + (entrada < 0 ? 0 : entrada),
      tokensSaida: base.tokensSaida + (saida < 0 ? 0 : saida),
    );
  }

  Map<String, Object?> paraMapa() => {
        'dia': dia,
        'chamadas': chamadas,
        'tokensEntrada': tokensEntrada,
        'tokensSaida': tokensSaida,
      };

  /// Lê um mapa gravado; dia diferente de hoje ou formato inválido vira vazio.
  static UsoDoDia deMapa(Object? dados, {required DateTime agora}) {
    if (dados is! Map) return UsoDoDia.deHoje(agora);
    final hoje = chaveDoDia(agora);
    final lido = '${dados['dia'] ?? ''}'.trim();
    if (lido != hoje) return UsoDoDia.deHoje(agora);
    int inteiro(Object? valor) =>
        valor is num && valor > 0 ? valor.toInt() : 0;
    return UsoDoDia(
      dia: hoje,
      chamadas: inteiro(dados['chamadas']),
      tokensEntrada: inteiro(dados['tokensEntrada']),
      tokensSaida: inteiro(dados['tokensSaida']),
    );
  }

  /// Linha do painel da pílula; vazia quando não houve nenhuma resposta.
  String texto() {
    if (vazio) return '';
    final respostas = chamadas == 1 ? '1 resposta' : '$chamadas respostas';
    if (tokensTotal == 0) {
      return 'hoje: $respostas de IA · tokens não informados';
    }
    return 'hoje: $respostas de IA · ${formatarInteiro(tokensTotal)} tokens';
  }
}

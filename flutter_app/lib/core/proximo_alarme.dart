/// O próximo alarme do aparelho para o painel da pílula — bloco 199 (Fase 4).
///
/// O roteiro lista, entre as sugestões extras da pílula, “próximo alarme”.
/// Antes disto o painel não dizia nada sobre despertador; agora o Android lê o
/// próximo alarme (`AlarmManager.nextAlarmClock` e o rótulo do sistema) e o
/// Dart decide como escrever.
///
/// Honestidade:
/// - sem resposta do Android (`disponivel` falso) o texto é vazio e a linha
///   some do painel — não afirma “nenhum alarme” sem ter perguntado;
/// - quando o Android respondeu e não há alarme, o texto diz “nenhum alarme
///   ligado”;
/// - alarme só com rótulo (sem horário de disparo) aparece como o sistema
///   escreveu; alarme já passado aparece sem a contagem “em …”.
///
/// Dart puro: quem lê o Android é `JarvisAmbiente.kt`; quem monta o retrato é
/// `PilulaViva`.
library;

import 'ilha.dart' show doisDigitos, formatarHora;

/// Próximo alarme do aparelho, como o Android informou.
class ProximoAlarme {
  const ProximoAlarme({
    this.disponivel = false,
    this.quando,
    this.rotulo = '',
  });

  /// O Android respondeu sobre alarmes (mesmo que a resposta seja “nenhum”).
  final bool disponivel;

  /// Horário de disparo, quando o Android informou; nulo sem horário.
  final DateTime? quando;

  /// Rótulo do sistema (`NEXT_ALARM_FORMATTED`), quando existe.
  final String rotulo;

  /// Existe alarme para mostrar?
  bool get existe => quando != null || rotulo.trim().isNotEmpty;

  /// Lê o mapa que `JarvisAmbiente.ler` devolve; ausente vira “não sei”.
  static ProximoAlarme deMapa(Object? dados) {
    if (dados is! Map) return const ProximoAlarme();
    if (dados['disponivel'] != true) return const ProximoAlarme();
    final bruto = dados['quandoMs'];
    final quandoMs = bruto is num ? bruto.toInt() : 0;
    final quando =
        quandoMs > 0 ? DateTime.fromMillisecondsSinceEpoch(quandoMs) : null;
    final rotulo = '${dados['rotulo'] ?? ''}'.trim();
    return ProximoAlarme(disponivel: true, quando: quando, rotulo: rotulo);
  }

  Map<String, Object?> paraMapa() => {
        'disponivel': disponivel,
        'quandoMs': quando?.millisecondsSinceEpoch ?? 0,
        'rotulo': rotulo,
      };

  /// Quanto falta para o alarme: `em 2 h 10 min`, `em menos de 1 min`; vazio
  /// quando não há horário ou o alarme já passou.
  String distancia(DateTime agora) {
    final alvo = quando;
    if (alvo == null) return '';
    final falta = alvo.difference(agora);
    if (falta.isNegative) return '';
    final minutos = falta.inMinutes;
    if (minutos < 1) return 'em menos de 1 min';
    final dias = minutos ~/ 1440;
    final horas = (minutos % 1440) ~/ 60;
    final mins = minutos % 60;
    final partes = <String>[];
    if (dias > 0) partes.add('$dias d');
    if (horas > 0) partes.add('$horas h');
    if (mins > 0 && dias == 0) partes.add('$mins min');
    return 'em ${partes.join(' ')}';
  }

  /// Horário do alarme no fuso do aparelho, com o dia quando não é hoje.
  String _quandoDoAlarme(DateTime agora) {
    final alvo = quando!;
    final hora = formatarHora(alvo);
    final hoje = DateTime(agora.year, agora.month, agora.day);
    final dia = DateTime(alvo.year, alvo.month, alvo.day);
    final diferenca = dia.difference(hoje).inDays;
    if (diferenca == 0) return hora;
    if (diferenca == 1) return 'amanhã $hora';
    if (diferenca == -1) return 'ontem $hora';
    return '${doisDigitos(alvo.day)}/${doisDigitos(alvo.month)} $hora';
  }

  /// Linha do painel: `alarme 07:30 (em 2 h 10 min)`; vazia quando o Android
  /// não informou.
  String texto(DateTime agora) {
    if (!disponivel) return '';
    if (!existe) return 'nenhum alarme ligado';
    final alvo = quando;
    if (alvo == null) return 'alarme ${rotulo.trim()}';
    final quandoTexto = _quandoDoAlarme(agora);
    final falta = distancia(agora);
    return falta.isEmpty
        ? 'alarme $quandoTexto'
        : 'alarme $quandoTexto ($falta)';
  }
}

/// Manutenção periódica do segundo plano — Dart puro.
library;

String descreverManutencao(Map<String, Object?>? estado, Object? agora) {
  final e = estado ?? <String, Object?>{};
  var t = 0.0;
  if (agora is num) {
    t = agora.toDouble();
  } else {
    final p = double.tryParse(agora?.toString() ?? '');
    if (p != null) t = p;
  }
  if (t <= 0) t = DateTime.now().millisecondsSinceEpoch.toDouble();
  var ultima = 0.0;
  final u = e['ultimaManutencao'];
  if (u is num) {
    ultima = u.toDouble();
  } else {
    final p = double.tryParse(u?.toString() ?? '');
    if (p != null) ultima = p;
  }
  final partes = <String>[];
  if (ultima <= 0) {
    partes.add('A verificação automática do segundo plano ainda não rodou.');
  } else {
    final ms = (t - ultima).clamp(0, double.infinity).toInt();
    final min = (ms / 60000).floor();
    String quando;
    if (min < 1) {
      quando = 'agora há pouco';
    } else if (min < 60) {
      quando = 'há $min minuto${min == 1 ? '' : 's'}';
    } else {
      final horas = (min / 60).floor();
      if (horas < 24) {
        quando = 'há $horas hora${horas == 1 ? '' : 's'}';
      } else {
        final dias = (horas / 24).floor();
        quando = 'há $dias dia${dias == 1 ? '' : 's'}';
      }
    }
    partes.add('Última verificação automática $quando.');
  }
  final agendada = e['manutencaoAgendada'] == true;
  if (agendada) {
    partes.add('A próxima é agendada pelo Android, a cada 6 horas, sem rodar com bateria baixa.');
  } else {
    partes.add('A manutenção periódica não está agendada: abra a escuta uma vez para o Android reagendar.');
  }
  return partes.join(' ');
}

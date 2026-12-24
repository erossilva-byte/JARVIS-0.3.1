/// Agenda Google (Calendar e Tasks) — regras puras da Fase 4.
///
/// Lê a resposta das APIs oficiais, monta o corpo de criação e calcula o
/// período pedido. Nada aqui faz rede nem fala com o Android.
library;

import 'dart:convert';

import 'conta_google.dart';
import 'google_resposta.dart';

/// Ação de agenda/tarefas pedida.
enum AcaoAgenda {
  listarEventos(0, 'listar eventos'),
  listarTarefas(0, 'listar tarefas'),
  criarEvento(1, 'criar evento'),
  criarTarefa(1, 'criar tarefa'),
  concluirTarefa(1, 'concluir tarefa');

  const AcaoAgenda(this.risco, this.rotulo);
  final int risco;
  final String rotulo;

  bool get exigeConfirmacao => risco >= 2;
}

/// Evento lido da Google Calendar API.
class EventoGoogle {
  const EventoGoogle({
    required this.id,
    required this.titulo,
    this.inicioMs = 0,
    this.fimMs = 0,
    this.local = '',
    this.link = '',
    this.diaInteiro = false,
  });

  final String id;
  final String titulo;
  final int inicioMs;
  final int fimMs;
  final String local;
  final String link;
  final bool diaInteiro;

  Map<String, Object?> paraJson() => {
        'id': id,
        'titulo': titulo,
        'inicioMs': inicioMs,
        'fimMs': fimMs,
        'local': local,
        'link': link,
        'diaInteiro': diaInteiro,
      };

  static EventoGoogle deJson(Object? bruto) {
    if (bruto is! Map) return const EventoGoogle(id: '', titulo: '');
    return EventoGoogle(
      id: (bruto['id'] ?? '').toString(),
      titulo: (bruto['titulo'] ?? bruto['summary'] ?? '').toString(),
      inicioMs: bruto['inicioMs'] is num
          ? (bruto['inicioMs'] as num).toInt()
          : (_msDe(bruto['inicioMs'] ?? bruto['inicio']) ?? 0),
      fimMs: bruto['fimMs'] is num
          ? (bruto['fimMs'] as num).toInt()
          : (_msDe(bruto['fimMs'] ?? bruto['fim']) ?? 0),
      local: (bruto['local'] ?? bruto['location'] ?? '').toString(),
      link: (bruto['link'] ?? bruto['htmlLink'] ?? '').toString(),
      diaInteiro: bruto['diaInteiro'] == true || bruto['diaInteiro'] == 'true',
    );
  }
}

/// Tarefa lida da Google Tasks API.
class TarefaGoogle {
  const TarefaGoogle({
    required this.id,
    required this.titulo,
    this.concluida = false,
    this.vencimentoMs = 0,
  });

  final String id;
  final String titulo;
  final bool concluida;
  final int vencimentoMs;

  Map<String, Object?> paraJson() => {
        'id': id,
        'titulo': titulo,
        'concluida': concluida,
        'vencimentoMs': vencimentoMs,
      };

  static TarefaGoogle deJson(Object? bruto) {
    if (bruto is! Map) return const TarefaGoogle(id: '', titulo: '');
    final status = (bruto['status'] ?? '').toString().toLowerCase();
    return TarefaGoogle(
      id: (bruto['id'] ?? '').toString(),
      titulo: (bruto['titulo'] ?? bruto['title'] ?? '').toString(),
      concluida: bruto['concluida'] == true || status == 'completed',
      vencimentoMs: bruto['vencimentoMs'] is num
          ? (bruto['vencimentoMs'] as num).toInt()
          : (_msDe(bruto['vencimentoMs'] ?? bruto['due']) ?? 0),
    );
  }
}

/// Lê os eventos de `calendar/v3/.../events`.
List<EventoGoogle> lerEventos(String corpo) {
  final dados = _json(corpo);
  if (dados is! Map) return const [];
  final itens = dados['itens'] ?? dados['items'];
  if (itens is! List) return const [];
  final saida = <EventoGoogle>[];
  for (final item in itens) {
    if (item is! Map) continue;
    final id = (item['id'] ?? '').toString();
    final titulo = (item['summary'] ?? item['titulo'] ?? '').toString();
    final inicio = item['start'] ?? item['inicio'];
    final fim = item['end'] ?? item['fim'];
    var diaInteiro = false;
    var inicioMs = 0;
    var fimMs = 0;
    if (inicio is Map) {
      if (inicio['date'] != null && inicio['dateTime'] == null) {
        diaInteiro = true;
      }
      inicioMs = _msDe(inicio) ?? 0;
    }
    if (fim is Map) fimMs = _msDe(fim) ?? 0;
    if (id.isEmpty && titulo.isEmpty) continue;
    saida.add(EventoGoogle(
      id: id,
      titulo: titulo.isEmpty ? '(sem título)' : titulo,
      inicioMs: inicioMs,
      fimMs: fimMs,
      local: (item['location'] ?? item['local'] ?? '').toString(),
      link: (item['htmlLink'] ?? item['link'] ?? '').toString(),
      diaInteiro: diaInteiro,
    ));
  }
  return saida;
}

/// Lê as tarefas de `tasks/v1/.../tasks`.
List<TarefaGoogle> lerTarefas(String corpo) {
  final dados = _json(corpo);
  if (dados is! Map) return const [];
  final itens = dados['itens'] ?? dados['items'];
  if (itens is! List) return const [];
  final saida = <TarefaGoogle>[];
  for (final item in itens) {
    if (item is! Map) continue;
    final status = (item['status'] ?? '').toString().toLowerCase();
    final id = (item['id'] ?? '').toString();
    final titulo = (item['title'] ?? item['titulo'] ?? '').toString();
    if (titulo.trim().isEmpty) continue;
    saida.add(TarefaGoogle(
      id: id,
      titulo: titulo.trim(),
      concluida: status == 'completed' || item['concluida'] == true,
      vencimentoMs: _msDe(item['due']) ?? _msDe(item['vencimentoMs']) ?? 0,
    ));
  }
  return saida;
}

int? _msDe(Object? valor) {
  if (valor is num) return valor.toInt();
  if (valor is String && valor.trim().isNotEmpty) {
    return DateTime.tryParse(valor.trim())?.millisecondsSinceEpoch;
  }
  if (valor is Map) {
    for (final chave in const ['dateTime', 'date', 'value']) {
      final v = valor[chave];
      if (v is String && v.trim().isNotEmpty) {
        return DateTime.tryParse(v.trim())?.millisecondsSinceEpoch;
      }
    }
  }
  return null;
}

/// Parâmetros de consulta de eventos entre agora e `dias` à frente.
Map<String, String> consultaEventos(DateTime agora, {int dias = 7}) {
  final fim = agora.add(Duration(days: dias));
  String iso(DateTime d) => d.toUtc().toIso8601String();
  return {
    'timeMin': iso(agora),
    'timeMax': iso(fim),
    'singleEvents': 'true',
    'orderBy': 'startTime',
    'maxResults': '10',
  };
}

/// Corpo de criação de evento (`calendar/v3/.../events`).
String montarEvento({
  required String titulo,
  required DateTime inicio,
  DateTime? fim,
  String local = '',
  String descricao = '',
}) {
  final termino = fim ?? inicio.add(const Duration(hours: 1));
  return jsonEncode({
    'summary': titulo.trim(),
    if (local.trim().isNotEmpty) 'location': local.trim(),
    if (descricao.trim().isNotEmpty) 'description': descricao.trim(),
    'start': {'dateTime': inicio.toUtc().toIso8601String()},
    'end': {'dateTime': termino.toUtc().toIso8601String()},
  });
}

/// Corpo de criação de tarefa (`tasks/v1/.../tasks`).
String montarTarefa({required String titulo, DateTime? vencimento}) =>
    jsonEncode({
      'title': titulo.trim(),
      if (vencimento != null) 'due': vencimento.toUtc().toIso8601String(),
    });

/// Frase curta com os próximos compromissos.
String resumirAgenda(List<EventoGoogle> eventos, {int limite = 3}) {
  final validos = [for (final e in eventos) if (e.titulo.isNotEmpty) e];
  if (validos.isEmpty) return 'Nenhum compromisso na agenda.';
  final partes = <String>[];
  for (var i = 0; i < validos.length && i < limite; i++) {
    final e = validos[i];
    final quando = _horaCurta(e.inicioMs);
    partes.add(quando == null
        ? e.titulo
        : '${e.titulo} — $quando');
  }
  return 'Próximos compromissos: ${partes.join('; ')}.';
}

String? _horaCurta(int ms) {
  if (ms <= 0) return null;
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  final dia = d.day.toString().padLeft(2, '0');
  final mes = d.month.toString().padLeft(2, '0');
  final h = d.hour.toString().padLeft(2, '0');
  final m = d.minute.toString().padLeft(2, '0');
  return '$dia/$mes $h:$m';
}

/// Frase curta com as tarefas pendentes.
String resumirTarefas(List<TarefaGoogle> tarefas, {int limite = 3}) {
  final pendentes = [
    for (final t in tarefas)
      if (!t.concluida && t.titulo.isNotEmpty) t,
  ];
  if (pendentes.isEmpty) return 'Nenhuma tarefa pendente.';
  final partes = [
    for (var i = 0; i < pendentes.length && i < limite; i++) pendentes[i].titulo,
  ];
  return '${pendentes.length} tarefa(s) pendente(s): ${partes.join('; ')}.';
}

/// Endereços oficiais usados pela agenda.
String urlAgenda(String caminho) =>
    'https://www.googleapis.com/calendar/v3/$caminho';

String urlTarefas(String caminho) =>
    'https://www.googleapis.com/tasks/v1/$caminho';

/// Verifica escopos necessários para a ação da agenda.
RespostaGoogle conferirEscoposAgenda(ContaGoogleInfo conta, AcaoAgenda acao) {
  final faltam = ContaGoogleRegras.escoposFaltando(conta, acao.name);
  if (faltam.isEmpty) return const RespostaGoogle.ok(null);
  final nomes = faltam.map((e) => e.rotulo).join(', ');
  return RespostaGoogle.erro(
    CodigoGoogle.semEscopo,
    'A conta conectada não tem permissão para ${acao.rotulo}. '
    'Reconecte autorizando: $nomes.',
  );
}

Object? _json(String corpo) {
  try {
    return jsonDecode(corpo);
  } catch (_) {
    return null;
  }
}

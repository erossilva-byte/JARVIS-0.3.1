// Teste puro da agenda Google (Fase 4) com respostas simuladas.
// Rodar: dart --enable-asserts tool/agenda_google_test.dart
import 'dart:convert';

import '../lib/core/agenda_google.dart';
import '../lib/core/conta_google.dart';
import '../lib/core/google_resposta.dart';

void main() {
  var erros = 0;
  void check(bool cond, String msg) {
    if (!cond) {
      erros++;
      print('FALHA: $msg');
    }
  }

  // Eventos.
  final eventosJson = jsonEncode({
    'items': [
      {
        'id': 'e1',
        'summary': 'Reunião',
        'start': {'dateTime': '2026-12-24T14:00:00Z'},
        'end': {'dateTime': '2026-12-24T15:00:00Z'},
        'location': 'Sala 1',
        'htmlLink': 'https://calendar.google.com/event?eid=e1',
      },
      {
        'id': 'e2',
        'summary': 'Feriado',
        'start': {'date': '2026-12-25'},
        'end': {'date': '2026-12-26'},
      },
      {
        'id': 'e3',
        'start': {'dateTime': '2026-12-26T10:00:00Z'},
      },
    ],
  });
  final eventos = lerEventos(eventosJson);
  check(eventos.length == 3, 'lê três eventos');
  check(eventos[0].titulo == 'Reunião' && eventos[0].local == 'Sala 1',
      'título e local');
  check(eventos[0].inicioMs > 0, 'início convertido');
  check(eventos[1].diaInteiro, 'evento de dia inteiro');
  check(eventos[2].titulo == '(sem título)', 'sem título vira rótulo honesto');
  check(lerEventos('torto').isEmpty, 'JSON torto não estoura');

  // Tarefas.
  final tarefasJson = jsonEncode({
    'items': [
      {'id': 't1', 'title': 'Pagar conta', 'status': 'needsAction'},
      {'id': 't2', 'title': 'Feita', 'status': 'completed'},
      {'id': 't3', 'title': '  '},
      {
        'id': 't4',
        'title': 'Estudar',
        'status': 'needsAction',
        'due': '2026-12-24T00:00:00Z',
      },
    ],
  });
  final tarefas = lerTarefas(tarefasJson);
  check(tarefas.length == 3, 'ignora tarefa sem título');
  check(!tarefas[0].concluida, 'pendente');
  check(tarefas[1].concluida, 'concluída');
  check(tarefas[2].vencimentoMs > 0, 'vencimento lido');

  // Consulta.
  final agora = DateTime.utc(2026, 12, 24, 12);
  final consulta = consultaEventos(agora, dias: 2);
  check(consulta['singleEvents'] == 'true', 'singleEvents');
  check(consulta['orderBy'] == 'startTime', 'ordena por início');
  check(consulta['timeMin']!.startsWith('2026-12-24T12:00:00'),
      'timeMin em ISO UTC');
  check(consulta['timeMax']!.startsWith('2026-12-26T12:00:00'),
      'timeMax soma os dias');

  // Criação.
  final evento = jsonDecode(montarEvento(
      titulo: 'Reunião com João',
      inicio: agora,
      local: 'Sala 2',
      descricao: 'Levar proposta')) as Map;
  check(evento['summary'] == 'Reunião com João', 'título no corpo');
  check((evento['start'] as Map)['dateTime'] == '2026-12-24T12:00:00.000Z',
      'início no corpo');
  check((evento['end'] as Map)['dateTime'] == '2026-12-24T13:00:00.000Z',
      'fim padrão de 1 hora');
  check(evento['location'] == 'Sala 2', 'local no corpo');
  final semLocal = jsonDecode(
      montarEvento(titulo: 'X', inicio: agora, fim: agora)) as Map;
  check(!semLocal.containsKey('location'), 'local vazio não entra');

  final tarefa = jsonDecode(
      montarTarefa(titulo: 'Ligar', vencimento: agora)) as Map;
  check(tarefa['title'] == 'Ligar', 'título da tarefa');
  check(tarefa['due'] == '2026-12-24T12:00:00.000Z', 'vencimento');

  // Resumos.
  final resumoAgenda = resumirAgenda(eventos);
  check(resumoAgenda.contains('Reunião'), 'resumo cita reunião');
  check(resumirAgenda(const []).contains('Nenhum'), 'agenda vazia honesta');
  final resumoTarefas = resumirTarefas(tarefas);
  check(resumoTarefas.contains('2 tarefa(s)'), 'conta pendentes');
  check(!resumoTarefas.contains('Feita'), 'não lista concluída');
  check(resumirTarefas(const []).contains('Nenhuma'), 'tarefas vazias');

  // Escopos.
  final contaBase = ContaGoogleInfo(
    conectada: true,
    email: 'a@b.com',
    escopos: ContaGoogleRegras.escoposBase,
    expiraEmMs: 9999999999,
  );
  check(conferirEscoposAgenda(contaBase, AcaoAgenda.listarEventos).ok,
      'agenda tem escopo base');
  check(conferirEscoposAgenda(contaBase, AcaoAgenda.listarTarefas).ok,
      'tarefas têm escopo base');
  check(!AcaoAgenda.listarEventos.exigeConfirmacao,
      'listar não exige confirmação');
  check(urlAgenda('x').startsWith('https://www.googleapis.com/calendar/'),
      'URL do Calendar');
  check(urlTarefas('x').startsWith('https://www.googleapis.com/tasks/'),
      'URL do Tasks');

  if (erros == 0) {
    print('OK: agenda_google — eventos, tarefas, consulta e resumos (Fase 4).');
  } else {
    print('FALHOU: $erros problema(s).');
  }
}

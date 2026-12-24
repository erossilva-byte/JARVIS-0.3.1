import 'package:flutter/services.dart';

import '../core/agenda_google.dart';
import '../core/google_resposta.dart';

/// Acesso à Agenda Google e às Tarefas pela ponte nativa (Fase 4).
class AgendaGoogleService {
  AgendaGoogleService({MethodChannel? canal})
      : _canal = canal ?? const MethodChannel('com.jarvis.nova/google');

  final MethodChannel _canal;

  Future<RespostaGoogle> _chamar(
      String metodo, [Map<String, Object?>? args]) async {
    try {
      final dados = await _canal.invokeMapMethod<Object?, Object?>(metodo, args);
      if (dados == null) {
        return const RespostaGoogle.erro(
            CodigoGoogle.invalido, 'A ponte da agenda não respondeu.');
      }
      return RespostaGoogle.deJson({
        for (final e in dados.entries) '${e.key}': e.value,
      });
    } on MissingPluginException {
      return const RespostaGoogle.erro(
          CodigoGoogle.naoConfigurado, 'Ponte da agenda indisponível neste aparelho.');
    } on PlatformException catch (erro) {
      return RespostaGoogle.erro(
          CodigoGoogle.desconhecido,
          erro.message ?? 'Falha da ponte da agenda.');
    }
  }

  Future<RespostaGoogle> eventos({int dias = 7}) =>
      _chamar('agendaEventos', {'dias': dias});

  Future<RespostaGoogle> tarefas() => _chamar('agendaTarefas');

  Future<RespostaGoogle> criarEvento({
    required String titulo,
    required DateTime inicio,
    DateTime? fim,
    String local = '',
    String descricao = '',
  }) =>
      _chamar('agendaCriarEvento', {
        'args': {
          'titulo': titulo,
          'inicioMs': inicio.millisecondsSinceEpoch,
          if (fim != null) 'fimMs': fim.millisecondsSinceEpoch,
          'local': local,
          'descricao': descricao,
        },
      });

  Future<RespostaGoogle> criarTarefa({
    required String titulo,
    DateTime? vencimento,
  }) =>
      _chamar('agendaCriarTarefa', {
        'args': {
          'titulo': titulo,
          if (vencimento != null)
            'vencimentoMs': vencimento.millisecondsSinceEpoch,
        },
      });

  Future<RespostaGoogle> concluirTarefa(String id) =>
      _chamar('agendaConcluirTarefa', {'id': id});
}

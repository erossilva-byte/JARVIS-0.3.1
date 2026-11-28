import '../core/rotinas.dart';
import 'agenda_service.dart';
import 'fala_jarvis.dart';
import 'rotinas_store.dart';
import 'tarefas_da_voz.dart';

/// O que aconteceu numa rotina executada.
class RotinaExecutada {
  const RotinaExecutada({
    required this.rotina,
    required this.resultados,
    required this.ok,
    this.atrasoMinutos = 0,
  });

  final Rotina rotina;
  final List<String> resultados;
  final bool ok;
  final int atrasoMinutos;

  String get mensagem {
    final atraso = atrasoMinutos > 1
        ? ' (${atrasoMinutos} min depois do horário)'
        : '';
    return '${resumoDaExecucao(rotina, resultados)}$atraso';
  }
}

/// Rotinas: cria, agenda, executa e apaga.
///
/// O horário é agendado no `AlarmManager` pelo mesmo `AgendaService` dos
/// lembretes — um relógio só no app. O alarme toca com o app fechado (chega
/// como notificação do Android); os passos rodam aqui na primeira vez que o app
/// volta, e o resultado diz quanto tempo passou, sem fingir pontualidade.
class RotinasService {
  RotinasService({
    RotinasStore? store,
    AgendaService? agenda,
    TarefasDaVoz? tarefas,
    Future<void> Function(String)? falar,
  })  : _store = store,
        _agenda = agenda ?? AgendaService(),
        _tarefas = tarefas ?? TarefasDaVoz(),
        _falar = falar;

  RotinasStore? _store;
  final AgendaService _agenda;
  final TarefasDaVoz _tarefas;
  final Future<void> Function(String)? _falar;

  Future<RotinasStore> get store async =>
      _store ??= await RotinasStore.abrir();

  /// Cria a partir do que foi dito; `null` quando falta horário ou nome.
  Future<Rotina?> criarPorVoz(String texto, {DateTime? agora}) async {
    final loja = await store;
    final nova = rotinaDoPedido(texto, id: loja.proximoId(), agora: agora);
    if (nova == null) return null;
    await loja.salvar(nova);
    await agendar(nova, agora: agora);
    return nova;
  }

  /// Programa o próximo toque. Devolve `false` quando o Android recusou — a
  /// rotina fica salva, mas sem alarme, e a resposta diz isso.
  ///
  /// Um alarme por vez, sempre no próximo horário válido: é o que permite
  /// rotina de segunda/quarta/sexta sem inventar repetição que o
  /// `AlarmManager` não tem. Depois de rodar, a próxima é reprogramada.
  Future<bool> agendar(Rotina rotina, {DateTime? agora}) async {
    final quando = rotina.proximaExecucao(agora ?? DateTime.now());
    return _agenda.agendar(
      id: rotina.idDoAlarme,
      titulo: 'Rotina ${rotina.nome}',
      texto: rotina.descricaoNoAviso,
      quando: quando,
    );
  }

  /// Reagenda todas — usado na abertura do app e depois de reiniciar o celular,
  /// quando o `AlarmManager` perde os alarmes.
  Future<int> reagendarTodas({DateTime? agora}) async {
    final loja = await store;
    var agendadas = 0;
    for (final rotina in loja.listar().where((r) => r.ativa)) {
      if (await agendar(rotina, agora: agora)) agendadas += 1;
    }
    return agendadas;
  }

  /// Executa agora, sem esperar o horário.
  Future<RotinaExecutada> executarAgora(Rotina rotina, {DateTime? agora}) async {
    final tempo = agora ?? DateTime.now();
    final resultado = await _executar(rotina, agora: tempo);
    final loja = await store;
    await loja.marcarExecutada(rotina.id, em: tempo);
    // O próximo toque é reprogramado depois de rodar: um alarme por vez.
    if (rotina.ativa) {
      await agendar(rotina, agora: tempo.add(const Duration(minutes: 1)));
    }
    return resultado;
  }

  /// Roda as rotinas cujo horário passou enquanto o app estava fechado.
  Future<List<RotinaExecutada>> executarVencidas({DateTime? agora}) async {
    final loja = await store;
    final tempo = agora ?? DateTime.now();
    final prontas = loja.listar().where((r) => r.vencida(tempo)).toList();
    final saida = <RotinaExecutada>[];
    for (final rotina in prontas) {
      saida.add(await executarAgora(rotina, agora: tempo));
    }
    return saida;
  }

  Future<RotinaExecutada> _executar(Rotina rotina, {DateTime? agora}) async {
    final tempo = agora ?? DateTime.now();
    final alvo = DateTime(tempo.year, tempo.month, tempo.day,
        rotina.hora, rotina.minuto);
    final atraso = tempo.difference(alvo).inMinutes;
    final resultados = <String>[];
    var ok = true;
    for (final passo in rotina.passos) {
      switch (passo.tipo) {
        case PassoDaRotina.falar:
          try {
            if (_falar != null) {
              await _falar(passo.texto);
            } else {
              await FalaJarvis().falar(passo.texto);
            }
            resultados.add('falei “${passo.texto}”.');
          } catch (_) {
            ok = false;
            resultados.add('não consegui falar “${passo.texto}”.');
          }
        case PassoDaRotina.semTela:
          resultados.add('anotei “${passo.texto}” (passo sem ação no aparelho).');
        case PassoDaRotina.abrirApp:
        case PassoDaRotina.musica:
        case PassoDaRotina.volume:
        case PassoDaRotina.mensagem:
          try {
            final feito = await _tarefas.executar(passo.texto);
            if (feito == null) {
              ok = false;
              resultados.add('não soube executar “${passo.texto}”.');
            } else {
              ok = ok && feito.ok;
              resultados.add(feito.mensagem);
            }
          } catch (_) {
            ok = false;
            resultados.add('falhou “${passo.texto}”.');
          }
      }
    }
    return RotinaExecutada(
      rotina: rotina,
      resultados: resultados,
      ok: ok,
      atrasoMinutos: atraso > 0 ? atraso : 0,
    );
  }

  /// Texto para “quais rotinas eu tenho”.
  Future<String> listarComoTexto() async {
    final loja = await store;
    final rotinas = loja.listar();
    if (rotinas.isEmpty) {
      return 'Nenhuma rotina ainda. Diga, por exemplo: “cria uma rotina boa '
          'noite às 22h30 que fala boa noite e pausa a música”.';
    }
    return rotinas
        .map((r) => '${r.nome}, às ${r.horario}, ${r.quando}, '
            '${r.passos.length} ${r.passos.length == 1 ? 'passo' : 'passos'}'
            '${r.ativa ? '' : ' (desligada)'}.')
        .join(' ');
  }

  Future<bool> apagarPorNome(String nome) async {
    final loja = await store;
    final rotina = loja.porNome(nome);
    if (rotina == null) return false;
    await _agenda.cancelar(rotina.idDoAlarme);
    return loja.apagar(rotina.id);
  }
}

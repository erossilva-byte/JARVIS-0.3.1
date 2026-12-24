// Teste puro do coletor do briefing (Fase 5): paralelo, timeout por fonte,
// timeout total, offline, fonte nula e falha por seção.
// Rodar: dart --enable-asserts tool/briefing_coletor_test.dart
import 'dart:async';

import '../lib/core/briefing.dart';
import '../lib/core/briefing_coletor.dart';
import '../lib/core/clima.dart';
import '../lib/core/google_resposta.dart';

Future<void> main() async {
  var erros = 0;
  void check(bool cond, String msg) {
    if (!cond) {
      erros++;
      print('FALHA: $msg');
    }
  }

  final agora = DateTime(2026, 12, 24, 9);
  const tudoLigado = BriefingConfig();

  // --- Sucesso em paralelo ------------------------------------------------
  var chamadas = 0;
  final dados = await coletarBriefing(
    config: tudoLigado,
    agora: agora,
    fontes: BriefingFontes(
      emails: () async {
        chamadas++;
        return RespostaGoogle.ok({
          'itens': [
            {
              'id': 'm1',
              'de': 'Ana',
              'assunto': 'Fatura',
              'resumo': 'fechou',
              'importante': true,
            },
          ],
        });
      },
      eventos: () async {
        chamadas++;
        return RespostaGoogle.ok({
          'itens': [
            {'id': 'e1', 'titulo': 'Reunião', 'inicioMs': 1000},
          ],
        });
      },
      tarefas: () async {
        chamadas++;
        return RespostaGoogle.ok({
          'itens': [
            {'id': 't1', 'titulo': 'Pagar conta'},
          ],
        });
      },
      manchetes: () async {
        chamadas++;
        return RespostaGoogle.ok({
          'manchetes': [
            {'titulo': 'Nova ponte', 'fonte': 'G1', 'url': 'https://x/1'},
          ],
          'doCache': true,
        });
      },
      clima: () async {
        chamadas++;
        return (clima: const ClimaAgora(temperatura: 24, codigo: 0), lugar: 'São Paulo');
      },
    ),
  );
  check(chamadas == 5, 'as cinco fontes foram chamadas');
  check(dados.emails.length == 1 && dados.emailPrimeiroOk, 'e-mail lido');
  check(dados.eventos.length == 1 && dados.tarefas.length == 1, 'agenda e tarefas');
  check(dados.manchetes.length == 1, 'manchetes lidas');
  check(dados.clima != null && dados.lugar == 'São Paulo', 'clima e lugar');
  check(dados.da(SecaoBriefing.noticias)?.doCache == true, 'marca cache da fonte');
  check(dados.avisos.isEmpty, 'sem avisos quando tudo responde');
  check(!dados.tudoFalhou, 'não marcou tudo como falha');
  check(dados.secoesComFalha.isEmpty, 'sem seções com falha');

  // --- Seção desligada não é chamada --------------------------------------
  var chamouNoticias = false;
  final parciais = await coletarBriefing(
    config: const BriefingConfig(noticias: false, clima: false),
    agora: agora,
    fontes: BriefingFontes(
      emails: () async => RespostaGoogle.ok({'itens': const []}),
      manchetes: () async {
        chamouNoticias = true;
        return RespostaGoogle.ok({'manchetes': const []});
      },
    ),
  );
  check(!chamouNoticias, 'seção desligada não chama a fonte');
  check(!parciais.secoes.containsKey(SecaoBriefing.noticias),
      'seção desligada fica fora do resultado');
  check(parciais.da(SecaoBriefing.emails)?.ok == true, 'seção ligada rodou');
  check(parciais.da(SecaoBriefing.agenda)?.tentou == false,
      'fonte nula não é tentada');

  // --- Falha de uma fonte não derruba as outras ---------------------------
  final comFalha = await coletarBriefing(
    config: const BriefingConfig(noticias: false, clima: false),
    agora: agora,
    fontes: BriefingFontes(
      emails: () async =>
          const RespostaGoogle.erro(CodigoGoogle.rede, 'Sem internet.'),
      eventos: () async => RespostaGoogle.ok({'itens': const []}),
      tarefas: () async => throw StateError('ponte caiu'),
    ),
  );
  check(comFalha.da(SecaoBriefing.emails)?.tentou == true, 'falha marca tentativa');
  check(comFalha.da(SecaoBriefing.emails)?.ok == false, 'falha não é sucesso');
  check((comFalha.da(SecaoBriefing.emails)?.erro ?? '').contains('Sem internet'),
      'motivo da falha preservado');
  check(comFalha.da(SecaoBriefing.agenda)?.ok == true,
      'outra fonte continua ok');
  check(comFalha.da(SecaoBriefing.tarefas)?.ok == false, 'exceção vira falha');
  check(comFalha.secoesComFalha.contains(SecaoBriefing.emails),
      'lista seção com falha');
  check(comFalha.tudoFalhou == false, 'sucesso vazio ainda não é tudo falhou');
  check(comFalha.avisos.any((a) => a.contains('E-mails')),
      'aviso cita a seção');

  // --- Timeout por fonte ---------------------------------------------------
  final lento = Completer<RespostaGoogle>();
  final relogio = Stopwatch()..start();
  final comTimeout = await coletarBriefing(
    config: const BriefingConfig(agenda: false, tarefas: false, clima: false),
    agora: agora,
    timeoutFonte: const Duration(milliseconds: 40),
    timeoutTotal: const Duration(milliseconds: 200),
    fontes: BriefingFontes(
      emails: () async => RespostaGoogle.ok({
        'itens': [
          {'id': 'm1', 'de': 'Ana', 'assunto': 'Fatura', 'importante': true},
        ],
      }),
      manchetes: () => lento.future,
    ),
  );
  relogio.stop();
  check(comTimeout.da(SecaoBriefing.noticias)?.timeout == true,
      'fonte lenta é marcada como timeout');
  check(comTimeout.da(SecaoBriefing.emails)?.ok == true,
      'fonte rápida chega mesmo com timeout na outra');
  check(comTimeout.manchetes.isEmpty, 'fonte lenta não contribui');
  check(relogio.elapsedMilliseconds < 1500,
      'timeout por fonte não segura a coleta');
  check(comTimeout.avisos.any((a) => a.contains('demorou')),
      'aviso explica o timeout');
  lento.complete(const RespostaGoogle.erro(CodigoGoogle.rede, 'tarde'));

  // --- Offline: nenhuma fonte é chamada ------------------------------------
  var chamouOffline = false;
  final offline = await coletarBriefing(
    config: tudoLigado,
    agora: agora,
    offline: true,
    fontes: BriefingFontes(
      emails: () async {
        chamouOffline = true;
        return RespostaGoogle.ok({'itens': const []});
      },
      clima: () async {
        chamouOffline = true;
        throw StateError('não deveria chamar');
      },
    ),
  );
  check(!chamouOffline, 'offline não chama nenhuma fonte');
  check(offline.offline && offline.tudoFalhou, 'offline marcado como falha total');
  check(offline.secoes.length == 5, 'todas as seções ligadas marcadas');
  check(offline.da(SecaoBriefing.emails)?.offline == true,
      'seção marcada offline');
  check(offline.avisos.any((a) => a.contains('offline')),
      'aviso de modo offline');
  check(offline.emails.isEmpty && offline.clima == null, 'sem dados offline');

  // --- Tudo falhou ---------------------------------------------------------
  final tudoFalhou = await coletarBriefing(
    config: const BriefingConfig(agenda: false, tarefas: false),
    agora: agora,
    fontes: BriefingFontes(
      emails: () async =>
          const RespostaGoogle.erro(CodigoGoogle.rede, 'Fora do ar.'),
      manchetes: () async =>
          const RespostaGoogle.erro(CodigoGoogle.rede, 'Fora do ar.'),
      clima: () async => throw StateError('sem GPS'),
    ),
  );
  check(tudoFalhou.tudoFalhou, 'todas as fontes com falha marca tudo falhou');
  check(tudoFalhou.secoesComFalha.length == 3, 'três seções com falha');

  // --- Sem fonte nenhuma ----------------------------------------------------
  final semFontes = await coletarBriefing(
    config: const BriefingConfig(noticias: false, clima: false),
    agora: agora,
    fontes: const BriefingFontes(),
  );
  check(!semFontes.tudoFalhou, 'fontes nulas não contam como falha');
  check(semFontes.avisos.isEmpty, 'sem aviso para fonte nula');

  if (erros == 0) {
    print('OK: briefing_coletor — paralelo, timeout por fonte e total, offline e '
        'falha por seção (Fase 5).');
  } else {
    print('FALHOU: $erros problema(s).');
  }
}

extension on BriefingDados {
  bool get emailPrimeiroOk =>
      da(SecaoBriefing.emails)?.ok == true && emails.length == 1;
}

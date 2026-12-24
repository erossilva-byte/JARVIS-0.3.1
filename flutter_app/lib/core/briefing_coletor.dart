/// Coletor do briefing (Fase 5) — junta as fontes em paralelo, com timeout.
///
/// Dart puro: as fontes chegam como funções (`Future<RespostaGoogle>`) e o
/// resultado traz o que cada seção devolveu e o estado de cada uma. Nada aqui
/// fala com Android nem com rede; quem monta as fontes reais é
/// `services/briefing_service.dart`.
///
/// Regras:
/// - cada fonte tem 6 s (`briefingTimeoutFonte`) e o conjunto tem 12 s
///   (`briefingTimeoutTotal`);
/// - fonte que estoura o tempo fica marcada como `timeout` e não segura as
///   outras;
/// - em modo offline nenhuma fonte é chamada: todas as seções ligadas ficam
///   marcadas como `offline`;
/// - seção sem fonte (por exemplo, sem conta Google conectada) não é chamada e
///   fica “não tentada”.
library;

import 'dart:async';

import 'agenda_google.dart';
import 'briefing.dart';
import 'clima.dart';
import 'gmail.dart';
import 'google_resposta.dart';
import 'noticias_manchetes.dart';

/// O que aconteceu com uma seção nesta coleta.
class ColetaSecao {
  const ColetaSecao({
    this.tentou = false,
    this.ok = false,
    this.timeout = false,
    this.offline = false,
    this.erro = '',
    this.doCache = false,
  });

  /// A fonte foi chamada.
  final bool tentou;

  /// A fonte respondeu com sucesso.
  final bool ok;

  /// A fonte estourou o tempo e foi ignorada.
  final bool timeout;

  /// Não foi chamada porque o aparelho está offline.
  final bool offline;

  /// Motivo da falha, quando houve.
  final String erro;

  /// A resposta veio do cache da própria fonte (notícias, por exemplo).
  final bool doCache;

  Map<String, Object?> paraJson() => {
        'tentou': tentou,
        'ok': ok,
        'timeout': timeout,
        'offline': offline,
        'erro': erro,
        'doCache': doCache,
      };
}

/// Dados brutos coletados das fontes, com o estado de cada seção.
class BriefingDados {
  const BriefingDados({
    this.emails = const [],
    this.eventos = const [],
    this.tarefas = const [],
    this.manchetes = const [],
    this.clima,
    this.lugar = '',
    this.secoes = const {},
    this.offline = false,
    this.tudoFalhou = false,
  });

  final List<MensagemGmail> emails;
  final List<EventoGoogle> eventos;
  final List<TarefaGoogle> tarefas;
  final List<Manchete> manchetes;
  final ClimaAgora? clima;
  final String lugar;
  final Map<SecaoBriefing, ColetaSecao> secoes;
  final bool offline;

  /// Nenhuma fonte ligada respondeu com sucesso (nem vazia): rede fora, timeout
  /// ou falha de todas.
  final bool tudoFalhou;

  ColetaSecao? da(SecaoBriefing secao) => secoes[secao];

  /// Avisos honestos para o briefing e a tela.
  List<String> get avisos {
    final saida = <String>[];
    final secoesOffline =
        secoes.values.any((coleta) => coleta.offline);
    if (secoesOffline) {
      saida.add('Modo offline: o resumo usou só o que estava guardado.');
    }
    secoes.forEach((secao, coleta) {
      if (coleta.offline) return;
      if (coleta.timeout) {
        saida.add('${secao.rotulo}: a fonte demorou mais de '
            '${briefingTimeoutFonte.inSeconds} segundos e ficou de fora.');
      } else if (coleta.tentou && !coleta.ok && coleta.erro.isNotEmpty) {
        saida.add('${secao.rotulo}: ${coleta.erro}');
      }
    });
    return saida;
  }

  List<SecaoBriefing> get secoesComFalha => [
        for (final entrada in secoes.entries)
          if (entrada.value.tentou && !entrada.value.ok) entrada.key,
      ];
}

/// Funções das fontes. Qualquer uma pode vir nula (seção sem conta conectada
/// ou sem serviço disponível).
class BriefingFontes {
  const BriefingFontes({
    this.emails,
    this.eventos,
    this.tarefas,
    this.manchetes,
    this.clima,
  });

  final Future<RespostaGoogle> Function()? emails;
  final Future<RespostaGoogle> Function()? eventos;
  final Future<RespostaGoogle> Function()? tarefas;
  final Future<RespostaGoogle> Function()? manchetes;

  /// Devolve o clima e o lugar, ou lança erro explicado.
  final Future<({ClimaAgora clima, String lugar})> Function()? clima;
}

class _Resposta {
  const _Resposta({
    required this.coleta,
    this.lista = const [],
    this.clima,
    this.lugar = '',
  });

  final ColetaSecao coleta;
  final List<Object?> lista;
  final ClimaAgora? clima;
  final String lugar;
}

List<MensagemGmail> _lerEmails(RespostaGoogle r) {
  final itens = r.dados is Map ? (r.dados as Map)['itens'] : null;
  if (itens is! List) return const [];
  return [for (final item in itens) MensagemGmail.deJson(item)];
}

List<EventoGoogle> _lerEventos(RespostaGoogle r) {
  final itens = r.dados is Map ? (r.dados as Map)['itens'] : null;
  if (itens is! List) return const [];
  return [for (final item in itens) EventoGoogle.deJson(item)];
}

List<TarefaGoogle> _lerTarefas(RespostaGoogle r) {
  final itens = r.dados is Map ? (r.dados as Map)['itens'] : null;
  if (itens is! List) return const [];
  return [for (final item in itens) TarefaGoogle.deJson(item)];
}

List<Manchete> _lerManchetes(RespostaGoogle r) {
  final dados = r.dados;
  final brutos = dados is Map ? dados['manchetes'] : null;
  if (brutos is! List) return const [];
  return [for (final item in brutos) Manchete.deJson(item)];
}

/// Coleta todas as seções ligadas, em paralelo, respeitando os timeouts.
Future<BriefingDados> coletarBriefing({
  required BriefingConfig config,
  required BriefingFontes fontes,
  required DateTime agora,
  bool offline = false,
  Duration timeoutFonte = briefingTimeoutFonte,
  Duration timeoutTotal = briefingTimeoutTotal,
}) async {
  final ativas = config.secoesAtivas;
  if (offline) {
    return BriefingDados(
      offline: true,
      tudoFalhou: true,
      secoes: {
        for (final secao in ativas)
          secao: const ColetaSecao(
            offline: true,
            erro: 'Sem conexão com a rede.',
          ),
      },
    );
  }

  Future<_Resposta> limitar(
    SecaoBriefing secao,
    Future<_Resposta> Function() chamar,
  ) async {
    final prazo = timeoutFonte < timeoutTotal ? timeoutFonte : timeoutTotal;
    try {
      return await chamar().timeout(
        prazo,
        onTimeout: () => _Resposta(
          coleta: ColetaSecao(
            tentou: true,
            timeout: true,
            erro: 'A fonte demorou mais de ${prazo.inSeconds} s.',
          ),
        ),
      );
    } catch (erro) {
      return _Resposta(
        coleta: ColetaSecao(tentou: true, erro: '$erro'),
      );
    }
  }

  Future<_Resposta> respostaGoogle(
    SecaoBriefing secao,
    Future<RespostaGoogle> Function()? fonte,
  ) {
    if (fonte == null) {
      return Future.value(const _Resposta(coleta: ColetaSecao()));
    }
    return limitar(secao, () async {
      final r = await fonte();
      if (!r.ok) {
        return _Resposta(
          coleta: ColetaSecao(tentou: true, erro: r.erro),
        );
      }
      final doCache = r.dados is Map && (r.dados as Map)['doCache'] == true;
      final List<Object?> lista = switch (secao) {
        SecaoBriefing.emails => _lerEmails(r).cast<Object?>(),
        SecaoBriefing.agenda => _lerEventos(r).cast<Object?>(),
        SecaoBriefing.tarefas => _lerTarefas(r).cast<Object?>(),
        SecaoBriefing.noticias => _lerManchetes(r).cast<Object?>(),
        SecaoBriefing.clima => const <Object?>[],
      };
      return _Resposta(
        coleta: ColetaSecao(tentou: true, ok: true, doCache: doCache),
        lista: lista,
      );
    });
  }

  final futuros = <SecaoBriefing, Future<_Resposta>>{};
  for (final secao in ativas) {
    switch (secao) {
      case SecaoBriefing.emails:
        futuros[secao] = respostaGoogle(secao, fontes.emails);
      case SecaoBriefing.agenda:
        futuros[secao] = respostaGoogle(secao, fontes.eventos);
      case SecaoBriefing.tarefas:
        futuros[secao] = respostaGoogle(secao, fontes.tarefas);
      case SecaoBriefing.noticias:
        futuros[secao] = respostaGoogle(secao, fontes.manchetes);
      case SecaoBriefing.clima:
        final fonte = fontes.clima;
        if (fonte == null) {
          futuros[secao] = Future.value(const _Resposta(coleta: ColetaSecao()));
        } else {
          futuros[secao] = limitar(secao, () async {
            final achado = await fonte();
            return _Resposta(
              coleta: const ColetaSecao(tentou: true, ok: true),
              clima: achado.clima,
              lugar: achado.lugar,
            );
          });
        }
    }
  }

  final respostas = <SecaoBriefing, _Resposta>{};
  if (futuros.isNotEmpty) {
    for (final entrada in futuros.entries) {
      // Cada seção guarda o resultado quando chega; o total não espera por
      // fonte que já estourou o tempo.
      unawaited(entrada.value.then((r) {
        respostas[entrada.key] = r;
      }));
    }
    await Future.wait(futuros.values)
        .timeout(timeoutTotal, onTimeout: () => const <_Resposta>[])
        .catchError((_) => const <_Resposta>[]);
    // Deixa os callbacks de .then rodarem antes de ler o mapa.
    await Future<void>.delayed(Duration.zero);
  }

  final secoes = <SecaoBriefing, ColetaSecao>{};
  for (final secao in ativas) {
    final resposta = respostas[secao];
    if (resposta != null) {
      secoes[secao] = resposta.coleta;
    } else if (!futuros.containsKey(secao) || futuros[secao] == null) {
      secoes[secao] = const ColetaSecao();
    } else {
      secoes[secao] = const ColetaSecao(
        tentou: true,
        timeout: true,
        erro: 'Tempo total do briefing esgotado.',
      );
    }
  }

  List<T> listaDe<T>(SecaoBriefing secao) {
    final lista = respostas[secao]?.lista;
    if (lista == null) return <T>[];
    return [for (final item in lista) if (item is T) item];
  }

  final emails = listaDe<MensagemGmail>(SecaoBriefing.emails);
  final eventos = listaDe<EventoGoogle>(SecaoBriefing.agenda);
  final tarefas = listaDe<TarefaGoogle>(SecaoBriefing.tarefas);
  final manchetes = listaDe<Manchete>(SecaoBriefing.noticias);
  final clima = respostas[SecaoBriefing.clima]?.clima;
  final lugar = respostas[SecaoBriefing.clima]?.lugar ?? '';

  final tentadas =
      secoes.entries.where((e) => e.value.tentou).toList();
  final tudoFalhou =
      tentadas.isNotEmpty && tentadas.every((e) => !e.value.ok);

  return BriefingDados(
    emails: emails,
    eventos: eventos,
    tarefas: tarefas,
    manchetes: manchetes,
    clima: clima,
    lugar: lugar,
    secoes: secoes,
    offline: false,
    tudoFalhou: tudoFalhou,
  );
}

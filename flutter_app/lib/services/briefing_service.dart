import 'package:flutter/services.dart';

import '../core/agenda_google.dart';
import '../core/briefing.dart';
import '../core/briefing_coletor.dart';
import '../core/conta_google.dart';
import '../core/discreicao.dart';
import '../core/gmail.dart';
import '../core/google_resposta.dart';
import '../core/musica_do_aparelho.dart';
import 'agenda_google_service.dart';
import 'aparelho_service.dart';
import 'briefing_store.dart';
import 'clima_service.dart';
import 'conta_google_service.dart';
import 'fala_jarvis.dart';
import 'gmail_service.dart';
import 'noticias_service.dart';

/// Resultado de uma execução do briefing.
class ResultadoBriefing {
  const ResultadoBriefing({
    this.briefing,
    this.novos = const [],
    this.exibido = false,
    this.motivo = '',
    this.silenciado = false,
    this.falou = false,
  });

  /// Briefing gerado ou vindo do cache; `null` quando o aviso ao abrir foi
  /// bloqueado antes da coleta (desligado, fora do horário ou silenciado).
  final Briefing? briefing;

  /// Itens que ainda não apareceram hoje.
  final List<BriefingItem> novos;

  /// `true` quando o cartão/notificação devem aparecer.
  final bool exibido;

  /// Motivo curto de não exibir: `desligado`, `fora_do_horario`,
  /// `silenciado` ou `sem_novidades`.
  final String motivo;
  final bool silenciado;

  /// A fala curta saiu pelo alto-falante (respeitando a discrição e a mídia).
  final bool falou;
}

/// Briefing: coleta e-mail, agenda, tarefas, notícias e clima e monta o resumo.
///
/// Reaproveita os serviços da Fase 4 (`GmailService`, `AgendaGoogleService`,
/// `NoticiasService`, `ClimaService`, `ContaGoogleService`) — não há segundo
/// cliente HTTP nem segundo relógio. A coleta roda em paralelo com timeout de
/// 6 s por fonte e 12 s no total (`coletarBriefing`).
///
/// Regras:
/// - sem conta Google conectada, e-mails/agenda/tarefas ficam de fora e o
///   briefing avisa que falta conectar; notícias e clima continuam;
/// - offline: nenhuma fonte é chamada; usa o cache válido (30 min) e marca como
///   cache; sem cache, devolve briefing vazio com aviso honesto;
/// - com discrição ligada, mídia tocando ou canal ausente, a fala curta não
///   sai; o cartão continua mostrando o texto;
/// - o mesmo item não é mostrado de novo no mesmo dia (estado do dia);
/// - aviso ao abrir só depois do horário escolhido e enquanto não silenciado.
class BriefingService {
  BriefingService({
    BriefingStore? store,
    GmailService? gmail,
    AgendaGoogleService? agenda,
    NoticiasService? noticias,
    ClimaService? clima,
    ContaGoogleService? conta,
    AparelhoService? aparelho,
    DateTime Function()? relogio,
    Future<bool> Function()? offline,
    Future<bool> Function()? vozPermitida,
    Future<bool> Function(String titulo, String texto)? notificar,
    Future<void> Function(String texto)? falar,
  })  : _store = store,
        _gmail = gmail ?? GmailService(),
        _agenda = agenda ?? AgendaGoogleService(),
        _noticias = noticias ?? NoticiasService(),
        _clima = clima ?? ClimaService(),
        _conta = conta ?? ContaGoogleService(),
        _aparelho = aparelho ?? AparelhoService(),
        _relogio = relogio ?? DateTime.now,
        _offline = offline,
        _vozPermitida = vozPermitida,
        _notificar = notificar,
        _falar = falar;

  BriefingStore? _store;
  final GmailService _gmail;
  final AgendaGoogleService _agenda;
  final NoticiasService _noticias;
  final ClimaService _clima;
  final ContaGoogleService _conta;
  final AparelhoService _aparelho;
  final DateTime Function() _relogio;
  final Future<bool> Function()? _offline;
  final Future<bool> Function()? _vozPermitida;
  final Future<bool> Function(String titulo, String texto)? _notificar;
  final Future<void> Function(String texto)? _falar;

  static const MethodChannel canalBriefing =
      MethodChannel('com.jarvis.nova/briefing');

  Future<BriefingStore> get store async => _store ??= await BriefingStore.abrir();

  Future<BriefingConfig> config() async => (await store).lerConfig();

  Future<bool> salvarConfig(BriefingConfig config) async =>
      (await store).salvarConfig(config);

  /// Desliga uma seção do briefing (usado por “desligar aviso de e-mail”).
  Future<BriefingConfig> desligarSecao(SecaoBriefing secao) async {
    final loja = await store;
    final nova = configuracaoDaFerramenta(loja.lerConfig(), secao);
    await loja.salvarConfig(nova);
    return nova;
  }

  /// Silencia o aviso de hoje (até a meia-noite seguinte).
  Future<BriefingConfig> silenciarHoje({DateTime? agora}) async {
    final loja = await store;
    final tempo = agora ?? _relogio();
    final nova = loja.lerConfig().silenciarHoje(tempo);
    await loja.salvarConfig(nova);
    return nova;
  }

  /// `true` quando o aparelho informou que está sem rede.
  Future<bool> offlineAgora() async {
    if (_offline != null) return _offline();
    try {
      final info = await _aparelho.infoDispositivo();
      return info.rede == 'offline';
    } catch (_) {
      // Canal ausente (teste/desktop): não afirma offline.
      return false;
    }
  }

  Future<bool> _temConta() async {
    try {
      final info = await _conta.estado();
      return info.conectada;
    } catch (_) {
      return false;
    }
  }

  /// Pode falar agora? Respeita o modo discrição e a mídia tocando.
  Future<bool> _podeFalar() async {
    if (_vozPermitida != null) return _vozPermitida();
    if (!Discreicao.falaPermitida) return false;
    try {
      final atual = await _aparelho.midiaAtual();
      final estado = EstadoDaMusica.deMapa(atual.detalhes['estado']);
      if (estado?.tocando ?? false) return false;
    } catch (_) {
      // Sem canal de mídia, a discrição continua valendo.
    }
    return true;
  }

  Future<bool> _notificarPadrao(String titulo, String texto) async {
    if (_notificar != null) return _notificar(titulo, texto);
    try {
      final dados = await canalBriefing.invokeMapMethod<Object?, Object?>(
        'notificar',
        {'titulo': titulo, 'texto': texto},
      );
      return dados?['ok'] == true;
    } on MissingPluginException {
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<void> _falarPadrao(String texto) async {
    if (_falar != null) {
      await _falar(texto);
      return;
    }
    await FalaJarvis().falar(texto);
  }

  /// Gera o briefing agora.
  ///
  /// Com [aoAbrir] verdadeiro aplica os bloqueios do aviso (interruptor,
  /// horário, silêncio), a deduplicação do dia, a notificação nativa e a fala
  /// curta. Com [forcar] verdadeiro (voz/“resumo do dia”) ignora horário e
  /// silêncio, mas continua respeitando as seções ligadas.
  Future<ResultadoBriefing> gerar({
    bool aoAbrir = false,
    bool forcar = false,
    DateTime? agora,
  }) async {
    final tempo = agora ?? _relogio();
    final loja = await store;
    final cfg = loja.lerConfig();
    final estado = loja.lerEstado();

    if (aoAbrir && !forcar) {
      if (!cfg.avisarAoAbrir) {
        return const ResultadoBriefing(motivo: 'desligado');
      }
      if (cfg.silenciadoEm(tempo)) {
        return const ResultadoBriefing(motivo: 'silenciado', silenciado: true);
      }
      if (!cfg.exibivelEm(tempo)) {
        return const ResultadoBriefing(motivo: 'fora_do_horario');
      }
    }

    final offline = await offlineAgora();
    final cache = loja.lerCache();
    final cacheValido = cache != null &&
        cache.validoEm(tempo.millisecondsSinceEpoch) &&
        !cache.vazio;

    Briefing briefing;
    if (offline) {
      if (cacheValido) {
        briefing = Briefing(
          geradoEmMs: cache.geradoEmMs,
          itens: [for (final item in cache.itens) if (cfg.secaoAtiva(item.secao)) item],
          avisos: const [
            'Modo offline: o resumo usou só o que estava guardado.',
          ],
          secoesComFalha: [
            for (final s in cfg.secoesAtivas)
              if (s != SecaoBriefing.clima) s,
          ],
          semConta: cache.semConta,
          doCache: true,
        );
      } else {
        briefing = Briefing(
          geradoEmMs: tempo.millisecondsSinceEpoch,
          avisos: const [
            'Modo offline e sem resumo guardado: não busquei nada na rede.',
          ],
          secoesComFalha: cfg.secoesAtivas,
        );
      }
    } else {
      final temConta = cfg.emails || cfg.agenda || cfg.tarefas
          ? await _temConta()
          : false;
      final fontes = BriefingFontes(
        emails: !cfg.emails || !temConta
            ? null
            : () => _gmail.listar(
                  consulta: ConsultaGmail.importantes,
                  limite: 5,
                ),
        eventos: !cfg.agenda || !temConta
            ? null
            : () => _agenda.eventos(dias: 2),
        tarefas: !cfg.tarefas || !temConta
            ? null
            : () => _agenda.tarefas(),
        manchetes: !cfg.noticias ? null : () => _noticias.buscar(),
        clima: !cfg.clima ? null : () => _clima.atual(),
      );
      final dados = await coletarBriefing(
        config: cfg,
        fontes: fontes,
        agora: tempo,
        offline: false,
      );
      final semConta = (cfg.emails || cfg.agenda || cfg.tarefas) && !temConta;
      if (dados.tudoFalhou && cacheValido) {
        briefing = Briefing(
          geradoEmMs: cache.geradoEmMs,
          itens: [
            for (final item in cache.itens)
              if (cfg.secaoAtiva(item.secao)) item,
          ],
          avisos: [
            'Nenhuma fonte respondeu agora. Mostrando o resumo guardado.',
            ...dados.avisos,
          ],
          secoesComFalha: dados.secoesComFalha,
          semConta: semConta,
          doCache: true,
        );
      } else {
        briefing = montarBriefing(
          config: cfg,
          agora: tempo,
          emails: dados.emails,
          eventos: dados.eventos,
          tarefas: dados.tarefas,
          manchetes: dados.manchetes,
          clima: dados.clima,
          lugar: dados.lugar,
          semConta: semConta,
          avisos: dados.avisos,
          secoesComFalha: dados.secoesComFalha,
        );
        if (!briefing.vazio) {
          await loja.salvarCache(briefing);
        }
      }
    }

    final novos = aoAbrir && !forcar
        ? itensNovosHoje(briefing, estado, tempo)
        : briefing.itens;

    if (aoAbrir && !forcar) {
      if (novos.isEmpty) {
        return ResultadoBriefing(
          briefing: briefing,
          novos: const [],
          exibido: false,
          motivo: 'sem_novidades',
        );
      }
      await loja.salvarEstado(estado.marcarVistos(
        novos.map((item) => item.id),
        agora: tempo,
        ultimoResumoMs: tempo.millisecondsSinceEpoch,
      ));
    } else {
      await loja.salvarEstado(estado.marcarVistos(
        briefing.itens.map((item) => item.id),
        agora: tempo,
        ultimoResumoMs: tempo.millisecondsSinceEpoch,
      ));
    }

    var falou = false;
    if (novos.isNotEmpty) {
      final resumo = Briefing(
        geradoEmMs: briefing.geradoEmMs,
        itens: novos,
        avisos: briefing.avisos,
        secoesComFalha: briefing.secoesComFalha,
        semConta: briefing.semConta,
        doCache: briefing.doCache,
      );
      if (aoAbrir) {
        await _notificarPadrao('Resumo do dia', textoDaNotificacao(resumo));
      }
      if (await _podeFalar()) {
        try {
          await _falarPadrao(falaCurta(resumo));
          falou = true;
        } catch (_) {
          falou = false;
        }
      }
    }

    return ResultadoBriefing(
      briefing: briefing,
      novos: novos,
      exibido: !aoAbrir || novos.isNotEmpty,
      motivo: '',
      falou: falou,
    );
  }

  /// Fala curta do último briefing guardado no cache, ou string vazia.
  Future<String> ultimoResumoFalado() async {
    final cache = (await store).lerCache();
    if (cache == null || cache.vazio) return '';
    return falaCurta(cache);
  }
}

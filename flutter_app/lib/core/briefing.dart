/// Briefing (Fase 5) — proatividade e aviso ao abrir.
///
/// Aqui ficam as regras puras, sem Flutter, sem rede e sem canal nativo:
///
/// - configuração do briefing (ligar/desligar, seções, horário, silenciar
///   hoje, VIPs e palavras-chave);
/// - estado do dia (itens já mostrados, para não repetir o mesmo item no mesmo
///   dia);
/// - classificação de e-mail importante: rótulo IMPORTANT, estrela, VIP ou
///   palavra-chave;
/// - resumo extrativo local (sem IA e sem rede);
/// - montagem do briefing a partir do que cada fonte devolveu;
/// - frase curta falada, texto do cartão e texto da notificação;
/// - JSON da configuração, do estado e do cache.
///
/// Quem busca os dados é `services/briefing_service.dart`; quem junta as
/// fontes em paralelo com timeout é `core/briefing_coletor.dart`.
library;

import 'dart:convert';

import 'agenda_google.dart';
import 'clima.dart';
import 'gmail.dart';
import 'noticias_manchetes.dart';

/// Chaves das preferências do briefing (config, estado do dia e cache).
const String chaveBriefingConfig = 'jarvis.briefing.config.v1';
const String chaveBriefingEstado = 'jarvis.briefing.estado.v1';
const String chaveBriefingCache = 'jarvis.briefing.cache.v1';

/// Limites de tempo da coleta: 6 s por fonte e 12 s no total.
const Duration briefingTimeoutFonte = Duration(seconds: 6);
const Duration briefingTimeoutTotal = Duration(seconds: 12);

/// Validade do cache do briefing: 30 minutos.
const Duration briefingValidadeCache = Duration(minutes: 30);

/// Seções que o briefing pode mostrar.
enum SecaoBriefing {
  emails('emails', 'E-mails'),
  agenda('agenda', 'Agenda'),
  tarefas('tarefas', 'Tarefas'),
  noticias('noticias', 'Notícias'),
  clima('clima', 'Clima');

  const SecaoBriefing(this.chave, this.rotulo);

  final String chave;
  final String rotulo;

  static SecaoBriefing? porChave(String chave) {
    for (final secao in values) {
      if (secao.chave == chave) return secao;
    }
    return null;
  }
}

/// Configuração do briefing, guardada em `jarvis.briefing.config.v1`.
class BriefingConfig {
  const BriefingConfig({
    this.avisarAoAbrir = true,
    this.emails = true,
    this.agenda = true,
    this.tarefas = true,
    this.noticias = true,
    this.clima = true,
    this.hora = 7,
    this.minuto = 0,
    this.silenciadoAteMs = 0,
    this.vips = const [],
    this.palavrasChave = const [],
  });

  /// Liga/desliga o aviso ao abrir.
  final bool avisarAoAbrir;
  final bool emails;
  final bool agenda;
  final bool tarefas;
  final bool noticias;
  final bool clima;

  /// Horário a partir do qual o aviso ao abrir aparece (padrão 07:00).
  final int hora;
  final int minuto;

  /// Fim do silêncio pedido em “silenciar hoje” (0 = sem silêncio).
  final int silenciadoAteMs;

  /// Remetentes (e-mail ou nome) que contam como importantes.
  final List<String> vips;

  /// Palavras que, no assunto ou no resumo, contam como importantes.
  final List<String> palavrasChave;

  String get horarioAviso =>
      '${hora.toString().padLeft(2, '0')}:${minuto.toString().padLeft(2, '0')}';

  bool secaoAtiva(SecaoBriefing secao) => switch (secao) {
        SecaoBriefing.emails => emails,
        SecaoBriefing.agenda => agenda,
        SecaoBriefing.tarefas => tarefas,
        SecaoBriefing.noticias => noticias,
        SecaoBriefing.clima => clima,
      };

  List<SecaoBriefing> get secoesAtivas =>
      [for (final s in SecaoBriefing.values) if (secaoAtiva(s)) s];

  /// Está silenciado agora? (silêncio de hoje, contado em milissegundos)
  bool silenciadoEm(DateTime agora) =>
      silenciadoAteMs > 0 && agora.millisecondsSinceEpoch < silenciadoAteMs;

  /// O aviso ao abrir deve aparecer neste momento?
  ///
  /// Exige o interruptor ligado, ao menos uma seção ativa, uma seção de rede,
  /// hora igual ou depois do horário escolhido e nenhum silêncio em vigor.
  bool exibivelEm(DateTime agora) {
    if (!avisarAoAbrir) return false;
    if (secoesAtivas.isEmpty) return false;
    if (silenciadoEm(agora)) return false;
    final alvo = DateTime(agora.year, agora.month, agora.day, hora, minuto);
    return !agora.isBefore(alvo);
  }

  /// Próximo momento em que o aviso pode aparecer, quando não agora.
  DateTime proximaExibicao(DateTime agora) {
    final alvo = DateTime(agora.year, agora.month, agora.day, hora, minuto);
    if (agora.isBefore(alvo)) return alvo;
    final amanha = DateTime(agora.year, agora.month, agora.day + 1, hora, minuto);
    if (silenciadoEm(agora)) {
      final fim = DateTime.fromMillisecondsSinceEpoch(silenciadoAteMs);
      return fim.isAfter(amanha) ? fim : amanha;
    }
    return amanha;
  }

  BriefingConfig copiarCom({
    bool? avisarAoAbrir,
    bool? emails,
    bool? agenda,
    bool? tarefas,
    bool? noticias,
    bool? clima,
    int? hora,
    int? minuto,
    int? silenciadoAteMs,
    List<String>? vips,
    List<String>? palavrasChave,
  }) =>
      BriefingConfig(
        avisarAoAbrir: avisarAoAbrir ?? this.avisarAoAbrir,
        emails: emails ?? this.emails,
        agenda: agenda ?? this.agenda,
        tarefas: tarefas ?? this.tarefas,
        noticias: noticias ?? this.noticias,
        clima: clima ?? this.clima,
        hora: hora ?? this.hora,
        minuto: minuto ?? this.minuto,
        silenciadoAteMs: silenciadoAteMs ?? this.silenciadoAteMs,
        vips: vips ?? this.vips,
        palavrasChave: palavrasChave ?? this.palavrasChave,
      );

  /// Silencia o aviso só pelo resto do dia de [agora] (meia-noite seguinte).
  BriefingConfig silenciarHoje(DateTime agora) {
    final amanha = DateTime(agora.year, agora.month, agora.day + 1);
    return copiarCom(silenciadoAteMs: amanha.millisecondsSinceEpoch);
  }

  Map<String, Object?> paraJson() => {
        'avisarAoAbrir': avisarAoAbrir,
        'emails': emails,
        'agenda': agenda,
        'tarefas': tarefas,
        'noticias': noticias,
        'clima': clima,
        'hora': hora,
        'minuto': minuto,
        'silenciadoAteMs': silenciadoAteMs,
        'vips': vips,
        'palavrasChave': palavrasChave,
      };

  static BriefingConfig deJson(Object? bruto) {
    Object? dados = bruto;
    if (dados is String) {
      try {
        dados = jsonDecode(dados);
      } catch (_) {
        return const BriefingConfig();
      }
    }
    if (dados is! Map) return const BriefingConfig();
    final hora = (dados['hora'] as num?)?.toInt() ?? 7;
    final minuto = (dados['minuto'] as num?)?.toInt() ?? 0;
    List<String> termos(Object? valor) {
      if (valor is! List) return const [];
      return [
        for (final item in valor)
          if (item is String && item.trim().isNotEmpty) item.trim(),
      ];
    }

    return BriefingConfig(
      avisarAoAbrir: dados['avisarAoAbrir'] != false,
      emails: dados['emails'] != false,
      agenda: dados['agenda'] != false,
      tarefas: dados['tarefas'] != false,
      noticias: dados['noticias'] != false,
      clima: dados['clima'] != false,
      hora: (hora >= 0 && hora <= 23) ? hora : 7,
      minuto: (minuto >= 0 && minuto <= 59) ? minuto : 0,
      silenciadoAteMs: (dados['silenciadoAteMs'] as num?)?.toInt() ?? 0,
      vips: termos(dados['vips']),
      palavrasChave: termos(dados['palavrasChave']),
    );
  }
}

/// Dia no formato `ano-mes-dia`, usado para “não repetir no mesmo dia”.
String diaDoBriefing(DateTime agora) =>
    '${agora.year.toString().padLeft(4, '0')}-'
    '${agora.month.toString().padLeft(2, '0')}-'
    '${agora.day.toString().padLeft(2, '0')}';

/// Estado do dia: itens já mostrados e quando o último resumo foi gerado.
class BriefingEstado {
  const BriefingEstado({
    this.dia = '',
    this.itensVistos = const [],
    this.ultimoResumoMs = 0,
  });

  final String dia;
  final List<String> itensVistos;
  final int ultimoResumoMs;

  bool jaVisto(String id, DateTime agora) =>
      dia == diaDoBriefing(agora) && itensVistos.contains(id);

  /// Marca os ids como vistos hoje; vira o dia quando o dia mudou.
  BriefingEstado marcarVistos(
    Iterable<String> ids, {
    required DateTime agora,
    int? ultimoResumoMs,
  }) {
    final hoje = diaDoBriefing(agora);
    final base = dia == hoje ? [...itensVistos] : <String>[];
    for (final id in ids) {
      if (id.isNotEmpty && !base.contains(id)) base.add(id);
    }
    return BriefingEstado(
      dia: hoje,
      itensVistos: base,
      ultimoResumoMs: ultimoResumoMs ?? this.ultimoResumoMs,
    );
  }

  Map<String, Object?> paraJson() => {
        'dia': dia,
        'itensVistos': itensVistos,
        'ultimoResumoMs': ultimoResumoMs,
      };

  static BriefingEstado deJson(Object? bruto) {
    Object? dados = bruto;
    if (dados is String) {
      try {
        dados = jsonDecode(dados);
      } catch (_) {
        return const BriefingEstado();
      }
    }
    if (dados is! Map) return const BriefingEstado();
    final vistos = dados['itensVistos'];
    return BriefingEstado(
      dia: (dados['dia'] ?? '').toString(),
      itensVistos: vistos is List
          ? [for (final item in vistos) if (item is String) item]
          : const [],
      ultimoResumoMs: (dados['ultimoResumoMs'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Um item do briefing (e-mail, compromisso, tarefa, manchete ou clima).
class BriefingItem {
  const BriefingItem({
    required this.id,
    required this.secao,
    required this.titulo,
    this.detalhe = '',
    this.fonte = '',
    this.url = '',
    this.remetente = '',
    this.dataMs = 0,
  });

  /// Identificador estável para não repetir o mesmo item no mesmo dia.
  final String id;
  final SecaoBriefing secao;
  final String titulo;
  final String detalhe;

  /// Fonte do item (remetente resumido, nome da manchete, lugar do clima).
  final String fonte;
  final String url;

  /// Remetente, quando o item é um e-mail (para “responder”).
  final String remetente;
  final int dataMs;

  bool get temUrl => url.trim().isNotEmpty;

  Map<String, Object?> paraJson() => {
        'id': id,
        'secao': secao.chave,
        'titulo': titulo,
        'detalhe': detalhe,
        'fonte': fonte,
        'url': url,
        'remetente': remetente,
        'dataMs': dataMs,
      };

  static BriefingItem? deJson(Object? bruto) {
    if (bruto is! Map) return null;
    final id = (bruto['id'] ?? '').toString().trim();
    final titulo = (bruto['titulo'] ?? '').toString().trim();
    final secao = SecaoBriefing.porChave((bruto['secao'] ?? '').toString());
    if (id.isEmpty || titulo.isEmpty || secao == null) return null;
    return BriefingItem(
      id: id,
      secao: secao,
      titulo: titulo,
      detalhe: (bruto['detalhe'] ?? '').toString(),
      fonte: (bruto['fonte'] ?? '').toString(),
      url: (bruto['url'] ?? '').toString(),
      remetente: (bruto['remetente'] ?? '').toString(),
      dataMs: (bruto['dataMs'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Resultado do briefing: itens, avisos honestos e falhas por seção.
class Briefing {
  const Briefing({
    required this.geradoEmMs,
    this.itens = const [],
    this.avisos = const [],
    this.secoesComFalha = const [],
    this.semConta = false,
    this.doCache = false,
  });

  final int geradoEmMs;
  final List<BriefingItem> itens;
  final List<String> avisos;

  /// Seções que falharam (rede, timeout, sem conta). O texto do aviso está em
  /// [avisos].
  final List<SecaoBriefing> secoesComFalha;
  final bool semConta;

  /// `true` quando veio do cache guardado.
  final bool doCache;

  int get total => itens.length;
  bool get vazio => itens.isEmpty;

  List<BriefingItem> porSecao(SecaoBriefing secao) =>
      [for (final item in itens) if (item.secao == secao) item];

  int quantidade(SecaoBriefing secao) =>
      itens.where((item) => item.secao == secao).length;

  /// Cache aceito: não vazio e dentro da validade de 30 minutos.
  bool validoEm(int agoraMs) {
    if (itens.isEmpty || geradoEmMs <= 0) return false;
    final idade = agoraMs - geradoEmMs;
    return idade >= 0 && idade <= briefingValidadeCache.inMilliseconds;
  }

  Map<String, Object?> paraJson() => {
        'geradoEmMs': geradoEmMs,
        'itens': [for (final item in itens) item.paraJson()],
        'avisos': avisos,
        'secoesComFalha': [for (final s in secoesComFalha) s.chave],
        'semConta': semConta,
        'doCache': doCache,
      };

  static Briefing? deJson(Object? bruto) {
    Object? dados = bruto;
    if (dados is String) {
      try {
        dados = jsonDecode(dados);
      } catch (_) {
        return null;
      }
    }
    if (dados is! Map) return null;
    final lista = <BriefingItem>[];
    final itens = dados['itens'];
    if (itens is List) {
      for (final item in itens) {
        final lido = BriefingItem.deJson(item);
        if (lido != null) lista.add(lido);
      }
    }
    final falhas = <SecaoBriefing>[];
    final secaoBruta = dados['secoesComFalha'];
    if (secaoBruta is List) {
      for (final item in secaoBruta) {
        final secao = SecaoBriefing.porChave('$item');
        if (secao != null) falhas.add(secao);
      }
    }
    return Briefing(
      geradoEmMs: (dados['geradoEmMs'] as num?)?.toInt() ?? 0,
      itens: lista,
      avisos: dados['avisos'] is List
          ? [for (final a in dados['avisos'] as List) a.toString()]
          : const [],
      secoesComFalha: falhas,
      semConta: dados['semConta'] == true,
      doCache: dados['doCache'] == true,
    );
  }
}

const _de = 'áàâãäéèêëíìîïóòôõöúùûüç';
const _para = 'aaaaaeeeeiiiiooooouuuuc';

String _simples(String texto) {
  final saida = StringBuffer();
  for (final rune in texto.toLowerCase().runes) {
    final c = String.fromCharCode(rune);
    final indice = _de.indexOf(c);
    saida.write(indice < 0 ? c : _para[indice]);
  }
  return saida.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Classifica um e-mail como importante: rótulo IMPORTANT, estrela, remetente
/// VIP ou palavra-chave no assunto/resumo. Nada aqui usa IA nem rede.
bool emailImportante(
  MensagemGmail mensagem, {
  List<String> vips = const [],
  List<String> palavrasChave = const [],
}) {
  if (mensagem.importante || mensagem.estrela) return true;
  final remetente = _simples(mensagem.de);
  for (final vip in vips) {
    final termo = _simples(vip);
    if (termo.isNotEmpty && remetente.contains(termo)) return true;
  }
  final texto = _simples('${mensagem.assunto} ${mensagem.resumo}');
  for (final palavra in palavrasChave) {
    final termo = _simples(palavra);
    if (termo.isNotEmpty && texto.contains(termo)) return true;
  }
  return false;
}

/// Resumo extrativo local: tira HTML, junta espaços e corta em [limite]
/// caracteres na última palavra inteira. Não inventa frase nem usa provedor.
String resumoExtrativo(String texto, {int limite = 160}) {
  final limpo = texto
      .replaceAll(RegExp(r'<[^>]*>'), ' ')
      .replaceAll(RegExp(r'&nbsp;', caseSensitive: false), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (limite <= 0) return '';
  if (limpo.length <= limite) return limpo;
  final corte = limpo.substring(0, limite);
  final espaco = corte.lastIndexOf(' ');
  final base = espaco > limite ~/ 2 ? corte.substring(0, espaco) : corte;
  return '${base.trimRight()}…';
}

/// Itens de e-mail: só os importantes, com remetente e resumo curto.
List<BriefingItem> itensDeEmails(
  List<MensagemGmail> mensagens,
  BriefingConfig config, {
  int limite = 3,
}) {
  final itens = <BriefingItem>[];
  for (final m in mensagens) {
    if (m.assunto.trim().isEmpty) continue;
    if (!emailImportante(m,
        vips: config.vips, palavrasChave: config.palavrasChave)) {
      continue;
    }
    final resumo = resumoExtrativo(
        m.resumo.trim().isNotEmpty ? m.resumo : m.corpo);
    itens.add(BriefingItem(
      id: 'email:${m.id}',
      secao: SecaoBriefing.emails,
      titulo: m.assunto.trim(),
      detalhe: resumo,
      fonte: m.de.trim(),
      remetente: m.de.trim(),
      dataMs: m.dataMs,
    ));
    if (itens.length >= limite) break;
  }
  return itens;
}

String _horaCurta(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  return '${d.hour.toString().padLeft(2, '0')}:'
      '${d.minute.toString().padLeft(2, '0')}';
}

String _quandoDoEvento(int inicioMs, DateTime agora) {
  if (inicioMs <= 0) return '';
  final d = DateTime.fromMillisecondsSinceEpoch(inicioMs);
  final hoje = DateTime(agora.year, agora.month, agora.day);
  final dia = DateTime(d.year, d.month, d.day);
  final diferenca = dia.difference(hoje).inDays;
  final nome = switch (diferenca) {
    0 => 'Hoje',
    1 => 'Amanhã',
    _ => '${d.day.toString().padLeft(2, '0')}/'
        '${d.month.toString().padLeft(2, '0')}',
  };
  return '$nome ${_horaCurta(inicioMs)}';
}

/// Itens de agenda: compromissos de agora até _dias_ à frente, em ordem.
List<BriefingItem> itensDeAgenda(
  List<EventoGoogle> eventos,
  BriefingConfig config,
  DateTime agora, {
  int limite = 3,
  int dias = 7,
}) {
  final inicioDoDia =
      DateTime(agora.year, agora.month, agora.day).millisecondsSinceEpoch;
  final fim = agora.add(Duration(days: dias)).millisecondsSinceEpoch;
  final validos = [
    for (final e in eventos)
      if (e.titulo.trim().isNotEmpty &&
          (e.inicioMs == 0 || (e.inicioMs >= inicioDoDia && e.inicioMs <= fim)))
        e,
  ]..sort((a, b) => a.inicioMs.compareTo(b.inicioMs));
  final itens = <BriefingItem>[];
  for (final e in validos) {
    final quando = _quandoDoEvento(e.inicioMs, agora);
    final local = e.local.trim();
    itens.add(BriefingItem(
      id: 'agenda:${e.id.isNotEmpty ? e.id : '${e.titulo}:${e.inicioMs}'}',
      secao: SecaoBriefing.agenda,
      titulo: quando.isEmpty ? e.titulo.trim() : '$quando — ${e.titulo.trim()}',
      detalhe: local,
      fonte: local,
      url: e.link,
      dataMs: e.inicioMs,
    ));
    if (itens.length >= limite) break;
  }
  return itens;
}

/// Itens de tarefas: só as pendentes, até [limite].
List<BriefingItem> itensDeTarefas(
  List<TarefaGoogle> tarefas,
  BriefingConfig config, {
  int limite = 3,
}) {
  final itens = <BriefingItem>[];
  for (final t in tarefas) {
    if (t.concluida || t.titulo.trim().isEmpty) continue;
    itens.add(BriefingItem(
      id: 'tarefa:${t.id.isNotEmpty ? t.id : t.titulo.trim()}',
      secao: SecaoBriefing.tarefas,
      titulo: t.titulo.trim(),
      fonte: 'Google Tarefas',
      dataMs: t.vencimentoMs,
    ));
    if (itens.length >= limite) break;
  }
  return itens;
}

/// Itens de notícias: até 3 manchetes com fonte e link.
List<BriefingItem> itensDeNoticias(
  List<Manchete> manchetes,
  BriefingConfig config, {
  int limite = 3,
}) {
  final itens = <BriefingItem>[];
  for (final m in manchetes) {
    final titulo = m.titulo.trim();
    if (titulo.isEmpty) continue;
    itens.add(BriefingItem(
      id: 'noticia:${normalizarTituloNoticia(titulo)}',
      secao: SecaoBriefing.noticias,
      titulo: titulo,
      fonte: m.fonte.trim(),
      url: m.url.trim(),
    ));
    if (itens.length >= limite) break;
  }
  return itens;
}

/// Item de clima, quando o provedor devolveu leitura válida.
BriefingItem? itemDeClima(ClimaAgora? clima, String lugar) {
  if (clima == null || !clima.valido) return null;
  return BriefingItem(
    id: 'clima',
    secao: SecaoBriefing.clima,
    titulo: '${clima.temperaturaRotulo} — ${clima.descricaoCodigo}',
    detalhe: lugar.trim(),
    fonte: lugar.trim(),
  );
}

/// Monta o briefing a partir do que cada fonte devolveu, respeitando as seções
/// ligadas na configuração. As seções desligadas não entram e não geram aviso.
Briefing montarBriefing({
  required BriefingConfig config,
  required DateTime agora,
  List<MensagemGmail> emails = const [],
  List<EventoGoogle> eventos = const [],
  List<TarefaGoogle> tarefas = const [],
  List<Manchete> manchetes = const [],
  ClimaAgora? clima,
  String lugar = '',
  bool semConta = false,
  List<String> avisos = const [],
  List<SecaoBriefing> secoesComFalha = const [],
  bool doCache = false,
}) {
  final itens = <BriefingItem>[];
  final avisosFinais = [...avisos];
  final usaConta = config.emails || config.agenda || config.tarefas;
  if (semConta && usaConta) {
    avisosFinais.insert(
      0,
      'Conta Google não conectada: conecte em Ajustes ▸ Conta Google para '
      'ver e-mails, agenda e tarefas.',
    );
  }
  if (config.emails) itens.addAll(itensDeEmails(emails, config));
  if (config.agenda) itens.addAll(itensDeAgenda(eventos, config, agora));
  if (config.tarefas) itens.addAll(itensDeTarefas(tarefas, config));
  if (config.noticias) itens.addAll(itensDeNoticias(manchetes, config));
  if (config.clima) {
    final item = itemDeClima(
      clima,
      lugar.trim().isEmpty ? 'localização não informada' : lugar.trim(),
    );
    if (item != null) itens.add(item);
  }
  return Briefing(
    geradoEmMs: agora.millisecondsSinceEpoch,
    itens: itens,
    avisos: avisosFinais,
    secoesComFalha: secoesComFalha,
    semConta: semConta,
    doCache: doCache,
  );
}

/// Itens que ainda não apareceram hoje — o mesmo item não se repete no dia.
List<BriefingItem> itensNovosHoje(
  Briefing briefing,
  BriefingEstado estado,
  DateTime agora,
) =>
    [
      for (final item in briefing.itens)
        if (!estado.jaVisto(item.id, agora)) item,
    ];

String _plural(int n, String singular, String plural) =>
    '$n ${n == 1 ? singular : plural}';

/// Frase curta do briefing, para o cartão, a notificação e a voz.
String falaCurta(Briefing briefing, {BriefingConfig? config}) {
  if (briefing.vazio) {
    final aviso = briefing.avisos.isEmpty ? '' : ' ${briefing.avisos.first}';
    return 'Sem novidades no resumo de hoje.$aviso';
  }
  final partes = <String>[];
  final emails = briefing.quantidade(SecaoBriefing.emails);
  final agenda = briefing.quantidade(SecaoBriefing.agenda);
  final tarefas = briefing.quantidade(SecaoBriefing.tarefas);
  final noticias = briefing.quantidade(SecaoBriefing.noticias);
  final clima = briefing.porSecao(SecaoBriefing.clima);
  if (emails > 0) {
    partes.add(_plural(
        emails, 'e-mail importante', 'e-mails importantes'));
  }
  if (agenda > 0) {
    partes.add(_plural(agenda, 'compromisso', 'compromissos'));
  }
  if (tarefas > 0) {
    partes.add(_plural(tarefas, 'tarefa pendente', 'tarefas pendentes'));
  }
  if (noticias > 0) {
    partes.add(_plural(noticias, 'manchete', 'manchetes'));
  }
  if (clima.isNotEmpty) {
    final item = clima.first;
    final lugar = item.detalhe.trim();
    partes.add(lugar.isEmpty || lugar == 'localização não informada'
        ? '${item.titulo}'
        : '${item.titulo} em $lugar');
  }
  if (partes.isEmpty) {
    final aviso = briefing.avisos.isEmpty ? '' : ' ${briefing.avisos.first}';
    return 'Sem novidades no resumo de hoje.$aviso';
  }
  return 'Resumo do dia: ${partes.join(', ')}.';
}

/// Frase para “ler o primeiro”: título e detalhe do primeiro item.
String falaDoPrimeiro(BriefingItem item) {
  final detalhe = item.detalhe.trim();
  final fonte = item.fonte.trim();
  final complemento = detalhe.isNotEmpty
      ? detalhe
      : (fonte.isNotEmpty ? fonte : '');
  return complemento.isEmpty
      ? '${item.titulo}.'
      : '${item.titulo}. $complemento';
}

/// Texto da notificação nativa do briefing (curto, sem listar tudo).
String textoDaNotificacao(Briefing briefing) {
  if (briefing.vazio) return 'Sem novidades no resumo de hoje.';
  final linhas = <String>[];
  for (final item in briefing.itens.take(4)) {
    linhas.add('• ${item.titulo}');
  }
  if (briefing.itens.length > 4) {
    linhas.add('… e mais ${briefing.itens.length - 4}.');
  }
  return linhas.join('\n');
}

/// Configuração usada ao pedir “desligar aviso de e-mail” ou “silenciar hoje”.
BriefingConfig configuracaoDaFerramenta(
  BriefingConfig base,
  SecaoBriefing? secao, {
  DateTime? agora,
}) {
  if (secao == SecaoBriefing.emails) return base.copiarCom(emails: false);
  if (secao == SecaoBriefing.agenda) return base.copiarCom(agenda: false);
  if (secao == SecaoBriefing.tarefas) return base.copiarCom(tarefas: false);
  if (secao == SecaoBriefing.noticias) return base.copiarCom(noticias: false);
  if (secao == SecaoBriefing.clima) return base.copiarCom(clima: false);
  return base;
}

/// Proatividade e voz natural — Fase 5 (3.6.0).
///
/// Dart puro: sem Flutter, sem Android, sem rede. Monta o briefing diário a
/// partir do que já existe (agenda, e-mails que pedem ação, lembretes e tempo),
/// tria notificações separando o que importa do ruído, decide o tamanho da
/// resposta para voz e para a tela, e registra correções explícitas de estilo
/// (tom, formalidade, tamanho) de forma reversível. Nada aqui inventa dados:
/// o que faltar é listado como ausente.
library;

import 'dart:convert';

/// Tamanho da resposta.
enum TamanhoResposta { curto, normal, detalhado }

extension RotuloTamanho on TamanhoResposta {
  String get rotulo => switch (this) {
        TamanhoResposta.curto => 'Curto',
        TamanhoResposta.normal => 'Normal',
        TamanhoResposta.detalhado => 'Detalhado',
      };
}

/// Formalidade da resposta.
enum FormalidadeResposta { informal, neutra, formal }

extension RotuloFormalidade on FormalidadeResposta {
  String get rotulo => switch (this) {
        FormalidadeResposta.informal => 'Informal',
        FormalidadeResposta.neutra => 'Neutra',
        FormalidadeResposta.formal => 'Formal',
      };
}

/// Tom da resposta.
enum TomResposta { direto, amigavel, tecnico }

extension RotuloTom on TomResposta {
  String get rotulo => switch (this) {
        TomResposta.direto => 'Direto',
        TomResposta.amigavel => 'Amigável',
        TomResposta.tecnico => 'Técnico',
      };
}

/// Preferência de estilo aprendida com correções explícitas.
class EstiloResposta {
  const EstiloResposta({
    this.tamanho = TamanhoResposta.normal,
    this.formalidade = FormalidadeResposta.neutra,
    this.tom = TomResposta.direto,
    this.correcoes = 0,
  });

  final TamanhoResposta tamanho;
  final FormalidadeResposta formalidade;
  final TomResposta tom;
  final int correcoes;

  EstiloResposta copiarCom({
    TamanhoResposta? tamanho,
    FormalidadeResposta? formalidade,
    TomResposta? tom,
    int? correcoes,
  }) =>
      EstiloResposta(
        tamanho: tamanho ?? this.tamanho,
        formalidade: formalidade ?? this.formalidade,
        tom: tom ?? this.tom,
        correcoes: correcoes ?? this.correcoes,
      );

  Map<String, Object?> paraJson() => {
        'tamanho': tamanho.name,
        'formalidade': formalidade.name,
        'tom': tom.name,
        'correcoes': correcoes,
      };

  static EstiloResposta deJson(Object? dados) {
    if (dados is! Map) return const EstiloResposta();
    return EstiloResposta(
      tamanho: TamanhoResposta.values.firstWhere(
        (t) => t.name == dados['tamanho'],
        orElse: () => TamanhoResposta.normal,
      ),
      formalidade: FormalidadeResposta.values.firstWhere(
        (f) => f.name == dados['formalidade'],
        orElse: () => FormalidadeResposta.neutra,
      ),
      tom: TomResposta.values.firstWhere(
        (t) => t.name == dados['tom'],
        orElse: () => TomResposta.direto,
      ),
      correcoes: dados['correcoes'] is num
          ? (dados['correcoes'] as num).toInt().clamp(0, 9999)
          : 0,
    );
  }
}

/// Um item do briefing diário.
class ItemBriefing {
  const ItemBriefing({
    required this.titulo,
    required this.detalhe,
    this.prioridade = 1,
  });

  final String titulo;
  final String detalhe;
  final int prioridade;

  Map<String, Object?> paraJson() => {
        'titulo': titulo,
        'detalhe': detalhe,
        'prioridade': prioridade,
      };

  static ItemBriefing? deJson(Object? dados) {
    if (dados is! Map) return null;
    final titulo = dados['titulo'];
    if (titulo is! String || titulo.trim().isEmpty) return null;
    return ItemBriefing(
      titulo: titulo,
      detalhe: dados['detalhe'] is String ? dados['detalhe'] as String : '',
      prioridade: dados['prioridade'] is num
          ? (dados['prioridade'] as num).toInt().clamp(0, 10)
          : 1,
    );
  }
}

/// Briefing diário montado a partir do que existe.
class BriefingDiario {
  const BriefingDiario({
    required this.data,
    this.agenda = const <ItemBriefing>[],
    this.emailsAcao = const <ItemBriefing>[],
    this.lembretes = const <ItemBriefing>[],
    this.tempo = '',
    this.editado = false,
  });

  final DateTime data;
  final List<ItemBriefing> agenda;
  final List<ItemBriefing> emailsAcao;
  final List<ItemBriefing> lembretes;
  final String tempo;
  final bool editado;

  bool get vazio =>
      agenda.isEmpty && emailsAcao.isEmpty && lembretes.isEmpty && tempo.trim().isEmpty;

  int get totalItens => agenda.length + emailsAcao.length + lembretes.length;

  BriefingDiario copiarCom({
    List<ItemBriefing>? agenda,
    List<ItemBriefing>? emailsAcao,
    List<ItemBriefing>? lembretes,
    String? tempo,
    bool? editado,
  }) =>
      BriefingDiario(
        data: data,
        agenda: agenda ?? this.agenda,
        emailsAcao: emailsAcao ?? this.emailsAcao,
        lembretes: lembretes ?? this.lembretes,
        tempo: tempo ?? this.tempo,
        editado: editado ?? this.editado,
      );

  Map<String, Object?> paraJson() => {
        'data': data.toIso8601String(),
        'agenda': agenda.map((i) => i.paraJson()).toList(),
        'emailsAcao': emailsAcao.map((i) => i.paraJson()).toList(),
        'lembretes': lembretes.map((i) => i.paraJson()).toList(),
        'tempo': tempo,
        'editado': editado,
      };

  static BriefingDiario? deJson(Object? dados) {
    if (dados is! Map) return null;
    final data = dados['data'] is String
        ? DateTime.tryParse(dados['data'] as String)
        : null;
    if (data == null) return null;
    List<ItemBriefing> lerLista(String chave) {
      final bruto = dados[chave];
      if (bruto is! List) return const <ItemBriefing>[];
      return bruto.map(ItemBriefing.deJson).whereType<ItemBriefing>().toList();
    }

    return BriefingDiario(
      data: data,
      agenda: lerLista('agenda'),
      emailsAcao: lerLista('emailsAcao'),
      lembretes: lerLista('lembretes'),
      tempo: dados['tempo'] is String ? dados['tempo'] as String : '',
      editado: dados['editado'] == true,
    );
  }
}

/// Monta o briefing diário. Omite o que faltar, nunca inventa.
BriefingDiario montarBriefing({
  required DateTime data,
  List<ItemBriefing> agenda = const <ItemBriefing>[],
  List<ItemBriefing> emailsAcao = const <ItemBriefing>[],
  List<ItemBriefing> lembretes = const <ItemBriefing>[],
  String tempo = '',
}) {
  return BriefingDiario(
    data: data,
    agenda: agenda,
    emailsAcao: emailsAcao,
    lembretes: lembretes,
    tempo: tempo.trim(),
  );
}

/// Texto curto do briefing para a voz (resumido).
String textoBriefingVoz(BriefingDiario briefing) {
  final partes = <String>[];
  if (briefing.tempo.trim().isNotEmpty) partes.add(briefing.tempo.trim());
  if (briefing.agenda.isNotEmpty) {
    partes.add('${briefing.agenda.length} compromisso(s) na agenda.');
  }
  if (briefing.emailsAcao.isNotEmpty) {
    partes.add('${briefing.emailsAcao.length} e-mail(s) pedem resposta.');
  }
  if (briefing.lembretes.isNotEmpty) {
    partes.add('${briefing.lembretes.length} lembrete(s).');
  }
  if (partes.isEmpty) return 'Nada urgente no briefing de hoje.';
  return 'Briefing de hoje: ${partes.join(' ')}';
}

/// Texto detalhado do briefing para a tela.
String textoBriefingTela(BriefingDiario briefing) {
  final linhas = <String>[];
  linhas.add('Briefing de ${_dataRotulo(briefing.data)}');
  if (briefing.tempo.trim().isNotEmpty) linhas.add('Tempo: ${briefing.tempo.trim()}');
  if (briefing.agenda.isNotEmpty) {
    linhas.add('Agenda:');
    for (final i in briefing.agenda) {
      linhas.add('  - ${i.titulo}: ${i.detalhe}');
    }
  } else {
    linhas.add('Agenda: nenhum compromisso.');
  }
  if (briefing.emailsAcao.isNotEmpty) {
    linhas.add('E-mails que pedem ação:');
    for (final i in briefing.emailsAcao) {
      linhas.add('  - ${i.titulo}: ${i.detalhe}');
    }
  } else {
    linhas.add('E-mails que pedem ação: nenhum.');
  }
  if (briefing.lembretes.isNotEmpty) {
    linhas.add('Lembretes:');
    for (final i in briefing.lembretes) {
      linhas.add('  - ${i.titulo}: ${i.detalhe}');
    }
  } else {
    linhas.add('Lembretes: nenhum.');
  }
  return linhas.join('\n');
}

String _dataRotulo(DateTime data) =>
    '${data.day.toString().padLeft(2, '0')}/${data.month.toString().padLeft(2, '0')}/${data.year}';

/// Triagem de notificações: separa o que importa do ruído.
class NotificacaoTriada {
  const NotificacaoTriada({
    required this.titulo,
    required this.texto,
    required this.importante,
    this.motivo = '',
  });

  final String titulo;
  final String texto;
  final bool importante;
  final String motivo;
}

const _termosRuidoNotificacao = <String>[
  'promocao',
  'promoção',
  'cupom',
  'desconto',
  'oferta',
  'curtida',
  'curtiu',
  'seguiu voce',
  'seguiu você',
  'novo seguidor',
];

const _termosImportantesNotificacao = <String, int>{
  'urgente': 3,
  'prazo': 2,
  'atrasad': 3,
  'vence': 2,
  'pagamento': 2,
  'fatura': 2,
  'boleto': 2,
  'reuniao': 2,
  'cliente': 2,
  'importante': 2,
  'seguranca': 2,
  'senha': 2,
};

/// Tria uma lista de notificações (título + texto) em importantes e ruído.
List<NotificacaoTriada> triarNotificacoes(
  List<({String titulo, String texto})> lista,
) {
  final resultado = <NotificacaoTriada>[];
  for (final n in lista) {
    final bruto = '${n.titulo} ${n.texto}'.toLowerCase();
    final normalizado = _semAcentoLocal(bruto);
    var ruido = false;
    for (final termo in _termosRuidoNotificacao) {
      if (bruto.contains(termo) || normalizado.contains(_semAcentoLocal(termo))) {
        ruido = true;
        break;
      }
    }
    var pontos = 0;
    String motivo = '';
    if (!ruido) {
      for (final entrada in _termosImportantesNotificacao.entries) {
        if (normalizado.contains(entrada.key) || bruto.contains(entrada.key)) {
          pontos += entrada.value;
          if (motivo.isEmpty) motivo = entrada.key;
        }
      }
    }
    resultado.add(NotificacaoTriada(
      titulo: n.titulo,
      texto: n.texto,
      importante: !ruido && pontos > 0,
      motivo: motivo,
    ));
  }
  return resultado;
}

List<NotificacaoTriada> notificacoesImportantesTriadas(
  List<({String titulo, String texto})> lista,
) =>
    triarNotificacoes(lista).where((n) => n.importante).toList();

/// Silenciar o resto: devolve só as importantes, descartando o ruído.
List<NotificacaoTriada> silenciarRuido(
  List<({String titulo, String texto})> lista,
) =>
    notificacoesImportantesTriadas(lista);

/// Resposta curta para a voz (máximo de caracteres).
String respostaParaVoz(String texto, {int limite = 280}) {
  final limpo = texto.trim();
  if (limpo.length <= limite) return limpo;
  // Corta na última frase completa dentro do limite.
  final corte = limpo.substring(0, limite);
  final ultimoPonto = corte.lastIndexOf(RegExp(r'[.!?]'));
  if (ultimoPonto > 0) return corte.substring(0, ultimoPonto + 1).trim();
  return '${corte.trim()}…';
}

/// Resposta detalhada para a tela (sem corte).
String respostaParaTela(String texto) => texto.trim();

/// Aplica uma correção explícita de estilo, incrementando o contador.
EstiloResposta aplicarCorrecao(
  EstiloResposta estilo, {
  TamanhoResposta? tamanho,
  FormalidadeResposta? formalidade,
  TomResposta? tom,
}) {
  return estilo.copiarCom(
    tamanho: tamanho,
    formalidade: formalidade,
    tom: tom,
    correcoes: estilo.correcoes + 1,
  );
}

/// Reverte o estilo para o padrão (zero correções).
EstiloResposta reverterEstilo(EstiloResposta estilo) => const EstiloResposta();

/// Texto do estilo para entrar no prompt.
String blocoEstiloPrompt(EstiloResposta estilo) {
  return 'ESTILO: tamanho ${estilo.tamanho.rotulo.toLowerCase()}, '
      'formalidade ${estilo.formalidade.rotulo.toLowerCase()}, '
      'tom ${estilo.tom.rotulo.toLowerCase()}. '
      'Correções aplicadas pelo usuário: ${estilo.correcoes}.';
}

/// Interpreta um pedido de briefing.
bool ehPedidoDeBriefing(String texto) {
  final limpo = _semAcentoLocal(texto);
  return RegExp(r'\b(briefing|resumo do dia|resumo de hoje|o que tenho hoje|meu dia)\b')
      .hasMatch(limpo);
}

/// Interpreta um pedido de triagem de notificações.
bool ehPedidoDeTriagem(String texto) {
  final limpo = _semAcentoLocal(texto);
  return RegExp(r'\b(triar|triagem|notificac|silenciar|o que importa)\b')
      .hasMatch(limpo);
}

String _semAcentoLocal(String texto) {
  const de = 'áàâãäéèêëíìîïóòôõöúùûüç';
  const para = 'aaaaaeeeeiiiiooooouuuuc';
  final saida = StringBuffer();
  for (final rune in texto.toLowerCase().runes) {
    final caractere = String.fromCharCode(rune);
    final indice = de.indexOf(caractere);
    saida.write(indice < 0 ? caractere : para[indice]);
  }
  return saida.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

List<BriefingDiario> briefingsDeJson(String? bruto) {
  if (bruto == null || bruto.trim().isEmpty) return const <BriefingDiario>[];
  try {
    final dados = jsonDecode(bruto);
    if (dados is! List) return const <BriefingDiario>[];
    return dados.map(BriefingDiario.deJson).whereType<BriefingDiario>().toList();
  } catch (_) {
    return const <BriefingDiario>[];
  }
}

String jsonDeBriefings(List<BriefingDiario> briefings) =>
    jsonEncode(briefings.map((b) => b.paraJson()).toList());

EstiloResposta estiloDeJson(String? bruto) {
  if (bruto == null || bruto.trim().isEmpty) return const EstiloResposta();
  try {
    final dados = jsonDecode(bruto);
    return EstiloResposta.deJson(dados);
  } catch (_) {
    return const EstiloResposta();
  }
}

String jsonDeEstilo(EstiloResposta estilo) => jsonEncode(estilo.paraJson());

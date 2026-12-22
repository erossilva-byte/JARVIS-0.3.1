/// Agenda local e aprovação do JARVIS — compromissos, rascunho de e-mail,
/// reconhecimento de pedidos em português e registro de ações.
///
/// Dart puro: sem Flutter, sem plugin e sem rede. O armazenamento fica em
/// `services/agenda_store.dart`; o Android só entra para abrir o app de e-mail
/// com o rascunho pronto depois do “sim”. Nada aqui envia, cancela ou remarca
/// por conta própria: tudo o que muda algo vira uma pendência que espera
/// confirmação explícita.
library;

import 'dart:convert';

/// Compromissos ativos guardados no aparelho.
const limiteCompromissos = 200;

/// Teto de bytes de toda a agenda local (compromissos + registro de ações).
const limiteBytesAgenda = 128 * 1024;

/// Quantos registros de ação ficam guardados (os mais recentes).
const limiteRegistrosAcao = 100;

const duracaoPadraoCompromissoMinutos = 60;
const horaPadraoCompromisso = 9;

const acaoLeitura = 'leitura';
const acaoPreparo = 'preparo';
const acaoConfirmacao = 'confirmacao';
const acaoExecucao = 'execucao';
const acaoCancelamento = 'cancelamento';

const situacaoLida = 'lida';
const situacaoPreparada = 'preparada';
const situacaoConfirmada = 'confirmada';
const situacaoExecutada = 'executada';
const situacaoCancelada = 'cancelada';

const rotulosDeSituacao = <String, String>{
  situacaoLida: 'lida',
  situacaoPreparada: 'preparada',
  situacaoConfirmada: 'confirmada',
  situacaoExecutada: 'executada',
  situacaoCancelada: 'cancelada',
};

String _semAcento(String texto) {
  const de = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
  const para = 'aaaaaeeeeiiiiooooouuuucn';
  final saida = StringBuffer();
  for (final rune in texto.toLowerCase().runes) {
    final caractere = String.fromCharCode(rune);
    final indice = de.indexOf(caractere);
    saida.write(indice < 0 ? caractere : para[indice]);
  }
  return saida.toString();
}

String _normalizar(String texto) => _semAcento(texto)
    .replaceAll(RegExp(r'[^a-z0-9@.:/+-]+'), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

String _palavras(String texto) =>
    _semAcento(texto).replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();

String _capitalizar(String texto) {
  final limpo = texto.trim();
  if (limpo.isEmpty) return limpo;
  return '${limpo[0].toUpperCase()}${limpo.substring(1)}';
}

DateTime _semHora(DateTime d) => DateTime(d.year, d.month, d.day);

bool _mesmoDia(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

int _diasNoMes(int ano, int mes) => DateTime(ano, mes + 1, 0).day;

const _diasSemana = <String, int>{
  'segunda': 1,
  'terca': 2,
  'quarta': 3,
  'quinta': 4,
  'sexta': 5,
  'sabado': 6,
  'domingo': 7,
};

const _nomesDiaCurto = <String>[
  'segunda',
  'terça',
  'quarta',
  'quinta',
  'sexta',
  'sábado',
  'domingo',
];

// ------------------------------------------------------------ compromisso

/// Um compromisso da agenda local.
class Compromisso {
  Compromisso({
    required this.id,
    required this.titulo,
    required this.inicio,
    this.duracaoMinutos = duracaoPadraoCompromissoMinutos,
    List<String> participantes = const [],
    this.local = '',
    this.notas = '',
    required this.criadoEm,
    required this.atualizadoEm,
  }) : participantes = List<String>.unmodifiable(participantes);

  final String id;
  final String titulo;
  final DateTime inicio;
  final int duracaoMinutos;
  final List<String> participantes;
  final String local;
  final String notas;
  final DateTime criadoEm;
  final DateTime atualizadoEm;

  DateTime get fim => inicio.add(Duration(minutes: duracaoMinutos));

  Compromisso copiarCom({
    String? titulo,
    DateTime? inicio,
    int? duracaoMinutos,
    List<String>? participantes,
    String? local,
    String? notas,
    DateTime? atualizadoEm,
  }) =>
      Compromisso(
        id: id,
        titulo: titulo ?? this.titulo,
        inicio: inicio ?? this.inicio,
        duracaoMinutos: duracaoMinutos ?? this.duracaoMinutos,
        participantes: participantes ?? this.participantes,
        local: local ?? this.local,
        notas: notas ?? this.notas,
        criadoEm: criadoEm,
        atualizadoEm: atualizadoEm ?? this.atualizadoEm,
      );

  Map<String, Object?> paraJson() => <String, Object?>{
        'id': id,
        'titulo': titulo,
        'inicio': inicio.toIso8601String(),
        'duracaoMinutos': duracaoMinutos,
        'participantes': participantes.toList(),
        'local': local,
        'notas': notas,
        'criadoEm': criadoEm.toIso8601String(),
        'atualizadoEm': atualizadoEm.toIso8601String(),
      };

  static Compromisso? deJson(Object? bruto) {
    if (bruto is! Map) return null;
    final id = bruto['id'];
    final titulo = bruto['titulo'];
    final inicio = DateTime.tryParse(bruto['inicio'] as String? ?? '');
    if (id is! String ||
        id.isEmpty ||
        titulo is! String ||
        titulo.trim().isEmpty ||
        inicio == null) {
      return null;
    }
    final duracao = bruto['duracaoMinutos'];
    final participantesBrutas = bruto['participantes'];
    final participantes = participantesBrutas is List
        ? participantesBrutas
            .whereType<String>()
            .map((p) => p.trim())
            .where((p) => p.isNotEmpty)
            .toList()
        : const <String>[];
    final criado = DateTime.tryParse(bruto['criadoEm'] as String? ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0);
    final atualizado =
        DateTime.tryParse(bruto['atualizadoEm'] as String? ?? '') ?? criado;
    return Compromisso(
      id: id,
      titulo: titulo.trim(),
      inicio: inicio,
      duracaoMinutos: duracao is int && duracao >= 5 ? duracao : 60,
      participantes: participantes,
      local: bruto['local'] is String ? bruto['local'] as String : '',
      notas: bruto['notas'] is String ? bruto['notas'] as String : '',
      criadoEm: criado,
      atualizadoEm: atualizado,
    );
  }
}

/// Ordena do mais próximo para o mais distante, desempatando pelo título.
List<Compromisso> ordenarCompromissos(List<Compromisso> lista) {
  final copia = List<Compromisso>.of(lista);
  copia.sort((a, b) {
    final porInicio = a.inicio.compareTo(b.inicio);
    if (porInicio != 0) return porInicio;
    return a.titulo.toLowerCase().compareTo(b.titulo.toLowerCase());
  });
  return copia;
}

List<Compromisso> compromissosDeJson(String? bruto) {
  if (bruto == null || bruto.isEmpty) return const [];
  try {
    final dados = jsonDecode(bruto);
    if (dados is! List) return const [];
    return ordenarCompromissos(
        dados.map(Compromisso.deJson).whereType<Compromisso>().toList());
  } catch (_) {
    return const [];
  }
}

String jsonDeCompromissos(List<Compromisso> compromissos) =>
    jsonEncode(ordenarCompromissos(compromissos)
        .map((c) => c.paraJson())
        .toList());

/// Valida os campos do compromisso antes de gravar.
String? validarCompromisso(Compromisso c) {
  final titulo = c.titulo.trim();
  if (titulo.isEmpty) return 'O compromisso precisa de um título.';
  if (titulo.length > 120) return 'O título passa de 120 caracteres.';
  if (c.duracaoMinutos < 5 || c.duracaoMinutos > 24 * 60) {
    return 'A duração precisa ficar entre 5 minutos e 24 horas.';
  }
  if (c.participantes.length > 20) {
    return 'Limite de 20 participantes por compromisso.';
  }
  if (c.participantes.any((p) => p.length > 60)) {
    return 'O nome de um participante passa de 60 caracteres.';
  }
  if (c.local.length > 160) return 'O local passa de 160 caracteres.';
  if (c.notas.length > 2000) return 'As notas passam de 2000 caracteres.';
  return null;
}

// ---------------------------------------------------------- registro de ação

/// O que foi feito, quando e em que ponto parou: leitura, preparo,
/// confirmação, execução ou cancelamento.
class RegistroAcao {
  const RegistroAcao({
    required this.id,
    required this.quando,
    required this.tipo,
    required this.descricao,
    required this.situacao,
    this.detalhe = '',
  });

  final String id;
  final DateTime quando;

  /// Ação de origem: `agenda`, `compromisso`, `e-mail` etc.
  final String tipo;
  final String descricao;

  /// `lida`, `preparada`, `confirmada`, `executada` ou `cancelada`.
  final String situacao;
  final String detalhe;

  String get rotuloSituacao => rotulosDeSituacao[situacao] ?? situacao;

  Map<String, Object?> paraJson() => <String, Object?>{
        'id': id,
        'quando': quando.toIso8601String(),
        'tipo': tipo,
        'descricao': descricao,
        'situacao': situacao,
        if (detalhe.isNotEmpty) 'detalhe': detalhe,
      };

  static RegistroAcao? deJson(Object? bruto) {
    if (bruto is! Map) return null;
    final id = bruto['id'];
    final tipo = bruto['tipo'];
    final descricao = bruto['descricao'];
    final situacao = bruto['situacao'];
    final quando = DateTime.tryParse(bruto['quando'] as String? ?? '');
    if (id is! String ||
        id.isEmpty ||
        tipo is! String ||
        descricao is! String ||
        situacao is! String ||
        quando == null) {
      return null;
    }
    return RegistroAcao(
      id: id,
      quando: quando,
      tipo: tipo,
      descricao: descricao,
      situacao: situacao,
      detalhe: bruto['detalhe'] is String ? bruto['detalhe'] as String : '',
    );
  }
}

List<RegistroAcao> registrosDeJson(String? bruto) {
  if (bruto == null || bruto.isEmpty) return const [];
  try {
    final dados = jsonDecode(bruto);
    if (dados is! List) return const [];
    return dados.map(RegistroAcao.deJson).whereType<RegistroAcao>().toList();
  } catch (_) {
    return const [];
  }
}

String jsonDeRegistros(List<RegistroAcao> registros) =>
    jsonEncode(registros.map((r) => r.paraJson()).toList());

// ------------------------------------------------------------- data e hora

/// Data e hora reconhecidas em uma frase, com a marca de o que foi dito.
class DataHoraFalada {
  const DataHoraFalada({
    required this.inicio,
    required this.temHora,
    required this.temData,
  });

  final DateTime inicio;
  final bool temHora;
  final bool temData;
}

({int hora, int minuto})? _horaDoTexto(String limpo) {
  if (RegExp(r'\bmeio\s*-?\s*dia\b').hasMatch(limpo)) {
    return (hora: 12, minuto: 0);
  }
  if (RegExp(r'\bmeia\s*-?\s*noite\b').hasMatch(limpo)) {
    return (hora: 0, minuto: 0);
  }
  int? hora;
  var minuto = 0;
  final hm = RegExp(r'\b(\d{1,2})\s*[h:]\s*(\d{2})?\b').firstMatch(limpo);
  if (hm != null) {
    hora = int.parse(hm.group(1)!);
    final m = hm.group(2);
    if (m != null) minuto = int.parse(m);
  } else {
    final solto = RegExp(r'\b(?:as|a)\s+(\d{1,2})\b').firstMatch(limpo);
    if (solto != null) hora = int.parse(solto.group(1)!);
  }
  if (hora == null) return null;
  final periodo =
      RegExp(r'\b(?:da|de|pela)\s+(manha|tarde|noite)\b').firstMatch(limpo);
  if (periodo != null) {
    final qual = periodo.group(1);
    if ((qual == 'tarde' || qual == 'noite') && hora < 12) hora += 12;
    if (qual == 'manha' && hora == 12) hora = 0;
  }
  if (hora < 0 || hora > 23 || minuto < 0 || minuto > 59) return null;
  return (hora: hora, minuto: minuto);
}

/// Interpreta “hoje”, “amanhã”, “depois de amanhã”, dias da semana (“terça”,
/// “sexta que vem”), “dia 25”, “25/12” e horários (“às 15h”, “15:30”,
/// “meio-dia”, “8 da noite”). Sem horário, usa 9h e marca `temHora: false`.
/// Devolve `null` quando a frase não traz data nem horário.
DataHoraFalada? interpretarDataHora(String texto, DateTime agora) {
  final original = texto.trim();
  if (original.isEmpty) return null;
  final limpo = _normalizar(original);
  if (limpo.isEmpty) return null;
  final hoje = _semHora(agora);
  DateTime? dia;
  var temData = false;
  var diaDaSemana = false;
  var semanaQueVem = false;

  if (RegExp(r'\bdepois\s+de\s+amanha\b').hasMatch(limpo)) {
    dia = hoje.add(const Duration(days: 2));
    temData = true;
  } else if (RegExp(r'\bamanha\b').hasMatch(limpo)) {
    dia = hoje.add(const Duration(days: 1));
    temData = true;
  } else if (RegExp(r'\bhoje\b').hasMatch(limpo)) {
    dia = hoje;
    temData = true;
  }

  if (dia == null) {
    final dm = RegExp(r'\b(\d{1,2})/(\d{1,2})(?:/(\d{2,4}))?\b').firstMatch(limpo);
    if (dm != null) {
      final d = int.parse(dm.group(1)!);
      final m = int.parse(dm.group(2)!);
      var a = agora.year;
      final ano = dm.group(3);
      if (ano != null) {
        a = int.parse(ano);
        if (a < 100) a += 2000;
      }
      if (m >= 1 && m <= 12 && d >= 1 && d <= _diasNoMes(a, m)) {
        dia = DateTime(a, m, d);
        temData = true;
      }
    }
  }

  if (dia == null) {
    final dn = RegExp(r'\bdia\s+(\d{1,2})\b').firstMatch(limpo);
    if (dn != null) {
      final d = int.parse(dn.group(1)!);
      if (d >= 1 && d <= 31) {
        var a = agora.year;
        var m = agora.month;
        if (d < hoje.day) {
          m++;
          if (m > 12) {
            m = 1;
            a++;
          }
        }
        if (d <= _diasNoMes(a, m)) {
          dia = DateTime(a, m, d);
          temData = true;
        }
      }
    }
  }

  if (dia == null) {
    final wd = RegExp(
            r'\b(domingo|segunda|terca|quarta|quinta|sexta|sabado)(?:\s*-?\s*feira)?\b')
        .firstMatch(limpo);
    if (wd != null) {
      final alvo = _diasSemana[wd.group(1)!]!;
      final queVem =
          RegExp(r'\b(?:que\s+vem|proxima|proximo)\b').hasMatch(limpo);
      semanaQueVem = queVem;
      final adiante = queVem
          ? (8 - hoje.weekday) + (alvo - 1)
          : (alvo - hoje.weekday) % 7;
      dia = hoje.add(Duration(days: adiante));
      temData = true;
      diaDaSemana = true;
    }
  }

  final hora = _horaDoTexto(limpo);
  final temHora = hora != null;
  if (!temData && !temHora) return null;

  if (dia == null) {
    final candidato = DateTime(hoje.year, hoje.month, hoje.day, hora!.hora,
        hora.minuto);
    dia = candidato.isAfter(agora)
        ? hoje
        : hoje.add(const Duration(days: 1));
  }
  var inicio = DateTime(
    dia.year,
    dia.month,
    dia.day,
    hora?.hora ?? horaPadraoCompromisso,
    hora?.minuto ?? 0,
  );
  // “na terça” no próprio dia, com o horário já passado, vira a próxima terça.
  if (diaDaSemana && !semanaQueVem && !inicio.isAfter(agora)) {
    inicio = inicio.add(const Duration(days: 7));
  }
  return DataHoraFalada(inicio: inicio, temHora: temHora, temData: temData);
}

/// Formata “terça, 24/12 às 15h” (com o ano quando é outro).
String descreverQuando(
  DateTime quando, {
  DateTime? referencia,
  bool temHora = true,
}) {
  final ref = referencia ?? DateTime.now();
  final dia = _nomesDiaCurto[quando.weekday - 1];
  final dd = quando.day.toString().padLeft(2, '0');
  final mm = quando.month.toString().padLeft(2, '0');
  final data = quando.year == ref.year
      ? '$dia, $dd/$mm'
      : '$dia, $dd/$mm/${quando.year}';
  if (!temHora) {
    return '$data (sem horário citado; usei ${quando.hour}h)';
  }
  final h = quando.hour;
  final m = quando.minute;
  final hora = m == 0 ? '${h}h' : '${h}h${m.toString().padLeft(2, '0')}';
  return '$data às $hora';
}

/// Texto completo de um compromisso para mostrar antes de salvar.
String descreverCompromisso(Compromisso c, {DateTime? referencia}) {
  final linhas = <String>[
    c.titulo,
    'Quando: ${descreverQuando(c.inicio, referencia: referencia)}',
  ];
  if (c.participantes.isNotEmpty) {
    linhas.add('Com: ${c.participantes.join(', ')}');
  }
  if (c.local.trim().isNotEmpty) linhas.add('Local: ${c.local.trim()}');
  if (c.notas.trim().isNotEmpty) linhas.add('Notas: ${c.notas.trim()}');
  return linhas.join('\n');
}

// ------------------------------------------------------------- pedido agenda

enum TipoPedidoAgenda { consultar, criar, remarcar, cancelar }

/// Pedido de agenda reconhecido: o que fazer e com quais dados.
class PedidoAgenda {
  const PedidoAgenda({
    required this.tipo,
    required this.textoOriginal,
    this.titulo = '',
    this.participantes = const [],
    this.quando,
    this.ate,
    this.temHora = false,
    this.rotuloPeriodo = '',
  });

  final TipoPedidoAgenda tipo;
  final String textoOriginal;
  final String titulo;
  final List<String> participantes;

  /// Criar/remarcar: novo horário. Consultar: início do período.
  final DateTime? quando;

  /// Consultar: fim do período (exclusivo).
  final DateTime? ate;
  final bool temHora;
  final String rotuloPeriodo;
}

final _termoEvento = RegExp(
    r'\b(reuniao|reunioes|compromisso|compromissos|evento|eventos|consulta|consultas|almoco|jantar|entrevista|exame|exames|apresentacao|treinamento|viagem|call)\b');
final _verboCancelar = RegExp(
    r'\b(cancele|cancelar|cancela|desmarque|desmarcar|desmarca|apague|apagar|apaga|remova|remover|remove)\b');
final _verboRemarcar = RegExp(
    r'\b(remarque|remarcar|remarca|reagende|reagendar|reagenda|mude|mudar|muda|adie|adiar|adia|troque|trocar|troca|altere|alterar|altera)\b');
final _verboCriar = RegExp(
    r'\b(marque|marcar|marca|agende|agendar|agenda|crie|criar|cria|adicione|adicionar|adiciona|coloque|colocar|coloca|anote|anotar|anota)\b');

const _palavrasDeLigacao = <String>{
  'com', 'sem', 'para', 'pra', 'pro', 'na', 'no', 'em', 'as', 'a', 'o', 'os',
  'de', 'do', 'da', 'dos', 'das', 'e', 'que', 'hoje', 'amanha', 'depois',
  'dia', 'semana', 'proxima', 'proximo', 'esta', 'neste', 'ao', 'aos', 'sobre',
  'essa', 'esse', 'minha', 'meu', 'uma', 'um', 'feira',
};

String _tituloDoTexto(String original) {
  final m = RegExp(
    r'\b(reuni[ãa]o|consultas?|compromissos?|eventos?|almo[çc]o|jantar|entrevistas?|exames?|apresenta[çc][ãa]o|treinamentos?|viagens?|call)\b',
    caseSensitive: false,
  ).firstMatch(original);
  if (m == null) return '';
  var titulo = m.group(0)!;
  final resto = original.substring(m.end);
  final prox = RegExp(r'^\s+([A-Za-zÀ-ÿ]+)').firstMatch(resto);
  if (prox != null) {
    final palavra = prox.group(1)!;
    final base = _semAcento(palavra);
    if (base.length > 2 &&
        !_palavrasDeLigacao.contains(base) &&
        !_diasSemana.containsKey(base) &&
        !RegExp(r'^\d+$').hasMatch(base)) {
      titulo = '$titulo $palavra';
    }
  }
  return _capitalizar(titulo);
}

List<String> _participantesDoTexto(String original) {
  final m = RegExp(
    r'\bcom\s+(?:o |a |os |as )?(.+?)(?=\s+(?:na|no|em|para|pra|pro|as|a|à|às|ao|aos|hoje|amanha|depois|dia|semana|que|proxima|proximo|sobre|de|do|da)\b|[,;.]|$)',
    caseSensitive: false,
  ).firstMatch(original);
  if (m == null) return const [];
  final bruto = m.group(1)!.trim();
  if (bruto.isEmpty) return const [];
  final partes =
      bruto.split(RegExp(r'\s*,\s*|\s+e\s+', caseSensitive: false));
  final lista = <String>[];
  for (final parte in partes) {
    final nome = parte
        .replaceFirst(
            RegExp(r'^(?:o|a|os|as|sr\.?|sra\.?)\s+', caseSensitive: false), '')
        .trim();
    if (nome.isNotEmpty && nome.length <= 60 && !lista.contains(nome)) {
      lista.add(nome);
    }
  }
  return lista;
}

bool _pareceConsultaDeAgenda(String limpo) {
  if (RegExp(r'\b(tenho|tem|ha|estou livre|quando e|que dia e)\b')
      .hasMatch(limpo)) {
    if (RegExp(
            r'\b(o que (eu )?tenho|que (eu )?tenho|tenho algo|tem algo|tenho (algum|alguma|reuniao|compromisso|evento|consulta)|tem (algum|alguma|reuniao|compromisso|evento|consulta)|ha (algum|alguma|reuniao|compromisso|evento|consulta)|estou livre|quando (e|sao)|que dia (e|sao))\b')
        .hasMatch(limpo)) {
      return true;
    }
  }
  return RegExp(
    r'\b(minha agenda|a agenda|agenda de|agenda da|agenda do|agenda desta|agenda deste|agenda hoje|agenda amanha|agenda (desta )?semana|quais (sao )?(os |meus |minhas )?(compromissos|eventos|reunioes|consultas)|meus compromissos|minhas reunioes|minhas consultas|meus eventos)\b',
  ).hasMatch(limpo);
}

({DateTime inicio, DateTime fim, String rotulo}) _periodoDeConsulta(
  String limpo,
  String original,
  DateTime agora,
) {
  final hoje = _semHora(agora);
  if (RegExp(r'\bdepois\s+de\s+amanha\b').hasMatch(limpo)) {
    final d = hoje.add(const Duration(days: 2));
    return (inicio: d, fim: d.add(const Duration(days: 1)), rotulo: 'depois de amanhã');
  }
  if (RegExp(r'\bamanha\b').hasMatch(limpo)) {
    final d = hoje.add(const Duration(days: 1));
    return (inicio: d, fim: d.add(const Duration(days: 1)), rotulo: 'amanhã');
  }
  if (RegExp(r'\bhoje\b').hasMatch(limpo)) {
    return (inicio: hoje, fim: hoje.add(const Duration(days: 1)), rotulo: 'hoje');
  }
  if (RegExp(r'\b(proxima semana|semana que vem)\b').hasMatch(limpo)) {
    final inicio = hoje.add(Duration(days: 8 - hoje.weekday));
    return (
      inicio: inicio,
      fim: inicio.add(const Duration(days: 7)),
      rotulo: 'próxima semana'
    );
  }
  if (RegExp(r'\b(esta semana|semana|proximos 7 dias|proximos dias)\b')
      .hasMatch(limpo)) {
    return (
      inicio: hoje,
      fim: hoje.add(const Duration(days: 7)),
      rotulo: 'esta semana'
    );
  }
  final wd = RegExp(
          r'\b(domingo|segunda|terca|quarta|quinta|sexta|sabado)(?:\s*-?\s*feira)?\b')
      .firstMatch(limpo);
  if (wd != null) {
    final d = interpretarDataHora(original, agora);
    if (d != null) {
      final dia = _semHora(d.inicio);
      return (inicio: dia, fim: dia.add(const Duration(days: 1)), rotulo: _nomesDiaCurto[dia.weekday - 1]);
    }
  }
  final dm = RegExp(r'\b(\d{1,2})/(\d{1,2})(?:/(\d{2,4}))?\b').firstMatch(limpo);
  if (dm != null) {
    final d = interpretarDataHora(original, agora);
    if (d != null) {
      final dia = _semHora(d.inicio);
      final dd = dia.day.toString().padLeft(2, '0');
      final mm = dia.month.toString().padLeft(2, '0');
      return (inicio: dia, fim: dia.add(const Duration(days: 1)), rotulo: '$dd/$mm');
    }
  }
  if (RegExp(r'\bdia\s+\d{1,2}\b').hasMatch(limpo)) {
    final d = interpretarDataHora(original, agora);
    if (d != null) {
      final dia = _semHora(d.inicio);
      final dd = dia.day.toString().padLeft(2, '0');
      final mm = dia.month.toString().padLeft(2, '0');
      return (inicio: dia, fim: dia.add(const Duration(days: 1)), rotulo: '$dd/$mm');
    }
  }
  return (
    inicio: hoje,
    fim: hoje.add(const Duration(days: 7)),
    rotulo: 'próximos 7 dias'
  );
}

/// Reconhece pedido de consultar, criar, remarcar ou cancelar compromisso.
///
/// Devolve `null` quando a frase não é da agenda — inclusive para lembrete e
/// tarefa, que continuam no fluxo de tarefas, e para “abre a agenda”, que abre
/// a tela. Criar e remarcar exigem data ou horário reconhecidos; sem isso, a
/// conversa comum assume.
PedidoAgenda? pedidoDeAgenda(String texto, {required DateTime agora}) {
  final original = texto.trim();
  if (original.length < 4) return null;
  final limpo = _normalizar(original);
  if (limpo.isEmpty) return null;
  if (RegExp(r'\b(lembrete|lembrar|me lembre|tarefa|tarefas)\b')
      .hasMatch(limpo)) {
    return null;
  }
  final evento = _termoEvento.hasMatch(limpo);
  final falaAgenda = RegExp(r'\b(agenda|calendario)\b').hasMatch(limpo);
  final consultaPura = _pareceConsultaDeAgenda(limpo) &&
      RegExp(
              r'\b(hoje|amanha|semana|segunda|terca|quarta|quinta|sexta|sabado|domingo|dia \d{1,2}|proximos|depois de amanha)\b')
          .hasMatch(limpo);
  if (!evento && !falaAgenda && !consultaPura) return null;
  if (RegExp(r'^(abre|abrir|mostra|mostrar|mostre|exibe|exibir|exiba|ver|veja)\b')
      .hasMatch(limpo)) {
    return null;
  }
  final dataHora = interpretarDataHora(original, agora);

  if (_verboCancelar.hasMatch(limpo) && evento) {
    return PedidoAgenda(
      tipo: TipoPedidoAgenda.cancelar,
      textoOriginal: original,
      titulo: _tituloDoTexto(original),
      participantes: _participantesDoTexto(original),
    );
  }
  if (_verboRemarcar.hasMatch(limpo) && evento && dataHora != null) {
    return PedidoAgenda(
      tipo: TipoPedidoAgenda.remarcar,
      textoOriginal: original,
      titulo: _tituloDoTexto(original),
      participantes: _participantesDoTexto(original),
      quando: dataHora.inicio,
      temHora: dataHora.temHora,
    );
  }
  final naAgenda =
      RegExp(r'\b(na agenda|da agenda|a agenda|minha agenda)\b').hasMatch(limpo);
  if (_verboCriar.hasMatch(limpo) && (evento || (falaAgenda && naAgenda))) {
    if (dataHora != null) {
      final titulo = _tituloDoTexto(original);
      if (titulo.isNotEmpty || naAgenda) {
        return PedidoAgenda(
          tipo: TipoPedidoAgenda.criar,
          textoOriginal: original,
          titulo: titulo.isEmpty ? 'Compromisso' : titulo,
          participantes: _participantesDoTexto(original),
          quando: dataHora.inicio,
          temHora: dataHora.temHora,
        );
      }
    }
    // Sem data/hora (ou sem evento reconhecido) não é criação: “minha agenda”
    // e “agenda de amanhã” seguem para a consulta.
    if (evento) return null;
  }
  if (_pareceConsultaDeAgenda(limpo)) {
    final periodo = _periodoDeConsulta(limpo, original, agora);
    return PedidoAgenda(
      tipo: TipoPedidoAgenda.consultar,
      textoOriginal: original,
      quando: periodo.inicio,
      ate: periodo.fim,
      rotuloPeriodo: periodo.rotulo,
    );
  }
  return null;
}

const _stopAlvo = <String>{
  'marque', 'marcar', 'marca', 'agende', 'agendar', 'agenda', 'crie', 'criar',
  'cria', 'remarque', 'remarcar', 'remarca', 'reagende', 'reagendar', 'mude',
  'mudar', 'muda', 'adie', 'adiar', 'adia', 'troque', 'trocar', 'troca',
  'altere', 'alterar', 'altera', 'cancele', 'cancelar', 'cancela', 'desmarque',
  'desmarcar', 'desmarca', 'apague', 'apagar', 'apaga', 'remova', 'remover',
  'remove', 'reuniao', 'reunioes', 'compromisso', 'compromissos', 'evento',
  'eventos', 'consulta', 'consultas', 'almoco', 'jantar', 'entrevista',
  'exame', 'exames', 'apresentacao', 'treinamento', 'viagem', 'call', 'hoje',
  'amanha', 'depois', 'semana', 'proxima', 'proximo', 'esta', 'dia', 'para',
  'pra', 'pro', 'com', 'sem', 'dos', 'das', 'que', 'qual', 'quais', 'quando',
  'onde', 'minha', 'meu', 'meus', 'minhas', 'uma', 'um', 'foi', 'era', 'eram',
  'tem', 'tenho', 'ha', 'sim', 'nao', 'confirmar', 'confirma',
  'pode', 'favor', 'obrigado', 'obrigada', 'sobre', 'pelo', 'pela', 'nos',
  'nas', 'domingo', 'segunda', 'terca', 'quarta', 'quinta', 'sexta', 'sabado',
  'feira', 'manha', 'tarde', 'noite', 'meio', 'meia', 'local', 'notas',
};

/// Encontra o compromisso citado na frase (participante, título ou data).
///
/// Data igual vale mais; participante e título desempatam. Sem pista, só age
/// quando existe um único compromisso guardado. Nunca inventa um alvo.
Compromisso? selecionarCompromisso(
  String texto,
  List<Compromisso> compromissos, {
  DateTime? agora,
}) {
  if (compromissos.isEmpty) return null;
  final quando = agora ?? DateTime.now();
  final limpo = _palavras(texto);
  final data = interpretarDataHora(texto, quando);
  final tokens = limpo
      .split(' ')
      .where((t) =>
          t.length >= 3 &&
          !_stopAlvo.contains(t) &&
          int.tryParse(t) == null &&
          !RegExp(r'^\d+h\d*$').hasMatch(t))
      .toSet();
  Compromisso? melhor;
  var melhorPontos = 0;
  var melhorDist = double.infinity;
  for (final c in compromissos) {
    final titulo = _palavras(c.titulo);
    final pessoas = _palavras(c.participantes.join(' '));
    final local = _palavras(c.local);
    var pontos = 0;
    for (final t in tokens) {
      if (titulo.contains(t)) pontos += 2;
      if (pessoas.contains(t)) pontos += 2;
      if (local.isNotEmpty && local.contains(t)) pontos += 1;
    }
    if (data != null && _mesmoDia(c.inicio, data.inicio)) pontos += 3;
    if (pontos == 0) continue;
    final dist = c.inicio.difference(quando).inMilliseconds.abs().toDouble();
    if (pontos > melhorPontos || (pontos == melhorPontos && dist < melhorDist)) {
      melhor = c;
      melhorPontos = pontos;
      melhorDist = dist;
    }
  }
  if (melhor != null) return melhor;
  if (compromissos.length == 1) return compromissos.first;
  return null;
}

/// Lista os compromissos do período em texto curto e honesto.
String listarCompromissos(
  List<Compromisso> compromissos, {
  required String periodo,
  DateTime? agora,
}) {
  final ref = agora ?? DateTime.now();
  if (compromissos.isEmpty) {
    if (periodo.trim().isEmpty) return 'Nenhum compromisso guardado.';
    return 'Nenhum compromisso para ${periodo.trim()}.';
  }
  final cabecalho = switch (periodo) {
    'hoje' => 'Compromissos de hoje',
    'amanhã' => 'Compromissos de amanhã',
    'depois de amanhã' => 'Compromissos de depois de amanhã',
    'esta semana' => 'Compromissos desta semana',
    'próxima semana' => 'Compromissos da próxima semana',
    'próximos 7 dias' => 'Próximos compromissos',
    _ when periodo.trim().isEmpty => 'Compromissos',
    _ => 'Compromissos de ${periodo.trim()}',
  };
  final linhas = <String>['$cabecalho (${compromissos.length}):'];
  for (final c in compromissos) {
    final quando = descreverQuando(c.inicio, referencia: ref);
    final pessoas = c.participantes.isEmpty
        ? ''
        : ' · Com: ${c.participantes.join(', ')}';
    final local = c.local.trim().isEmpty ? '' : ' · ${c.local.trim()}';
    linhas.add('• ${c.titulo} — $quando$pessoas$local');
  }
  return linhas.join('\n');
}

// ------------------------------------------------------------ pedido e-mail

final _emailRegex = RegExp(r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}');

/// Primeiro endereço de e-mail válido da frase, em minúsculas.
String? extrairEmail(String texto) {
  final m = _emailRegex.firstMatch(texto);
  return m?.group(0)?.toLowerCase();
}

/// Rascunho de e-mail pronto para revisar. Nunca é enviado pelo JARVIS.
/// Limite do arquivo anexado a um rascunho de e-mail: 3 MB.
const limiteAnexoEmailBytes = 3 * 1024 * 1024;

/// Documento local já lido na Fase 2 que vai anexado ao rascunho de e-mail.
class AnexoRascunho {
  const AnexoRascunho({
    required this.documentoId,
    required this.nome,
    required this.mime,
    required this.tamanhoBytes,
  });

  final String documentoId;
  final String nome;
  final String mime;
  final int tamanhoBytes;
}

String _tamanhoLegivelAnexo(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) {
    return '${(bytes / 1024).toStringAsFixed(1).replaceAll('.', ',')} kB';
  }
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1).replaceAll('.', ',')} MB';
}

class RascunhoEmail {
  const RascunhoEmail({
    required this.destinatario,
    required this.email,
    required this.assunto,
    required this.corpo,
    this.anexo,
  });

  /// Como a pessoa foi chamada (nome ou o próprio endereço).
  final String destinatario;
  final String email;
  final String assunto;
  final String corpo;

  /// Documento guardado que vai anexado; nulo quando o e-mail não tem anexo.
  final AnexoRascunho? anexo;

  bool get temEmail => email.trim().isNotEmpty;

  bool get temAnexo => anexo != null;

  /// Cópia com os campos trocados; sem [anexo] novo, mantém o atual.
  RascunhoEmail copiarCom({
    String? destinatario,
    String? email,
    String? assunto,
    String? corpo,
    AnexoRascunho? anexo,
  }) =>
      RascunhoEmail(
        destinatario: destinatario ?? this.destinatario,
        email: email ?? this.email,
        assunto: assunto ?? this.assunto,
        corpo: corpo ?? this.corpo,
        anexo: anexo ?? this.anexo,
      );

  /// Cópia sem anexo, usada quando o arquivo original não está disponível.
  RascunhoEmail semAnexo() => RascunhoEmail(
        destinatario: destinatario,
        email: email,
        assunto: assunto,
        corpo: corpo,
      );
}

/// Texto do rascunho mostrado antes da confirmação.
String descreverRascunhoEmail(RascunhoEmail r) {
  final para = r.email.isEmpty
      ? r.destinatario
      : (r.destinatario.toLowerCase() == r.email
          ? r.email
          : '${r.destinatario} <${r.email}>');
  final anexo = r.anexo;
  return 'Para: $para\nAssunto: ${r.assunto}'
      '${anexo == null ? '' : '\nAnexo: ${anexo.nome} (${_tamanhoLegivelAnexo(anexo.tamanhoBytes)})'}\n'
      'Mensagem:\n${r.corpo}';
}

/// Pedido de rascunho de e-mail reconhecido na frase.
class PedidoEmail {
  const PedidoEmail({
    required this.destinatario,
    required this.email,
    required this.assunto,
    required this.corpo,
    required this.textoOriginal,
  });

  final String destinatario;
  final String email;
  final String assunto;
  final String corpo;
  final String textoOriginal;

  bool get temEmail => email.trim().isNotEmpty;
}

String _limparCorpo(String bruto) {
  var corpo = bruto.trim();
  corpo = corpo.replaceAll(RegExp(r'^["“”]+|["“”]+$'), '').trim();
  if (corpo.isEmpty) return '';
  corpo = _capitalizar(corpo);
  if (!RegExp(r'[.!?…]$').hasMatch(corpo)) corpo = '$corpo.';
  if (corpo.length > 2000) corpo = '${corpo.substring(0, 1997)}...';
  return corpo;
}

/// Reconhece “responda ao João dizendo que aceito a reunião…” ou
/// “escreva um e-mail para maria@exemplo.com sobre a proposta dizendo que…”.
///
/// Só age quando o verbo é de resposta ou a frase fala de e-mail, e quando há
/// destinatário e texto. “Escreva um poema sobre o mar” continua na conversa.
PedidoEmail? pedidoDeEmail(String texto) {
  final original = texto.trim();
  if (original.length < 8) return null;
  final limpo = _normalizar(original);
  final verbos =
      RegExp(r'\b(responda|responder|responde|redija|redigir|redige|escreva|escrever|escreve|prepare|preparar|prepara)\b')
          .hasMatch(limpo);
  if (!verbos) return null;
  final ehResposta =
      RegExp(r'\b(responda|responder|responde)\b').hasMatch(limpo);
  final falaEmail =
      RegExp(r'\b(e-?mail|email|gmail|correio)\b').hasMatch(limpo);
  if (!ehResposta && !falaEmail) return null;

  final dest = RegExp(
    r'\b(?:responda|responder|responde|redija|redigir|redige|escreva|escrever|escreve|prepare|preparar|prepara)\s+(?:um\s+)?(?:e-?mail\s+|email\s+)?(?:para|pra|pro|aos|ao|a|à)\s+(?:o\s+|a\s+|os\s+|as\s+|sr\.?\s+|sra\.?\s+)?(.+?)(?=\s+(?:dizendo|falando|informando|avisando|sobre|assunto|com\s+o\s+texto|no\s+gmail|pelo\s+gmail|por\s+e-?mail|por\s+email)\b|\s+texto\s*:|[,;:]|$)',
    caseSensitive: false,
  ).firstMatch(original);
  if (dest == null) return null;
  final destinatario = dest
      .group(1)!
      .trim()
      .replaceAll(RegExp(r'[.!?,;:]+$'), '')
      .trim();
  if (destinatario.isEmpty) return null;

  final cauda = original.substring(dest.end);
  final conteudo = RegExp(
    r'\b(?:dizendo(?:\s+que)?|falando(?:\s+que)?|informando(?:\s+que)?|avisando(?:\s+que)?|com\s+o\s+texto\s*:?|texto\s*:)\s*(.+)$',
    caseSensitive: false,
  ).firstMatch(cauda);
  if (conteudo == null) return null;
  final corpo = _limparCorpo(conteudo.group(1)!);
  if (corpo.isEmpty) return null;

  final sobre = RegExp(
    r'\b(?:sobre|assunto)\s*:?\s*(.+?)(?=\s+(?:dizendo|falando|informando|avisando|com\s+o\s+texto)\b|\s+texto\s*:|[,;]|$)',
    caseSensitive: false,
  ).firstMatch(cauda);
  var assunto = sobre == null ? '' : _capitalizar(sobre.group(1)!.trim());
  if (assunto.isEmpty) assunto = ehResposta ? 'Resposta' : 'Mensagem preparada';

  final email = extrairEmail(destinatario) ?? '';
  return PedidoEmail(
    destinatario: destinatario,
    email: email,
    assunto: assunto,
    corpo: corpo,
    textoOriginal: original,
  );
}

/// Procura o e-mail de uma pessoa pelo nome ou apelido nas fichas guardadas.
String? emailDoDestinatario(
  String destinatario,
  List<({String nome, String apelido, String contatos})> fichas,
) {
  final alvo = _normalizar(destinatario);
  if (alvo.isEmpty) return null;
  for (final ficha in fichas) {
    final nomes = [
      _normalizar(ficha.nome),
      _normalizar(ficha.apelido),
    ].where((n) => n.isNotEmpty);
    final casa = nomes.any((n) =>
        n == alvo || n.split(' ').first == alvo || n.split(' ').contains(alvo));
    if (!casa) continue;
    final email = extrairEmail(ficha.contatos);
    if (email != null) return email;
  }
  return null;
}

/// “Sim” ou “não” curto para confirmar pendências; `null` quando é assunto novo.
bool? respostaDeConfirmacao(String texto) {
  final limpo = _normalizar(texto)
      .replaceAll(RegExp(r'[.!?,;]+'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (limpo.isEmpty) return null;
  final sim = RegExp(
      r'^(sim|confirmo|confirmar|confirmado|pode|pode sim|ok|okay|claro|manda|mande|envia|envie|salva|salve|agende|agenda|marque|marca|cria|faz|faca|isso|certo|beleza|positivo)( por favor| obrigado| obrigada)?( sim| pode| mesmo)?$');
  final nao = RegExp(
      r'^(nao|n|cancelar|cancela|cancele|esquece|esqueca|deixa|deixa pra la|desisti|desistir|pare|para|negativo|nao quero|nao precisa)( por favor| obrigado| obrigada)?$');
  if (sim.hasMatch(limpo)) return true;
  if (nao.hasMatch(limpo)) return false;
  return null;
}

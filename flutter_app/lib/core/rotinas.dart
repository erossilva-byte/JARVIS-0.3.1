/// Rotinas: vários passos num horário, e não uma ação só.
///
/// A automação que já existia executa **uma** ação quando o gatilho chega.
/// Rotina é outra coisa: um nome (“boa noite”), um horário e uma sequência de
/// passos que rodam em ordem. O agendamento continua no `AlarmManager`
/// (o mesmo `AgendaService`), então não há um segundo relógio no app.
///
/// Dart puro: sem Flutter, sem canal nativo. Quem grava é
/// `services/rotinas_store.dart`; quem executa é `services/rotinas_service.dart`.
library;

import 'dart:convert';

/// Ações que uma rotina sabe pedir, na mesma linguagem da voz.
enum PassoDaRotina {
  falar('falar'),
  abrirApp('abrir_app'),
  musica('musica'),
  mensagem('mensagem'),
  volume('volume'),
  semTela('sem_tela');

  const PassoDaRotina(this.chave);

  final String chave;

  static PassoDaRotina porChave(String chave) {
    for (final passo in values) {
      if (passo.chave == chave) return passo;
    }
    return PassoDaRotina.semTela;
  }
}

class PassoRotina {
  const PassoRotina(this.tipo, this.texto);

  final PassoDaRotina tipo;

  /// O que dizer, abrir ou tocar — já em texto, como a voz pediria.
  final String texto;

  /// Passos de tela precisam do app aberto; o resto roda sem ele.
  bool get precisaDeTela =>
      tipo == PassoDaRotina.abrirApp ||
      tipo == PassoDaRotina.mensagem ||
      tipo == PassoDaRotina.semTela;

  Map<String, Object?> paraJson() => {'tipo': tipo.chave, 'texto': texto};

  static PassoRotina? deJson(Object? bruto) {
    if (bruto is! Map) return null;
    final texto = (bruto['texto'] ?? '').toString().trim();
    if (texto.isEmpty) return null;
    return PassoRotina(
      PassoDaRotina.porChave((bruto['tipo'] ?? '').toString()),
      texto,
    );
  }
}

class Rotina {
  const Rotina({
    required this.id,
    required this.nome,
    required this.hora,
    required this.minuto,
    required this.passos,
    this.dias = const <int>[],
    this.ativa = true,
    this.ultimaEm,
  });

  /// Id serve de base para o alarme; rotinas usam a faixa 50000+ para não
  /// colidir com lembretes e automações.
  static const baseDoAlarme = 50000;

  final int id;
  final String nome;
  final int hora;
  final int minuto;

  /// Vazio = todos os dias. 1 = segunda … 7 = domingo.
  final List<int> dias;
  final List<PassoRotina> passos;
  final bool ativa;
  final DateTime? ultimaEm;

  int get idDoAlarme => baseDoAlarme + id;

  String get horario =>
      '${hora.toString().padLeft(2, '0')}:${minuto.toString().padLeft(2, '0')}';

  String get quando => dias.isEmpty
      ? 'todos os dias'
      : 'toda ${dias.map(_nomeDia).join(', ')}';

  String get resumoFalado {
    final lista = passos.isEmpty
        ? 'sem passos'
        : passos.map((p) => p.texto).join('; depois, ');
    return 'Rotina $nome, às $horario, $quando: $lista.';
  }

  String get descricaoNoAviso {
    if (passos.isEmpty) return 'Rotina $nome — sem passos para executar.';
    return passos.map((p) => '• ${p.texto}').join('\n');
  }

  Rotina copiarCom({
    String? nome,
    int? hora,
    int? minuto,
    List<int>? dias,
    List<PassoRotina>? passos,
    bool? ativa,
    DateTime? ultimaEm,
  }) =>
      Rotina(
        id: id,
        nome: nome ?? this.nome,
        hora: hora ?? this.hora,
        minuto: minuto ?? this.minuto,
        dias: dias ?? this.dias,
        passos: passos ?? this.passos,
        ativa: ativa ?? this.ativa,
        ultimaEm: ultimaEm ?? this.ultimaEm,
      );

  Map<String, Object?> paraJson() => {
        'id': id,
        'nome': nome,
        'hora': hora,
        'minuto': minuto,
        'dias': dias,
        'ativa': ativa,
        'ultimaEm': ultimaEm?.millisecondsSinceEpoch,
        'passos': passos.map((p) => p.paraJson()).toList(),
      };

  static Rotina? deJson(Object? bruto) {
    if (bruto is! Map) return null;
    final id = bruto['id'];
    final nome = (bruto['nome'] ?? '').toString().trim();
    if (id is! int || id < 1 || nome.isEmpty) return null;
    final hora = (bruto['hora'] as num?)?.toInt() ?? -1;
    final minuto = (bruto['minuto'] as num?)?.toInt() ?? -1;
    if (hora < 0 || hora > 23 || minuto < 0 || minuto > 59) return null;
    final dias = (bruto['dias'] is List)
        ? (bruto['dias'] as List)
            .whereType<num>()
            .map((d) => d.toInt())
            .where((d) => d >= 1 && d <= 7)
            .toSet()
            .toList()
        : <int>[];
    final passos = (bruto['passos'] is List)
        ? (bruto['passos'] as List)
            .map(PassoRotina.deJson)
            .whereType<PassoRotina>()
            .toList()
        : <PassoRotina>[];
    final ultima = bruto['ultimaEm'];
    return Rotina(
      id: id,
      nome: nome,
      hora: hora,
      minuto: minuto,
      dias: dias,
      passos: passos,
      ativa: bruto['ativa'] != false,
      ultimaEm: ultima is int && ultima > 0
          ? DateTime.fromMillisecondsSinceEpoch(ultima)
          : null,
    );
  }

  /// Próximo horário em que a rotina deve tocar, a partir de [agora].
  ///
  /// Com dias escolhidos, procura o próximo dia válido; sem dias, é hoje (ou
  /// amanhã, se o horário já passou). Nunca devolve o passado.
  DateTime proximaExecucao(DateTime agora) {
    final hoje = DateTime(agora.year, agora.month, agora.day,
        hora, minuto);
    if (dias.isEmpty) {
      return hoje.isAfter(agora)
          ? hoje
          : hoje.add(const Duration(days: 1));
    }
    for (var adiante = 0; adiante <= 7; adiante += 1) {
      final dia = hoje.add(Duration(days: adiante));
      if (!dias.contains(dia.weekday)) continue;
      if (dia.isAfter(agora)) return dia;
    }
    return hoje.add(const Duration(days: 7));
  }

  /// Já passou da hora e ainda não foi executada hoje (janela generosa para
  /// quando o aparelho estava desligado).
  bool vencida(DateTime agora, {int toleranciaMinutos = 240}) {
    if (!ativa || passos.isEmpty) return false;
    final alvo = DateTime(agora.year, agora.month, agora.day, hora, minuto);
    final atraso = agora.difference(alvo);
    if (atraso.isNegative || atraso.inMinutes > toleranciaMinutos) return false;
    if (dias.isNotEmpty && !dias.contains(agora.weekday)) return false;
    final ultima = ultimaEm;
    if (ultima != null &&
        !ultima.isBefore(alvo) &&
        ultima.year == agora.year &&
        ultima.month == agora.month &&
        ultima.day == agora.day) {
      return false;
    }
    return true;
  }

  /// Passos que rodam sem a tela do app; o resto pede o app aberto.
  List<PassoRotina> get passosSemTela =>
      passos.where((p) => !p.precisaDeTela).toList();

  List<PassoRotina> get passosComTela =>
      passos.where((p) => p.precisaDeTela).toList();
}

String _nomeDia(int dia) => switch (dia) {
      1 => 'segunda',
      2 => 'terça',
      3 => 'quarta',
      4 => 'quinta',
      5 => 'sexta',
      6 => 'sábado',
      _ => 'domingo',
    };

String jsonDeRotinas(List<Rotina> rotinas) =>
    jsonEncode(rotinas.map((r) => r.paraJson()).toList());

List<Rotina> rotinasDeJson(String? bruto) {
  if (bruto == null || bruto.trim().isEmpty) return const [];
  try {
    final dados = jsonDecode(bruto);
    if (dados is! List) return const [];
    return dados.map(Rotina.deJson).whereType<Rotina>().toList();
  } catch (_) {
    return const [];
  }
}

const _dePara = 'áàâãäéèêëíìîïóòôõöúùûüç';
const _para = 'aaaaaeeeeiiiiooooouuuuc';

String _simples(String texto) {
  final saida = StringBuffer();
  for (final rune in texto.toLowerCase().runes) {
    final caractere = String.fromCharCode(rune);
    final indice = _dePara.indexOf(caractere);
    saida.write(indice < 0 ? caractere : _para[indice]);
  }
  return saida.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// “às 22h30”, “22:30”, “as 7”, “7 horas” → hora e minuto.
({int hora, int minuto})? horarioDito(String texto) {
  final limpo = _simples(texto);
  final comMinuto =
      RegExp(r'\b(\d{1,2})\s*(?:h|:|horas?)\s*(\d{2})\b').firstMatch(limpo);
  if (comMinuto != null) {
    final hora = int.parse(comMinuto.group(1)!);
    final minuto = int.parse(comMinuto.group(2)!);
    if (hora <= 23 && minuto <= 59) return (hora: hora, minuto: minuto);
  }
  final comHora = RegExp(r'\b(\d{1,2})\s*(?:h|horas?)\b').firstMatch(limpo);
  if (comHora != null) {
    final hora = int.parse(comHora.group(1)!);
    if (hora <= 23) return (hora: hora, minuto: 0);
  }
  final semH = RegExp(r'\b(?:as|a|pelas)\s+(\d{1,2})(?:\s*e\s*(\d{2}))?\b')
      .firstMatch(limpo);
  if (semH != null) {
    final hora = int.parse(semH.group(1)!);
    final minuto = int.tryParse(semH.group(2) ?? '') ?? 0;
    if (hora <= 23 && minuto <= 59) return (hora: hora, minuto: minuto);
  }
  return null;
}

/// Dias ditos na frase; vazio = todos os dias.
List<int> diasDitos(String texto) {
  final limpo = _simples(texto);
  if (RegExp(r'\b(todos os dias|todo dia|diariamente|diaria)\b').hasMatch(limpo)) {
    return const [];
  }
  final dias = <int>{};
  final uteis = RegExp(r'\b(dias uteis|segunda a sexta|de segunda a sexta|'
          r'durante a semana|em dias uteis)\b')
      .hasMatch(limpo);
  final fimDeSemana =
      RegExp(r'\b(fim de semana|finais de semana|sabado e domingo)\b')
          .hasMatch(limpo);
  if (uteis) dias.addAll(const [1, 2, 3, 4, 5]);
  if (fimDeSemana) dias.addAll(const [6, 7]);
  // Faixa explícita ganha dos dias soltos: “segunda a sexta” não é [1, 5].
  if (!uteis && !fimDeSemana) {
    const nomes = {
      'segunda': 1,
      'terca': 2,
      'quarta': 3,
      'quinta': 4,
      'sexta': 5,
      'sabado': 6,
      'domingo': 7,
    };
    nomes.forEach((nome, numero) {
      if (RegExp('\\b$nome').hasMatch(limpo)) dias.add(numero);
    });
  }
  return dias.toList()..sort();
}

/// Um passo por trecho: “fala bom dia e pausa a musica depois abre o jornal”.
List<PassoRotina> passosDitos(String texto) {
  final partes = texto
      .split(RegExp(r'\b(?:e depois|depois|em seguida|e|;|,)\b'))
      .map((p) => p.trim())
      .where((p) => p.isNotEmpty)
      .toList();
  final passos = <PassoRotina>[];
  for (final parte in partes) {
    final limpo = _simples(parte);
    if (limpo.isEmpty) continue;
    if (RegExp(r'^(fala|falar|diga|dizer|avisa|avisar|anuncia)\b')
        .hasMatch(limpo)) {
      final textoFalado = parte.replaceFirst(
          RegExp(r'^\s*(fala|falar|diga|dizer|avisa|avisar|anuncia)\s*(que)?\s*',
              caseSensitive: false),
          '');
      passos.add(PassoRotina(PassoDaRotina.falar, textoFalado.trim()));
      continue;
    }
    if (RegExp(r'\b(musica|spotify|playlist|toca|tocar)\b').hasMatch(limpo)) {
      passos.add(PassoRotina(PassoDaRotina.musica, parte));
      continue;
    }
    if (RegExp(r'\b(volume|som)\b').hasMatch(limpo)) {
      passos.add(PassoRotina(PassoDaRotina.volume, parte));
      continue;
    }
    if (RegExp(r'\b(abre|abrir|manda|mande|mensagem)\b').hasMatch(limpo)) {
      passos.add(PassoRotina(PassoDaRotina.abrirApp, parte));
      continue;
    }
    passos.add(PassoRotina(PassoDaRotina.semTela, parte));
  }
  return passos;
}

/// Interpreta “cria uma rotina boa noite às 22h30 que fala boa noite e pausa a
/// música”; `null` quando não é pedido de rotina ou falta o horário.
Rotina? rotinaDoPedido(String texto, {int? id, DateTime? agora}) {
  final limpo = _simples(texto);
  if (!RegExp(r'\b(rotina|ritual)\b').hasMatch(limpo)) return null;
  final horario = horarioDito(texto);
  if (horario == null) return null;
  final nome = _nomeDoPedido(texto);
  final passos = passosDitos(_descricaoDoPedido(texto));
  return Rotina(
    id: id ?? (agora ?? DateTime.now()).millisecondsSinceEpoch % 100000,
    nome: nome,
    hora: horario.hora,
    minuto: horario.minuto,
    dias: diasDitos(texto),
    passos: passos,
  );
}

String _nomeDoPedido(String texto) {
  final semPrefixo = texto.replaceFirst(
      RegExp(r'^\s*.*?\b(rotina|ritual)\b\s*(?:chamada|de|do|da)?\s*',
          caseSensitive: false),
      '');
  final corte = semPrefixo.split(
      RegExp(r'\b(?:as|a|pelas)\s+\d|\b\d{1,2}\s*(?:h|:)|que\b',
          caseSensitive: false));
  final nome = corte.first
      .replaceAll(RegExp(r'[\s.!?,;]+$'), '')
      .replaceAll(RegExp(r'(?:^|\s)(às|as|a|pelas|para|de)\s*$'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return nome.isEmpty ? 'rotina' : nome;
}

String _descricaoDoPedido(String texto) {
  final achado = RegExp(r'\bque\b(.*)$', caseSensitive: false).firstMatch(texto);
  if (achado != null && achado.group(1)!.trim().isNotEmpty) {
    return achado.group(1)!.trim();
  }
  final doisPontos = texto.split(':');
  if (doisPontos.length > 2) {
    return doisPontos.sublist(2).join(':').trim();
  }
  return '';
}

/// Fala o que a rotina fez, sem inventar passo que não rodou.
String resumoDaExecucao(Rotina rotina, List<String> resultados) {
  if (resultados.isEmpty) {
    return 'A rotina ${rotina.nome} não tinha passos para executar.';
  }
  return 'Rotina ${rotina.nome}: ${resultados.join(' ')}';
}

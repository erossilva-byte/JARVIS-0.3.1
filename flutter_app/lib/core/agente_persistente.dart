/// Agente persistente — planos que sobrevivem ao fechar o app (Fase 4 — 3.5.0).
///
/// Dart puro: sem Flutter, sem Android, sem rede. Decide o estado de cada plano
/// e de cada passo, quantas vezes tentar de novo, quando notificar e quando
/// parar tudo. Quem grava é o serviço; quem executa é o app. Nada aqui afirma
/// que uma ação externa aconteceu.
library;

import 'dart:convert';

/// Estado de um plano ou de um passo.
///
/// A ordem é a do dia a dia: pendente → em andamento → aguardando resposta →
/// concluída ou bloqueada. Um plano bloqueado só sai dessa situação com
/// `retomarPlano` ou com `tentarNovamente`.
enum EstadoPlano { pendente, emAndamento, aguardandoResposta, concluido, bloqueado }

extension RotuloEstadoPlano on EstadoPlano {
  String get rotulo => switch (this) {
        EstadoPlano.pendente => 'Pendente',
        EstadoPlano.emAndamento => 'Em andamento',
        EstadoPlano.aguardandoResposta => 'Aguardando resposta',
        EstadoPlano.concluido => 'Concluída',
        EstadoPlano.bloqueado => 'Bloqueada',
      };

  /// Plano ou passo que já terminou (bem ou mal).
  bool get terminado =>
      this == EstadoPlano.concluido || this == EstadoPlano.bloqueado;

  /// Plano ou passo que ainda pode andar.
  bool get ativo =>
      this == EstadoPlano.pendente ||
      this == EstadoPlano.emAndamento ||
      this == EstadoPlano.aguardandoResposta;
}

const limitePlanosPersistentes = 50;
const maxTentativasPlano = 3;
const janelaAgendamentoMinutos = 5;

/// Um passo de um plano persistente.
class PassoPlano {
  const PassoPlano({
    required this.id,
    required this.titulo,
    this.instrucao = '',
    this.estado = EstadoPlano.pendente,
    this.tentativas = 0,
    this.ultimoErro = '',
    this.concluidoEm,
  });

  final String id;
  final String titulo;
  final String instrucao;
  final EstadoPlano estado;
  final int tentativas;
  final String ultimoErro;
  final DateTime? concluidoEm;

  bool get terminado => estado.terminado;
  bool get ativo => estado.ativo;

  PassoPlano copiarCom({
    String? titulo,
    String? instrucao,
    EstadoPlano? estado,
    int? tentativas,
    String? ultimoErro,
    DateTime? concluidoEm,
    bool limparConclusao = false,
  }) =>
      PassoPlano(
        id: id,
        titulo: titulo ?? this.titulo,
        instrucao: instrucao ?? this.instrucao,
        estado: estado ?? this.estado,
        tentativas: tentativas ?? this.tentativas,
        ultimoErro: ultimoErro ?? this.ultimoErro,
        concluidoEm: limparConclusao ? null : (concluidoEm ?? this.concluidoEm),
      );

  Map<String, Object?> paraJson() => {
        'id': id,
        'titulo': titulo,
        'instrucao': instrucao,
        'estado': estado.name,
        'tentativas': tentativas,
        'ultimoErro': ultimoErro,
        'concluidoEm': concluidoEm?.toIso8601String(),
      };

  static PassoPlano? deJson(Object? dados) {
    if (dados is! Map) return null;
    final id = dados['id'];
    final titulo = dados['titulo'];
    if (id is! String || id.isEmpty || titulo is! String) return null;
    return PassoPlano(
      id: id,
      titulo: titulo,
      instrucao: dados['instrucao'] is String ? dados['instrucao'] as String : '',
      estado: EstadoPlano.values.firstWhere(
        (e) => e.name == dados['estado'],
        orElse: () => EstadoPlano.pendente,
      ),
      tentativas: dados['tentativas'] is num
          ? (dados['tentativas'] as num).toInt().clamp(0, 99)
          : 0,
      ultimoErro: dados['ultimoErro'] is String ? dados['ultimoErro'] as String : '',
      concluidoEm: dados['concluidoEm'] is String
          ? DateTime.tryParse(dados['concluidoEm'] as String)
          : null,
    );
  }
}

/// Plano persistente: vários passos que sobrevivem ao fechar o app.
class PlanoPersistente {
  const PlanoPersistente({
    required this.id,
    required this.titulo,
    this.descricao = '',
    this.passos = const <PassoPlano>[],
    this.estado = EstadoPlano.pendente,
    required this.criadoEm,
    required this.atualizadoEm,
    this.tentativas = 0,
    this.maxTentativas = maxTentativasPlano,
    this.parado = false,
    this.agendadoPara,
    this.recorrenciaDias = const <int>[],
    this.notificar = true,
  });

  final String id;
  final String titulo;
  final String descricao;
  final List<PassoPlano> passos;
  final EstadoPlano estado;
  final DateTime criadoEm;
  final DateTime atualizadoEm;
  final int tentativas;
  final int maxTentativas;
  final bool parado;
  final DateTime? agendadoPara;
  final List<int> recorrenciaDias;
  final bool notificar;

  int get total => passos.length;
  int get concluidos => passos.where((p) => p.estado == EstadoPlano.concluido).length;
  int get bloqueados => passos.where((p) => p.estado == EstadoPlano.bloqueado).length;
  bool get terminado => estado.terminado || parado;
  bool get ativo => !parado && estado.ativo;

  /// Próximo passo que ainda não terminou, ou null quando o plano acabou.
  PassoPlano? get proximoPasso {
    for (final passo in passos) {
      if (!passo.terminado) return passo;
    }
    return null;
  }

  /// Verdadeiro quando o plano pede notificação (resultado, bloqueio ou decisão).
  bool get deveNotificar =>
      notificar &&
      (estado == EstadoPlano.concluido ||
          estado == EstadoPlano.bloqueado ||
          estado == EstadoPlano.aguardandoResposta ||
          parado);

  PlanoPersistente copiarCom({
    String? titulo,
    String? descricao,
    List<PassoPlano>? passos,
    EstadoPlano? estado,
    DateTime? criadoEm,
    DateTime? atualizadoEm,
    int? tentativas,
    int? maxTentativas,
    bool? parado,
    DateTime? agendadoPara,
    bool limparAgendamento = false,
    List<int>? recorrenciaDias,
    bool? notificar,
  }) =>
      PlanoPersistente(
        id: id,
        titulo: titulo ?? this.titulo,
        descricao: descricao ?? this.descricao,
        passos: passos ?? this.passos,
        estado: estado ?? this.estado,
        criadoEm: criadoEm ?? this.criadoEm,
        atualizadoEm: atualizadoEm ?? this.atualizadoEm,
        tentativas: tentativas ?? this.tentativas,
        maxTentativas: maxTentativas ?? this.maxTentativas,
        parado: parado ?? this.parado,
        agendadoPara: limparAgendamento ? null : (agendadoPara ?? this.agendadoPara),
        recorrenciaDias: recorrenciaDias ?? this.recorrenciaDias,
        notificar: notificar ?? this.notificar,
      );

  Map<String, Object?> paraJson() => {
        'id': id,
        'titulo': titulo,
        'descricao': descricao,
        'passos': passos.map((p) => p.paraJson()).toList(),
        'estado': estado.name,
        'criadoEm': criadoEm.toIso8601String(),
        'atualizadoEm': atualizadoEm.toIso8601String(),
        'tentativas': tentativas,
        'maxTentativas': maxTentativas,
        'parado': parado,
        'agendadoPara': agendadoPara?.toIso8601String(),
        'recorrenciaDias': recorrenciaDias,
        'notificar': notificar,
      };

  static PlanoPersistente? deJson(Object? dados) {
    if (dados is! Map) return null;
    final id = dados['id'];
    final titulo = dados['titulo'];
    final criadoEm = dados['criadoEm'] is String
        ? DateTime.tryParse(dados['criadoEm'] as String)
        : null;
    final atualizadoEm = dados['atualizadoEm'] is String
        ? DateTime.tryParse(dados['atualizadoEm'] as String)
        : null;
    if (id is! String || id.isEmpty || titulo is! String) return null;
    final passosLidos = dados['passos'] is List
        ? (dados['passos'] as List).map(PassoPlano.deJson).whereType<PassoPlano>().toList()
        : <PassoPlano>[];
    return PlanoPersistente(
      id: id,
      titulo: titulo,
      descricao: dados['descricao'] is String ? dados['descricao'] as String : '',
      passos: passosLidos,
      estado: EstadoPlano.values.firstWhere(
        (e) => e.name == dados['estado'],
        orElse: () => EstadoPlano.pendente,
      ),
      criadoEm: criadoEm ?? DateTime.fromMillisecondsSinceEpoch(0),
      atualizadoEm: atualizadoEm ?? criadoEm ?? DateTime.fromMillisecondsSinceEpoch(0),
      tentativas: dados['tentativas'] is num
          ? (dados['tentativas'] as num).toInt().clamp(0, 99)
          : 0,
      maxTentativas: dados['maxTentativas'] is num
          ? (dados['maxTentativas'] as num).toInt().clamp(1, 99)
          : maxTentativasPlano,
      parado: dados['parado'] == true,
      agendadoPara: dados['agendadoPara'] is String
          ? DateTime.tryParse(dados['agendadoPara'] as String)
          : null,
      recorrenciaDias: dados['recorrenciaDias'] is List
          ? (dados['recorrenciaDias'] as List)
              .whereType<num>()
              .map((n) => n.toInt())
              .where((d) => d >= 1 && d <= 7)
              .toSet()
              .toList()
          : const <int>[],
      notificar: dados['notificar'] != false,
    );
  }
}

String limparTextoPlano(String? texto, int limite) {
  var limpo = (texto ?? '')
      .replaceAll(RegExp(r'[\u0000-\u0008\u000b\u000c\u000e-\u001f\u007f]'), ' ')
      .replaceAll(RegExp(r'[<>]'), '')
      .replaceAll(RegExp(r'[ \t]+'), ' ')
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();
  if (limpo.length > limite) limpo = limpo.substring(0, limite).trim();
  return limpo;
}

String? validarPlano(PlanoPersistente plano) {
  if (plano.titulo.trim().isEmpty) return 'Informe o título do plano.';
  if (plano.titulo.length > 120) return 'O título passa de 120 caracteres.';
  if (plano.passos.isEmpty) return 'Um plano precisa de pelo menos um passo.';
  if (plano.passos.length > 20) return 'O plano passa de 20 passos.';
  for (final passo in plano.passos) {
    if (passo.titulo.trim().isEmpty) return 'Todo passo precisa de título.';
  }
  if (plano.maxTentativas < 1 || plano.maxTentativas > 10) {
    return 'Tentativas fora do limite permitido.';
  }
  return null;
}

/// Cria um plano novo, com estado inicial pendente e data de criação.
PlanoPersistente criarPlano({
  required String id,
  required String titulo,
  String descricao = '',
  List<PassoPlano> passos = const <PassoPlano>[],
  DateTime? agora,
  DateTime? agendadoPara,
  List<int> recorrenciaDias = const <int>[],
  bool notificar = true,
}) {
  final quando = agora ?? DateTime.now();
  return PlanoPersistente(
    id: id,
    titulo: titulo,
    descricao: descricao,
    passos: passos,
    estado: EstadoPlano.pendente,
    criadoEm: quando,
    atualizadoEm: quando,
    agendadoPara: agendadoPara,
    recorrenciaDias: recorrenciaDias,
    notificar: notificar,
  );
}

/// Marca um passo com o novo estado e atualiza o plano.
PlanoPersistente marcarPasso(
  PlanoPersistente plano,
  String passoId,
  EstadoPlano estado, {
  String erro = '',
  DateTime? agora,
}) {
  final quando = agora ?? DateTime.now();
  final novosPassos = plano.passos.map((passo) {
    if (passo.id != passoId) return passo;
    return passo.copiarCom(
      estado: estado,
      tentativas: estado == EstadoPlano.bloqueado
          ? passo.tentativas + 1
          : passo.tentativas,
      ultimoErro: erro,
      concluidoEm: estado == EstadoPlano.concluido ? quando : null,
      limparConclusao: estado != EstadoPlano.concluido,
    );
  }).toList();
  var novoEstado = plano.estado;
  if (novosPassos.isNotEmpty && novosPassos.every((p) => p.estado == EstadoPlano.concluido)) {
    novoEstado = EstadoPlano.concluido;
  } else if (novosPassos.any((p) => p.estado == EstadoPlano.bloqueado)) {
    novoEstado = EstadoPlano.bloqueado;
  } else if (novosPassos.any((p) => p.estado == EstadoPlano.aguardandoResposta)) {
    novoEstado = EstadoPlano.aguardandoResposta;
  } else if (novosPassos.any((p) => p.estado == EstadoPlano.emAndamento)) {
    novoEstado = EstadoPlano.emAndamento;
  } else if (novosPassos.any((p) => p.estado == EstadoPlano.pendente)) {
    novoEstado = EstadoPlano.pendente;
  }
  return plano.copiarCom(
    passos: novosPassos,
    estado: novoEstado,
    atualizadoEm: quando,
  );
}

/// Coloca o plano em andamento, começando pelo primeiro passo pendente.
PlanoPersistente iniciarPlano(PlanoPersistente plano, {DateTime? agora}) {
  final quando = agora ?? DateTime.now();
  if (plano.parado) return plano;
  final passos = plano.passos.map((p) {
    if (p.estado == EstadoPlano.pendente && p == plano.proximoPasso) {
      return p.copiarCom(estado: EstadoPlano.emAndamento);
    }
    return p;
  }).toList();
  return plano.copiarCom(
    passos: passos,
    estado: passos.any((p) => p.estado == EstadoPlano.emAndamento)
        ? EstadoPlano.emAndamento
        : plano.estado,
    atualizadoEm: quando,
  );
}

/// Tenta de novo um plano bloqueado ou com passo bloqueado, respeitando o limite.
PlanoPersistente tentarNovamente(PlanoPersistente plano, {DateTime? agora}) {
  final quando = agora ?? DateTime.now();
  if (plano.parado) return plano;
  if (plano.tentativas >= plano.maxTentativas) {
    return plano.copiarCom(
      estado: EstadoPlano.bloqueado,
      atualizadoEm: quando,
    );
  }
  final passos = plano.passos.map((p) {
    if (p.estado == EstadoPlano.bloqueado) {
      return p.copiarCom(estado: EstadoPlano.pendente, ultimoErro: '');
    }
    return p;
  }).toList();
  return plano.copiarCom(
    passos: passos,
    estado: EstadoPlano.pendente,
    tentativas: plano.tentativas + 1,
    atualizadoEm: quando,
  );
}

/// Para tudo: marca o plano como parado e bloqueado, sem apagar o histórico.
PlanoPersistente pararTudo(PlanoPersistente plano, {DateTime? agora}) {
  final quando = agora ?? DateTime.now();
  return plano.copiarCom(
    parado: true,
    estado: EstadoPlano.bloqueado,
    atualizadoEm: quando,
  );
}

/// Retoma um plano parado, mantendo o histórico e o ponto onde parou.
PlanoPersistente retomarPlano(PlanoPersistente plano, {DateTime? agora}) {
  final quando = agora ?? DateTime.now();
  var estado = plano.estado;
  if (estado == EstadoPlano.bloqueado && !plano.parado) {
    estado = plano.proximoPasso == null
        ? EstadoPlano.concluido
        : EstadoPlano.pendente;
  }
  return plano.copiarCom(
    parado: false,
    estado: estado,
    atualizadoEm: quando,
  );
}

/// Verdadeiro quando o plano está agendado e a hora chegou (com janela curta).
bool planoVencido(PlanoPersistente plano, DateTime agora) {
  if (plano.parado) return false;
  if (plano.estado.terminado) return false;
  final alvo = plano.agendadoPara;
  if (alvo == null) return false;
  final fim = alvo.add(const Duration(minutes: janelaAgendamentoMinutos));
  if (agora.isBefore(alvo) || agora.isAfter(fim)) return false;
  return true;
}

List<PlanoPersistente> planosVencidos(
  List<PlanoPersistente> planos, {
  required DateTime agora,
}) =>
    planos.where((p) => planoVencido(p, agora)).toList();

List<PlanoPersistente> ordenarPlanos(List<PlanoPersistente> planos) {
  final copia = planos.toList();
  copia.sort((a, b) {
    if (a.parado != b.parado) return a.parado ? 1 : -1;
    if (a.estado.terminado != b.estado.terminado) {
      return a.estado.terminado ? 1 : -1;
    }
    final pa = a.agendadoPara;
    final pb = b.agendadoPara;
    if (pa != null && pb != null) return pa.compareTo(pb);
    if (pa != null) return -1;
    if (pb != null) return 1;
    return b.atualizadoEm.compareTo(a.atualizadoEm);
  });
  return copia;
}

/// Próxima vez que o plano deve rodar, a partir de [apos], ou null se nunca.
DateTime? proximaOcorrenciaPlano(PlanoPersistente plano, DateTime apos) {
  final base = plano.agendadoPara;
  if (base == null) return null;
  if (plano.recorrenciaDias.isEmpty) {
    var candidato = DateTime(apos.year, apos.month, apos.day, base.hour, base.minute);
    if (!candidato.isAfter(apos)) {
      candidato = candidato.add(const Duration(days: 1));
    }
    return candidato;
  }
  for (var i = 0; i < 800; i++) {
    final dia = DateTime(apos.year, apos.month, apos.day).add(Duration(days: i));
    if (!plano.recorrenciaDias.contains(dia.weekday)) continue;
    final alvo = DateTime(dia.year, dia.month, dia.day, base.hour, base.minute);
    if (alvo.isAfter(apos)) return alvo;
  }
  return null;
}

/// Interpreta um prazo de acompanhamento (“em três dias”, “em 2 dias”).
DateTime? prazoDeAcompanhamento(String texto, DateTime agora) {
  final limpo = texto.toLowerCase();
  final dias = RegExp(r'\bem\s+(\d{1,2})\s+dias?\b').firstMatch(limpo);
  if (dias != null) {
    final n = int.tryParse(dias.group(1)!) ?? 1;
    return agora.add(Duration(days: n.clamp(1, 365)));
  }
  if (RegExp(r'\bem\s+uma\s+semana\b').hasMatch(limpo)) {
    return agora.add(const Duration(days: 7));
  }
  if (RegExp(r'\bamanha\b').hasMatch(limpo)) {
    return agora.add(const Duration(days: 1));
  }
  return null;
}

List<PlanoPersistente> planosDeJson(String? bruto) {
  if (bruto == null || bruto.trim().isEmpty) return const <PlanoPersistente>[];
  try {
    final dados = jsonDecode(bruto);
    if (dados is! List) return const <PlanoPersistente>[];
    return dados.map(PlanoPersistente.deJson).whereType<PlanoPersistente>().toList();
  } catch (_) {
    return const <PlanoPersistente>[];
  }
}

String jsonDePlanos(List<PlanoPersistente> planos) =>
    jsonEncode(planos.map((p) => p.paraJson()).toList());

/// Quantos planos podem ser notificados agora (resultado, bloqueio ou decisão).
int planosAguardandoNotificacao(List<PlanoPersistente> planos) =>
    planos.where((p) => p.deveNotificar).length;

/// Verdadeiro quando todos os planos ativos pararam (botão de parar tudo).
bool tudoParado(List<PlanoPersistente> planos) =>
    planos.isNotEmpty && planos.every((p) => p.parado || p.estado.terminado);

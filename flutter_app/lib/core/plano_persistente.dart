/// Planos persistentes e retomada (bloco 7C da Fase 7).
///
/// Tarefa longa sobrevive a fechar e reabrir o app: cada passo guarda estado e
/// recibo, o plano inteiro tem estado próprio e a retomada diz exatamente de
/// qual passo continuar. Permissão pendente deixa o plano parado em
/// `esperandoPermissao` até o “sim”.
///
/// Dart puro: sem Flutter, sem disco e sem rede. O armazenamento fica em
/// `services/planos_store.dart` (chave `jarvis.planos.v1`, até 10 planos) e a
/// retomada na abertura em `services/planos_ao_abrir.dart`.
///
/// Regras:
/// 1. passo concluído é passo com `ReciboFerramenta.ok` — recibo de falha não
///    vira conclusão;
/// 2. recibo pendente de confirmação para o passo em `aguardandoPermissao` e o
///    plano em `esperandoPermissao`; nada executa sem o “sim”;
/// 3. plano vencido (mais de 7 dias) não retoma: vira falha com motivo;
/// 4. notificação só em resultado, bloqueio ou pedido de decisão — plano em
///    curso não avisa.
library;

import 'dart:convert';

import 'ferramentas.dart';

/// Chave do preferências do aparelho onde os planos ficam guardados.
const chavePlanos = 'jarvis.planos.v1';

/// Versão do formato de um plano.
const versaoPlano = 1;

/// Quantos planos o aparelho guarda; o mais antigo sai primeiro.
const limitePlanos = 10;

/// Depois deste tempo sem fim, o plano não retoma.
const validadePlano = Duration(days: 7);

/// Estado do plano inteiro.
enum EstadoTarefa {
  pendente('pendente', 'Pendente'),
  emCurso('em_curso', 'Em curso'),
  esperandoPermissao('esperando_permissao', 'Esperando permissão'),
  concluida('concluida', 'Concluída'),
  falhou('falhou', 'Falhou'),
  cancelada('cancelada', 'Cancelada');

  const EstadoTarefa(this.chave, this.rotulo);

  final String chave;
  final String rotulo;

  /// Ainda pode andar quando o app reabre?
  bool get retomavel =>
      this == EstadoTarefa.emCurso || this == EstadoTarefa.esperandoPermissao;

  /// Já terminou (não retoma nem notifica de novo).
  bool get encerrado =>
      this == EstadoTarefa.concluida ||
      this == EstadoTarefa.cancelada ||
      this == EstadoTarefa.falhou;

  static EstadoTarefa porChave(String? chave) {
    final alvo = (chave ?? '').trim().toLowerCase();
    for (final estado in values) {
      if (estado.chave == alvo || estado.name == alvo) return estado;
    }
    return EstadoTarefa.pendente;
  }
}

/// Estado de um passo do plano.
enum EstadoPasso {
  pendente,
  concluido,
  falhou,
  aguardandoPermissao;

  bool get pendenteOuEspera =>
      this == EstadoPasso.pendente ||
      this == EstadoPasso.aguardandoPermissao;

  static EstadoPasso porNome(String? nome) {
    final alvo = (nome ?? '').trim().toLowerCase();
    for (final estado in values) {
      if (estado.name == alvo) return estado;
    }
    return EstadoPasso.pendente;
  }
}

/// Um passo do plano guardado: ferramenta, parâmetros, estado e recibo.
class PassoPersistente {
  const PassoPersistente({
    required this.ordem,
    required this.ferramenta,
    this.parametros = const {},
    this.descricao = '',
    this.estado = EstadoPasso.pendente,
    this.recibo,
    this.pergunta = '',
  });

  /// Posição no plano, começando em 1 (é o número mostrado e retomado).
  final int ordem;
  final String ferramenta;
  final Map<String, Object?> parametros;
  final String descricao;
  final EstadoPasso estado;
  final ReciboFerramenta? recibo;

  /// Pergunta de confirmação quando o passo espera permissão.
  final String pergunta;

  bool get concluido => estado == EstadoPasso.concluido;

  ChamadaFerramenta get chamada => ChamadaFerramenta(
        ferramenta: ferramenta,
        parametros: parametros,
      );

  PassoPersistente copiar({
    EstadoPasso? estado,
    ReciboFerramenta? recibo,
    bool limparRecibo = false,
    String? pergunta,
  }) =>
      PassoPersistente(
        ordem: ordem,
        ferramenta: ferramenta,
        parametros: parametros,
        descricao: descricao,
        estado: estado ?? this.estado,
        recibo: limparRecibo ? null : (recibo ?? this.recibo),
        pergunta: pergunta ?? this.pergunta,
      );

  Map<String, Object?> paraJson() => {
        'ordem': ordem,
        'ferramenta': ferramenta,
        'parametros': parametros,
        'descricao': descricao,
        'estado': estado.name,
        if (recibo != null) 'recibo': recibo!.paraMapa(),
        if (pergunta.isNotEmpty) 'pergunta': pergunta,
      };

  /// Lê um passo do JSON; `null` quando o passo está corrompido.
  static PassoPersistente? deJson(Object? bruto) {
    if (bruto is! Map) return null;
    final ordemBruta = bruto['ordem'];
    final ordem = ordemBruta is int
        ? ordemBruta
        : int.tryParse((ordemBruta ?? '').toString()) ?? 0;
    final ferramenta = (bruto['ferramenta'] ?? '').toString().trim();
    if (ordem < 1 || ferramenta.isEmpty) return null;
    final brutos = bruto['parametros'];
    if (brutos != null && brutos is! Map) return null;
    final parametros = <String, Object?>{};
    if (brutos is Map) {
      for (final e in brutos.entries) {
        parametros[e.key.toString()] = e.value;
      }
    }
    return PassoPersistente(
      ordem: ordem,
      ferramenta: ferramenta,
      parametros: parametros,
      descricao: (bruto['descricao'] ?? '').toString(),
      estado: EstadoPasso.porNome(bruto['estado']?.toString()),
      recibo: ReciboFerramenta.deMapa(bruto['recibo']),
      pergunta: (bruto['pergunta'] ?? '').toString(),
    );
  }
}

/// O que fazer com o plano ao abrir o app.
enum AcaoDaRetomada {
  /// Segue do [RetomadaDoPlano.passo], que está pendente.
  executar,

  /// Permissão pendente: fica parado e pede decisão; não executa.
  esperarPermissao,

  /// Passou da validade: não retoma, vira falha com motivo.
  vencido,

  /// Já terminou ou não tem passo pendente.
  encerrado,
}

/// Decisão da retomada de um plano.
class RetomadaDoPlano {
  const RetomadaDoPlano({
    required this.acao,
    required this.plano,
    this.passo,
  });

  final AcaoDaRetomada acao;
  final PlanoPersistente plano;
  final PassoPersistente? passo;

  bool get retoma => acao == AcaoDaRetomada.executar;
}

/// Plano persistente: pedido, passos, estado e resultado.
class PlanoPersistente {
  PlanoPersistente({
    required this.id,
    required this.pedido,
    required List<PassoPersistente> passos,
    this.estado = EstadoTarefa.pendente,
    required this.quandoMs,
    this.resultado = '',
    this.versao = versaoPlano,
  }) : passos = List.unmodifiable(passos);

  final String id;
  final String pedido;
  final List<PassoPersistente> passos;
  final EstadoTarefa estado;

  /// Criado ou atualizado por último (ms desde 1970).
  final int quandoMs;

  /// Frase curta do resultado, do bloqueio ou da pergunta pendente.
  final String resultado;

  final int versao;

  DateTime get quando => DateTime.fromMillisecondsSinceEpoch(quandoMs);

  int get totalPassos => passos.length;

  int get passosConcluidos =>
      passos.where((p) => p.estado == EstadoPasso.concluido).length;

  /// Primeiro passo ainda pendente (ou esperando permissão), na ordem.
  PassoPersistente? get proximoPassoPendente {
    for (final p in passos) {
      if (p.estado.pendenteOuEspera) return p;
    }
    return null;
  }

  /// Índice do próximo passo pendente; -1 quando não há.
  int get indicePendente {
    for (var i = 0; i < passos.length; i++) {
      if (passos[i].estado.pendenteOuEspera) return i;
    }
    return -1;
  }

  bool get todosConcluidos =>
      passos.isNotEmpty &&
      passos.every((p) => p.estado == EstadoPasso.concluido);

  /// Recibos preservados, na ordem dos passos (inclusive os de falha).
  List<ReciboFerramenta> get recibos => [
        for (final p in passos)
          if (p.recibo != null) p.recibo!,
      ];

  /// Plano passou da validade?
  bool planoVencido({
    required DateTime agora,
    Duration validade = validadePlano,
  }) =>
      agora.millisecondsSinceEpoch - quandoMs > validade.inMilliseconds;

  /// O que fazer com este plano ao abrir o app.
  RetomadaDoPlano retomarDe(
    DateTime agora, {
    Duration validade = validadePlano,
  }) {
    final ms = agora.millisecondsSinceEpoch;
    if (planoVencido(agora: agora, validade: validade)) {
      return RetomadaDoPlano(
        acao: AcaoDaRetomada.vencido,
        plano: copiar(
          estado: EstadoTarefa.falhou,
          resultado: 'plano vencido após ${validade.inDays} dias sem fim',
          quandoMs: ms,
        ),
      );
    }
    if (estado.encerrado) {
      return RetomadaDoPlano(acao: AcaoDaRetomada.encerrado, plano: this);
    }
    final passo = proximoPassoPendente;
    if (passo == null) {
      return RetomadaDoPlano(
        acao: AcaoDaRetomada.encerrado,
        plano: todosConcluidos
            ? copiar(
                estado: EstadoTarefa.concluida,
                resultado: resultado.isEmpty ? 'plano concluído' : resultado,
                quandoMs: ms,
              )
            : this,
      );
    }
    if (estado == EstadoTarefa.esperandoPermissao ||
        passo.estado == EstadoPasso.aguardandoPermissao) {
      return RetomadaDoPlano(
        acao: AcaoDaRetomada.esperarPermissao,
        plano: copiar(
          estado: EstadoTarefa.esperandoPermissao,
          resultado: resultado.isEmpty
              ? (passo.pergunta.isEmpty
                  ? 'passo ${passo.ordem} espera confirmação'
                  : passo.pergunta)
              : resultado,
          quandoMs: ms,
        ),
        passo: passo,
      );
    }
    return RetomadaDoPlano(
      acao: AcaoDaRetomada.executar,
      plano: copiar(estado: EstadoTarefa.emCurso, quandoMs: ms),
      passo: passo,
    );
  }

  PlanoPersistente copiar({
    EstadoTarefa? estado,
    String? resultado,
    int? quandoMs,
    List<PassoPersistente>? passos,
  }) =>
      PlanoPersistente(
        id: id,
        pedido: pedido,
        passos: passos ?? this.passos,
        estado: estado ?? this.estado,
        quandoMs: quandoMs ?? this.quandoMs,
        resultado: resultado ?? this.resultado,
        versao: versao,
      );

  /// Registra o recibo do passo [ordem] e recalcula o estado do plano.
  ///
  /// Recibo pendente de confirmação deixa o passo em `aguardandoPermissao` e o
  /// plano em `esperandoPermissao`. Falha vira `falhou`. Todos os passos com
  /// recibo ok viram `concluida`.
  PlanoPersistente comPassoConcluido(
    int ordem,
    ReciboFerramenta recibo, {
    DateTime? agora,
  }) {
    var achou = false;
    final novos = <PassoPersistente>[];
    for (final p in passos) {
      if (p.ordem != ordem) {
        novos.add(p);
        continue;
      }
      achou = true;
      if (recibo.pendenteDeConfirmacao) {
        novos.add(p.copiar(
          estado: EstadoPasso.aguardandoPermissao,
          recibo: recibo,
          pergunta: recibo.motivo,
        ));
      } else if (recibo.ok) {
        novos.add(p.copiar(
          estado: EstadoPasso.concluido,
          recibo: recibo,
          pergunta: '',
        ));
      } else {
        novos.add(p.copiar(
          estado: EstadoPasso.falhou,
          recibo: recibo,
          pergunta: '',
        ));
      }
    }
    if (!achou) return this;
    final ms = (agora ?? DateTime.now()).millisecondsSinceEpoch;
    final esperando = novos.any(
        (p) => p.estado == EstadoPasso.aguardandoPermissao);
    if (esperando) {
      final passo =
          novos.firstWhere((p) => p.estado == EstadoPasso.aguardandoPermissao);
      final pergunta = passo.pergunta.isEmpty
          ? 'passo ${passo.ordem} espera confirmação'
          : passo.pergunta;
      return copiar(
        passos: novos,
        estado: EstadoTarefa.esperandoPermissao,
        resultado: pergunta,
        quandoMs: ms,
      );
    }
    final falhou = novos.where((p) => p.estado == EstadoPasso.falhou);
    if (falhou.isNotEmpty) {
      return copiar(
        passos: novos,
        estado: EstadoTarefa.falhou,
        resultado: falhou.first.recibo?.motivo ?? 'um passo falhou',
        quandoMs: ms,
      );
    }
    final todos =
        novos.isNotEmpty && novos.every((p) => p.estado == EstadoPasso.concluido);
    if (todos) {
      final motivos = [
        for (final p in novos)
          if (p.recibo?.ok == true && p.recibo!.motivo.isNotEmpty)
            p.recibo!.motivo,
      ];
      return copiar(
        passos: novos,
        estado: EstadoTarefa.concluida,
        resultado: motivos.isEmpty
            ? 'plano concluído'
            : 'plano concluído: ${motivos.join(' · ')}',
        quandoMs: ms,
      );
    }
    final proximo = novos.firstWhere(
      (p) => p.estado.pendenteOuEspera,
      orElse: () => novos.last,
    );
    return copiar(
      passos: novos,
      estado: EstadoTarefa.emCurso,
      resultado: 'passo ${proximo.ordem} de ${novos.length} pendente',
      quandoMs: ms,
    );
  }

  /// Muda o estado sem tocar nos passos (parar, cancelar).
  PlanoPersistente comEstado(
    EstadoTarefa estado, {
    String? resultado,
    DateTime? agora,
  }) =>
      copiar(
        estado: estado,
        resultado: resultado,
        quandoMs: (agora ?? DateTime.now()).millisecondsSinceEpoch,
      );

  String get resumo =>
      '$passosConcluidos de $totalPassos passos · ${estado.rotulo}'
      '${resultado.isEmpty ? '' : ' · $resultado'}';

  Map<String, Object?> paraJson() => {
        'versao': versao,
        'id': id,
        'pedido': pedido,
        'estado': estado.chave,
        'quandoMs': quandoMs,
        'resultado': resultado,
        'passos': [for (final p in passos) p.paraJson()],
      };

  /// Lê um plano do JSON; `null` quando está corrompido.
  static PlanoPersistente? deJson(Object? bruto) {
    if (bruto is! Map) return null;
    final id = (bruto['id'] ?? '').toString().trim();
    final pedido = (bruto['pedido'] ?? '').toString().trim();
    if (id.isEmpty || pedido.isEmpty) return null;
    final versao = bruto['versao'] is int
        ? bruto['versao'] as int
        : int.tryParse((bruto['versao'] ?? '').toString()) ?? versaoPlano;
    if (versao > versaoPlano) return null;
    final brutos = bruto['passos'];
    if (brutos is! List || brutos.isEmpty) return null;
    final passos = <PassoPersistente>[];
    for (final item in brutos) {
      final passo = PassoPersistente.deJson(item);
      if (passo == null) return null;
      passos.add(passo);
    }
    passos.sort((a, b) => a.ordem.compareTo(b.ordem));
    final quando = bruto['quandoMs'];
    final quandoMs =
        quando is int ? quando : int.tryParse((quando ?? '').toString()) ?? 0;
    if (quandoMs <= 0) return null;
    return PlanoPersistente(
      id: id,
      pedido: pedido,
      passos: passos,
      estado: EstadoTarefa.porChave(bruto['estado']?.toString()),
      quandoMs: quandoMs,
      resultado: (bruto['resultado'] ?? '').toString(),
      versao: versao,
    );
  }
}

/// Monta um plano novo com passos numerados a partir de 1.
PlanoPersistente criarPlano({
  required String pedido,
  required List<({String ferramenta, Map<String, Object?> parametros, String descricao})>
      passos,
  DateTime? agora,
  String? id,
}) {
  final ms = (agora ?? DateTime.now()).millisecondsSinceEpoch;
  final numerados = <PassoPersistente>[];
  for (var i = 0; i < passos.length; i++) {
    numerados.add(PassoPersistente(
      ordem: i + 1,
      ferramenta: passos[i].ferramenta,
      parametros: passos[i].parametros,
      descricao: passos[i].descricao,
    ));
  }
  return PlanoPersistente(
    id: id ?? 'plano-$ms-${pedido.length}',
    pedido: pedido.trim(),
    passos: numerados,
    quandoMs: ms,
  );
}

/// Lista de planos a partir do texto guardado. Corrompido vira lista vazia,
/// nunca derruba a abertura do app; plano inválido é pulado e o limite vale.
List<PlanoPersistente> planosDeJson(String? bruto) {
  if (bruto == null || bruto.trim().isEmpty) return const [];
  Object? decodificado;
  try {
    decodificado = jsonDecode(bruto);
  } catch (_) {
    return const [];
  }
  List<Object?> itens;
  if (decodificado is Map) {
    final versao = decodificado['versao'];
    final numero = versao is int
        ? versao
        : int.tryParse((versao ?? '').toString()) ?? versaoPlano;
    if (numero > versaoPlano) return const [];
    final lista = decodificado['planos'];
    if (lista is! List) return const [];
    itens = lista;
  } else if (decodificado is List) {
    itens = decodificado;
  } else {
    return const [];
  }
  final planos = <PlanoPersistente>[];
  for (final item in itens) {
    final plano = PlanoPersistente.deJson(item);
    if (plano != null) planos.add(plano);
    if (planos.length >= limitePlanos) break;
  }
  return planos;
}

/// Guarda os planos em JSON versionado, respeitando o limite.
String planosParaJson(List<PlanoPersistente> planos) {
  final recorte = planos.length > limitePlanos
      ? planos.sublist(0, limitePlanos)
      : planos;
  return jsonEncode({
    'versao': versaoPlano,
    'planos': [for (final p in recorte) p.paraJson()],
  });
}

/// Põe o plano na frente da lista (mais recente primeiro), sem repetir id,
/// respeitando o limite: o mais antigo sai primeiro.
List<PlanoPersistente> adicionarPlano(
  List<PlanoPersistente> atuais,
  PlanoPersistente novo, {
  int limite = limitePlanos,
}) {
  final lista = <PlanoPersistente>[
    novo,
    for (final p in atuais)
      if (p.id != novo.id) p,
  ];
  if (lista.length > limite) lista.removeRange(limite, lista.length);
  return lista;
}

/// Tipo de aviso que o plano merece ao abrir o app.
enum TipoAviso {
  resultado,
  bloqueio,
  decisao,
  nenhum,
}

/// Notificação só em resultado, bloqueio ou pedido de decisão.
TipoAviso avisoDoPlano(PlanoPersistente plano) {
  switch (plano.estado) {
    case EstadoTarefa.esperandoPermissao:
      return TipoAviso.decisao;
    case EstadoTarefa.concluida:
      return TipoAviso.resultado;
    case EstadoTarefa.falhou:
      return TipoAviso.bloqueio;
    case EstadoTarefa.pendente:
    case EstadoTarefa.emCurso:
    case EstadoTarefa.cancelada:
      return TipoAviso.nenhum;
  }
}

bool deveNotificar(PlanoPersistente plano) =>
    avisoDoPlano(plano) != TipoAviso.nenhum;

String tituloDoAviso(PlanoPersistente plano) => switch (avisoDoPlano(plano)) {
      TipoAviso.resultado => 'Plano concluído',
      TipoAviso.bloqueio => 'Plano bloqueado',
      TipoAviso.decisao => 'Decisão pendente',
      TipoAviso.nenhum => '',
    };

String textoDoAviso(PlanoPersistente plano) {
  if (avisoDoPlano(plano) == TipoAviso.nenhum) return '';
  final base = plano.resultado.trim().isEmpty ? plano.resumo : plano.resultado;
  return '${plano.pedido}: $base';
}

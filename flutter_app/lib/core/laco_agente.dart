/// Laço de agente do JARVIS (bloco 7B da Fase 7).
///
/// O roteiro pede o ciclo planejar → agir → observar → corrigir com limite de
/// passos, detecção de repetição, parada de emergência e resposta honesta
/// quando bloqueado. Este arquivo é Dart puro: define o estado, as transições,
/// o teto de ações, a checagem de repetição e o texto honesto. Quem executa de
/// verdade é `services/agente_service.dart`, e quem age é o executor único do
/// bloco 7A (`ReciboFerramenta`).
///
/// Regras que valem para todo o laço:
/// 1. nenhuma etapa "concluir" sem recibo `ok` de todas as ações executadas;
/// 2. o laço para sozinho ao bater no teto de ações, no prazo, na repetição
///    idêntica ou na parada de emergência;
/// 3. uma falha ganha **uma** correção; outra falha bloqueia o laço;
/// 4. a resposta de bloqueio diz o motivo e o que já rodou — nunca diz que
///    deu certo.
library;

import 'dart:convert';

import 'ferramentas.dart';
import 'roteador.dart';

/// Etapas do ciclo do agente.
enum PassoAgente {
  planejar,
  agir,
  observar,
  corrigir,
  concluir,
  bloquear,
}

/// Tetos do laço.
class LimiteDoLaco {
  const LimiteDoLaco({
    this.maxPassos = 8,
    this.maxRepeticoes = 2,
    this.prazoSegundos = 120,
  });

  /// Máximo de ações executadas (cada `agir` conta um passo).
  final int maxPassos;

  /// Quantas vezes a mesma chamada (ferramenta + parâmetros) pode rodar.
  /// A tentativa seguinte é repetição e bloqueia o laço.
  final int maxRepeticoes;

  /// Prazo total do laço, em segundos.
  final int prazoSegundos;

  /// Teto de registros internos (planejar/agir/observar/corrigir), para o
  /// laço não girar sem executar nada.
  int get maxRegistros => maxPassos * 4 + 4;
}

/// Registro de uma etapa do laço.
class PassoDoAgente {
  const PassoDoAgente({
    required this.passo,
    required this.descricao,
    this.ferramenta = '',
    this.assinatura = '',
    this.ok = false,
    this.observacao = '',
    required this.quandoMs,
    this.chamada,
    this.recibo,
  });

  final PassoAgente passo;

  /// O que esta etapa fez, em frase curta.
  final String descricao;

  /// Ferramenta escolhida no planejamento (ou executada na ação).
  final String ferramenta;

  /// Ferramenta + parâmetros ordenados, para detectar repetição idêntica.
  final String assinatura;

  final bool ok;

  /// Observação curta: motivo, saída ou recibo resumido.
  final String observacao;

  final int quandoMs;
  final ChamadaFerramenta? chamada;
  final ReciboFerramenta? recibo;

  Map<String, Object?> paraMapa() => {
        'passo': passo.name,
        'descricao': descricao,
        'ferramenta': ferramenta,
        'assinatura': assinatura,
        'ok': ok,
        'observacao': observacao,
        'quandoMs': quandoMs,
        if (recibo != null) 'recibo': recibo!.paraMapa(),
      };
}

/// Estado do laço em andamento.
class EstadoAgente {
  EstadoAgente({
    required this.pedido,
    LimiteDoLaco? limite,
    int? iniciadoMs,
  })  : limite = limite ?? const LimiteDoLaco(),
        iniciadoMs = iniciadoMs ?? DateTime.now().millisecondsSinceEpoch;

  final String pedido;
  final LimiteDoLaco limite;
  final int iniciadoMs;

  final List<PassoDoAgente> passos = <PassoDoAgente>[];

  /// Verdadeiro quando a parada de emergência foi pedida durante este laço.
  bool paradoPorEmergencia = false;

  void registrar(PassoDoAgente passo) => passos.add(passo);

  /// Parada de emergência: a deste laço ou a global (`parar tudo`).
  bool get parado => paradoPorEmergencia || ParadaDeEmergencia.parada;

  int get totalPassos => passos.length;

  /// Ações executadas (cada `agir`).
  int get acoes =>
      passos.where((p) => p.passo == PassoAgente.agir).length;

  /// Correções já tentadas.
  int get correcoes =>
      passos.where((p) => p.passo == PassoAgente.corrigir).length;

  PassoDoAgente? get ultimo => passos.isEmpty ? null : passos.last;

  /// Último recibo emitido por uma ação, se houver.
  ReciboFerramenta? get ultimoRecibo {
    for (final p in passos.reversed) {
      if (p.passo == PassoAgente.agir && p.recibo != null) return p.recibo;
    }
    return null;
  }

  /// Recibos das ações, na ordem.
  List<ReciboFerramenta> get recibos => [
        for (final p in passos)
          if (p.passo == PassoAgente.agir && p.recibo != null) p.recibo!,
      ];

  bool get concluido => ultimo?.passo == PassoAgente.concluir;

  bool get bloqueado => ultimo?.passo == PassoAgente.bloquear;

  bool excedeuPrazo({int? agoraMs}) {
    final agora = agoraMs ?? DateTime.now().millisecondsSinceEpoch;
    return agora - iniciadoMs > limite.prazoSegundos * 1000;
  }

  bool excedeuPassos() => acoes >= limite.maxPassos;

  bool excedeuRegistros() => totalPassos >= limite.maxRegistros;
}

/// Parada de emergência global do laço: “para tudo” a aciona.
class ParadaDeEmergencia {
  static bool _parada = false;

  static bool get parada => _parada;

  static void parar() => _parada = true;

  static void limpar() => _parada = false;
}

/// Aciona a parada de emergência (atalho de [ParadaDeEmergencia.parar]).
void pararPorEmergencia() => ParadaDeEmergencia.parar();

/// A parada de emergência foi pedida?
bool emergenciaPedida() => ParadaDeEmergencia.parada;

/// Assinatura determinística da chamada: ferramenta + parâmetros ordenados.
String assinaturaDe(ChamadaFerramenta chamada) {
  final chaves = chamada.parametros.keys.toList()..sort();
  final pares = chaves
      .map((k) => '$k=${chamada.parametros[k]}')
      .join('&');
  return '${chamada.ferramenta}?$pares';
}

/// Quantas vezes esta assinatura já foi executada em `historico`.
int repeticoesDe(List<PassoDoAgente> historico, String assinatura) {
  if (assinatura.isEmpty) return 0;
  return historico
      .where((p) =>
          p.passo == PassoAgente.agir && p.assinatura == assinatura)
      .length;
}

/// Repetição idêntica: a mesma chamada passou do teto.
///
/// Com [proximaAssinatura], simula a próxima ação antes de executar: se ela
/// faria passar de [maxRepeticoes], devolve `true` e o executor nem roda.
bool detectarRepeticao(
  List<PassoDoAgente> historico, {
  int maxRepeticoes = 2,
  String? proximaAssinatura,
}) {
  if (proximaAssinatura != null && proximaAssinatura.isNotEmpty) {
    return repeticoesDe(historico, proximaAssinatura) + 1 > maxRepeticoes;
  }
  final contagem = <String, int>{};
  for (final p in historico) {
    if (p.passo != PassoAgente.agir || p.assinatura.isEmpty) continue;
    final total = (contagem[p.assinatura] ?? 0) + 1;
    contagem[p.assinatura] = total;
    if (total > maxRepeticoes) return true;
  }
  return false;
}

/// Decide a próxima etapa do laço a partir do estado.
///
/// Ordem: bloqueio por emergência/teto → planejar (início) → agir → observar →
/// planejar (próximo passo) ou corrigir uma vez → bloquear na segunda falha.
PassoAgente proximoPasso(
  EstadoAgente estado, {
  String observacao = '',
  int? agoraMs,
}) {
  if (estado.paradoPorEmergencia || ParadaDeEmergencia.parada) {
    return PassoAgente.bloquear;
  }
  if (estado.excedeuPassos() ||
      estado.excedeuRegistros() ||
      estado.excedeuPrazo(agoraMs: agoraMs)) {
    return PassoAgente.bloquear;
  }
  if (detectarRepeticao(estado.passos,
      maxRepeticoes: estado.limite.maxRepeticoes)) {
    return PassoAgente.bloquear;
  }
  final ultimo = estado.ultimo;
  if (ultimo == null) return PassoAgente.planejar;
  switch (ultimo.passo) {
    case PassoAgente.planejar:
      // Planejamento sem ferramenta significa "não há mais ação a fazer".
      return ultimo.ferramenta.isEmpty
          ? PassoAgente.concluir
          : PassoAgente.agir;
    case PassoAgente.agir:
      return PassoAgente.observar;
    case PassoAgente.observar:
      if (ultimo.ok) return PassoAgente.planejar;
      // Uma falha ganha uma correção; depois disso, bloquear.
      if (estado.correcoes >= 1) return PassoAgente.bloquear;
      return PassoAgente.corrigir;
    case PassoAgente.corrigir:
      return PassoAgente.planejar;
    case PassoAgente.concluir:
    case PassoAgente.bloquear:
      return ultimo.passo;
  }
}

/// Motivo curto do bloqueio, na ordem em que as travas valem.
String motivoDoBloqueio(EstadoAgente estado) {
  if (estado.paradoPorEmergencia || ParadaDeEmergencia.parada) {
    return 'parada de emergência';
  }
  if (estado.excedeuPassos()) {
    return 'limite de ${estado.limite.maxPassos} passos atingido';
  }
  if (estado.excedeuRegistros()) return 'limite interno de registros atingido';
  if (estado.excedeuPrazo()) {
    return 'prazo de ${estado.limite.prazoSegundos} s esgotado';
  }
  if (detectarRepeticao(estado.passos,
      maxRepeticoes: estado.limite.maxRepeticoes)) {
    return 'repetição da mesma chamada detectada';
  }
  final ultimo = estado.ultimo;
  if (ultimo != null && ultimo.passo == PassoAgente.bloquear) {
    return ultimo.descricao;
  }
  if (ultimo != null &&
      ultimo.passo == PassoAgente.observar &&
      !ultimo.ok &&
      estado.correcoes >= 1) {
    return 'a correção não resolveu: ${ultimo.observacao}';
  }
  return 'o laço não pôde continuar';
}

/// Todas as ações executadas têm recibo `ok`?
bool todosOsRecibosOk(List<ReciboFerramenta> recibos) {
  if (recibos.isEmpty) return false;
  return recibos.every((r) => r.ok);
}

/// Só é verdadeiro com pelo menos uma ação e todos os recibos `ok`.
bool podeConcluir(EstadoAgente estado) {
  if (estado.acoes == 0) return false;
  if (estado.passos.any((p) => p.passo == PassoAgente.bloquear)) return false;
  return todosOsRecibosOk(estado.recibos);
}

/// Resposta de conclusão: só com recibo `ok` de todas as ações.
String respostaDeConclusao(EstadoAgente estado) {
  if (!podeConcluir(estado)) return respostaHonestaQuandoBloqueado(estado);
  final partes = <String>[];
  for (final p in estado.passos) {
    if (p.passo != PassoAgente.agir) continue;
    final recibo = p.recibo;
    if (recibo == null || !recibo.ok) continue;
    partes.add(recibo.motivo);
  }
  final total = partes.length;
  return 'Terminei o pedido com $total '
      '${total == 1 ? 'ação confirmada' : 'ações confirmadas'}: '
      '${partes.join(' · ')}';
}

/// Resposta honesta quando o laço para: motivo e o que já rodou.
///
/// Não usa a palavra de sucesso nem afirma que o pedido inteiro terminou.
String respostaHonestaQuandoBloqueado(EstadoAgente estado) {
  final motivo = motivoDoBloqueio(estado);
  final acoes = estado.passos
      .where((p) => p.passo == PassoAgente.agir)
      .toList();
  if (acoes.isEmpty) {
    return 'Não concluí o pedido: $motivo. Nenhuma ação rodou.';
  }
  final confirmadas =
      acoes.where((p) => p.recibo?.ok == true).length;
  final semConfirmacao = acoes.length - confirmadas;
  final base = 'Não concluí o pedido: $motivo.';
  if (semConfirmacao == 0) {
    return '$base $confirmadas de ${acoes.length} '
        '${acoes.length == 1 ? 'ação foi confirmada' : 'ações foram confirmadas'}, '
        'mas o laço parou antes do fim.';
  }
  return '$base $confirmadas de ${acoes.length} '
      '${acoes.length == 1 ? 'ação confirmada' : 'ações confirmadas'}; '
      '$semConfirmacao sem confirmação.';
}

/// Decisão lida da resposta do provedor ao planejar.
class DecisaoDoPlanejador {
  const DecisaoDoPlanejador({
    this.concluir = false,
    this.ferramenta = '',
    this.parametros = const {},
    this.motivo = '',
    this.invalida = false,
  });

  final bool concluir;
  final String ferramenta;
  final Map<String, Object?> parametros;

  /// Motivo curto de quem planejou (para o resumo final e a observação).
  final String motivo;

  /// A resposta não era um JSON válido de planejamento.
  final bool invalida;

  static const invalidaPadrao = DecisaoDoPlanejador(
    invalida: true,
    motivo: 'o planejador não devolveu uma ação válida',
  );
}

/// Lê o JSON do planejador. Aceita só objeto com `ferramenta` e `parametros`
/// (ação) ou `concluir: true` (fim). Qualquer outro texto é inválido — o laço
/// não adivinha passo.
DecisaoDoPlanejador interpretarPlanejamento(String bruto) {
  final texto = bruto.trim();
  if (texto.isEmpty) return DecisaoDoPlanejador.invalidaPadrao;
  final inicio = texto.indexOf('{');
  final fim = texto.lastIndexOf('}');
  if (inicio < 0 || fim <= inicio) return DecisaoDoPlanejador.invalidaPadrao;
  final trecho = texto.substring(inicio, fim + 1);
  final decodificado = _jsonDecodeSimples(trecho);
  if (decodificado == null) return DecisaoDoPlanejador.invalidaPadrao;
  if (decodificado is! Map) return DecisaoDoPlanejador.invalidaPadrao;
  final mapa = decodificado.map((k, v) => MapEntry(k.toString(), v));
  if (mapa['concluir'] == true) {
    return DecisaoDoPlanejador(
      concluir: true,
      motivo: (mapa['motivo'] ?? 'sem mais ações').toString(),
    );
  }
  final ferramenta = (mapa['ferramenta'] ?? '').toString().trim();
  if (ferramenta.isEmpty) return DecisaoDoPlanejador.invalidaPadrao;
  final brutos = mapa['parametros'];
  if (brutos != null && brutos is! Map) {
    return DecisaoDoPlanejador.invalidaPadrao;
  }
  final parametros = <String, Object?>{};
  if (brutos is Map) {
    for (final e in brutos.entries) {
      parametros[e.key.toString()] = e.value;
    }
  }
  return DecisaoDoPlanejador(
    ferramenta: ferramenta,
    parametros: parametros,
  );
}

/// Decodifica o JSON do planejador; devolve `null` quando o texto não é JSON.
Object? _jsonDecodeSimples(String texto) {
  try {
    return jsonDecode(texto);
  } catch (_) {
    return null;
  }
}

/// Mensagens para o provedor escolher o próximo passo, com a lista fechada de
/// ferramentas do registro. Sem chave, nada disso é chamado.
List<Map<String, String>> mensagensDoPlanejador(
  EstadoAgente estado, {
  List<FerramentaRegistro>? ferramentas,
}) {
  final catalogo = ferramentas ?? catalogoFerramentas();
  final linhas = catalogo.map((f) {
    final obrigatorios = f.parametros
        .where((p) => p.obrigatorio)
        .map((p) => p.nome)
        .toList();
    return '- ${f.id}: ${f.nome} '
        '(risco ${f.risco.rotulo}'
        '${obrigatorios.isEmpty ? '' : '; obrigatórios: ${obrigatorios.join(', ')}'})';
  }).join('\n');
  final historico = estado.passos
      .where((p) =>
          p.passo == PassoAgente.agir || p.passo == PassoAgente.observar)
      .map((p) => '${p.passo.name}: ${p.descricao} — ${p.observacao}')
      .join('\n');
  final sistema = 'Você é o planejador do J.A.R.V.I.S. Nova. Escolha UMA ação '
      'por vez, usando só ferramentas da lista. Responda apenas um objeto JSON: '
      '{"ferramenta":"id","parametros":{...}} para agir, ou '
      '{"concluir":true,"motivo":"..."} quando o pedido já estiver atendido. '
      'Não invente ferramenta nem resultado.\n\nFerramentas:\n$linhas';
  final usuario = 'Pedido: ${estado.pedido}\n\n'
      'Passos já registrados (${estado.acoes}/${estado.limite.maxPassos}):\n'
      '${historico.isEmpty ? 'nenhum' : historico}\n\n'
      'Qual é a próxima ação?';
  return [
    {'role': 'system', 'content': sistema},
    {'role': 'user', 'content': usuario},
  ];
}

/// O pedido parece objetivo de várias etapas? Só então o laço é ativado.
///
/// Quebra o texto em cláusulas (`vírgula`, ` e `, `depois`) e conta cláusulas
/// com verbo de ação. Uma ação só não ativa o laço; conversa também não.
bool objetivoMultiEtapa(String texto) {
  final limpo = texto.trim();
  if (limpo.length < 8) return false;
  final clausulas = limpo
      .split(RegExp(r'\s*,\s*|\s+e\s+|\s+depois\s+', caseSensitive: false))
      .map((c) => c.trim())
      .where((c) => c.isNotEmpty)
      .toList();
  if (clausulas.length < 2) return false;
  var acoes = 0;
  for (final clausula in clausulas) {
    if (decidirRota(clausula) != null) {
      acoes++;
    } else if (_verboDeAcao.hasMatch(_semAcento(clausula))) {
      acoes++;
    }
  }
  return acoes >= 2;
}

final _verboDeAcao = RegExp(
    r'\b(abre|abrir|abri|abra|desliga|desligar|desligue|mostra|mostrar|'
    r'mostre|pesquisa|pesquisar|pesquise|busca|buscar|busque|resume|resumir|'
    r'resuma|cria|criar|crie|manda|mandar|mande|envia|enviar|envie|lembra|'
    r'lembrar|lembre|toca|tocar|toque|liga|ligar|ligue|planeja|planejar|'
    r'planeje|organiza|organizar|organize|escreve|escrever|escreva|marca|'
    r'marcar|marque|anota|anotar|anote)\b');

/// Quem responde ao planejamento: recebe as mensagens e devolve o texto do
/// provedor (que deve conter um JSON de ação ou de conclusão).
typedef ResponderDoPlanejador = Future<String> Function(
    List<Map<String, String>> mensagens);

/// Quem executa a chamada escolhida e devolve o recibo.
typedef ExecutarChamada = Future<ReciboFerramenta> Function(
    ChamadaFerramenta chamada);

/// Resultado final do laço.
class ResultadoDoLaco {
  const ResultadoDoLaco({
    required this.estado,
    required this.concluido,
    required this.mensagem,
  });

  final EstadoAgente estado;
  final bool concluido;
  final String mensagem;

  List<ReciboFerramenta> get recibos => estado.recibos;

  int get acoes => estado.acoes;

  /// Recibo da última ação executada, se houver.
  ReciboFerramenta? get reciboFinal => estado.ultimoRecibo;
}

/// Roda o laço inteiro: planejar → agir → observar → corrigir, até concluir
/// ou bloquear. Não lança por falha do planejador nem da ferramenta: vira
/// etapa de bloqueio com motivo.
///
/// [relogio] existe para o teste controlar o prazo sem esperar de verdade.
Future<ResultadoDoLaco> executarLacoDeAgente({
  required String pedido,
  required ResponderDoPlanejador? responder,
  required ExecutarChamada executar,
  LimiteDoLaco limite = const LimiteDoLaco(),
  List<FerramentaRegistro>? ferramentas,
  int Function()? relogio,
}) async {
  final agora = relogio ?? () => DateTime.now().millisecondsSinceEpoch;
  final estado = EstadoAgente(
    pedido: pedido.trim(),
    limite: limite,
    iniciadoMs: agora(),
  );
  final catalogo = ferramentas ?? catalogoFerramentas();
  final registro = registroPadrao;
  var observacao = '';

  while (true) {
    final quando = agora();
    final proximo = proximoPasso(estado,
        observacao: observacao, agoraMs: quando);

    if (proximo == PassoAgente.bloquear) {
      estado.registrar(PassoDoAgente(
        passo: PassoAgente.bloquear,
        descricao: motivoDoBloqueio(estado),
        ok: false,
        observacao: observacao,
        quandoMs: quando,
      ));
      break;
    }

    if (proximo == PassoAgente.concluir) {
      if (podeConcluir(estado)) {
        estado.registrar(PassoDoAgente(
          passo: PassoAgente.concluir,
          descricao: 'pedido concluído',
          ok: true,
          observacao: observacao,
          quandoMs: quando,
        ));
      } else {
        estado.registrar(PassoDoAgente(
          passo: PassoAgente.bloquear,
          descricao: estado.acoes == 0
              ? 'nenhuma ação foi executada'
              : 'há ação sem confirmação',
          ok: false,
          observacao: observacao,
          quandoMs: quando,
        ));
      }
      break;
    }

    if (proximo == PassoAgente.planejar) {
      if (responder == null) {
        estado.registrar(PassoDoAgente(
          passo: PassoAgente.bloquear,
          descricao:
              'não consigo planejar: nenhum provedor de IA está configurado',
          ok: false,
          observacao: observacao,
          quandoMs: quando,
        ));
        break;
      }
      String bruto;
      try {
        bruto = await responder(mensagensDoPlanejador(estado,
            ferramentas: catalogo));
      } catch (erro) {
        estado.registrar(PassoDoAgente(
          passo: PassoAgente.bloquear,
          descricao: 'não consegui planejar o próximo passo '
              '(${erro.runtimeType})',
          ok: false,
          observacao: observacao,
          quandoMs: quando,
        ));
        break;
      }
      final decisao = interpretarPlanejamento(bruto);
      if (decisao.invalida) {
        estado.registrar(PassoDoAgente(
          passo: PassoAgente.bloquear,
          descricao: decisao.motivo.isEmpty
              ? 'o planejador não devolveu uma ação válida'
              : decisao.motivo,
          ok: false,
          observacao: observacao,
          quandoMs: quando,
        ));
        break;
      }
      if (decisao.concluir) {
        estado.registrar(PassoDoAgente(
          passo: PassoAgente.planejar,
          descricao: decisao.motivo.isNotEmpty
              ? 'fim: ${decisao.motivo}'
              : 'nada mais a fazer',
          ok: true,
          observacao: observacao,
          quandoMs: quando,
        ));
        continue;
      }
      final chamada = ChamadaFerramenta(
        ferramenta: decisao.ferramenta,
        parametros: decisao.parametros,
        textoOriginal: estado.pedido,
      );
      final erro = validarChamada(chamada, registro: registro);
      if (erro != null) {
        estado.registrar(PassoDoAgente(
          passo: PassoAgente.bloquear,
          descricao: erro,
          ok: false,
          observacao: observacao,
          quandoMs: quando,
        ));
        break;
      }
      estado.registrar(PassoDoAgente(
        passo: PassoAgente.planejar,
        descricao: 'planejar ${chamada.ferramenta}',
        ferramenta: chamada.ferramenta,
        assinatura: assinaturaDe(chamada),
        ok: true,
        observacao: observacao,
        quandoMs: quando,
        chamada: chamada,
      ));
      continue;
    }

    if (proximo == PassoAgente.agir) {
      final chamada = estado.ultimo?.chamada;
      if (chamada == null) {
        estado.registrar(PassoDoAgente(
          passo: PassoAgente.bloquear,
          descricao: 'não há chamada planejada para executar',
          ok: false,
          observacao: observacao,
          quandoMs: quando,
        ));
        break;
      }
      final assinatura = assinaturaDe(chamada);
      if (detectarRepeticao(
        estado.passos,
        maxRepeticoes: limite.maxRepeticoes,
        proximaAssinatura: assinatura,
      )) {
        estado.registrar(PassoDoAgente(
          passo: PassoAgente.bloquear,
          descricao: 'repetição da mesma chamada detectada',
          ok: false,
          observacao: assinatura,
          quandoMs: quando,
        ));
        break;
      }
      ReciboFerramenta recibo;
      try {
        recibo = await executar(chamada);
      } catch (erro) {
        recibo = reciboDeFalha(
          chamada,
          motivo: 'falha ao executar a ferramenta (${erro.runtimeType})',
        );
      }
      estado.registrar(PassoDoAgente(
        passo: PassoAgente.agir,
        descricao: 'executar ${chamada.ferramenta}',
        ferramenta: chamada.ferramenta,
        assinatura: assinatura,
        ok: recibo.ok,
        observacao: resumoDoRecibo(recibo),
        quandoMs: agora(),
        chamada: chamada,
        recibo: recibo,
      ));
      continue;
    }

    if (proximo == PassoAgente.observar) {
      final recibo = estado.ultimoRecibo;
      observacao = recibo == null
          ? 'sem recibo da ação'
          : '${resumoDoRecibo(recibo)}'
              '${recibo.evidencia.isEmpty ? '' : ' — ${recibo.evidencia}'}';
      estado.registrar(PassoDoAgente(
        passo: PassoAgente.observar,
        descricao: recibo?.ok == true
            ? 'ação confirmada'
            : 'ação sem confirmação',
        ferramenta: recibo?.ferramenta ?? '',
        ok: recibo?.ok == true,
        observacao: observacao,
        quandoMs: agora(),
        recibo: recibo,
      ));
      continue;
    }

    if (proximo == PassoAgente.corrigir) {
      estado.registrar(PassoDoAgente(
        passo: PassoAgente.corrigir,
        descricao: 'tentar corrigir uma vez',
        ok: false,
        observacao: observacao,
        quandoMs: agora(),
      ));
      continue;
    }
  }

  final concluiu = podeConcluir(estado);
  return ResultadoDoLaco(
    estado: estado,
    concluido: concluiu,
    mensagem: concluiu
        ? respostaDeConclusao(estado)
        : respostaHonestaQuandoBloqueado(estado),
  );
}

const _de = 'áàâãäéèêëíìîïóòôõöúùûüç';
const _para = 'aaaaaeeeeiiiiooooouuuuc';

String _semAcento(String texto) {
  final saida = StringBuffer();
  for (final rune in texto.toLowerCase().runes) {
    final c = String.fromCharCode(rune);
    final i = _de.indexOf(c);
    saida.write(i < 0 ? c : _para[i]);
  }
  return saida.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

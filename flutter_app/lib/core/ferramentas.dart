/// Roteador único, registro de ferramentas e recibos (bloco 7A da Fase 7).
///
/// Toda ação do JARVIS passa a ser uma ferramenta declarada, com risco,
/// parâmetros e recibo. Este arquivo é Dart puro: sem Flutter, sem Android e
/// sem rede. Quem executa é `services/executor_ferramentas.dart`; aqui só se
/// declara, valida e registra o que aconteceu.
///
/// Regra que vale para toda ferramenta nova:
/// 1. entra em [catalogoFerramentas] com id único, risco e parâmetros;
/// 2. risco [RiscoFerramenta.irreversivel] ou `confirmacaoExigida` só roda
///    depois de confirmação explícita;
/// 3. sucesso só existe com evidência ([reciboDeSucesso]); sem resultado, o
///    recibo é de falha e o JARVIS não diz "feito".
library;

import 'comandos_android.dart';
import 'ferramentas_fase4.dart';
import 'ferramentas_fase5.dart';

/// Escala de risco de uma ferramenta (política única, alinhada à Fase 8).
enum RiscoFerramenta {
  /// Só lê ou consulta; nenhum efeito no aparelho ou na conta.
  ler(0, 'leitura'),

  /// Propõe algo sem aplicar (rascunho, plano, pergunta).
  propor(1, 'proposta'),

  /// Muda estado ou dado local; reversível, sem confirmação própria.
  alterar(2, 'alteração'),

  /// Envia, apaga ou não tem volta; sempre pede confirmação explícita.
  irreversivel(3, 'irreversível');

  const RiscoFerramenta(this.nivel, this.rotulo);

  final int nivel;
  final String rotulo;
}

/// Um parâmetro que a ferramenta aceita.
class ParametroFerramenta {
  const ParametroFerramenta({
    required this.nome,
    this.obrigatorio = false,
    this.descricao = '',
  });

  final String nome;
  final bool obrigatorio;
  final String descricao;
}

/// Declaração de uma ferramenta: o que é, o risco e o que precisa receber.
class FerramentaRegistro {
  const FerramentaRegistro({
    required this.id,
    required this.nome,
    required this.risco,
    this.parametros = const [],
    this.confirmacaoExigida = false,
    this.dominio = '',
  });

  final String id;
  final String nome;
  final RiscoFerramenta risco;
  final List<ParametroFerramenta> parametros;

  /// Confirmação que a própria ferramenta pede, mesmo com risco menor
  /// (por exemplo: rascunho de resposta e ficha de pessoa).
  final bool confirmacaoExigida;

  /// Origem da ferramenta (fase4, fase5, android, palco, tela, ...).
  final String dominio;

  /// Confirmação vale para o que foi marcado e para todo risco irreversível.
  bool get exigeConfirmacao =>
      confirmacaoExigida || risco == RiscoFerramenta.irreversivel;
}

/// Pedido estruturado para uma ferramenta.
class ChamadaFerramenta {
  const ChamadaFerramenta({
    required this.ferramenta,
    this.parametros = const {},
    this.textoOriginal = '',
  });

  final String ferramenta;
  final Map<String, Object?> parametros;
  final String textoOriginal;

  @override
  String toString() => 'ChamadaFerramenta($ferramenta: $parametros)';
}

/// Prova do que foi feito (ou do que não foi). Sem recibo, o JARVIS não diz
/// "feito".
class ReciboFerramenta {
  const ReciboFerramenta({
    required this.id,
    required this.ferramenta,
    required this.ok,
    required this.motivo,
    required this.quandoMs,
    this.dados = const {},
    this.pendenteDeConfirmacao = false,
  });

  final String id;
  final String ferramenta;
  final bool ok;

  /// Motivo curto do resultado: o que foi feito, ou o que faltou.
  final String motivo;

  /// Horário em milissegundos desde 1970 (UTC).
  final int quandoMs;

  /// Dados de apoio; em sucesso, guarda a evidência observada.
  final Map<String, Object?> dados;

  /// `true` quando a chamada só espera o "sim" do usuário.
  final bool pendenteDeConfirmacao;

  /// A evidência observada, quando o recibo é de sucesso.
  String get evidencia =>
      dados['evidencia'] == null ? '' : dados['evidencia'].toString();

  DateTime get quando => DateTime.fromMillisecondsSinceEpoch(quandoMs);

  Map<String, Object?> paraMapa() => {
        'id': id,
        'ferramenta': ferramenta,
        'ok': ok,
        'motivo': motivo,
        'quandoMs': quandoMs,
        'dados': dados,
        'pendenteDeConfirmacao': pendenteDeConfirmacao,
      };

  static ReciboFerramenta? deMapa(Object? bruto) {
    if (bruto is! Map) return null;
    final ferramenta = (bruto['ferramenta'] ?? '').toString().trim();
    if (ferramenta.isEmpty) return null;
    final quando = bruto['quandoMs'];
    final quandoMs = quando is int
        ? quando
        : int.tryParse((quando ?? '').toString()) ?? 0;
    if (quandoMs <= 0) return null;
    final dados = bruto['dados'];
    return ReciboFerramenta(
      id: (bruto['id'] ?? '').toString(),
      ferramenta: ferramenta,
      ok: bruto['ok'] == true,
      motivo: (bruto['motivo'] ?? '').toString(),
      quandoMs: quandoMs,
      dados: dados is Map
          ? dados.map((chave, valor) => MapEntry(chave.toString(), valor))
          : const {},
      pendenteDeConfirmacao: bruto['pendenteDeConfirmacao'] == true,
    );
  }
}

int _sequenciaRecibo = 0;

String _proximoReciboId(String ferramenta, int quandoMs) =>
    '$ferramenta-$quandoMs-${++_sequenciaRecibo}';

/// Lista fechada das ferramentas que já têm rota no roteador único.
///
/// Cobre tudo o que as Fases 4 e 5 registraram, os comandos Android de
/// baixo risco e as rotas de tela, app, palco, apelido, ficha, mídia e plano.
List<FerramentaRegistro> catalogoFerramentas() {
  final lista = <FerramentaRegistro>[];

  // Fase 4: e-mail, agenda, tarefas e manchetes.
  for (final f in FerramentaFase4.values) {
    lista.add(FerramentaRegistro(
      id: f.id,
      nome: f.rotulo,
      risco: switch (f.risco) {
        0 => RiscoFerramenta.ler,
        1 => RiscoFerramenta.alterar,
        _ => RiscoFerramenta.irreversivel,
      },
      confirmacaoExigida: f.exigeConfirmacao,
      dominio: 'fase4',
      parametros: switch (f) {
        FerramentaFase4.emailEnviar ||
        FerramentaFase4.emailResponder =>
          const [
            ParametroFerramenta(nome: 'destinatario', obrigatorio: true),
            ParametroFerramenta(nome: 'corpo', obrigatorio: true),
          ],
        FerramentaFase4.agendaCriar => const [
            ParametroFerramenta(nome: 'titulo', obrigatorio: true),
            ParametroFerramenta(nome: 'inicioMs', obrigatorio: true),
          ],
        _ => const [],
      },
    ));
  }

  // Fase 5: briefing ao abrir.
  for (final f in FerramentaFase5.values) {
    lista.add(FerramentaRegistro(
      id: f.id,
      nome: f.rotulo,
      risco: f.risco == 0 ? RiscoFerramenta.ler : RiscoFerramenta.alterar,
      confirmacaoExigida: f.exigeConfirmacao,
      dominio: 'fase5',
    ));
  }

  // Comandos Android de baixo risco.
  for (final acao in acoesAndroid) {
    lista.add(FerramentaRegistro(
      id: 'android.${acao.nome}',
      nome: acao.descricao,
      risco: acao.nome == 'localizacao'
          ? RiscoFerramenta.ler
          : RiscoFerramenta.alterar,
      dominio: 'android',
      parametros: switch (acao.nome) {
        'alarme' => const [
            ParametroFerramenta(nome: 'hora', obrigatorio: true),
            ParametroFerramenta(nome: 'minuto', obrigatorio: true),
          ],
        _ => const [],
      },
    ));
  }

  // Rotas únicas das telas e dos fluxos que já existiam no aparelho.
  lista.addAll(const [
    FerramentaRegistro(
      id: 'palco.buscar',
      nome: 'buscar imagens, vídeos ou notícias no palco',
      risco: RiscoFerramenta.ler,
      dominio: 'palco',
    ),
    FerramentaRegistro(
      id: 'tela.abrir',
      nome: 'abrir uma tela do JARVIS',
      risco: RiscoFerramenta.alterar,
      dominio: 'tela',
    ),
    FerramentaRegistro(
      id: 'app.acao',
      nome: 'abrir um app de terceiro já numa ação',
      risco: RiscoFerramenta.alterar,
      dominio: 'app',
    ),
    FerramentaRegistro(
      id: 'contato.apelido',
      nome: 'ensinar ou esquecer apelido de contato',
      risco: RiscoFerramenta.alterar,
      dominio: 'apelido',
    ),
    FerramentaRegistro(
      id: 'pessoa.ficha',
      nome: 'criar ficha de pessoa com consentimento',
      risco: RiscoFerramenta.alterar,
      confirmacaoExigida: true,
      dominio: 'ficha',
    ),
    FerramentaRegistro(
      id: 'midia.controlar',
      nome: 'controlar a música do aparelho',
      risco: RiscoFerramenta.alterar,
      dominio: 'midia',
    ),
    FerramentaRegistro(
      id: 'hermes.plano',
      nome: 'montar o plano do pedido',
      risco: RiscoFerramenta.ler,
      dominio: 'hermes',
    ),
    FerramentaRegistro(
      id: 'web.buscar',
      nome: 'pesquisar na web com citação da fonte',
      risco: RiscoFerramenta.ler,
      dominio: 'web',
      parametros: [
        ParametroFerramenta(nome: 'consulta', obrigatorio: true),
      ],
    ),
    FerramentaRegistro(
      id: 'codigo.executar',
      nome: 'rodar código no sandbox do PC pareado',
      risco: RiscoFerramenta.irreversivel,
      dominio: 'codigo',
      parametros: [
        ParametroFerramenta(nome: 'linguagem', obrigatorio: true),
        ParametroFerramenta(nome: 'codigo', obrigatorio: true),
      ],
    ),
  ]);

  return lista;
}

/// Registro indexado por id, sem duplicatas. Id repetido é erro de código e
/// derruba a montagem em vez de esconder a ferramenta.
Map<String, FerramentaRegistro> registroUnico(
    Iterable<FerramentaRegistro> ferramentas) {
  final mapa = <String, FerramentaRegistro>{};
  for (final f in ferramentas) {
    final id = f.id.trim();
    if (id.isEmpty) {
      throw ArgumentError('Ferramenta sem id no registro.');
    }
    if (mapa.containsKey(id)) {
      throw ArgumentError('Ferramenta repetida no registro: $id');
    }
    mapa[id] = f;
  }
  return Map.unmodifiable(mapa);
}

/// Registro único do app (montado uma vez, sob demanda).
final Map<String, FerramentaRegistro> registroPadrao =
    registroUnico(catalogoFerramentas());

/// Ferramenta pelo id; `null` quando não existe.
FerramentaRegistro? ferramentaPorId(
  String id, {
  Map<String, FerramentaRegistro>? registro,
}) =>
    (registro ?? registroPadrao)[id];

/// Valida a chamada contra o registro. Devolve o motivo da recusa ou `null`.
String? validarChamada(
  ChamadaFerramenta chamada, {
  Map<String, FerramentaRegistro>? registro,
}) {
  final id = chamada.ferramenta.trim();
  if (id.isEmpty) return 'falta o id da ferramenta';
  final ferramenta = (registro ?? registroPadrao)[id];
  if (ferramenta == null) {
    return 'ferramenta desconhecida: $id';
  }
  for (final parametro in ferramenta.parametros) {
    if (!parametro.obrigatorio) continue;
    final valor = chamada.parametros[parametro.nome];
    final vazio = valor == null ||
        (valor is String && valor.trim().isEmpty) ||
        (valor is Iterable && valor.isEmpty);
    if (vazio) {
      return 'falta o parâmetro ${parametro.nome} para ${ferramenta.id}';
    }
  }
  return null;
}

/// Recibo de sucesso: exige evidência não vazia. Sem prova, não há "feito".
ReciboFerramenta reciboDeSucesso(
  ChamadaFerramenta chamada, {
  required String evidencia,
  Map<String, Object?> dados = const {},
  String? motivo,
  DateTime? quando,
}) {
  final prova = evidencia.trim();
  if (prova.isEmpty) {
    throw ArgumentError(
        'recibo de sucesso sem evidência para ${chamada.ferramenta}');
  }
  final agora = (quando ?? DateTime.now()).millisecondsSinceEpoch;
  return ReciboFerramenta(
    id: _proximoReciboId(chamada.ferramenta, agora),
    ferramenta: chamada.ferramenta,
    ok: true,
    motivo: (motivo ?? prova).trim(),
    quandoMs: agora,
    dados: {...dados, 'evidencia': prova},
  );
}

/// Recibo de falha: diz o que faltou e nunca afirma sucesso.
ReciboFerramenta reciboDeFalha(
  ChamadaFerramenta chamada, {
  required String motivo,
  Map<String, Object?> dados = const {},
  DateTime? quando,
}) {
  final agora = (quando ?? DateTime.now()).millisecondsSinceEpoch;
  final texto = motivo.trim();
  return ReciboFerramenta(
    id: _proximoReciboId(chamada.ferramenta, agora),
    ferramenta: chamada.ferramenta,
    ok: false,
    motivo: texto.isEmpty ? 'a ação não foi concluída' : texto,
    quandoMs: agora,
    dados: dados,
  );
}

/// Recibo de espera: a ferramenta só roda depois do "sim" do usuário.
ReciboFerramenta reciboPendente(
  ChamadaFerramenta chamada, {
  required String pergunta,
  DateTime? quando,
}) {
  final agora = (quando ?? DateTime.now()).millisecondsSinceEpoch;
  final texto = pergunta.trim();
  return ReciboFerramenta(
    id: _proximoReciboId(chamada.ferramenta, agora),
    ferramenta: chamada.ferramenta,
    ok: false,
    motivo: texto.isEmpty ? 'Confirma a ação?' : texto,
    quandoMs: agora,
    pendenteDeConfirmacao: true,
  );
}

/// Linha curta do recibo para a tela e para o histórico.
String resumoDoRecibo(ReciboFerramenta recibo) {
  final estado = recibo.ok
      ? 'ok'
      : recibo.pendenteDeConfirmacao
          ? 'aguardando confirmação'
          : 'falha';
  return '$estado · ${recibo.ferramenta} · ${recibo.motivo}';
}

/// Últimos recibos desta sessão, com teto fixo — o mais antigo sai primeiro.
class HistoricoDeRecibos {
  HistoricoDeRecibos({this.limite = 100});

  final int limite;
  final List<ReciboFerramenta> _itens = <ReciboFerramenta>[];

  /// Recibos na ordem em que foram registrados.
  List<ReciboFerramenta> get itens => List.unmodifiable(_itens);

  int get total => _itens.length;

  ReciboFerramenta? get ultimo => _itens.isEmpty ? null : _itens.last;

  void adicionar(ReciboFerramenta recibo) {
    _itens.add(recibo);
    while (_itens.length > limite) {
      _itens.removeAt(0);
    }
  }

  void limpar() => _itens.clear();
}

/// Administração ampliada e ecossistema — Fase 6 (3.7.0+).
///
/// Dart puro: sem Flutter, sem Android e sem rede. Cobre, em ordem de risco,
/// as entregas possíveis da Fase 6:
///
/// 1. **Arquivos e notas** — pastas autorizadas, pesquisa em notas e resumo;
/// 2. **Agenda e e-mail** — respostas em lote com revisão item a item;
/// 3. **PC conectado** — transferência de tarefa assinada e com prazo;
/// 4. **Casa e rotinas** — cenas que só rodam depois da confirmação;
/// 5. **Plugins e habilidades** — descrição declarativa, sem código no app;
/// 6. **Modelo local opcional** — escolha honesta entre local e nuvem.
///
/// Regra de ouro: o JARVIS lê, resume, prepara e sugere. Para mudar algo de
/// terceiros (enviar, apagar, cancelar) ou executar uma cena, exige confirmação
/// explícita. Nada aqui executa nem envia: quem grava é o serviço e quem
/// executa é o app. Compra, pagamento, transferência de dinheiro, assinatura
/// de contrato e gravação contínua para a nuvem ficam bloqueados por decisão.
library;

import 'dart:convert';

// ------------------------------------------------------------- texto puro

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
    .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

// ------------------------------------------------------------------ risco

/// Nível de risco de um pedido de administração.
enum NivelRisco { baixo, medio, alto, proibido }

extension RotuloRisco on NivelRisco {
  String get rotulo => switch (this) {
        NivelRisco.baixo => 'Baixo',
        NivelRisco.medio => 'Médio',
        NivelRisco.alto => 'Alto',
        NivelRisco.proibido => 'Proibido',
      };

  /// Só o risco baixo (ler, resumir, pesquisar, sugerir) roda sem confirmação.
  bool get exigeConfirmacao => this == NivelRisco.medio || this == NivelRisco.alto;

  /// Bloqueado por decisão do roteiro.
  bool get bloqueado => this == NivelRisco.proibido;
}

/// Área da Fase 6 a que um pedido pertence.
enum AreaAdministracao {
  arquivosNotas,
  agendaEmail,
  pcConectado,
  casaRotinas,
  plugins,
  modeloLocal,
  geral,
}

extension RotuloArea on AreaAdministracao {
  String get rotulo => switch (this) {
        AreaAdministracao.arquivosNotas => 'Arquivos e notas',
        AreaAdministracao.agendaEmail => 'Agenda e e-mail',
        AreaAdministracao.pcConectado => 'PC conectado',
        AreaAdministracao.casaRotinas => 'Casa e rotinas',
        AreaAdministracao.plugins => 'Plugins e habilidades',
        AreaAdministracao.modeloLocal => 'Modelo local',
        AreaAdministracao.geral => 'Geral',
      };
}

/// Pedido de administração já classificado.
class PedidoAdministracao {
  const PedidoAdministracao({
    required this.descricao,
    required this.area,
    required this.risco,
    this.motivo = '',
  });

  final String descricao;
  final AreaAdministracao area;
  final NivelRisco risco;
  final String motivo;

  bool get exigeConfirmacao => risco.exigeConfirmacao;
  bool get bloqueado => risco.bloqueado;
}

// Bloqueados por decisão: dinheiro, contrato e áudio contínuo para a nuvem.
const _termosProibidos = <String>[
  'comprar',
  'compra de',
  'pagar',
  'pagamento',
  'transferir dinheiro',
  'transferencia bancaria',
  'fazer pix',
  'enviar pix',
  'assinar contrato',
  'assinar o contrato',
  'gravar audio continuo',
  'enviar audio continuo',
  'microfone continuo',
];

// Alto risco: muda ou apaga algo de terceiros, ou envia para alguém.
const _termosAltoRisco = <String>[
  'enviar email',
  'enviar e mail',
  'enviar mensagem',
  'disparar email',
  'apagar dados',
  'apagar nota',
  'apagar arquivo',
  'apagar email',
  'excluir',
  'deletar',
  'cancelar evento',
  'cancelar compromisso',
  'remarcar',
  'revogar',
];

// Médio risco: prepara ou executa algo reversível, mas ainda pede “sim”.
const _termosMedioRisco = <String>[
  'organizar',
  'mover arquivo',
  'responder em lote',
  'lote de respostas',
  'executar cena',
  'acender luz',
  'apagar luz',
  'tocar musica',
  'continuar no pc',
  'transferir tarefa',
  'ativar plugin',
  'instalar plugin',
];

const _areasPorTermo = <String, AreaAdministracao>{
  'nota': AreaAdministracao.arquivosNotas,
  'notas': AreaAdministracao.arquivosNotas,
  'arquivo': AreaAdministracao.arquivosNotas,
  'arquivos': AreaAdministracao.arquivosNotas,
  'pasta': AreaAdministracao.arquivosNotas,
  'pasta autorizada': AreaAdministracao.arquivosNotas,
  'resumo de nota': AreaAdministracao.arquivosNotas,
  'email': AreaAdministracao.agendaEmail,
  'e mail': AreaAdministracao.agendaEmail,
  'agenda': AreaAdministracao.agendaEmail,
  'compromisso': AreaAdministracao.agendaEmail,
  'reuniao': AreaAdministracao.agendaEmail,
  'lote': AreaAdministracao.agendaEmail,
  'respostas em lote': AreaAdministracao.agendaEmail,
  'pc': AreaAdministracao.pcConectado,
  'computador': AreaAdministracao.pcConectado,
  'continuar no pc': AreaAdministracao.pcConectado,
  'transferir tarefa': AreaAdministracao.pcConectado,
  'casa': AreaAdministracao.casaRotinas,
  'luz': AreaAdministracao.casaRotinas,
  'luzes': AreaAdministracao.casaRotinas,
  'musica': AreaAdministracao.casaRotinas,
  'cena': AreaAdministracao.casaRotinas,
  'rotina': AreaAdministracao.casaRotinas,
  'plugin': AreaAdministracao.plugins,
  'plugins': AreaAdministracao.plugins,
  'habilidade': AreaAdministracao.plugins,
  'conector': AreaAdministracao.plugins,
  'modelo local': AreaAdministracao.modeloLocal,
  'offline': AreaAdministracao.modeloLocal,
};

bool _contemTermo(String texto, String termo) {
  final t = _normalizar(texto);
  final n = _normalizar(termo);
  if (n.isEmpty) return false;
  return t == n || t.contains(' $n ') || t.startsWith('$n ') || t.endsWith(' $n');
}

/// Classifica um pedido em área e risco. Não executa nada.
PedidoAdministracao classificarPedido(String descricao) {
  final texto = descricao.trim();
  var area = AreaAdministracao.geral;
  for (final entrada in _areasPorTermo.entries) {
    if (_contemTermo(texto, entrada.key)) {
      area = entrada.value;
      break;
    }
  }
  for (final termo in _termosProibidos) {
    if (_contemTermo(texto, termo)) {
      return PedidoAdministracao(
        descricao: texto,
        area: area,
        risco: NivelRisco.proibido,
        motivo: 'Bloqueado por decisão: dinheiro, contrato ou áudio contínuo na nuvem.',
      );
    }
  }
  for (final termo in _termosAltoRisco) {
    if (_contemTermo(texto, termo)) {
      return PedidoAdministracao(
        descricao: texto,
        area: area,
        risco: NivelRisco.alto,
        motivo: 'Muda ou apaga algo de terceiros: precisa de confirmação explícita.',
      );
    }
  }
  for (final termo in _termosMedioRisco) {
    if (_contemTermo(texto, termo)) {
      return PedidoAdministracao(
        descricao: texto,
        area: area,
        risco: NivelRisco.medio,
        motivo: 'Prepara ou executa algo reversível: pergunta antes.',
      );
    }
  }
  return PedidoAdministracao(
    descricao: texto,
    area: area,
    risco: NivelRisco.baixo,
    motivo: 'Ler, resumir, pesquisar ou sugerir não muda nada.',
  );
}

/// O pedido pode rodar agora? Baixo risco roda; médio e alto só com “sim”;
/// proibido nunca.
bool podeExecutarPedido(PedidoAdministracao pedido, {bool confirmado = false}) {
  if (pedido.bloqueado) return false;
  if (pedido.risco == NivelRisco.baixo) return true;
  return confirmado;
}

// ------------------------------------------------------ arquivos e notas

const limitePastasAutorizadas = 10;
const limiteNotasAdministracao = 200;
const limiteCaracteresNota = 20000;
const limitePesquisaNotas = 8;

/// O que se pode fazer numa pasta autorizada.
enum PermissaoPasta { ler, resumir, organizar }

/// Pasta do aparelho liberada pelo usuário, com o que ela permite.
class PastaAutorizada {
  const PastaAutorizada({
    required this.apelido,
    required this.caminho,
    this.permissoes = const <PermissaoPasta>[PermissaoPasta.ler],
  });

  final String apelido;
  final String caminho;
  final List<PermissaoPasta> permissoes;

  bool permite(PermissaoPasta permissao) => permissoes.contains(permissao);

  Map<String, Object?> paraJson() => {
        'apelido': apelido,
        'caminho': caminho,
        'permissoes': permissoes.map((p) => p.name).toList(),
      };

  static PastaAutorizada? deJson(Object? dados) {
    if (dados is! Map) return null;
    final apelido = dados['apelido'];
    final caminho = dados['caminho'];
    if (apelido is! String || apelido.trim().isEmpty) return null;
    if (caminho is! String || normalizarCaminho(caminho).isEmpty) return null;
    final permissoesBrutas = dados['permissoes'];
    final permissoes = <PermissaoPasta>[];
    if (permissoesBrutas is List) {
      for (final bruto in permissoesBrutas) {
        for (final p in PermissaoPasta.values) {
          if (p.name == bruto && !permissoes.contains(p)) permissoes.add(p);
        }
      }
    }
    return PastaAutorizada(
      apelido: apelido.trim(),
      caminho: normalizarCaminho(caminho),
      permissoes: permissoes.isEmpty
          ? const <PermissaoPasta>[PermissaoPasta.ler]
          : permissoes,
    );
  }
}

/// Caminho relativo sem `..`, sem barra dupla e sempre com `/`.
String normalizarCaminho(String caminho) {
  final partes = <String>[];
  for (final bruta in caminho.replaceAll('\\', '/').split('/')) {
    final parte = bruta.trim();
    if (parte.isEmpty || parte == '.') continue;
    if (parte == '..') {
      if (partes.isNotEmpty) partes.removeLast();
      continue;
    }
    partes.add(parte);
  }
  return partes.join('/');
}

/// O caminho está dentro da pasta (na raiz ou abaixo dela)?
bool caminhoEmPasta(String caminho, String pasta) {
  final alvo = normalizarCaminho(caminho);
  final base = normalizarCaminho(pasta);
  if (alvo.isEmpty || base.isEmpty) return false;
  return alvo == base || alvo.startsWith('$base/');
}

/// Pasta autorizada que contém o caminho (a mais específica), ou nulo.
PastaAutorizada? pastaDeCaminho(String caminho, List<PastaAutorizada> pastas) {
  PastaAutorizada? melhor;
  var tamanhoMelhor = -1;
  for (final pasta in pastas) {
    if (!caminhoEmPasta(caminho, pasta.caminho)) continue;
    final tamanho = normalizarCaminho(pasta.caminho).length;
    if (tamanho > tamanhoMelhor) {
      melhor = pasta;
      tamanhoMelhor = tamanho;
    }
  }
  return melhor;
}

/// Nulo quando o caminho está numa pasta autorizada com a permissão pedida;
/// senão, explica o motivo. Caminho com `..` que escapa da pasta é recusado.
String? validarAcessoArquivo(
  String caminho,
  List<PastaAutorizada> pastas, {
  PermissaoPasta permissao = PermissaoPasta.ler,
}) {
  if (normalizarCaminho(caminho).isEmpty) return 'Informe o caminho do arquivo.';
  final pasta = pastaDeCaminho(caminho, pastas);
  if (pasta == null) return 'O caminho está fora das pastas autorizadas.';
  if (!pasta.permite(permissao)) {
    return 'A pasta ${pasta.apelido} não permite ${permissao.name}.';
  }
  return null;
}

/// Nota local guardada no aparelho.
class NotaLocal {
  const NotaLocal({
    required this.id,
    required this.titulo,
    required this.conteudo,
    required this.caminho,
    required this.atualizadoEm,
  });

  final String id;
  final String titulo;
  final String conteudo;
  final String caminho;
  final DateTime atualizadoEm;

  Map<String, Object?> paraJson() => {
        'id': id,
        'titulo': titulo,
        'conteudo': conteudo,
        'caminho': caminho,
        'atualizadoEm': atualizadoEm.toIso8601String(),
      };

  static NotaLocal? deJson(Object? dados) {
    if (dados is! Map) return null;
    final id = dados['id'];
    final titulo = dados['titulo'];
    final caminho = dados['caminho'];
    if (id is! String || id.isEmpty || titulo is! String) return null;
    if (caminho is! String || normalizarCaminho(caminho).isEmpty) return null;
    final quando = dados['atualizadoEm'] is String
        ? DateTime.tryParse(dados['atualizadoEm'] as String)
        : null;
    return NotaLocal(
      id: id,
      titulo: titulo,
      conteudo: dados['conteudo'] is String ? dados['conteudo'] as String : '',
      caminho: normalizarCaminho(caminho),
      atualizadoEm: quando ?? DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}

String? validarNota(NotaLocal nota) {
  if (nota.id.trim().isEmpty) return 'A nota precisa de identificação.';
  if (nota.titulo.trim().isEmpty) return 'A nota precisa de título.';
  if (nota.titulo.length > 160) return 'O título passa de 160 caracteres.';
  if (normalizarCaminho(nota.caminho).isEmpty) return 'A nota precisa de caminho.';
  if (nota.conteudo.length > limiteCaracteresNota) {
    return 'A nota passa de ${limiteCaracteresNota ~/ 1000} mil caracteres.';
  }
  return null;
}

/// Resumo curto e honesto da nota: primeiras frases, sem inventar nada.
String resumirNota(NotaLocal nota, {int limite = 180}) {
  final limpo = nota.conteudo.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (limpo.isEmpty) return 'Nota vazia: ${nota.titulo.trim()}.';
  if (limpo.length <= limite) return limpo;
  final corte = limpo.substring(0, limite);
  final ultimoPonto = corte.lastIndexOf(RegExp(r'[.!?]'));
  if (ultimoPonto > 40) return corte.substring(0, ultimoPonto + 1).trim();
  final ultimoEspaco = corte.lastIndexOf(' ');
  final base = ultimoEspaco > 0 ? corte.substring(0, ultimoEspaco) : corte;
  return '${base.trim()}…';
}

/// Pesquisa notas dentro das pastas autorizadas. Fora delas, nada é lido.
List<NotaLocal> pesquisarNotas(
  String consulta,
  List<NotaLocal> notas,
  List<PastaAutorizada> pastas, {
  int limite = limitePesquisaNotas,
}) {
  final termos = _normalizar(consulta).split(' ').where((t) => t.isNotEmpty).toList();
  if (termos.isEmpty) return const <NotaLocal>[];
  final achados = <({NotaLocal nota, int pontos})>[];
  for (final nota in notas) {
    final pasta = pastaDeCaminho(nota.caminho, pastas);
    if (pasta == null || !pasta.permite(PermissaoPasta.ler)) continue;
    final titulo = _normalizar(nota.titulo);
    final corpo = _normalizar(nota.conteudo);
    var pontos = 0;
    for (final termo in termos) {
      if (titulo.contains(termo)) pontos += 2;
      if (corpo.contains(termo)) pontos += 1;
    }
    if (pontos > 0) achados.add((nota: nota, pontos: pontos));
  }
  achados.sort((a, b) {
    if (a.pontos != b.pontos) return b.pontos.compareTo(a.pontos);
    return b.nota.atualizadoEm.compareTo(a.nota.atualizadoEm);
  });
  return achados.take(limite).map((a) => a.nota).toList();
}

/// Sugestão de organização: só sugere, nunca move nada sozinho.
class SugestaoOrganizacao {
  const SugestaoOrganizacao({
    required this.notaId,
    required this.pastaAtual,
    required this.pastaSugerida,
    required this.motivo,
  });

  final String notaId;
  final String pastaAtual;
  final String pastaSugerida;
  final String motivo;
}

/// Sugere para onde mover notas cujo título cita outra pasta autorizada.
List<SugestaoOrganizacao> sugerirOrganizacao(
  List<NotaLocal> notas,
  List<PastaAutorizada> pastas,
) {
  final sugestoes = <SugestaoOrganizacao>[];
  for (final nota in notas) {
    final atual = pastaDeCaminho(nota.caminho, pastas);
    if (atual == null || !atual.permite(PermissaoPasta.organizar)) continue;
    final titulo = _normalizar(nota.titulo);
    for (final pasta in pastas) {
      if (pasta.caminho == atual.caminho) continue;
      if (!pasta.permite(PermissaoPasta.organizar)) continue;
      final apelido = _normalizar(pasta.apelido);
      if (apelido.isEmpty || apelido.length < 3) continue;
      if (titulo.contains(apelido)) {
        sugestoes.add(SugestaoOrganizacao(
          notaId: nota.id,
          pastaAtual: atual.caminho,
          pastaSugerida: pasta.caminho,
          motivo: 'O título cita “${pasta.apelido}”.',
        ));
        break;
      }
    }
  }
  return sugestoes;
}

// --------------------------------------------- agenda e e-mail em lote

const limiteItensLote = 20;

/// Situação de um item de lote de respostas.
enum SituacaoItemLote { pendenteRevisao, aprovado, rejeitado }

/// Um rascunho a revisar antes de qualquer envio.
class ItemLoteResposta {
  const ItemLoteResposta({
    required this.id,
    required this.destinatario,
    required this.assunto,
    required this.corpo,
    this.situacao = SituacaoItemLote.pendenteRevisao,
  });

  final String id;
  final String destinatario;
  final String assunto;
  final String corpo;
  final SituacaoItemLote situacao;

  ItemLoteResposta copiarCom({String? corpo, SituacaoItemLote? situacao}) =>
      ItemLoteResposta(
        id: id,
        destinatario: destinatario,
        assunto: assunto,
        corpo: corpo ?? this.corpo,
        situacao: situacao ?? this.situacao,
      );

  Map<String, Object?> paraJson() => {
        'id': id,
        'destinatario': destinatario,
        'assunto': assunto,
        'corpo': corpo,
        'situacao': situacao.name,
      };

  static ItemLoteResposta? deJson(Object? dados) {
    if (dados is! Map) return null;
    final id = dados['id'];
    final destinatario = dados['destinatario'];
    if (id is! String || id.isEmpty) return null;
    if (destinatario is! String || destinatario.trim().isEmpty) return null;
    return ItemLoteResposta(
      id: id,
      destinatario: destinatario.trim(),
      assunto: dados['assunto'] is String ? dados['assunto'] as String : '',
      corpo: dados['corpo'] is String ? dados['corpo'] as String : '',
      situacao: SituacaoItemLote.values.firstWhere(
        (s) => s.name == dados['situacao'],
        orElse: () => SituacaoItemLote.pendenteRevisao,
      ),
    );
  }
}

/// Conjunto de respostas preparadas que esperam a sua revisão, uma a uma.
class LoteRespostas {
  LoteRespostas({
    required this.id,
    required this.titulo,
    required List<ItemLoteResposta> itens,
    required this.criadoEm,
  }) : itens = List<ItemLoteResposta>.unmodifiable(itens);

  final String id;
  final String titulo;
  final List<ItemLoteResposta> itens;
  final DateTime criadoEm;

  int get total => itens.length;
  int get pendentes =>
      itens.where((i) => i.situacao == SituacaoItemLote.pendenteRevisao).length;
  int get aprovados =>
      itens.where((i) => i.situacao == SituacaoItemLote.aprovado).length;
  int get rejeitados =>
      itens.where((i) => i.situacao == SituacaoItemLote.rejeitado).length;

  Map<String, Object?> paraJson() => {
        'id': id,
        'titulo': titulo,
        'itens': itens.map((i) => i.paraJson()).toList(),
        'criadoEm': criadoEm.toIso8601String(),
      };

  static LoteRespostas? deJson(Object? dados) {
    if (dados is! Map) return null;
    final id = dados['id'];
    if (id is! String || id.isEmpty) return null;
    final bruto = dados['itens'];
    final itens = bruto is List
        ? bruto.map(ItemLoteResposta.deJson).whereType<ItemLoteResposta>().toList()
        : <ItemLoteResposta>[];
    final quando = dados['criadoEm'] is String
        ? DateTime.tryParse(dados['criadoEm'] as String)
        : null;
    return LoteRespostas(
      id: id,
      titulo: dados['titulo'] is String ? dados['titulo'] as String : '',
      itens: itens,
      criadoEm: quando ?? DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}

String? validarLoteRespostas(LoteRespostas lote) {
  if (lote.id.trim().isEmpty) return 'O lote precisa de identificação.';
  if (lote.titulo.trim().isEmpty) return 'O lote precisa de título.';
  if (lote.itens.isEmpty) return 'O lote está sem itens.';
  if (lote.itens.length > limiteItensLote) {
    return 'O lote passa de $limiteItensLote itens.';
  }
  final vistos = <String>{};
  for (final item in lote.itens) {
    if (item.id.trim().isEmpty) return 'Todo item precisa de identificação.';
    if (!vistos.add(item.id)) return 'Há item repetido no lote.';
    if (item.destinatario.trim().isEmpty) {
      return 'Todo item precisa de destinatário.';
    }
  }
  return null;
}

/// Monta um lote novo: todos os itens nascem pendentes de revisão.
LoteRespostas criarLoteRespostas({
  required String id,
  required String titulo,
  required List<({String destinatario, String assunto, String corpo})> itens,
  DateTime? agora,
}) {
  final quando = agora ?? DateTime.now();
  final lista = <ItemLoteResposta>[];
  for (var i = 0; i < itens.length; i++) {
    final item = itens[i];
    lista.add(ItemLoteResposta(
      id: 'item-${i + 1}',
      destinatario: item.destinatario,
      assunto: item.assunto,
      corpo: item.corpo,
    ));
  }
  return LoteRespostas(id: id, titulo: titulo, itens: lista, criadoEm: quando);
}

/// Revisa um item do lote: aprova, rejeita ou volta para pendente.
LoteRespostas revisarItemLote(
  LoteRespostas lote,
  String itemId, {
  required SituacaoItemLote situacao,
  String? novoCorpo,
}) {
  final itens = lote.itens.map((item) {
    if (item.id != itemId) return item;
    return item.copiarCom(corpo: novoCorpo, situacao: situacao);
  }).toList();
  return LoteRespostas(
    id: lote.id,
    titulo: lote.titulo,
    itens: itens,
    criadoEm: lote.criadoEm,
  );
}

LoteRespostas aprovarItemLote(LoteRespostas lote, String itemId) =>
    revisarItemLote(lote, itemId, situacao: SituacaoItemLote.aprovado);

LoteRespostas rejeitarItemLote(LoteRespostas lote, String itemId) =>
    revisarItemLote(lote, itemId, situacao: SituacaoItemLote.rejeitado);

/// Resultado da revisão do lote. Nada aqui envia: os aprovados ficam prontos
/// para o app pedir o “sim” final; os pendentes seguram o lote inteiro.
class PreparacaoLote {
  const PreparacaoLote({
    required this.loteId,
    required this.prontos,
    required this.pendentes,
    required this.rejeitados,
    required this.podePreparar,
    required this.resumo,
  });

  final String loteId;
  final List<ItemLoteResposta> prontos;
  final List<ItemLoteResposta> pendentes;
  final List<ItemLoteResposta> rejeitados;
  final bool podePreparar;
  final String resumo;
}

PreparacaoLote prepararLoteRespostas(LoteRespostas lote) {
  final prontos = lote.itens
      .where((i) => i.situacao == SituacaoItemLote.aprovado)
      .toList();
  final pendentes = lote.itens
      .where((i) => i.situacao == SituacaoItemLote.pendenteRevisao)
      .toList();
  final rejeitados = lote.itens
      .where((i) => i.situacao == SituacaoItemLote.rejeitado)
      .toList();
  final pode = validarLoteRespostas(lote) == null && pendentes.isEmpty && prontos.isNotEmpty;
  final resumo = 'Lote “${lote.titulo}”: ${prontos.length} pronto(s), '
      '${pendentes.length} aguardando revisão, ${rejeitados.length} rejeitado(s). '
      'Nada é enviado sem o seu “sim”.';
  return PreparacaoLote(
    loteId: lote.id,
    prontos: prontos,
    pendentes: pendentes,
    rejeitados: rejeitados,
    podePreparar: pode,
    resumo: resumo,
  );
}

List<LoteRespostas> lotesDeJson(String? bruto) {
  if (bruto == null || bruto.trim().isEmpty) return const <LoteRespostas>[];
  try {
    final dados = jsonDecode(bruto);
    if (dados is! List) return const <LoteRespostas>[];
    return dados.map(LoteRespostas.deJson).whereType<LoteRespostas>().toList();
  } catch (_) {
    return const <LoteRespostas>[];
  }
}

String jsonDeLotes(List<LoteRespostas> lotes) =>
    jsonEncode(lotes.map((l) => l.paraJson()).toList());

// ------------------------------------------------------- PC conectado

const validadeTransferenciaMinutos = 10;

bool _iguaisEmTempoConstante(String a, String b) {
  if (a.length != b.length) return false;
  var diferenca = 0;
  for (var i = 0; i < a.length; i++) {
    diferenca |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
  }
  return diferenca == 0;
}

/// Texto canônico assinado na transferência de tarefa para o PC.
String _textoAssinatura({
  required String id,
  required String titulo,
  required int passoAtual,
  required int totalPassos,
  required String origem,
  required String destino,
  required DateTime criadaEm,
  required DateTime expiraEm,
}) =>
    [
      id,
      titulo,
      '$passoAtual',
      '$totalPassos',
      origem,
      destino,
      criadaEm.toIso8601String(),
      expiraEm.toIso8601String(),
    ].join('|');

const _kSha256 = <int>[
  0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1,
  0x923f82a4, 0xab1c5ed5, 0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
  0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786,
  0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
  0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147,
  0x06ca6351, 0x14292967, 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
  0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b,
  0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
  0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a,
  0x5b9cca4f, 0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
  0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
];

String _hexDosBytes(List<int> bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

/// SHA-256 em Dart puro, para não depender de pacote externo nesta regra.
List<int> _sha256Bytes(List<int> mensagem) {
  const mascara = 0xffffffff;
  int rotr(int x, int n) => ((x >> n) | (x << (32 - n))) & mascara;
  final bits = mensagem.length * 8;
  final dados = <int>[...mensagem, 0x80];
  while (dados.length % 64 != 56) {
    dados.add(0);
  }
  for (var i = 7; i >= 0; i--) {
    dados.add((bits >> (i * 8)) & 0xff);
  }
  var h0 = 0x6a09e667;
  var h1 = 0xbb67ae85;
  var h2 = 0x3c6ef372;
  var h3 = 0xa54ff53a;
  var h4 = 0x510e527f;
  var h5 = 0x9b05688c;
  var h6 = 0x1f83d9ab;
  var h7 = 0x5be0cd19;
  for (var bloco = 0; bloco < dados.length; bloco += 64) {
    final w = List<int>.filled(64, 0);
    for (var i = 0; i < 16; i++) {
      final j = bloco + i * 4;
      w[i] = ((dados[j] << 24) |
              (dados[j + 1] << 16) |
              (dados[j + 2] << 8) |
              dados[j + 3]) &
          mascara;
    }
    for (var i = 16; i < 64; i++) {
      final s0 = rotr(w[i - 15], 7) ^ rotr(w[i - 15], 18) ^ (w[i - 15] >> 3);
      final s1 = rotr(w[i - 2], 17) ^ rotr(w[i - 2], 19) ^ (w[i - 2] >> 10);
      w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & mascara;
    }
    var a = h0, b = h1, c = h2, d = h3, e = h4, f = h5, g = h6, h = h7;
    for (var i = 0; i < 64; i++) {
      final s1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25);
      final ch = (e & f) ^ ((~e & mascara) & g);
      final temp1 = (h + s1 + ch + _kSha256[i] + w[i]) & mascara;
      final s0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22);
      final maj = (a & b) ^ (a & c) ^ (b & c);
      final temp2 = (s0 + maj) & mascara;
      h = g;
      g = f;
      f = e;
      e = (d + temp1) & mascara;
      d = c;
      c = b;
      b = a;
      a = (temp1 + temp2) & mascara;
    }
    h0 = (h0 + a) & mascara;
    h1 = (h1 + b) & mascara;
    h2 = (h2 + c) & mascara;
    h3 = (h3 + d) & mascara;
    h4 = (h4 + e) & mascara;
    h5 = (h5 + f) & mascara;
    h6 = (h6 + g) & mascara;
    h7 = (h7 + h) & mascara;
  }
  final saida = <int>[];
  for (final partes in <int>[h0, h1, h2, h3, h4, h5, h6, h7]) {
    saida..add((partes >> 24) & 0xff)
        ..add((partes >> 16) & 0xff)
        ..add((partes >> 8) & 0xff)
        ..add(partes & 0xff);
  }
  return saida;
}

String _hmacSha256Hex(List<int> chave, List<int> mensagem) {
  final k = chave.length > 64 ? _sha256Bytes(chave) : chave;
  final bloco = List<int>.filled(64, 0);
  for (var i = 0; i < k.length; i++) {
    bloco[i] = k[i];
  }
  final ipad = bloco.map((b) => b ^ 0x36).toList();
  final opad = bloco.map((b) => b ^ 0x5c).toList();
  final interno = _sha256Bytes(<int>[...ipad, ...mensagem]);
  return _hexDosBytes(_sha256Bytes(<int>[...opad, ...interno]));
}

/// HMAC-SHA256 em hexadecimal, em Dart puro (sem pacote externo).
String hmacSha256Hex(String segredo, String mensagem) =>
    _hmacSha256Hex(utf8.encode(segredo), utf8.encode(mensagem));

/// Assinatura HMAC-SHA256 da transferência, com o segredo do pareamento.
/// Implementação local em Dart puro: não depende de pacote externo.
String assinaturaDeTransferencia({
  required String id,
  required String titulo,
  required int passoAtual,
  required int totalPassos,
  required String origem,
  required String destino,
  required DateTime criadaEm,
  required DateTime expiraEm,
  required String segredo,
}) {
  final texto = _textoAssinatura(
    id: id,
    titulo: titulo,
    passoAtual: passoAtual,
    totalPassos: totalPassos,
    origem: origem,
    destino: destino,
    criadaEm: criadaEm,
    expiraEm: expiraEm,
  );
  return hmacSha256Hex(segredo, texto);
}

/// Tarefa que continua no PC a partir do ponto em que parou no celular.
class TransferenciaTarefa {
  const TransferenciaTarefa({
    required this.id,
    required this.titulo,
    required this.passoAtual,
    required this.totalPassos,
    required this.origem,
    required this.destino,
    required this.criadaEm,
    required this.expiraEm,
    required this.assinatura,
  });

  final String id;
  final String titulo;
  final int passoAtual;
  final int totalPassos;
  final String origem;
  final String destino;
  final DateTime criadaEm;
  final DateTime expiraEm;
  final String assinatura;

  Map<String, Object?> paraJson() => {
        'id': id,
        'titulo': titulo,
        'passoAtual': passoAtual,
        'totalPassos': totalPassos,
        'origem': origem,
        'destino': destino,
        'criadaEm': criadaEm.toIso8601String(),
        'expiraEm': expiraEm.toIso8601String(),
        'assinatura': assinatura,
      };

  static TransferenciaTarefa? deJson(Object? dados) {
    if (dados is! Map) return null;
    final id = dados['id'];
    final titulo = dados['titulo'];
    final origem = dados['origem'];
    final destino = dados['destino'];
    if (id is! String || id.isEmpty || titulo is! String) return null;
    if (origem is! String || destino is! String || destino.trim().isEmpty) return null;
    final criadaEm = dados['criadaEm'] is String
        ? DateTime.tryParse(dados['criadaEm'] as String)
        : null;
    final expiraEm = dados['expiraEm'] is String
        ? DateTime.tryParse(dados['expiraEm'] as String)
        : null;
    if (criadaEm == null || expiraEm == null) return null;
    return TransferenciaTarefa(
      id: id,
      titulo: titulo,
      passoAtual: dados['passoAtual'] is num
          ? (dados['passoAtual'] as num).toInt().clamp(0, 9999)
          : 0,
      totalPassos: dados['totalPassos'] is num
          ? (dados['totalPassos'] as num).toInt().clamp(0, 9999)
          : 0,
      origem: origem,
      destino: destino.trim(),
      criadaEm: criadaEm,
      expiraEm: expiraEm,
      assinatura: dados['assinatura'] is String ? dados['assinatura'] as String : '',
    );
  }
}

/// Cria e assina uma transferência. Sem segredo não assina: devolve nulo.
TransferenciaTarefa? criarTransferenciaTarefa({
  required String id,
  required String titulo,
  required int passoAtual,
  required int totalPassos,
  required String origem,
  required String destino,
  required String segredo,
  DateTime? agora,
  Duration validade = const Duration(minutes: validadeTransferenciaMinutos),
}) {
  if (id.trim().isEmpty || titulo.trim().isEmpty) return null;
  if (destino.trim().isEmpty || segredo.trim().isEmpty) return null;
  if (totalPassos < 1 || passoAtual < 0 || passoAtual > totalPassos) return null;
  final quando = agora ?? DateTime.now();
  final expira = quando.add(validade);
  final assinatura = assinaturaDeTransferencia(
    id: id,
    titulo: titulo,
    passoAtual: passoAtual,
    totalPassos: totalPassos,
    origem: origem,
    destino: destino,
    criadaEm: quando,
    expiraEm: expira,
    segredo: segredo,
  );
  return TransferenciaTarefa(
    id: id,
    titulo: titulo,
    passoAtual: passoAtual,
    totalPassos: totalPassos,
    origem: origem,
    destino: destino.trim(),
    criadaEm: quando,
    expiraEm: expira,
    assinatura: assinatura,
  );
}

/// Confere assinatura e prazo. Segredo vazio ou assinatura errada é recusado.
bool conferirTransferencia(
  TransferenciaTarefa transferencia, {
  required String segredo,
  required DateTime agora,
}) {
  if (segredo.trim().isEmpty || transferencia.assinatura.isEmpty) return false;
  if (!agora.isBefore(transferencia.expiraEm)) return false;
  final esperada = assinaturaDeTransferencia(
    id: transferencia.id,
    titulo: transferencia.titulo,
    passoAtual: transferencia.passoAtual,
    totalPassos: transferencia.totalPassos,
    origem: transferencia.origem,
    destino: transferencia.destino,
    criadaEm: transferencia.criadaEm,
    expiraEm: transferencia.expiraEm,
    segredo: segredo,
  );
  return _iguaisEmTempoConstante(esperada, transferencia.assinatura);
}

// ------------------------------------------------------- casa e rotinas

const limiteAcoesCena = 12;

/// Tipo de ação de uma cena da casa.
enum TipoAcaoCasa { luz, musica }

extension RotuloAcaoCasa on TipoAcaoCasa {
  String get rotulo => switch (this) {
        TipoAcaoCasa.luz => 'Luz',
        TipoAcaoCasa.musica => 'Música',
      };
}

/// Uma ação dentro de uma cena (ligar/desligar luz, tocar/parar música).
class AcaoCasa {
  const AcaoCasa({
    required this.tipo,
    required this.alvo,
    this.ligar = true,
  });

  final TipoAcaoCasa tipo;
  final String alvo;
  final bool ligar;

  Map<String, Object?> paraJson() => {
        'tipo': tipo.name,
        'alvo': alvo,
        'ligar': ligar,
      };

  static AcaoCasa? deJson(Object? dados) {
    if (dados is! Map) return null;
    final alvo = dados['alvo'];
    if (alvo is! String || alvo.trim().isEmpty) return null;
    final tipo = TipoAcaoCasa.values.firstWhere(
      (t) => t.name == dados['tipo'],
      orElse: () => TipoAcaoCasa.luz,
    );
    return AcaoCasa(tipo: tipo, alvo: alvo.trim(), ligar: dados['ligar'] != false);
  }
}

/// Cena da casa com regras claras: lista fechada de ações declaradas.
class CenaCasa {
  CenaCasa({
    required this.id,
    required this.nome,
    required List<AcaoCasa> acoes,
  }) : acoes = List<AcaoCasa>.unmodifiable(acoes);

  final String id;
  final String nome;
  final List<AcaoCasa> acoes;

  Map<String, Object?> paraJson() => {
        'id': id,
        'nome': nome,
        'acoes': acoes.map((a) => a.paraJson()).toList(),
      };

  static CenaCasa? deJson(Object? dados) {
    if (dados is! Map) return null;
    final id = dados['id'];
    final nome = dados['nome'];
    if (id is! String || id.isEmpty || nome is! String) return null;
    final bruto = dados['acoes'];
    final acoes = bruto is List
        ? bruto.map(AcaoCasa.deJson).whereType<AcaoCasa>().toList()
        : <AcaoCasa>[];
    return CenaCasa(id: id, nome: nome, acoes: acoes);
  }
}

String? validarCenaCasa(CenaCasa cena) {
  if (cena.id.trim().isEmpty) return 'A cena precisa de identificação.';
  if (cena.nome.trim().isEmpty) return 'A cena precisa de nome.';
  if (cena.acoes.isEmpty) return 'A cena está sem ações.';
  if (cena.acoes.length > limiteAcoesCena) {
    return 'A cena passa de $limiteAcoesCena ações.';
  }
  for (final acao in cena.acoes) {
    if (acao.alvo.trim().isEmpty) return 'Toda ação precisa de alvo.';
  }
  return null;
}

/// Cenas cujo nome aparece no pedido. Mais de uma significa ambiguidade:
/// quem chama não deve chutar.
List<CenaCasa> cenasQueCasam(String texto, List<CenaCasa> cenas) {
  final limpo = _normalizar(texto);
  if (limpo.isEmpty) return const <CenaCasa>[];
  return cenas.where((cena) {
    final nome = _normalizar(cena.nome);
    return nome.isNotEmpty && limpo.contains(nome);
  }).toList();
}

/// Resultado de pedir uma cena. Sem confirmação, nada é executado.
class ResultadoCena {
  const ResultadoCena({
    required this.executada,
    required this.cenaId,
    required this.motivo,
    required this.acoes,
  });

  final bool executada;
  final String cenaId;
  final String motivo;
  final List<AcaoCasa> acoes;
}

ResultadoCena executarCenaCasa(CenaCasa? cena, {required bool confirmado}) {
  if (cena == null) {
    return const ResultadoCena(
      executada: false,
      cenaId: '',
      motivo: 'nao_encontrada',
      acoes: <AcaoCasa>[],
    );
  }
  final erro = validarCenaCasa(cena);
  if (erro != null) {
    return ResultadoCena(
      executada: false,
      cenaId: cena.id,
      motivo: 'cena_invalida',
      acoes: const <AcaoCasa>[],
    );
  }
  if (!confirmado) {
    return ResultadoCena(
      executada: false,
      cenaId: cena.id,
      motivo: 'aguardando_confirmacao',
      acoes: cena.acoes,
    );
  }
  return ResultadoCena(
    executada: true,
    cenaId: cena.id,
    motivo: 'executada',
    acoes: cena.acoes,
  );
}

List<CenaCasa> cenasDeJson(String? bruto) {
  if (bruto == null || bruto.trim().isEmpty) return const <CenaCasa>[];
  try {
    final dados = jsonDecode(bruto);
    if (dados is! List) return const <CenaCasa>[];
    return dados.map(CenaCasa.deJson).whereType<CenaCasa>().toList();
  } catch (_) {
    return const <CenaCasa>[];
  }
}

String jsonDeCenas(List<CenaCasa> cenas) =>
    jsonEncode(cenas.map((c) => c.paraJson()).toList());

// ------------------------------------------------ plugins e habilidades

const limitePlugins = 12;
const limiteEscoposPlugin = 4;

/// Escopos que um plugin pode declarar. Fora desta lista, não registra.
const escoposPluginPermitidos = <String>[
  'ler_arquivos',
  'ler_notas',
  'ler_agenda',
  'ler_email',
  'pesquisar_web',
  'casa',
];

/// Plugin é só declaração: nome, descrição e escopos. Sem código embutido no
/// app — o conector novo vive fora e pede só os escopos que precisa.
class PluginHabilidade {
  const PluginHabilidade({
    required this.id,
    required this.nome,
    this.descricao = '',
    this.escopos = const <String>[],
    this.ativo = true,
  });

  final String id;
  final String nome;
  final String descricao;
  final List<String> escopos;
  final bool ativo;

  PluginHabilidade copiarCom({bool? ativo}) => PluginHabilidade(
        id: id,
        nome: nome,
        descricao: descricao,
        escopos: escopos,
        ativo: ativo ?? this.ativo,
      );

  Map<String, Object?> paraJson() => {
        'id': id,
        'nome': nome,
        'descricao': descricao,
        'escopos': escopos,
        'ativo': ativo,
      };

  static PluginHabilidade? deJson(Object? dados) {
    if (dados is! Map) return null;
    final id = dados['id'];
    final nome = dados['nome'];
    if (id is! String || id.isEmpty || nome is! String) return null;
    final escoposBrutos = dados['escopos'];
    final escopos = <String>[];
    if (escoposBrutos is List) {
      for (final bruto in escoposBrutos) {
        if (bruto is String && bruto.trim().isNotEmpty && !escopos.contains(bruto.trim())) {
          escopos.add(bruto.trim());
        }
      }
    }
    return PluginHabilidade(
      id: id,
      nome: nome,
      descricao: dados['descricao'] is String ? dados['descricao'] as String : '',
      escopos: escopos,
      ativo: dados['ativo'] != false,
    );
  }
}

String? validarPlugin(PluginHabilidade plugin) {
  if (!RegExp(r'^[a-z0-9][a-z0-9_-]{1,39}$').hasMatch(plugin.id)) {
    return 'A identificação do plugin deve ter de 2 a 40 letras minúsculas, '
        'números, hífen ou sublinhado.';
  }
  if (plugin.nome.trim().isEmpty) return 'O plugin precisa de nome.';
  if (plugin.nome.length > 80) return 'O nome do plugin passa de 80 caracteres.';
  if (plugin.escopos.isEmpty) return 'O plugin precisa declarar pelo menos um escopo.';
  if (plugin.escopos.length > limiteEscoposPlugin) {
    return 'O plugin passa de $limiteEscoposPlugin escopos.';
  }
  final vistos = <String>{};
  for (final escopo in plugin.escopos) {
    if (!escoposPluginPermitidos.contains(escopo)) {
      return 'Escopo não permitido: $escopo.';
    }
    if (!vistos.add(escopo)) return 'Escopo repetido: $escopo.';
  }
  return null;
}

/// Registra ou substitui um plugin pelo id, respeitando o limite. Plugin
/// inválido não entra e a lista atual volta igual.
List<PluginHabilidade> registrarPlugin(
  List<PluginHabilidade> atuais,
  PluginHabilidade novo,
) {
  if (validarPlugin(novo) != null) return List<PluginHabilidade>.unmodifiable(atuais);
  final existe = atuais.any((p) => p.id == novo.id);
  if (!existe && atuais.length >= limitePlugins) {
    return List<PluginHabilidade>.unmodifiable(atuais);
  }
  final lista = atuais.map((p) => p.id == novo.id ? novo : p).toList();
  if (!existe) lista.add(novo);
  return List<PluginHabilidade>.unmodifiable(lista);
}

/// Nulo quando o plugin pode usar o escopo; senão, explica o motivo.
String? motivoPluginSemAcesso(PluginHabilidade plugin, String escopo) {
  if (!plugin.ativo) return 'Plugin desativado.';
  if (!escoposPluginPermitidos.contains(escopo)) return 'Escopo fora da lista permitida.';
  if (!plugin.escopos.contains(escopo)) return 'O plugin não declarou este escopo.';
  return null;
}

bool pluginPodeAcessar(PluginHabilidade plugin, String escopo) =>
    motivoPluginSemAcesso(plugin, escopo) == null;

List<PluginHabilidade> pluginsAtivos(List<PluginHabilidade> plugins) =>
    plugins.where((p) => p.ativo).toList();

List<PluginHabilidade> pluginsDeJson(String? bruto) {
  if (bruto == null || bruto.trim().isEmpty) return const <PluginHabilidade>[];
  try {
    final dados = jsonDecode(bruto);
    if (dados is! List) return const <PluginHabilidade>[];
    return dados.map(PluginHabilidade.deJson).whereType<PluginHabilidade>().toList();
  } catch (_) {
    return const <PluginHabilidade>[];
  }
}

String jsonDePlugins(List<PluginHabilidade> plugins) =>
    jsonEncode(plugins.map((p) => p.paraJson()).toList());

// ------------------------------------------------ modelo local opcional

/// Onde a resposta foi gerada.
enum MotorResposta { local, nuvem, nenhum }

extension RotuloMotor on MotorResposta {
  String get rotulo => switch (this) {
        MotorResposta.local => 'Modelo local',
        MotorResposta.nuvem => 'Nuvem gratuita',
        MotorResposta.nenhum => 'Nenhum',
      };
}

/// Preferência de modelo local, quando o aparelho permitir.
class PoliticaModeloLocal {
  const PoliticaModeloLocal({
    this.preferirLocal = false,
    this.modeloLocal = '',
    this.disponivel = false,
    this.permiteNuvem = true,
  });

  final bool preferirLocal;
  final String modeloLocal;
  final bool disponivel;
  final bool permiteNuvem;

  Map<String, Object?> paraJson() => {
        'preferirLocal': preferirLocal,
        'modeloLocal': modeloLocal,
        'disponivel': disponivel,
        'permiteNuvem': permiteNuvem,
      };

  static PoliticaModeloLocal deJson(Object? dados) {
    if (dados is! Map) return const PoliticaModeloLocal();
    return PoliticaModeloLocal(
      preferirLocal: dados['preferirLocal'] == true,
      modeloLocal: dados['modeloLocal'] is String ? dados['modeloLocal'] as String : '',
      disponivel: dados['disponivel'] == true,
      permiteNuvem: dados['permiteNuvem'] != false,
    );
  }
}

/// Decisão de qual motor usar, com motivo honesto.
class DecisaoMotor {
  const DecisaoMotor({required this.motor, required this.motivo});

  final MotorResposta motor;
  final String motivo;
}

/// Escolhe o motor: local quando preferido e disponível (ou sem rede); nuvem
/// gratuita quando há rede; se nada serve, diz que não há motor — sem fingir.
DecisaoMotor decidirMotorResposta({
  required PoliticaModeloLocal politica,
  required bool precisaRaciocinio,
  required bool temRede,
}) {
  final localPronto =
      politica.disponivel && politica.modeloLocal.trim().isNotEmpty;
  if (politica.preferirLocal && localPronto && (!precisaRaciocinio || !temRede)) {
    return const DecisaoMotor(
      motor: MotorResposta.local,
      motivo: 'Modelo local preferido e disponível neste aparelho.',
    );
  }
  if (temRede && politica.permiteNuvem) {
    return const DecisaoMotor(
      motor: MotorResposta.nuvem,
      motivo: 'Provedor gratuito na nuvem com reserva automática.',
    );
  }
  if (localPronto) {
    return const DecisaoMotor(
      motor: MotorResposta.local,
      motivo: 'Sem nuvem: usando o modelo local disponível.',
    );
  }
  return const DecisaoMotor(
    motor: MotorResposta.nenhum,
    motivo: 'Sem rede e sem modelo local disponível neste aparelho.',
  );
}

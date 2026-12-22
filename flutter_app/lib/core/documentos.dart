/// Documentos locais do JARVIS — formato, busca por trecho e citações.
///
/// Dart puro: sem Flutter, sem plugin e sem rede. A extração de bytes (PDF,
/// DOCX, XLSX, CSV e TXT) fica em `services/documentos_extrator.dart`; aqui
/// ficam o modelo, os limites, a busca lexical nos trechos e a montagem das
/// mensagens enviadas ao provedor de IA.
library;

import 'dart:convert';

/// Formatos aceitos e o nome curto de cada um.
const formatosDocumento = <String, String>{
  'pdf': 'PDF',
  'docx': 'DOCX',
  'xlsx': 'XLSX',
  'csv': 'CSV',
  'txt': 'TXT',
};

/// Limite de tamanho do arquivo original (5 MB).
const limiteBytesDocumento = 5 * 1024 * 1024;

/// Limite de texto guardado por documento.
const limiteCaracteresDocumento = 120000;

/// Quantos documentos o cache local aceita.
const limiteDocumentos = 10;

/// Limite de texto somado entre todos os documentos guardados.
const limiteCaracteresCache = 500000;

/// Extensão aceita (sem ponto), ou nulo quando o formato não é suportado.
String? extensaoDocumento(String nome) {
  final limpo = nome.trim().toLowerCase();
  final ponto = limpo.lastIndexOf('.');
  if (ponto < 0 || ponto == limpo.length - 1) return null;
  final extensao = limpo.substring(ponto + 1);
  return formatosDocumento.containsKey(extensao) ? extensao : null;
}

String formatoDeNome(String nome) => extensaoDocumento(nome) ?? '';

String nomeSemExtensao(String nome) {
  final limpo = nome.trim();
  final ponto = limpo.lastIndexOf('.');
  return ponto > 0 ? limpo.substring(0, ponto) : limpo;
}

/// Valida o tamanho do arquivo antes de extrair qualquer coisa.
String? validarTamanhoDocumento(int bytes) {
  if (bytes <= 0) return 'O arquivo está vazio.';
  if (bytes > limiteBytesDocumento) {
    final mb = (bytes / (1024 * 1024)).toStringAsFixed(1).replaceAll('.', ',');
    return 'O arquivo tem $mb MB; o limite para leitura local é de 5 MB.';
  }
  return null;
}

String tamanhoLegivelDocumento(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) {
    return '${(bytes / 1024).toStringAsFixed(1).replaceAll('.', ',')} kB';
  }
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1).replaceAll('.', ',')} MB';
}

/// Pedaço citável de um documento: uma página de PDF, uma aba de planilha,
/// um bloco de linhas ou um trecho de DOCX.
class TrechoDocumento {
  const TrechoDocumento({
    required this.numero,
    required this.rotulo,
    required this.texto,
  });

  /// Número sequencial do trecho dentro do documento (1 em diante).
  final int numero;

  /// Como a fonte é citada: `p. 1`, `aba Gastos`, `linhas 1–40`.
  final String rotulo;
  final String texto;

  Map<String, Object?> paraJson() => {
        'numero': numero,
        'rotulo': rotulo,
        'texto': texto,
      };

  static TrechoDocumento? deJson(Object? bruto) {
    if (bruto is! Map) return null;
    final numero = bruto['numero'];
    final rotulo = bruto['rotulo'];
    final texto = bruto['texto'];
    if (numero is! int || numero < 1 || texto is! String) return null;
    return TrechoDocumento(
      numero: numero,
      rotulo: rotulo is String && rotulo.trim().isNotEmpty
          ? rotulo.trim()
          : 'trecho $numero',
      texto: texto,
    );
  }
}

/// Documento lido e guardado no aparelho. O conteúdo fica só neste aparelho.
class DocumentoLocal {
  DocumentoLocal({
    required this.id,
    required this.nome,
    required this.formato,
    required this.tamanhoBytes,
    required this.criadoEm,
    required List<TrechoDocumento> trechos,
    this.aviso = '',
  }) : trechos = List<TrechoDocumento>.unmodifiable(trechos);

  final String id;
  final String nome;

  /// `pdf`, `docx`, `xlsx`, `csv` ou `txt`.
  final String formato;
  final int tamanhoBytes;
  final DateTime criadoEm;
  final List<TrechoDocumento> trechos;

  /// Aviso honesto quando o texto foi cortado ou a leitura foi parcial.
  final String aviso;

  String get formatoLegivel => formatosDocumento[formato] ?? formato.toUpperCase();

  int get caracteres =>
      trechos.fold<int>(0, (soma, trecho) => soma + trecho.texto.length);

  bool get ehPlanilha => formato == 'csv' || formato == 'xlsx';

  String get textoCompleto => trechos
      .map((trecho) => '[${trecho.rotulo}]\n${trecho.texto}')
      .join('\n\n');

  Map<String, Object?> paraJson() => {
        'id': id,
        'nome': nome,
        'formato': formato,
        'tamanhoBytes': tamanhoBytes,
        'criadoEm': criadoEm.toIso8601String(),
        'trechos': trechos.map((trecho) => trecho.paraJson()).toList(),
        if (aviso.isNotEmpty) 'aviso': aviso,
      };

  static DocumentoLocal? deJson(Object? bruto) {
    if (bruto is! Map) return null;
    final id = bruto['id'];
    final nome = bruto['nome'];
    final formato = bruto['formato'];
    if (id is! String ||
        id.isEmpty ||
        nome is! String ||
        nome.trim().isEmpty ||
        formato is! String ||
        !formatosDocumento.containsKey(formato)) {
      return null;
    }
    final brutos = bruto['trechos'];
    if (brutos is! List) return null;
    final trechos =
        brutos.map(TrechoDocumento.deJson).whereType<TrechoDocumento>().toList();
    if (trechos.isEmpty) return null;
    final tamanho = bruto['tamanhoBytes'];
    final criado = DateTime.tryParse(bruto['criadoEm'] as String? ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0);
    return DocumentoLocal(
      id: id,
      nome: nome.trim(),
      formato: formato,
      tamanhoBytes: tamanho is int && tamanho >= 0 ? tamanho : 0,
      criadoEm: criado,
      trechos: trechos,
      aviso: bruto['aviso'] is String ? bruto['aviso'] as String : '',
    );
  }
}

List<DocumentoLocal> documentosDeJson(String? bruto) {
  if (bruto == null || bruto.isEmpty) return const [];
  try {
    final dados = jsonDecode(bruto);
    if (dados is! List) return const [];
    return dados.map(DocumentoLocal.deJson).whereType<DocumentoLocal>().toList();
  } catch (_) {
    return const [];
  }
}

String jsonDeDocumentos(List<DocumentoLocal> documentos) =>
    jsonEncode(documentos.map((doc) => doc.paraJson()).toList());

/// Resultado da leitura de um arquivo: documento pronto ou motivo da recusa.
class ResultadoLeituraDocumento {
  const ResultadoLeituraDocumento.ok(this.documento) : erro = null;
  const ResultadoLeituraDocumento.falha(this.erro) : documento = null;

  final DocumentoLocal? documento;
  final String? erro;

  bool get ok => documento != null;
}

/// Citação de um trecho local usada na resposta da conversa.
class CitacaoDocumento {
  const CitacaoDocumento({
    required this.documentoId,
    required this.documentoNome,
    required this.indiceDocumento,
    required this.trechoNumero,
    required this.rotulo,
    required this.trecho,
  });

  final String documentoId;
  final String documentoNome;

  /// Número 1-based do documento dentro da resposta (`Doc 1`).
  final int indiceDocumento;
  final int trechoNumero;
  final String rotulo;
  final String trecho;

  String get marca => 'Doc $indiceDocumento · $rotulo';

  Map<String, Object?> paraJson() => {
        'documentoId': documentoId,
        'documentoNome': documentoNome,
        'indiceDocumento': indiceDocumento,
        'trechoNumero': trechoNumero,
        'rotulo': rotulo,
        'trecho': trecho,
      };

  static CitacaoDocumento? deJson(Object? bruto) {
    if (bruto is! Map) return null;
    final id = bruto['documentoId'];
    final nome = bruto['documentoNome'];
    final indice = bruto['indiceDocumento'];
    final numero = bruto['trechoNumero'];
    final rotulo = bruto['rotulo'];
    final trecho = bruto['trecho'];
    if (id is! String ||
        id.isEmpty ||
        nome is! String ||
        nome.isEmpty ||
        indice is! int ||
        indice < 1 ||
        numero is! int ||
        numero < 1 ||
        rotulo is! String ||
        trecho is! String) {
      return null;
    }
    return CitacaoDocumento(
      documentoId: id,
      documentoNome: nome,
      indiceDocumento: indice,
      trechoNumero: numero,
      rotulo: rotulo,
      trecho: trecho,
    );
  }
}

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

String _normalizar(String texto) =>
    _semAcento(texto).replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();

const _vazias = <String>{
  'a', 'o', 'as', 'os', 'um', 'uma', 'de', 'do', 'da', 'dos', 'das', 'e',
  'em', 'no', 'na', 'nos', 'nas', 'para', 'por', 'com', 'que', 'qual',
  'quais', 'como', 'quando', 'onde', 'quem', 'porque', 'voce', 'seu', 'sua',
  'meu', 'minha', 'me', 'mostra', 'mostre', 'diga', 'dizer', 'fala', 'fale',
  'sobre', 'este', 'esta', 'isso', 'isto', 'tem', 'ha', 'foi', 'sao', 'ser',
  'mais', 'muito', 'pode', 'poderia', 'favor', 'jarvis', 'documento',
  'documentos', 'arquivo', 'arquivos', 'pdf', 'docx', 'xlsx', 'csv', 'txt',
  'planilha', 'planilhas', 'texto', 'conteudo', 'local', 'locais',
};

const _genericosDeNome = <String>{
  'documento', 'documentos', 'arquivo', 'arquivos', 'proposta', 'propostas',
  'contrato', 'contratos', 'relatorio', 'relatorios', 'planilha', 'planilhas',
};

List<String> _termosDe(String consulta) {
  final base = <String>{};
  for (final t in _normalizar(consulta).split(' ')) {
    if (t.length < 3 || _vazias.contains(t)) continue;
    base.add(t);
    // Plural simples vira singular: “prazos” casa com “prazo”, “valores” com “valor”.
    if (t.length > 4 && t.endsWith('s')) base.add(t.substring(0, t.length - 1));
  }
  final lista = base.toList()..sort();
  return lista;
}

const _termosDeDocumento = <String>[
  'documento',
  'documentos',
  'arquivo',
  'arquivos',
  'pdf',
  'pdfs',
  'docx',
  'xlsx',
  'planilha',
  'planilhas',
  'contrato',
  'contratos',
  'proposta',
  'propostas',
];

bool mencionaDocumento(String texto) {
  final limpo = _normalizar(texto);
  for (final termo in _termosDeDocumento) {
    if (RegExp('\\b$termo\\b').hasMatch(limpo)) return true;
  }
  return false;
}

enum TipoPedidoDocumento { resumir, comparar, perguntar }

class PedidoDocumento {
  const PedidoDocumento({
    required this.tipo,
    required this.consulta,
    required this.textoOriginal,
  });

  final TipoPedidoDocumento tipo;
  final String consulta;
  final String textoOriginal;
}

final _verboResumir =
    RegExp(r'\b(resuma|resumir|resume|resumo|sintetize|sintetizar|sintese)\b');
final _verboComparar = RegExp(
    r'\b(compare|comparar|compara|comparacao|diferenca|diferencas|mudou|mudancas|versus|vs)\b');
final _verboLer = RegExp(
    r'\b(leia|ler|le|analise|analisar|analisa|explique|explicar|responda|responder|responde|busque|buscar|procure|procurar|pergunte|perguntar)\b');
final _pergunta = RegExp(
    r'^(\s*)(qual|quais|quanto|quantos|quanta|quantas|quando|onde|quem|como|por que|porque|o que|que)\b');
final _referencia = RegExp(
    r'\b(no|nos|do|dos|deste|deste|destes|nesse|nesses|desse|desses|meu|meus|minha|minhas|este|estes|esse|esses)\s+(documento|documentos|arquivo|arquivos|pdf|docx|xlsx|planilha|planilhas|contrato|proposta)\b');
final _pedeResposta = RegExp(
    r'\b(o que diz|o que fala|o que consta|o que tem|quais sao|quais os|quais as|me diga|me diz|resuma|resumir|compare|comparar)\b');

/// Reconhece um pedido sobre documentos locais.
///
/// Com [temDocumentos] falso, só age quando a frase cita documento/arquivo e
/// tem verbo ou pergunta clara — “o que é um documento?” não vira consulta.
/// Com documentos guardados, uma pergunta solta (“quais são os prazos?”)
/// também é tratada como pergunta sobre eles, que é o fluxo esperado depois
/// de importar um arquivo.
PedidoDocumento? pedidoDeDocumento(String texto, {bool temDocumentos = false}) {
  final original = texto.trim();
  if (original.length < 3) return null;
  final limpo = _normalizar(original);
  if (limpo.isEmpty) return null;
  final cita = mencionaDocumento(original);
  final temVerbo = _verboResumir.hasMatch(limpo) ||
      _verboComparar.hasMatch(limpo) ||
      _verboLer.hasMatch(limpo);
  final pergunta = original.endsWith('?') || _pergunta.hasMatch(limpo);
  final referencia = _referencia.hasMatch(limpo) || _pedeResposta.hasMatch(limpo);
  if (!temDocumentos) {
    if (!cita) return null;
    if (!temVerbo && !(pergunta && referencia)) return null;
  } else if (!cita && !pergunta) {
    // Com documentos guardados, só pergunta solta ou menção explícita vira
    // consulta: “resuma a conversa”, sem citar documento, não é sequestrada.
    return null;
  }
  TipoPedidoDocumento tipo;
  if (_verboComparar.hasMatch(limpo) ||
      RegExp(r'\bentre\b').hasMatch(limpo) &&
          RegExp(r'\b(documentos|arquivos|propostas|contratos|pdfs|planilhas)\b')
              .hasMatch(limpo)) {
    tipo = TipoPedidoDocumento.comparar;
  } else if (_verboResumir.hasMatch(limpo)) {
    tipo = TipoPedidoDocumento.resumir;
  } else {
    tipo = TipoPedidoDocumento.perguntar;
  }
  return PedidoDocumento(
    tipo: tipo,
    consulta: original,
    textoOriginal: original,
  );
}

/// Escolhe quais documentos guardados respondem ao pedido.
///
/// Nome citado na frase tem prioridade; sem nome, o plural ou “todos” pega os
/// mais recentes (até três), e a pergunta solta escolhe o documento que mais
/// casa com as palavras da pergunta. Nunca inventa documento que não existe.
List<DocumentoLocal> selecionarDocumentos(
  String texto,
  List<DocumentoLocal> documentos, {
  TipoPedidoDocumento tipo = TipoPedidoDocumento.perguntar,
}) {
  if (documentos.isEmpty) return const [];
  final limpo = _normalizar(texto);
  final bases = <String, String>{
    for (final doc in documentos)
      doc.id:
          _normalizar(nomeSemExtensao(doc.nome)),
  };
  // Nome inteiro na frase vale mais; depois, palavra exclusiva de um documento
  // (evita que “proposta” ou “contrato” escolha todos os parecidos).
  int pesoDoNome(DocumentoLocal doc) {
    final base = bases[doc.id] ?? '';
    if (base.isEmpty) return 0;
    if (limpo.contains(base)) return 3;
    var pontos = 0;
    for (final token in base.split(' ')) {
      if (token.length < 4 || _genericosDeNome.contains(token)) continue;
      final compartilhado = bases.values.any(
          (outro) => outro != base && outro.split(' ').contains(token));
      if (!compartilhado && limpo.contains(token)) pontos++;
    }
    return pontos;
  }

  final pesos = {for (final doc in documentos) doc.id: pesoDoNome(doc)};
  final maiorPeso = pesos.values.fold<int>(0, (a, b) => a > b ? a : b);
  final citados = maiorPeso == 0
      ? <DocumentoLocal>[]
      : documentos.where((doc) => pesos[doc.id] == maiorPeso).toList();
  if (citados.isNotEmpty) {
    if (tipo == TipoPedidoDocumento.comparar && citados.length >= 2) {
      return citados.take(2).toList();
    }
    return citados;
  }
  final plural = RegExp(r'\b(documentos|arquivos|todos|todas|planilhas|propostas|contratos)\b')
      .hasMatch(limpo);
  if (tipo == TipoPedidoDocumento.comparar) {
    if (documentos.length < 2) return documentos;
    return documentos.take(2).toList();
  }
  if (plural) return documentos.take(3).toList();
  if (tipo == TipoPedidoDocumento.resumir) return [documentos.first];
  // Pergunta sem nome: fica com o documento que mais cita os termos da pergunta.
  final termos = _termosDe(texto);
  if (termos.isNotEmpty) {
    DocumentoLocal? melhor;
    var melhorPontos = 0;
    for (final doc in documentos) {
      var pontos = 0;
      for (final trecho in doc.trechos) {
        final corpo = _normalizar(trecho.texto);
        for (final termo in termos) {
          if (corpo.contains(termo)) pontos++;
        }
      }
      if (pontos > melhorPontos) {
        melhor = doc;
        melhorPontos = pontos;
      }
    }
    if (melhor != null) return [melhor];
  }
  return [documentos.first];
}

class ContextoDocumentos {
  const ContextoDocumentos({
    required this.texto,
    required this.citacoes,
    required this.documentos,
    required this.semCorrespondencia,
    this.caracteres = 0,
  });

  final String texto;
  final List<CitacaoDocumento> citacoes;
  final List<DocumentoLocal> documentos;

  /// Verdadeiro quando nenhuma palavra da pergunta apareceu nos trechos.
  final bool semCorrespondencia;
  final int caracteres;

  bool get vazio => texto.isEmpty || citacoes.isEmpty;
}

String _recorte(String texto, int limite) {
  final limpo = texto.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (limpo.length <= limite) return limpo;
  return '${limpo.substring(0, limite - 1).trimRight()}…';
}

/// Seleciona os trechos mais ligados à consulta e monta o contexto citável.
ContextoDocumentos montarContextoDocumentos(
  List<DocumentoLocal> documentos,
  String consulta, {
  TipoPedidoDocumento tipo = TipoPedidoDocumento.perguntar,
  int orcamento = 6000,
}) {
  if (documentos.isEmpty) {
    return const ContextoDocumentos(
      texto: '',
      citacoes: [],
      documentos: [],
      semCorrespondencia: false,
    );
  }
  final termos = _termosDe(consulta);
  final escolhidos = <({int indiceDoc, DocumentoLocal doc, TrechoDocumento trecho, int pontos})>[];
  for (var i = 0; i < documentos.length; i++) {
    final doc = documentos[i];
    final pontuados = <({TrechoDocumento trecho, int pontos, int ordem})>[];
    for (var j = 0; j < doc.trechos.length; j++) {
      final trecho = doc.trechos[j];
      var pontos = 0;
      if (termos.isNotEmpty) {
        final corpo = _normalizar('${trecho.rotulo} ${trecho.texto}');
        for (final termo in termos) {
          if (corpo.contains(termo)) pontos++;
        }
      }
      pontuados.add((trecho: trecho, pontos: pontos, ordem: j));
    }
    if (tipo == TipoPedidoDocumento.resumir) {
      // Resumo: começo de cada documento, em ordem; o resto só se sobrar espaço.
      final limiteDoc = documentos.length > 1 ? 2 : 4;
      for (final p in pontuados.take(limiteDoc)) {
        escolhidos.add(
            (indiceDoc: i + 1, doc: doc, trecho: p.trecho, pontos: p.pontos));
      }
      continue;
    }
    pontuados.sort((a, b) {
      final porPontos = b.pontos.compareTo(a.pontos);
      return porPontos != 0 ? porPontos : a.ordem.compareTo(b.ordem);
    });
    final comTexto = pontuados.where((p) => p.pontos > 0).toList();
    final limiteDoc = tipo == TipoPedidoDocumento.comparar
        ? (documentos.length > 1 ? 2 : 3)
        : 3;
    final usar = comTexto.isNotEmpty ? comTexto : pontuados;
    for (final p in usar.take(limiteDoc)) {
      escolhidos.add(
          (indiceDoc: i + 1, doc: doc, trecho: p.trecho, pontos: p.pontos));
    }
  }
  final semCorrespondencia = termos.isNotEmpty &&
      escolhidos.every((e) => e.pontos == 0) &&
      tipo != TipoPedidoDocumento.resumir;

  // Comparação: intercala os documentos para os dois lados aparecerem juntos.
  if (tipo == TipoPedidoDocumento.comparar && escolhidos.length > 1) {
    escolhidos.sort((a, b) {
      final porDoc = a.indiceDoc.compareTo(b.indiceDoc);
      return porDoc != 0 ? porDoc : a.trecho.numero.compareTo(b.trecho.numero);
    });
  } else if (tipo != TipoPedidoDocumento.resumir) {
    escolhidos.sort((a, b) => b.pontos.compareTo(a.pontos));
  }

  final partes = <String>[];
  final citacoes = <CitacaoDocumento>[];
  final usados = <DocumentoLocal>[];
  var total = 0;
  for (final e in escolhidos) {
    if (citacoes.length >= 6) break;
    final restante = orcamento - total;
    if (restante < 120 && citacoes.isNotEmpty) break;
    final limiteTrecho = restante < 600 ? restante - 60 : 1100;
    final trecho = _recorte(e.trecho.texto, limiteTrecho.clamp(80, 1100));
    final bloco = 'Documento ${e.indiceDoc}: ${e.doc.nome} (${e.doc.formatoLegivel})\n'
        '[Doc ${e.indiceDoc} · ${e.trecho.rotulo}]\n$trecho';
    partes.add(bloco);
    citacoes.add(CitacaoDocumento(
      documentoId: e.doc.id,
      documentoNome: e.doc.nome,
      indiceDocumento: e.indiceDoc,
      trechoNumero: e.trecho.numero,
      rotulo: e.trecho.rotulo,
      trecho: trecho,
    ));
    if (!usados.any((d) => d.id == e.doc.id)) usados.add(e.doc);
    total += bloco.length + 2;
  }
  final texto = partes.join('\n\n');
  return ContextoDocumentos(
    texto: texto,
    citacoes: citacoes,
    documentos: usados,
    semCorrespondencia: semCorrespondencia,
    caracteres: texto.length,
  );
}

const instrucaoDocumentos =
    'Você é o JARVIS Nova, assistente em português do Brasil. Responda usando '
    'SOMENTE os trechos dos documentos locais abaixo. Para cada informação, '
    'cite o documento e o trecho entre colchetes, exatamente como '
    '[Doc 1 · p. 3]. Se o trecho não tiver a resposta, diga com clareza o que '
    'não foi encontrado; não invente prazos, valores, linhas nem fatos. Em '
    'comparação, diga o que mudou e cite os dois lados. Em planilhas, conte '
    'apenas as células mostradas; não invente linhas. Seja direto e útil.';

List<Map<String, String>> montarMensagensDeDocumentos(
  PedidoDocumento pedido,
  ContextoDocumentos contexto,
) {
  final tipo = switch (pedido.tipo) {
    TipoPedidoDocumento.resumir => 'resumo',
    TipoPedidoDocumento.comparar => 'comparação',
    TipoPedidoDocumento.perguntar => 'pergunta',
  };
  return [
    {'role': 'system', 'content': instrucaoDocumentos},
    {
      'role': 'user',
      'content': 'Pedido: ${pedido.textoOriginal}\n'
          'Tipo: $tipo\n\n'
          'Documentos locais (use apenas eles):\n\n${contexto.texto}',
    },
  ];
}

// --------------------------------------------------------------- tabelas

String _formatarNumero(double valor) {
  final inteiro = valor == valor.roundToDouble();
  final base = inteiro
      ? valor.round().toString()
      : valor.toStringAsFixed(2).replaceAll('.', ',');
  final partes = base.split(',');
  final negativo = partes.first.startsWith('-');
  final digitos = negativo ? partes.first.substring(1) : partes.first;
  final comMilhar = StringBuffer();
  for (var i = 0; i < digitos.length; i++) {
    if (i > 0 && (digitos.length - i) % 3 == 0) comMilhar.write('.');
    comMilhar.write(digitos[i]);
  }
  final corpo = partes.length > 1 ? '$comMilhar,${partes[1]}' : comMilhar.toString();
  return negativo ? '-$corpo' : corpo;
}

double? _numeroPtBr(String bruto) {
  var s = bruto.trim();
  if (s.isEmpty) return null;
  s = s.replaceAll(RegExp(r'R\$|\s'), '');
  s = s.replaceAll(RegExp(r'[^0-9,.\-+]'), '');
  if (s.isEmpty) return null;
  final temVirgula = s.contains(',');
  final temPonto = s.contains('.');
  if (temVirgula && temPonto) {
    // Formato brasileiro: ponto é milhar e vírgula é decimal.
    s = s.replaceAll('.', '').replaceAll(',', '.');
  } else if (temVirgula) {
    s = s.replaceAll(',', '.');
  } else if (temPonto) {
    final partes = s.split('.');
    // Dois pontos ou mais, ou três dígitos depois do último ponto: milhar.
    if (partes.length > 2 || (partes.last.length == 3 && partes.first.length <= 3)) {
      s = s.replaceAll('.', '');
    }
  }
  return double.tryParse(s);
}

String _separadorDeLinha(String texto) {
  final amostra = texto
      .split('\n')
      .where((l) => l.trim().isNotEmpty)
      .take(5)
      .join('\n');
  int contar(String sep) => sep.allMatches(amostra).length;
  final opcoes = <String, int>{
    '\t': contar('\t'),
    ';': contar(';'),
    ',': contar(','),
    '|': contar('|'),
  };
  var melhor = ';';
  var maior = 0;
  for (final entrada in opcoes.entries) {
    if (entrada.value > maior) {
      maior = entrada.value;
      melhor = entrada.key;
    }
  }
  return maior == 0 ? ';' : melhor;
}

List<String> _celulasDaLinha(String linha, String sep) {
  final bruto = sep == ';' || sep == ',' ? _dividirComAspas(linha, sep) : linha.split(sep);
  return bruto.map((c) => c.trim().replaceAll(RegExp(r'^"|"$'), '')).toList();
}

List<String> _dividirComAspas(String linha, String sep) {
  final saida = <String>[];
  final atual = StringBuffer();
  var dentro = false;
  for (var i = 0; i < linha.length; i++) {
    final c = linha[i];
    if (c == '"') {
      if (dentro && i + 1 < linha.length && linha[i + 1] == '"') {
        atual.write('"');
        i++;
      } else {
        dentro = !dentro;
      }
    } else if (c == sep && !dentro) {
      saida.add(atual.toString());
      atual.clear();
    } else {
      atual.write(c);
    }
  }
  saida.add(atual.toString());
  return saida;
}

/// Lê o primeiro trecho tabular do documento como linhas e colunas.
List<List<String>> _linhasDeTabela(DocumentoLocal doc) {
  final texto = doc.trechos.map((t) => t.texto).join('\n');
  final sep = _separadorDeLinha(texto);
  final linhas = <List<String>>[];
  for (final linha in texto.split('\n')) {
    if (linha.trim().isEmpty) continue;
    final celulas = _celulasDaLinha(linha, sep);
    if (celulas.length > 1) linhas.add(celulas);
  }
  return linhas;
}

/// Resumo honesto de uma planilha CSV/XLSX: colunas e contas por coluna.
String? resumirPlanilha(DocumentoLocal doc, {int indice = 1}) {
  if (!doc.ehPlanilha) return null;
  final linhas = _linhasDeTabela(doc);
  if (linhas.isEmpty) {
    return 'Planilha “${doc.nome}”: não encontrei linhas com colunas para resumir.';
  }
  final largura = linhas
      .map((l) => l.length)
      .fold<int>(0, (maior, atual) => atual > maior ? atual : maior);
  final cabecalho = List<String>.generate(largura, (i) {
    final bruto = i < linhas.first.length ? linhas.first[i].trim() : '';
    return bruto.isEmpty ? 'Coluna ${i + 1}' : bruto;
  });
  final dados = linhas.skip(1).toList();
  final colunas = <String>[];
  for (var c = 0; c < largura; c++) {
    var preenchidas = 0;
    final numeros = <double>[];
    for (final linha in dados) {
      if (c >= linha.length) continue;
      final valor = linha[c].trim();
      if (valor.isEmpty) continue;
      preenchidas++;
      final numero = _numeroPtBr(valor);
      if (numero != null) numeros.add(numero);
    }
    final nome = cabecalho[c];
    if (numeros.isNotEmpty && preenchidas == numeros.length) {
      final soma = numeros.fold<double>(0, (s, v) => s + v);
      final media = soma / numeros.length;
      colunas.add('$nome ($preenchidas preenchidas; soma ${_formatarNumero(soma)}; '
          'média ${_formatarNumero(media)})');
    } else {
      colunas.add('$nome ($preenchidas preenchidas)');
    }
  }
  final linhasLegiveis = dados.where((l) => l.any((c) => c.trim().isNotEmpty)).length;
  return 'Planilha “${doc.nome}” [Doc $indice]: $linhasLegiveis linha(s) de dados e '
      '$largura coluna(s). Colunas: ${colunas.join('; ')}.';
}

/// Soma a coluna pedida quando a pergunta é claramente uma soma/total.
///
/// Só devolve algo quando acha a coluna pelo nome e há números nela; nunca
/// inventa linhas nem valores que não estão no texto extraído.
String? calcularTotalDeColuna(
  DocumentoLocal doc,
  String consulta, {
  int indice = 1,
}) {
  if (!doc.ehPlanilha) return null;
  final normal = _normalizar(consulta);
  if (!RegExp(r'\b(soma|somar|some|total|totais|quanto|quanta)\b')
      .hasMatch(normal)) {
    return null;
  }
  final linhas = _linhasDeTabela(doc);
  if (linhas.length < 2) return null;
  final largura = linhas
      .map((l) => l.length)
      .fold<int>(0, (maior, atual) => atual > maior ? atual : maior);
  final cabecalho = List<String>.generate(largura, (i) {
    final bruto = i < linhas.first.length ? linhas.first[i].trim() : '';
    return bruto.isEmpty ? 'Coluna ${i + 1}' : bruto;
  });
  int? coluna;
  for (var c = 0; c < largura; c++) {
    final nome = _normalizar(cabecalho[c]);
    if (nome.isEmpty) continue;
    final tokens = nome.split(' ').where((t) => t.length >= 3);
    if (tokens.any((t) => RegExp('\\b${RegExp.escape(t)}\\b').hasMatch(normal))) {
      coluna = c;
      break;
    }
  }
  if (coluna == null) return null;
  final numeros = <double>[];
  for (final linha in linhas.skip(1)) {
    if (coluna >= linha.length) continue;
    final numero = _numeroPtBr(linha[coluna]);
    if (numero != null) numeros.add(numero);
  }
  if (numeros.isEmpty) return null;
  final soma = numeros.fold<double>(0, (s, v) => s + v);
  return 'Na planilha “${doc.nome}” [Doc $indice], a coluna “${cabecalho[coluna]}” '
      'soma ${_formatarNumero(soma)} (${numeros.length} valor(es) numérico(s)).';
}

/// Resposta local quando não há provedor de IA: mostra os trechos lidos,
/// com a fonte de cada um, sem inventar resumo.
String respostaLocalDeDocumentos(
  PedidoDocumento pedido,
  ContextoDocumentos contexto, {
  String aviso = '',
}) {
  final partes = <String>[];
  final cabecalho = aviso.trim().isNotEmpty
      ? aviso.trim()
      : pedido.tipo == TipoPedidoDocumento.resumir
          ? 'Sem provedor de IA configurado; mostro os primeiros trechos dos documentos.'
          : pedido.tipo == TipoPedidoDocumento.comparar
              ? 'Sem provedor de IA configurado; mostro trechos dos dois lados para comparar.'
              : 'Sem provedor de IA configurado; mostro os trechos que encontrei.';
  partes.add(cabecalho);
  if (pedido.tipo == TipoPedidoDocumento.perguntar) {
    final vistos = <String>{};
    for (final doc in contexto.documentos) {
      if (!doc.ehPlanilha || !vistos.add(doc.id)) continue;
      final indice = contexto.citacoes
              .where((c) => c.documentoId == doc.id)
              .map((c) => c.indiceDocumento)
              .firstOrNull ??
          1;
      final total = calcularTotalDeColuna(doc, pedido.consulta, indice: indice);
      if (total != null) partes.add(total);
      final resumo = resumirPlanilha(doc, indice: indice);
      if (resumo != null) partes.add(resumo);
    }
  }
  if (contexto.semCorrespondencia) {
    partes.add('Não achei as palavras da pergunta nos trechos; '
        'mostro o começo do que foi lido.');
  }
  if (contexto.vazio) {
    partes.add('Não há trecho de documento local para responder a isso.');
    return partes.join('\n\n');
  }
  final limite = pedido.tipo == TipoPedidoDocumento.resumir ? 260 : 700;
  final porDoc = <int, int>{};
  for (final citacao in contexto.citacoes) {
    if (pedido.tipo == TipoPedidoDocumento.comparar) {
      final contagem = porDoc[citacao.indiceDocumento] ?? 0;
      if (contagem >= 2) continue;
      porDoc[citacao.indiceDocumento] = contagem + 1;
    }
    final trecho = _recorte(citacao.trecho, limite);
    partes.add('[${citacao.marca}] ${citacao.documentoNome}\n$trecho');
  }
  return partes.join('\n\n');
}

/// Texto com as citações locais no fim, para copiar ou compartilhar.
String textoComCitacoes(String texto, List<CitacaoDocumento> citacoes) {
  final limpo = texto.trim();
  if (citacoes.isEmpty) return limpo;
  final linhas = <String>[limpo, '', 'Documentos usados:'];
  final vistas = <String>{};
  for (final c in citacoes) {
    final chave = '${c.marca} ${c.documentoNome}';
    if (vistas.add(chave)) linhas.add('[${c.marca}] ${c.documentoNome}');
  }
  return linhas.join('\n');
}

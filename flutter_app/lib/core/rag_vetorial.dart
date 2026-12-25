/// RAG vetorial sobre a memória, em Dart puro.
///
/// Sem Flutter, sem rede e sem modelo de embeddings: este arquivo modela
/// chunks de memória, calcula vetores TF-IDF e busca por similaridade de
/// cosseno. É uma busca semântica aproximada, honesta sobre suas limitações.
library;

import 'dart:math' as math;

/// Um pedaço de memória indexado.
class ChunkMemoria {
  const ChunkMemoria({
    required this.id,
    required this.texto,
    this.vetor = const [],
    this.origem = '',
    this.peso = 1.0,
  });

  final String id;
  final String texto;
  final List<double> vetor;
  final String origem;
  final double peso;

  ChunkMemoria copiarCom({
    String? id,
    String? texto,
    List<double>? vetor,
    String? origem,
    double? peso,
  }) =>
      ChunkMemoria(
        id: id ?? this.id,
        texto: texto ?? this.texto,
        vetor: vetor ?? this.vetor,
        origem: origem ?? this.origem,
        peso: peso ?? this.peso,
      );

  Map<String, Object?> paraMapa() => <String, Object?>{
        'id': id,
        'texto': texto,
        'vetor': vetor.toList(),
        'origem': origem,
        'peso': peso,
      };

  static ChunkMemoria? deMapa(Object? bruto) {
    if (bruto is! Map) return null;
    final id = bruto['id']?.toString().trim() ?? '';
    final texto = bruto['texto']?.toString() ?? '';
    if (id.isEmpty || texto.trim().isEmpty) return null;
    final vetor = <double>[];
    final lista = bruto['vetor'];
    if (lista is List) {
      for (final v in lista) {
        if (v is num) vetor.add(v.toDouble());
      }
    }
    return ChunkMemoria(
      id: id,
      texto: texto,
      vetor: List.unmodifiable(vetor),
      origem: bruto['origem']?.toString() ?? '',
      peso: bruto['peso'] is num ? (bruto['peso'] as num).toDouble() : 1.0,
    );
  }
}

/// Resultado de uma busca.
class ResultadoBuscaSemantica {
  const ResultadoBuscaSemantica({
    required this.chunk,
    required this.similaridade,
  });

  final ChunkMemoria chunk;
  final double similaridade;

  Map<String, Object?> paraMapa() => <String, Object?>{
        'chunk': chunk.paraMapa(),
        'similaridade': similaridade,
      };
}

/// Tokeniza texto em palavras (minúsculas, sem acento básico, sem pontuação).
List<String> tokenizarRag(String texto) {
  final limpo = texto
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9à-ÿ\s]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (limpo.isEmpty) return const [];
  return limpo.split(' ').where((t) => t.length >= 2).toList();
}

/// Vocabulário ordenado (determinístico).
List<String> vocabularioRag(Iterable<String> textos) {
  final termos = <String>{};
  for (final t in textos) {
    for (final tok in tokenizarRag(t)) {
      termos.add(tok);
    }
  }
  final lista = termos.toList()..sort();
  return lista;
}

/// Frequência de termo em um texto.
Map<String, int> frequenciasRag(String texto) {
  final f = <String, int>{};
  for (final tok in tokenizarRag(texto)) {
    f[tok] = (f[tok] ?? 0) + 1;
  }
  return f;
}

/// IDF de um termo no corpus.
double idfRag(String termo, List<String> documentos) {
  if (documentos.isEmpty) return 0.0;
  var contendo = 0;
  for (final d in documentos) {
    if (tokenizarRag(d).contains(termo)) contendo++;
  }
  if (contendo == 0) return 0.0;
  return math.log((documentos.length + 1) / (contendo + 1)) + 1.0;
}

/// Vetor TF-IDF de um texto dado o vocabulário e o corpus.
List<double> vetorTfidfRag(
  String texto,
  List<String> vocabulario,
  List<String> corpus,
) {
  final freq = frequenciasRag(texto);
  final total = tokenizarRag(texto).length;
  final vetor = List<double>.filled(vocabulario.length, 0.0);
  if (total == 0) return vetor;
  for (var i = 0; i < vocabulario.length; i++) {
    final termo = vocabulario[i];
    final tf = (freq[termo] ?? 0) / total;
    final idf = idfRag(termo, corpus);
    vetor[i] = tf * idf;
  }
  return vetor;
}

/// Similaridade de cosseno entre dois vetores.
double similaridadeCosseno(List<double> a, List<double> b) {
  if (a.length != b.length || a.isEmpty) return 0.0;
  var produto = 0.0;
  var na = 0.0;
  var nb = 0.0;
  for (var i = 0; i < a.length; i++) {
    produto += a[i] * b[i];
    na += a[i] * a[i];
    nb += b[i] * b[i];
  }
  if (na == 0.0 || nb == 0.0) return 0.0;
  return produto / (math.sqrt(na) * math.sqrt(nb));
}

/// Indexa uma lista de textos em chunks com vetores TF-IDF.
List<ChunkMemoria> indexarChunksRag(
  List<({String id, String texto, String origem})> entradas,
) {
  if (entradas.isEmpty) return const [];
  final corpus = entradas.map((e) => e.texto).toList();
  final vocab = vocabularioRag(corpus);
  final saida = <ChunkMemoria>[];
  for (final e in entradas) {
    saida.add(ChunkMemoria(
      id: e.id,
      texto: e.texto,
      vetor: vetorTfidfRag(e.texto, vocab, corpus),
      origem: e.origem,
    ));
  }
  return List.unmodifiable(saida);
}

/// Busca semântica: retorna os top-k chunks mais similares à consulta.
List<ResultadoBuscaSemantica> buscarSemanticamenteRag(
  String consulta,
  List<ChunkMemoria> indice, {
  int topK = 5,
  double limiar = 0.0,
}) {
  if (indice.isEmpty || consulta.trim().isEmpty) return const [];
  // Reconstrói o vocabulário a partir dos chunks do índice.
  final corpus = indice.map((c) => c.texto).toList();
  final vocab = vocabularioRag([...corpus, consulta]);
  // Re-vetoriza consulta e chunks no mesmo vocabulário.
  final vetorConsulta = vetorTfidfRag(consulta, vocab, corpus);
  final resultados = <ResultadoBuscaSemantica>[];
  for (final chunk in indice) {
    final vetorChunk = vetorTfidfRag(chunk.texto, vocab, corpus);
    final sim = similaridadeCosseno(vetorConsulta, vetorChunk) * chunk.peso;
    if (sim >= limiar) {
      resultados.add(ResultadoBuscaSemantica(chunk: chunk, similaridade: sim));
    }
  }
  resultados.sort((a, b) => b.similaridade.compareTo(a.similaridade));
  if (topK > 0 && resultados.length > topK) {
    return resultados.sublist(0, topK);
  }
  return resultados;
}

/// Detecta pedido de busca semântica na memória.
bool pedidoDeBuscaSemanticaRag(String texto) {
  final limpo = texto.trim().toLowerCase();
  if (limpo.isEmpty) return false;
  final falaBuscar = RegExp(r'\b(buscar|procurar|pesquisar|encontrar|rag)\b')
      .hasMatch(limpo);
  final falaMemoria = RegExp(r'\b(memória|memoria|notas|documentos|conhecimento)\b')
      .hasMatch(limpo);
  return falaBuscar && falaMemoria;
}

/// Extrai a consulta da mensagem (remove palavras de comando).
String extrairConsultaRag(String texto) {
  var q = texto.trim();
  q = q.replaceAll(
      RegExp(r'\b(buscar|procurar|pesquisar|encontrar|na|no|memória|memoria|notas|documentos|conhecimento|rag)\b',
          caseSensitive: false),
      ' ');
  q = q.replaceAll(RegExp(r'\s+'), ' ').trim();
  return q.isEmpty ? texto.trim() : q;
}

/// Resumo dos resultados para fala.
String resumoBuscaSemanticaRag(List<ResultadoBuscaSemantica> resultados) {
  if (resultados.isEmpty) {
    return 'Nada relevante encontrado na memória.';
  }
  final linhas = <String>['Encontrei ${resultados.length} resultado(s):'];
  for (final r in resultados) {
    final pct = (r.similaridade * 100).toStringAsFixed(0);
    linhas.add('• ($pct%) ${r.chunk.texto}');
  }
  return linhas.join('\n');
}

// Aliases.
List<ChunkMemoria> indexar(List<({String id, String texto, String origem})> e) =>
    indexarChunksRag(e);
List<ResultadoBuscaSemantica> buscar(String q, List<ChunkMemoria> i, {int topK = 5}) =>
    buscarSemanticamenteRag(q, i, topK: topK);
bool pedido(String t) => pedidoDeBuscaSemanticaRag(t);
String consulta(String t) => extrairConsultaRag(t);
String resumo(List<ResultadoBuscaSemantica> r) => resumoBuscaSemanticaRag(r);
double cosseno(List<double> a, List<double> b) => similaridadeCosseno(a, b);
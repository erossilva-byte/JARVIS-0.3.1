// ignore_for_file: avoid_print

import '../lib/core/rag_vetorial.dart';

void main() {
  final chunks = indexar([
    (id: '1', texto: 'O gato dorme no sofá', origem: 'nota'),
    (id: '2', texto: 'Receita de bolo de chocolate', origem: 'nota'),
    (id: '3', texto: 'O cachorro late no quintal', origem: 'nota'),
  ]);
  assert(chunks.length == 3, 'indexar');

  final res = buscar('gato sofá', chunks, topK: 2);
  assert(res.isNotEmpty, 'busca');
  assert(res.first.chunk.id == '1', 'top1 gato');

  assert(similaridadeCosseno([1.0, 0.0], [1.0, 0.0]) == 1.0, 'cosseno');
  assert(tokenizarRag('Olá, mundo!').contains('mundo'), 'tokenizar');

  assert(pedidoDeBuscaSemanticaRag('buscar na memória gato'), 'pedido');
  assert(!pedidoDeBuscaSemanticaRag('oi'), 'nao pedido');

  final q = extrairConsultaRag('buscar na memória gato');
  assert(q.contains('gato'), 'consulta');

  assert(resumoBuscaSemanticaRag([]).contains('Nada'), 'resumo vazio');
  assert(resumoBuscaSemanticaRag(res).contains('resultado'), 'resumo');

  // roundtrip
  final m = chunks.first.paraMapa();
  final c = ChunkMemoria.deMapa(m);
  assert(c != null && c.id == '1', 'roundtrip chunk');

  final rm = res.first.paraMapa();
  assert(rm['similaridade'] is num, 'roundtrip resultado');

  // alias
  assert(indexar([(id: 'x', texto: 'texto', origem: 'o')]).length == 1, 'alias indexar');
  assert(buscar('texto', indexar([(id: 'x', texto: 'texto', origem: 'o')])).isNotEmpty, 'alias buscar');
  assert(pedido('procurar na memória'), 'alias pedido');
  assert(cosseno([1.0], [1.0]) == 1.0, 'alias cosseno');
  print('ok — rag_vetorial: indexação, busca, cosseno e aliases');
}

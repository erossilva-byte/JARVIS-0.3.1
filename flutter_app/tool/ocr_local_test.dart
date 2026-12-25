// ignore_for_file: avoid_print

import '../lib/core/ocr_local.dart';

void main() {
  final b1 = BlocoOcr(texto: 'Olá', x: 0, y: 0, confianca: 0.9);
  final b2 = BlocoOcr(texto: 'Mundo', x: 0, y: 10, confianca: 0.8);
  final r = ResultadoOcr(texto: 'Olá\nMundo', blocos: [b1, b2], fonte: 'imagem');
  assert(r.temTexto, 'tem texto');
  assert(r.totalBlocos == 2, 'blocos');
  assert(limparTextoOcr('a\n\nb  ') == 'a\nb', 'limpar');
  assert(textoDosBlocos([b2, b1]) == 'Olá\nMundo', 'ordenar');
  assert(resumoOcr(r).contains('Olá'), 'resumo');
  assert((confiancaMediaOcr([b1, b2]) - 0.85).abs() < 0.001, 'confianca');
  assert(pedidoDeOcr('ler texto da imagem'), 'pedido');
  assert(pedidoDeOcrDeTela('ler a tela'), 'tela');
  // roundtrip
  final m = r.paraMapa();
  final rr = ResultadoOcr.deMapa(m);
  assert(rr != null && rr.totalBlocos == 2, 'roundtrip');
  final bm = b1.paraMapa();
  final br = BlocoOcr.deMapa(bm);
  assert(br != null && br.texto == 'Olá', 'bloco roundtrip');
  // alias
  assert(pedido('ocr agora'), 'alias pedido');
  assert(tela('ler a tela'), 'alias tela');
  print('ok — ocr_local: resultado, blocos, limpeza, resumo e aliases');
}

// ignore_for_file: avoid_print

import '../lib/core/exemplos_ilustrados.dart';

void main() {
  assert(exemplosIlustrados.isNotEmpty, 'catálogo vazio');
  assert(exemplosPorCategoria(CategoriaExemplo.circuito).isNotEmpty, 'circuitos');
  assert(exemplosPorCategoria(CategoriaExemplo.programacao).isNotEmpty, 'programação');

  final busca = buscarExemplos('led');
  assert(busca.isNotEmpty, 'busca led');

  final exemplo = exemploPorId('circuito-divisor-tensao');
  assert(exemplo != null, 'porId');
  assert(exemplo!.titulo.contains('Divisor'), 'titulo');

  assert(exemplosPorTag('led').isNotEmpty, 'porTag');
  assert(resumoExemplos().contains('Exemplos'), 'resumo');
  assert(ehPedidoDeExemplo('mostre exemplo de circuito led'), 'pedido');
  assert(responderExemplo('led').contains('LED') || responderExemplo('led').contains('led'), 'responder');
  assert(rotuloCategoria(CategoriaExemplo.circuito) == 'Circuito', 'rotulo');

  // Roundtrip mapa.
  final m = exemplo!.paraMapa();
  final r = ExemploIlustrado.deMapa(m);
  assert(r != null && r.id == exemplo!.id, 'roundtrip');

  // Alias.
  assert(exemplosCircuito().isNotEmpty, 'alias circuitos');
  assert(exemplosProgramacao().isNotEmpty, 'alias programacao');
  assert(buscar('led').isNotEmpty, 'alias buscar');
  assert(porId('circuito-led-resistor') != null, 'alias porId');
  assert(porTag('led').isNotEmpty, 'alias porTag');
  assert(resumo().contains('Exemplos'), 'alias resumo');
  assert(ehPedido('exemplo de programação blink'), 'alias ehPedido');
  assert(responder('blink').isNotEmpty, 'alias responder');
  assert(todos().length == exemplosIlustrados.length, 'alias todos');
  assert(total() == exemplosIlustrados.length, 'alias total');

  print('ok — exemplos_ilustrados: catálogo, busca, id, tag, resumo, pedido');
}

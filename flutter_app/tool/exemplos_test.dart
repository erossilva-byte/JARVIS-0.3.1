// ignore_for_file: avoid_print

import '../lib/core/exemplos.dart';

void main() {
  assert(exemplosIlustrados.isNotEmpty, 'catálogo vazio');
  assert(buscarExemplos('led').isNotEmpty, 'busca');
  assert(resumoExemplos().contains('Exemplos'), 'resumo');
  print('ok — exemplos');
}

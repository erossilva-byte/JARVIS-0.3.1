// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/orbita_puro.dart';

void main() {
  // paletas base
  assert(PALETAS_ORBITA.containsKey('idle'));
  assert(PALETAS_ORBITA['idle']!['prim'] == 0x06b6d4);
  assert(PALETAS_ORBITA.length == 6);

  // aliases
  final m = paletasOrbitaComAliases;
  assert(m['erro'] == m['error']);
  assert(m['ouvindo'] == m['listening']);
  assert(m['falando'] == m['speaking']);
  assert(m['pensando'] == m['thinking']);

  // paletaOrbita
  assert(paletaOrbita('idle') != null);
  assert(paletaOrbita('inexistente') == null);

  // movimento reduzido
  assert(detectarMovimentoReduzido() == false);
  assert(detectarMovimentoReduzido(matchMedia: () => true) == true);
  assert(detectarMovimentoReduzido(matchMedia: () => false) == false);
  bool threw = false;
  try {
    detectarMovimentoReduzido(matchMedia: () { throw Exception('x'); });
  } catch (_) {
    threw = true;
  }
  assert(!threw);
  assert(detectarMovimentoReduzido(matchMedia: () { throw Exception('x'); }) == false);

  print('ok orbita_puro');
}

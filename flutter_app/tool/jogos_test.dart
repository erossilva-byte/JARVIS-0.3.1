// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/jogos.dart';

void main() {
  assert(ehComandoJogo('jogar cs2') == true);
  assert(extrairJogo('jogar cs2') == 'cs2');
  assert(normalizarTextoJogos('Água') == 'agua');
  assert(jogosConhecidosJogos.isNotEmpty);
  print('ok jogos');
}

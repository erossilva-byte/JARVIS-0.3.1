// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/comandos_compostos.dart';

void main() {
  final d = dividirComandosCompostos('abre a visão e lê a tela');
  assert(d.length == 2);
  assert(ehCompostoComandosCompostos('abre a visão e lê a tela') == true);
  assert(fraseLocalComandosCompostos('ler-tela') == 'leia a tela');
  assert(fraseLocalComandosCompostos('xxx') == null);
  final c = classificarComandosCompostos('ler a tela');
  assert(c['comando'] == 'ler-tela');
  print('ok comandos_compostos');
}

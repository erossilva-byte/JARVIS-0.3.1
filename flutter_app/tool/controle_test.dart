// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/controle.dart';

void main() {
  assert(enderecoLocalControle('192.168.1.5') == true);
  assert(enderecoLocalControle('8.8.8.8') == false);
  final ped = conferirPedidoControle({'protocolo': 'jarvis/2', 'id': 'a' * 32, 'emitidoEm': 12345, 'acao': 'volume', 'argumentos': {'argumento': 'mudo'}});
  assert(ped.acao == 'volume');
  assert(perigosaControle('dormir') == true);
  assert(perigosaControle('volume') == false);
  print('ok controle');
}

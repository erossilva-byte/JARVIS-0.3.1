// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/privacidade.dart';

void main() {
  assert(formatarBytesPrivacidade(0) == '0 B');
  assert(formatarBytesPrivacidade(1024) == '1,0 KB');
  final r = resumoPrivacidade(<String, Object?>{'redeBytesDesdeInicio': 0, 'escutando': true});
  assert(r.contains('Nenhum byte'));
  assert(r.contains('escuta está ativa'));
  final r2 = resumoPrivacidade(<String, Object?>{'redeBytesDesdeInicio': -1});
  assert(r2.contains('não informou'));
  print('ok privacidade');
}

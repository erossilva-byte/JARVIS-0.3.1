// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/cofre_chaves.dart';

class _Safe {
  bool isEncryptionAvailable() => true;
  String encryptString(String v) => 'enc:$v';
  String decryptString(String v) => v.replaceFirst('enc:', '');
}

void main() {
  final ss = _Safe();
  final c = CofreChaves.emMemoria(safeStorage: ss);
  assert(c.disponivel() == true);
  assert((c.guardar({'nome': 'groq', 'valor': 'secret'})['ok']) == true);
  assert((c.ler({'nome': 'groq'})['valor']) == 'secret');
  assert((c.listar()['nomes'] as List).contains('groq'));
  assert(c.apagar({'nome': 'groq'})['removida'] == true);
  assert((c.ler({'nome': 'groq'})['valor']) == '');
  // invalid name
  assert(c.guardar({'nome': 'foo', 'valor': 'x'})['ok'] == false);
  print('ok cofre_chaves');
}

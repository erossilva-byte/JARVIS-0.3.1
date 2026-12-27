// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/seguranca_ferramentas.dart';

void main() {
  final u = urlSeguraSegurancaFerramentas('https://example.com/x');
  assert(u['ok'] == true);
  final u2 = urlSeguraSegurancaFerramentas('http://169.254.169.254/');
  assert(u2['ok'] == false);
  final u3 = urlSeguraSegurancaFerramentas('ftp://example.com');
  assert(u3['ok'] == false);

  final lim = criarLimitadorTaxaSegurancaFerramentas(capacidade: 2, janelaMs: 100000);
  assert(lim.permite('a') == true);
  assert(lim.permite('a') == true);
  assert(lim.permite('a') == false);

  final guarda = criarGuardaCicloSegurancaFerramentas(maxRepeticoes: 2, janelaMs: 100000);
  assert(guarda.verificar('f', <String, Object?>{'x': 1})['ok'] == true);
  assert(guarda.verificar('f', <String, Object?>{'x': 1})['ok'] == true);
  assert(guarda.verificar('f', <String, Object?>{'x': 1})['ok'] == false);

  assert(analisarIpSegurancaFerramentas('127.0.0.1')?['privado'] == true);
  assert(ehIpPrivadoSegurancaFerramentas('8.8.8.8') == false);
  print('ok seguranca_ferramentas');
}

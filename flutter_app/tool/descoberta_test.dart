// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/descoberta.dart';

void main() async {
  assert(codigoCurtoDescoberta('abcdef123456') == 'ABC-DEF');
  final an = lerAnuncioDescoberta('{"servico":"jarvis","tipo":"pareamento","nome":"cel","porta":8080,"impressao":"${'a' * 64}"}', '192.168.1.2');
  assert(an != null);
  assert(an!['nome'] == 'cel');
  final d = criarDescoberta(relogio: () => 1000);
  await d.iniciar();
  d.registrar(an);
  assert(d.listar().isNotEmpty);
  await d.fechar();
  assert(d.listar().isEmpty);
  print('ok descoberta');
}

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/programacao_base.dart';

void main() {
  assert(conceitosProgramacaoBase.length == 12);
  final r = buscarProgramacaoBase('variavel');
  assert(r['ok'] == true);
  final e = explicarProgramacaoBase('funcao');
  assert(e['ok'] == true && e['id'] == 'funcao');
  final l = listarProgramacaoBase();
  assert(l.length == 12);
  final t = porTagProgramacaoBase('basico');
  assert(t.isNotEmpty);
  print('ok programacao_base');
}

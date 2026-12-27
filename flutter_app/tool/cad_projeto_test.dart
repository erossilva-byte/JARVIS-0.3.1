// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/cad_projeto.dart';

void main() {
  assert(slugCadProjeto('Meu Projeto') == 'Meu-Projeto');
  final doc = {'nome': 'x', 'unidades': 'mm', 'objetos': [{'tipo': 'caixa', 'nome': 'a', 'posicao': [0,0,0], 'dimensoes': [10,10,10]}]};
  final p = problemasCadProjeto(doc);
  assert(p.isEmpty || p.every((e) => e['nivel'] == 'aviso') == true || p.any((e) => e['nivel'] == 'critico') == false);
  final v = validarCadProjeto(doc);
  assert(v['ok'] == true);
  final r = repararCadProjeto({'unidades': 'xx', 'objetos': [{'tipo': 'caixa', 'posicao': [1,2], 'dimensoes': [-1,0,0]}]});
  assert(r['ok'] == true || (r['correcoes'] as List).isNotEmpty);
  final s = gerarScadCadProjeto(doc);
  assert(s.contains('cube'));
  print('ok cad_projeto');
}

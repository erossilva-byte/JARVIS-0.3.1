// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/cad.dart';

void main() {
  // parse valid
  const txt = '{"formato":"CadSimu CAD","versao":1,"nome":"p","unidades":"mm","objetos":[{"tipo":"caixa","nome":"base","posicao":[0,0,0],"dimensoes":[10,20,30]}]}';
  final p = parseCad(txt);
  assert(p['ok'] == true, 'parse');
  final doc = p['doc'] as Map<String, dynamic>;
  assert(doc['nome'] == 'p');

  // validarObjeto invalid
  assert(validarObjetoCad({'tipo': 'caixa', 'dimensoes': [0, 1, 2]}, 0).isNotEmpty);

  // malha
  final m = malhaCad(doc);
  assert((m['vertices'] as List).isNotEmpty);
  assert((m['indices'] as List).isNotEmpty);

  // volumeArea/manifold
  final va = volumeAreaCad(m);
  assert(va['area'] is num);
  assert(manifoldCad(m) == true);

  // analisar
  final a = analisarCad(txt);
  assert(a['ok'] == true);
  assert((a['resumo'] as String).contains('objeto'));

  // netlist (no circuit)
  assert(netlistCad(doc) == '');

  // circuit parse
  const txt2 = '{"formato":"CadSimu CAD","versao":1,"nome":"c","unidades":"mm","objetos":[{"tipo":"caixa","dimensoes":[1,1,1]}],"circuito":{"componentes":[{"id":"R1","tipo":"resistor","valor":10},{"id":"V1","tipo":"fonte","valor":5}],"conexoes":[{"de":"R1.1","para":"V1.1"}]}}';
  final p2 = parseCad(txt2);
  assert(p2['ok'] == true);
  final nl = netlistCad(p2['doc'] as Map<String, dynamic>);
  assert(nl.contains('.end'));

  // simular
  final sim = simularCircuitoCad((p2['doc'] as Map)['circuito']);
  assert(sim['ok'] == true);

  // storage
  final store = MemoriaCadStore();
  final sv = salvarCad(store, 'teste', txt);
  assert(sv['ok'] == true);
  assert(listarCad(store).length == 1);
  final rd = lerCad(store, 'teste');
  assert(rd['ok'] == true);
  assert(apagarCad(store, 'teste')['ok'] == true);
  assert(listarCad(store).isEmpty);
  assert(apagarTudoCad(store)['ok'] == true);
  assert(espacoCad(store)['arquivos'] == 0);

  // exemplo
  final ex = exemploCad(nome: 'x');
  assert(ex['nome'] == 'x');

  // criar
  final c = criarCad({'nome': 'foo', 'tipo': 'esfera'});
  assert(c['nome'] == 'foo');

  print('ok cad');
}

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/visao_contexto.dart';

void main() {
  final ctx = novoContextoVisaoContexto();
  assert((ctx['objetos'] as List).isEmpty);
  final reg = registrarVisaoContexto(ctx, {'objetos': [{'nome': 'tenis', 'marca': 'nike', 'evidencia': ['logo']}], 'textoLegivel': 'size 42'});
  assert(reg['evidenciaSuficiente'] == true);
  final c = reg['contexto'] as Map<String, Object?>;
  assert((c['objetos'] as List).length == 1);
  final ip = intencaoPerguntaVisaoContexto('ele é bom para corrida?');
  assert(ip['ok'] == true);
  final r = resolverVisaoContexto(c, 'ele é bom?');
  assert(r['ok'] == true);
  final comp = compararVisaoContexto(c, 0, 0);
  // same object not found twice? actually filter by name returns first; comparing same index maybe same object -> diferencas empty
  print('ok visao_contexto');
}

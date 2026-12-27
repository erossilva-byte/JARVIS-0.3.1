// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/memoria_regras.dart';

void main() {
  final notas = <Map<String, Object?>>[
    <String, Object?>{'id': '1', 'titulo': 'Café', 'texto': 'gosto de café forte', 'tags': <String>['café'], 'atualizadoEm': 1000},
  ];
  final r = buscarNotasMemoriaRegras(notas, 'café');
  assert(r.isNotEmpty);
  final ctx = contextoRelevanteMemoriaRegras(notas, 'café', agora: 1000);
  assert((ctx['texto'] as String).contains('Café'));

  final md = escreverMarkdownMemoriaRegras(notas.first);
  assert(md.contains('Café'));
  final lido = lerMarkdownMemoriaRegras(md);
  assert(lido['titulo'].toString().contains('Café'));
  print('ok memoria_regras');
}

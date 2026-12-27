// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/memoria_sugestoes.dart';

void main() {
  assert(extrairMemoriaSugestoes('eu gosto de café').isNotEmpty);
  assert(extrairMemoriaSugestoes('qual é a hora?').isEmpty);
  final ms = criarSugestoesMemoria(armazenamento: null, maximo: 5, agora: () => 1000);
  final r = ms.sugerir('eu gosto de café');
  assert((r['adicionadas'] as List).isNotEmpty);
  assert(ms.listar().length == 1);
  final item = ms.listar().first;
  final a = ms.aceitar(item['id']);
  assert(a['ok'] == true);
  assert(ms.listar().isEmpty);
  print('ok memoria_sugestoes');
}

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/atualizacao_pc.dart';

void main() {
  assert(canonicoAtualizacaoPc({'b': 2, 'a': 1}) == '{"a":1,"b":2}');
  assert(versaoValidaAtualizacaoPc('1.2.3'));
  assert(compararVersoesAtualizacaoPc('2.0.0', '1.0.0') == 1);
  assert(compararVersoesAtualizacaoPc('1.0.0', '1.0.0') == 0);
  final vm = validarManifestoAtualizacaoPc({'app': appAtualizacaoPc, 'canal': 'estavel', 'versao': '1.0.0', 'arquivo': 'x.exe', 'tamanho': 10, 'sha256': 'a' * 64, 'data': '2024-01-01'});
  assert(vm['ok'] == true);
  final n = notasDaVersaoAtualizacaoPc('## 1.0.0\n- nota\n', '1.0.0');
  assert(n['ok'] == true);
  final p = planoDeAtualizacaoAtualizacaoPc({'ok': true, 'versao': '2.0.0', 'arquivo': 'x.exe'});
  assert((p['aplicar'] as List).isNotEmpty);
  print('ok atualizacao_pc');
}

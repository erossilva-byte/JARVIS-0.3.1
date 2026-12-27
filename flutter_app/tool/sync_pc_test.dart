// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/sync_pc.dart';

void main() async {
  assert(segredoDePareamento({'token': 'abc'}) == 'abc');
  final p = montarPacoteLocal({'memoria': []}, 'abc');
  final payload = p['payload'] as Map;
  assert(payload['origem'] == 'pc');
  final c = conciliarPayloadLocal({'memoria': []}, p['payload'] is Map ? Map<String, Object?>.from(p['payload'] as Map) : <String, Object?>{});
  assert(c is Map);
  // sincronizar throws without registro
  var threw = false;
  try { await sincronizarComCelular(null, {}); } catch (_) { threw = true; }
  assert(threw);
  print('ok sync_pc');
}

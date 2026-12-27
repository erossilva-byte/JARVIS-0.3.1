import 'package:jarvis_nova/core/wake_on_lan.dart';

void main() {
  assert(tamanhoPacote == 102);
  assert(repeticoes == 16);
  assert(portaPadrao == 9);
  assert(prefixo == 0xff);

  assert(normalizarMac('aa:bb:cc:dd:ee:ff') == 'AA:BB:CC:DD:EE:FF');
  assert(normalizarMac('AA-BB-CC-DD-EE-FF') == 'AA:BB:CC:DD:EE:FF');
  assert(normalizarMac('aabbccddeeff') == 'AA:BB:CC:DD:EE:FF');
  assert(normalizarMac('aabb.ccdd.eeff') == 'AA:BB:CC:DD:EE:FF');
  assert(!macValido(''));
  assert(!macValido('FF:FF:FF:FF:FF:FF'));
  assert(!macValido('00:00:00:00:00:00'));
  assert(!macValido('01:00:5E:00:00:01'));

  final pacote = montarPacoteMagico('AA:BB:CC:DD:EE:FF');
  assert(pacote.length == 102);
  assert(pacote[0] == 0xff && pacote[5] == 0xff);
  assert(pacote[6] == 0xaa && pacote[101] == 0xff);

  final hex = pacoteParaHex(pacote);
  assert(hex.length == 204);
  assert(hex == 'ffffffffffff' + 'aabbccddeeff' * 16);

  // MAC inválido lança.
  bool lancou = false;
  try {
    montarPacoteMagico('nao-e-mac');
  } catch (_) {
    lancou = true;
  }
  assert(lancou, 'deveria lançar');

  // Envio com emissor injetável (sem abrir socket de verdade).
  var chamou = false;
  var envio = enviarPacoteMagico('aa-bb-cc-dd-ee-ff',
      emitir: (bytes, broadcast, porta) {
    chamou = true;
    assert(bytes.length == 102);
    assert(broadcast == '255.255.255.255');
    assert(porta == portaPadrao);
    return true;
  });
  assert(envio.ok && envio.codigo.isEmpty && envio.bytes == 102);
  assert(envio.mac == 'AA:BB:CC:DD:EE:FF' && chamou);
  assert(envio.broadcast == '255.255.255.255' && envio.porta == 9);

  var chamadas = <String>[];
  envio = enviarPacoteMagico('AA:BB:CC:DD:EE:FF',
      broadcast: '192.168.0.255',
      porta: 7,
      emitir: (bytes, broadcast, porta) {
    chamadas.add('$broadcast:$porta');
    return true;
  });
  assert(envio.ok && envio.broadcast == '192.168.0.255' && envio.porta == 7);
  assert(chamadas.single == '192.168.0.255:7');

  chamou = false;
  envio = enviarPacoteMagico('AA:BB:CC:DD:EE:FF', emitir: (_, __, ___) {
    chamou = true;
    return false;
  });
  assert(!envio.ok && envio.codigo == 'falha-envio' && chamou);

  envio = enviarPacoteMagico('AA:BB:CC:DD:EE:FF',
      emitir: (_, __, ___) => throw StateError('rede caiu'));
  assert(!envio.ok && envio.codigo == 'falha-envio');
  assert(envio.erro.contains('rede caiu'));

  envio = enviarPacoteMagico('AA:BB:CC:DD:EE:FF');
  assert(!envio.ok && envio.codigo == 'sem-envio');

  chamou = false;
  envio = enviarPacoteMagico('01:00:5E:00:00:01', emitir: (_, __, ___) {
    chamou = true;
    return true;
  });
  assert(!envio.ok && envio.codigo == 'mac' && !chamou);

  envio = enviarPacoteMagico('AA:BB:CC:DD:EE:FF',
      broadcast: '300.1.1.1', emitir: (_, __, ___) => true);
  assert(!envio.ok && envio.codigo == 'broadcast');
  envio = enviarPacoteMagico('AA:BB:CC:DD:EE:FF',
      broadcast: '192.168.0', emitir: (_, __, ___) => true);
  assert(!envio.ok && envio.codigo == 'broadcast');
  envio = enviarPacoteMagico('AA:BB:CC:DD:EE:FF',
      porta: 0, emitir: (_, __, ___) => true);
  assert(!envio.ok && envio.codigo == 'porta');
  envio = enviarPacoteMagico('AA:BB:CC:DD:EE:FF',
      porta: 70000, emitir: (_, __, ___) => true);
  assert(!envio.ok && envio.codigo == 'porta');

  print('ok wake_on_lan');
}

// ignore_for_file: constant_identifier_names, curly_braces_in_flow_control_structures, prefer_if_null_operators
/// Wake-on-LAN — Dart puro.
///
/// Espelho do `wake_on_lan.js`: transforma um MAC em bytes do pacote mágico.
/// Quem envia o datagrama UDP (porta 9, broadcast) é a camada de plataforma.
library;

const tamanhoPacote = 102;
const repeticoes = 16;
const portaPadrao = 9;
const prefixo = 0xff;

const _macBroadcast = 'FFFFFFFFFFFF';
const _macZero = '000000000000';

String normalizarMac(Object? valor) {
  if (valor == null) return '';
  var bruto = valor.toString().trim().toUpperCase();
  if (bruto.isEmpty) return '';
  final hex = bruto.replaceAll(RegExp(r'[:.\-\s]'), '');
  if (!RegExp(r'^[0-9A-F]{12}$').hasMatch(hex)) return '';
  if (hex == _macBroadcast || hex == _macZero) return '';
  // Bit 0 do primeiro octeto é o bit de grupo: 1 = multicast.
  if ((int.parse(hex.substring(0, 2), radix: 16) & 1) == 1) return '';
  final partes = <String>[];
  for (var i = 0; i < hex.length; i += 2) {
    partes.add(hex.substring(i, i + 2));
  }
  return partes.join(':');
}

bool macValido(Object? valor) => normalizarMac(valor).isNotEmpty;

List<int> montarPacoteMagico(Object? mac) {
  final normalizado = normalizarMac(mac);
  if (normalizado.isEmpty) {
    throw ArgumentError('Endereço MAC inválido para Wake-on-LAN: ${mac ?? ''}. '
        'Use um MAC unicast, por exemplo AA:BB:CC:DD:EE:FF.');
  }
  final bytesMac = normalizado.split(':').map((p) => int.parse(p, radix: 16)).toList();
  final pacote = List<int>.filled(tamanhoPacote, 0);
     for (var i = 0; i < 6; i++) { pacote[i] = prefixo; }
  var pos = 6;
  for (var r = 0; r < repeticoes; r++) {
         for (var j = 0; j < 6; j++) { pacote[pos++] = bytesMac[j]; }
  }
  return pacote;
}

String pacoteParaHex(List<int>? pacote) {
  if (pacote == null) return '';
  final saida = StringBuffer();
  for (final b in pacote) {
    saida.write(b.toRadixString(16).padLeft(2, '0'));
  }
  return saida.toString();
}

final _ipv4Re = RegExp(
    r'^(25[0-5]|2[0-4]\d|1\d\d|[1-9]?\d)(\.(25[0-5]|2[0-4]\d|1\d\d|[1-9]?\d)){3}$');

/// Resultado do envio do pacote mágico (espelho do JS `enviarPacoteMagico`).
class ResultadoEnvioWol {
  const ResultadoEnvioWol({
    required this.ok,
    required this.codigo,
    required this.erro,
    required this.mac,
    required this.broadcast,
    required this.porta,
    required this.bytes,
  });

  final bool ok;
  final String codigo;
  final String erro;
  final String mac;
  final String broadcast;
  final int porta;
  final int bytes;
}

ResultadoEnvioWol _falhaEnvio(String codigo, String erro) => ResultadoEnvioWol(
    ok: false,
    codigo: codigo,
    erro: erro,
    mac: '',
    broadcast: '',
    porta: 0,
    bytes: 0);

/// Monta o pacote e entrega ao emissor informado, sem abrir socket aqui.
/// `emitir(bytes, broadcast, porta)` devolve `true` quando enviou.
ResultadoEnvioWol enviarPacoteMagico(
  Object? mac, {
  bool Function(List<int> bytes, String broadcast, int porta)? emitir,
  String broadcast = '255.255.255.255',
  int porta = portaPadrao,
}) {
  final normalizado = normalizarMac(mac);
  if (normalizado.isEmpty) {
    return _falhaEnvio('mac',
        'Endereço MAC inválido para Wake-on-LAN: ${mac ?? ''}. Use um MAC unicast, por exemplo AA:BB:CC:DD:EE:FF.');
  }
  final alvo = broadcast.trim();
  if (!_ipv4Re.hasMatch(alvo)) {
    return _falhaEnvio('broadcast', 'Endereço de broadcast IPv4 inválido: $alvo.');
  }
  if (porta < 1 || porta > 65535) {
    return _falhaEnvio('porta', 'Porta UDP inválida: use um inteiro de 1 a 65535.');
  }
  if (emitir == null) {
    return _falhaEnvio('sem-envio', 'Nenhum emissor UDP foi informado: o pacote não foi enviado.');
  }
  List<int> pacote;
  try {
    pacote = montarPacoteMagico(normalizado);
  } catch (e) {
    return _falhaEnvio('mac', e.toString());
  }
  bool enviado;
  try {
    enviado = emitir(pacote, alvo, porta);
  } catch (e) {
    return _falhaEnvio('falha-envio', 'Falha ao enviar o pacote: $e');
  }
  if (!enviado) {
    return _falhaEnvio('falha-envio',
        'O emissor não confirmou o envio do pacote de $tamanhoPacote bytes.');
  }
  return ResultadoEnvioWol(
      ok: true,
      codigo: '',
      erro: '',
      mac: normalizado,
      broadcast: alvo,
      porta: porta,
      bytes: tamanhoPacote);
}

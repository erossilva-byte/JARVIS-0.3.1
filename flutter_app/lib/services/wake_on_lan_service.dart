import 'dart:io';
import 'dart:typed_data';

import '../core/wake_on_lan.dart';

/// Wake-on-LAN ligado ao app (C5): envia o pacote mágico para ligar o PC
/// remotamente. Quem fornece o MAC é o pareamento (ou a configuração manual).
class WakeOnLanService {
  WakeOnLanService({this.porta = portaPadrao});

  final int porta;

  /// Envia o pacote mágico para o endereço de broadcast na rede local.
  /// Devolve true quando o datagrama foi enviado.
  Future<bool> ligarPc(String mac, {String broadcast = '255.255.255.255'}) async {
    montarPacoteMagico(mac); // MAC inválido continua lançando antes de abrir o socket
    final socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
    try {
      socket.broadcastEnabled = true;
      final envio = enviarPacoteMagico(mac,
          broadcast: broadcast,
          porta: porta,
          emitir: (bytes, endereco, p) {
            final pacote = Uint8List.fromList(bytes);
            return socket.send(pacote, InternetAddress(endereco), p) == pacote.length;
          });
      return envio.ok;
    } finally {
      socket.close();
    }
  }

  /// Valida e normaliza o MAC antes de tentar enviar.
  String normalizar(String mac) => normalizarMac(mac);

  bool macValido(String mac) => macValido(mac);
}

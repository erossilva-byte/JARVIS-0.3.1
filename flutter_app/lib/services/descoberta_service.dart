import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../core/anuncio.dart';

/// Anuncia o canal do celular na rede local enquanto o pareamento está aberto.
///
/// Sem isso, o PC precisa digitar o IP. O anúncio vai em UDP broadcast a cada
/// dois segundos, com nome, porta, versão e impressão do certificado. Quem
/// escuta não ganha confiança nenhuma com isso: o PC continua conferindo a
/// impressão no handshake TLS; o anúncio só evita digitação.
///
/// O anúncio para depois do pareamento: canal fechado não precisa se anunciar.
class DescobertaService {
  DescobertaService({
    this.porta = portaDescoberta,
    this.intervalo = const Duration(seconds: 2),
  });

  final int porta;
  final Duration intervalo;

  RawDatagramSocket? _soquete;
  Timer? _relogio;
  AnuncioDePareamento? _anuncio;

  bool get ativo => _soquete != null;

  /// Começa (ou atualiza) o anúncio. Erro de rede não derruba o pareamento:
  /// o código e o IP na tela continuam valendo.
  Future<void> anunciar(AnuncioDePareamento anuncio) async {
    _anuncio = anuncio;
    try {
      var soquete = _soquete;
      if (soquete == null) {
        soquete = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
        soquete.broadcastEnabled = true;
        _soquete = soquete;
      }
      _enviar();
      _relogio ??= Timer.periodic(intervalo, (_) => _enviar());
    } catch (_) {
      _soquete = null;
    }
  }

  void _enviar() {
    final anuncio = _anuncio;
    final soquete = _soquete;
    if (anuncio == null || soquete == null) return;
    try {
      soquete.send(
        utf8.encode(anuncio.paraTexto()),
        InternetAddress('255.255.255.255'),
        porta,
      );
    } catch (_) {
      // Rede sem broadcast (ou Wi-Fi dormindo): o anúncio é só conveniência.
    }
  }

  void parar() {
    _relogio?.cancel();
    _relogio = null;
    _anuncio = null;
    _soquete?.close();
    _soquete = null;
  }
}

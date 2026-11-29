import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/certificado.dart';
import 'package:jarvis_nova/core/controle_pc.dart';
import 'package:jarvis_nova/services/controle_pc_service.dart';

/// Servidor HTTPS de mentira com o certificado do PC de teste.
Future<HttpServer> _servidor(CertificadoDoCanal cert) async {
  final contexto = SecurityContext()
    ..useCertificateChainBytes(utf8.encode(cert.certificadoPem))
    ..usePrivateKeyBytes(utf8.encode(cert.chavePem));
  return HttpServer.bindSecure(InternetAddress.loopbackIPv4, 0, contexto);
}

void main() {
  test('controle só fala HTTPS e confere a impressão do PC', () async {
    final cert = gerarCertificadoDoCanal(nome: 'PC de teste');
    final servidor = await _servidor(cert);
    servidor.listen((pedido) async {
      pedido.response.headers.contentType = ContentType.json;
      pedido.response.write(jsonEncode({
        'ok': true,
        'id': 'abc',
        'resultado': 'volume aumentado',
      }));
      await pedido.response.close();
    });
    addTearDown(() => servidor.close(force: true));

    final credencial = CredencialDeControle(
      porta: servidor.port,
      token: 'a' * 64,
      certificado: cert.impressao,
    );
    final servico = ControlePcService(
      host: '127.0.0.1',
      credencial: credencial,
      relogio: () => DateTime.utc(2026, 11, 29, 12),
    );

    final resposta = await servico.executar(acaoDoPc('volume')!,
        argumento: 'aumentar');
    expect(resposta.ok, isTrue);
    expect(resposta.resultado, 'volume aumentado');

    // Certificado diferente do preso: o handshake cai e a tela explica.
    final outro = CredencialDeControle(
      porta: servidor.port,
      token: 'a' * 64,
      certificado: 'f' * 64,
    );
    final trocado = await ControlePcService(
      host: '127.0.0.1',
      credencial: outro,
      relogio: () => DateTime.utc(2026, 11, 29, 12),
    ).executar(acaoDoPc('volume')!, argumento: 'aumentar');
    expect(trocado.ok, isFalse);
    expect(trocado.erro, contains('certificado do PC mudou'));
  });

  test('credencial sem certificado não abre o canal', () async {
    final semImpressao = CredencialDeControle(
      porta: 47601,
      token: 'a' * 64,
      certificado: '',
    );
    expect(semImpressao.canalSeguro, isFalse);
    expect(semImpressao.codigoCurto, '');
    expect(credencialDeControleDe({
      'porta': 47601,
      'token': 'a' * 64,
    }), isNull, reason: 'pareamento antigo (sem TLS) não pode controlar o PC');

    final servico = ControlePcService(
      host: '127.0.0.1',
      credencial: semImpressao,
      relogio: () => DateTime.utc(2026, 11, 29, 12),
    );
    final resposta =
        await servico.executar(acaoDoPc('volume')!, argumento: 'aumentar');
    expect(resposta.ok, isFalse);
    expect(resposta.erro, contains('Pareie de novo'));
  });
}

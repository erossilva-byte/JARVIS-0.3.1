import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/certificado.dart';

void main() {
  test('gera certificado legível, com impressão estável e código curto', () {
    final cert = gerarCertificadoDoCanal(nome: 'JARVIS no celular');

    expect(cert.certificadoPem, contains('BEGIN CERTIFICATE'));
    expect(cert.certificadoPem, contains('END CERTIFICATE'));
    expect(cert.chavePem, contains('PRIVATE KEY'));
    expect(cert.impressao, matches(RegExp(r'^[0-9a-f]{64}$')));
    expect(cert.codigoCurto, matches(RegExp(r'^[0-9A-F]{3}-[0-9A-F]{3}$')));
    expect(impressaoDoPem(cert.certificadoPem), cert.impressao);
  });

  test('vai e volta do armazenamento sem perder a impressão', () {
    final cert = gerarCertificadoDoCanal(nome: 'JARVIS no celular');
    final relido = CertificadoDoCanal.deMapa(cert.paraMapa());

    expect(relido, isNotNull);
    expect(relido!.certificadoPem, cert.certificadoPem);
    expect(relido.chavePem, cert.chavePem);
    expect(relido.impressao, cert.impressao);
    expect(relido.codigoCurto, cert.codigoCurto);
  });

  test('arquivo torto ou adulterado não vira certificado', () {
    final cert = gerarCertificadoDoCanal(nome: 'JARVIS no celular');

    expect(CertificadoDoCanal.deMapa(null), isNull);
    expect(CertificadoDoCanal.deMapa('nada'), isNull);
    expect(CertificadoDoCanal.deMapa(<String, Object?>{}), isNull);
    expect(
      CertificadoDoCanal.deMapa({
        'certificado': cert.certificadoPem,
        'chave': cert.chavePem,
        'impressao': 'f' * 64,
      }),
      isNull,
      reason: 'impressão que não bate com o certificado precisa ser recusada',
    );
    expect(
      CertificadoDoCanal.deMapa({
        'certificado': cert.certificadoPem,
        'chave': '',
        'impressao': cert.impressao,
      }),
      isNull,
    );
  });

  test('impressão inválida, código curto e comparação', () {
    final cert = gerarCertificadoDoCanal(nome: 'JARVIS no celular');

    expect(impressaoDoPem('não é um pem'), '');
    expect(impressaoDoPem(''), '');
    expect(codigoCurtoDaImpressao('curta'), '');
    expect(codigoCurtoDaImpressao(''), '');
    expect(codigoCurtoDaImpressao(cert.impressao.toUpperCase()), cert.codigoCurto);

    expect(mesmaImpressao(cert.impressao, cert.impressao.toUpperCase()), isTrue);
    expect(mesmaImpressao(cert.impressao, 'f' * 64), isFalse);
    expect(mesmaImpressao(null, cert.impressao), isFalse);
    expect(mesmaImpressao('curta', 'curta'), isFalse);
  });
}

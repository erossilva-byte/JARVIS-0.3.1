/// Certificado do canal local — a identidade TLS do celular.
///
/// O canal celular ↔ PC era HTTP puro: o token viajava legível na rede. Com TLS,
/// cada aparelho tem um certificado autoassinado próprio, guardado no aparelho,
/// e o outro lado confere a **impressão** (SHA-256 do certificado) antes de
/// mandar qualquer segredo. Não há autoridade certificadora: a confiança vem de
/// parear e comparar o código curto nas duas telas.
///
/// Este arquivo é Dart puro (só `basic_utils` e `crypto`), então roda com
/// `dart run` nos testes do núcleo, sem Flutter.
library;

import 'dart:convert';

import 'package:basic_utils/basic_utils.dart';
import 'package:crypto/crypto.dart' as cripto;

/// Tamanho da chave RSA. 2048 bits é o mínimo aceito por navegadores e pelo
/// BoringSSL do Android, e gera em menos de um segundo no celular. Chave EC
/// seria mais rápida, mas o certificado do `basic_utils` em curva não é aceito
/// pelo `SecurityContext` do Dart (CANNOT_PARSE_LEAF_CERT).
const bitsDoCertificado = 2048;

/// Anos de validade. O certificado é local, sem revogação: se vencer, o app
/// gera outro e o pareamento pede confirmação de novo.
const validadeCertificadoDias = 3650;

/// Certificado + chave privada + impressão, prontos para servir TLS.
class CertificadoDoCanal {
  const CertificadoDoCanal({
    required this.certificadoPem,
    required this.chavePem,
    required this.impressao,
  });

  final String certificadoPem;
  final String chavePem;

  /// SHA-256 do certificado em hexadecimal minúsculo — a identidade que o
  /// outro lado prende no pareamento.
  final String impressao;

  /// Código curto para comparar nas duas telas: `A1B2-C3`.
  String get codigoCurto => codigoCurtoDaImpressao(impressao);

  Map<String, Object?> paraMapa() => {
        'certificado': certificadoPem,
        'chave': chavePem,
        'impressao': impressao,
      };

  /// Leitura tolerante: campo estranho vira `null` em vez de derrubar o app.
  static CertificadoDoCanal? deMapa(Object? dados) {
    if (dados is! Map) return null;
    final certificado = (dados['certificado'] ?? '').toString();
    final chave = (dados['chave'] ?? '').toString();
    if (certificado.isEmpty || chave.isEmpty) return null;
    final impressao = impressaoDoPem(certificado);
    if (impressao.isEmpty) return null;
    final gravada = (dados['impressao'] ?? '').toString().toLowerCase();
    // Impressão gravada que não bate com o certificado é sinal de arquivo
    // mexido: melhor recusar e gerar outro do que confiar no campo.
    if (gravada.isNotEmpty && gravada != impressao) return null;
    return CertificadoDoCanal(
      certificadoPem: certificado,
      chavePem: chave,
      impressao: impressao,
    );
  }
}

/// Gera um certificado autoassinado novo para este aparelho.
///
/// Chama o gerador de chave do `basic_utils`; é a única operação cara (alguns
/// milissegundos com curva de 256 bits). O resultado é gravado no aparelho, e
/// só se gera outro quando não existe ou quando venceu.
CertificadoDoCanal gerarCertificadoDoCanal({
  required String nome,
  List<String> sans = const ['jarvis.local'],
  int dias = validadeCertificadoDias,
  DateTime? agora,
}) {
  final par = CryptoUtils.generateRSAKeyPair(keySize: bitsDoCertificado);
  final privada = par.privateKey as RSAPrivateKey;
  final publica = par.publicKey as RSAPublicKey;
  final cn = nome.trim().isEmpty ? 'JARVIS no celular' : nome.trim();
  final csr = X509Utils.generateRsaCsrPem({'CN': cn}, privada, publica);
  final certificado = X509Utils.generateSelfSignedCertificate(
    privada,
    csr,
    dias,
    sans: sans,
    // Sem `keyUsage`: a codificação dessa extensão no `basic_utils` é recusada
    // pelo BoringSSL do Dart (CANNOT_PARSE_LEAF_CERT) na verificação do par.
    // SAN + uso estendido de servidor/cliente já dão o que o canal precisa.
    extKeyUsage: const [
      ExtendedKeyUsage.SERVER_AUTH,
      ExtendedKeyUsage.CLIENT_AUTH,
    ],
    notBefore: agora,
  );
  final chave = CryptoUtils.encodeRSAPrivateKeyToPem(privada);
  return CertificadoDoCanal(
    certificadoPem: certificado,
    chavePem: chave,
    impressao: impressaoDoPem(certificado),
  );
}

/// Impressão SHA-256 do certificado, em hexadecimal minúsculo.
///
/// Devolve string vazia quando o PEM não é um certificado legível — quem chama
/// trata como “sem canal seguro”, nunca como impressão válida.
String impressaoDoPem(String pem) {
  final corpo = pem
      .replaceAll(RegExp(r'-----[^-]+-----'), '')
      .replaceAll(RegExp(r'\s'), '');
  if (corpo.isEmpty) return '';
  late final List<int> der;
  try {
    der = base64.decode(corpo);
  } on FormatException {
    return '';
  }
  return impressaoDoDer(der);
}

/// Impressão a partir do DER — é o que o `X509Certificate` do `dart:io` expõe
/// (`der` existe; `sha256` não).
String impressaoDoDer(List<int> der) {
  if (der.isEmpty) return '';
  return cripto.sha256.convert(der).toString().toLowerCase();
}

/// Seis caracteres da impressão, para conferir nas duas telas.
String codigoCurtoDaImpressao(String impressao) {
  final limpa = impressao.replaceAll(RegExp(r'[^0-9a-fA-F]'), '').toUpperCase();
  if (limpa.length < 6) return '';
  return '${limpa.substring(0, 3)}-${limpa.substring(3, 6)}';
}

/// As duas impressões são do mesmo certificado?
bool mesmaImpressao(String? a, String? b) {
  final um = (a ?? '').replaceAll(RegExp(r'[^0-9a-fA-F]'), '').toLowerCase();
  final outro = (b ?? '').replaceAll(RegExp(r'[^0-9a-fA-F]'), '').toLowerCase();
  if (um.length != 64 || outro.length != 64) return false;
  return um == outro;
}

import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../core/certificado.dart';

/// Guarda o certificado TLS do celular entre aberturas do app.
///
/// Se o certificado mudasse a cada abertura, o PC recusaria o canal toda vez —
/// e recusar é o comportamento certo quando a identidade muda. Por isso ele é
/// gerado uma vez, gravado na pasta do app e reaproveitado. O arquivo é do
/// próprio app (não sai do aparelho) e guarda a chave privada junto: a pasta
/// privada do Android já é o cofre disponível para isso.
class CertificadoStore {
  CertificadoStore(this.arquivo);

  static const nomeArquivo = 'canal-certificado.json';

  final File arquivo;

  static Future<CertificadoStore> abrir() async {
    final pasta = await getApplicationSupportDirectory();
    return CertificadoStore(File('${pasta.path}/$nomeArquivo'));
  }

  /// O certificado gravado; `null` quando não existe ou está ilegível.
  CertificadoDoCanal? carregar() {
    try {
      if (!arquivo.existsSync()) return null;
      return CertificadoDoCanal.deMapa(jsonDecode(arquivo.readAsStringSync()));
    } catch (_) {
      return null;
    }
  }

  Future<bool> salvar(CertificadoDoCanal certificado) async {
    try {
      await arquivo.parent.create(recursive: true);
      final temporario = File('${arquivo.path}.tmp');
      await temporario.writeAsString(jsonEncode(certificado.paraMapa()));
      await temporario.rename(arquivo.path);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Lê o certificado do aparelho; gera e grava um novo quando não há.
  Future<CertificadoDoCanal> abrirOuGerar(
      {String nome = 'JARVIS no celular'}) async {
    final atual = carregar();
    if (atual != null) return atual;
    final novo = gerarCertificadoDoCanal(nome: nome);
    await salvar(novo);
    return novo;
  }
}

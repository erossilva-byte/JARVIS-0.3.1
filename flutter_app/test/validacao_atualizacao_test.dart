import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/validacao_atualizacao.dart';

String _ler(String caminho) {
  for (final arquivo in [File(caminho), File('../$caminho')]) {
    if (arquivo.existsSync()) return arquivo.readAsStringSync();
  }
  fail('não achei $caminho a partir de ${Directory.current.path}');
}

void main() {
  final assinatura = 'a' * 64;
  final outro = 'b' * 64;
  final sha = '0123456789abcdef' * 4;

  test('pacote com versão, assinatura e hash corretos é aceito', () {
    expect(
      problemaDoPacoteDeAtualizacao(
        versionCodeNovo: 240000,
        versionCodeInstalado: 230002,
        assinaturaNova: assinatura,
        assinaturaInstalada: assinatura,
        sha256Calculado: sha,
        sha256Publicado: sha,
      ),
      isNull,
    );
  });

  test('versionCode menor ou igual é recusado', () {
    expect(
      problemaDoPacoteDeAtualizacao(
        versionCodeNovo: 230002,
        versionCodeInstalado: 230002,
        assinaturaNova: assinatura,
        assinaturaInstalada: assinatura,
        sha256Calculado: sha,
        sha256Publicado: sha,
      ),
      contains('menor ou igual'),
    );
    expect(
      problemaDoPacoteDeAtualizacao(
        versionCodeNovo: 230001,
        versionCodeInstalado: 230002,
        assinaturaNova: assinatura,
        assinaturaInstalada: assinatura,
        sha256Calculado: sha,
        sha256Publicado: sha,
      ),
      contains('versionCode'),
    );
  });

  test('assinatura diferente é recusada mesmo com hash correto', () {
    expect(
      problemaDoPacoteDeAtualizacao(
        versionCodeNovo: 240000,
        versionCodeInstalado: 230002,
        assinaturaNova: outro,
        assinaturaInstalada: assinatura,
        sha256Calculado: sha,
        sha256Publicado: sha,
      ),
      contains('mesma assinatura'),
    );
  });

  test('hash divergente ou ausente é recusado', () {
    expect(
      problemaDoPacoteDeAtualizacao(
        versionCodeNovo: 240000,
        versionCodeInstalado: 230002,
        assinaturaNova: assinatura,
        assinaturaInstalada: assinatura,
        sha256Calculado: outro,
        sha256Publicado: sha,
      ),
      contains('SHA-256'),
    );
    expect(
      problemaDoPacoteDeAtualizacao(
        versionCodeNovo: 240000,
        versionCodeInstalado: 230002,
        assinaturaNova: assinatura,
        assinaturaInstalada: assinatura,
        sha256Calculado: sha,
        sha256Publicado: '',
      ),
      contains('SHA-256'),
    );
  });

  test('lê o hash do arquivo .sha256 publicado', () {
    expect(
      hashPublicadoDoArquivo('$sha  jarvis-nova-2.4.0-arm64.apk\n'),
      sha,
    );
    expect(hashPublicadoDoArquivo('sem hash'), isNull);
  });

  test('a ponte Kotlin aplica as mesmas travas antes de instalar', () {
    final kotlin = _ler('android/JarvisAtualizacao.kt');
    expect(kotlin, contains('GET_SIGNING_CERTIFICATES'));
    expect(kotlin, contains('assinaturasInstaladas'));
    expect(kotlin, contains('assinaturasDoApk'));
    expect(kotlin, contains('codigoDoApk'));
    expect(kotlin, contains('menor ou igual ao instalado'));
    expect(kotlin, contains('mesma assinatura do app instalado'));
    expect(kotlin, contains('problemaDoApk(destino)'));
    expect(kotlin, contains('problemaDoApk(apk)'));
  });
}

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/backup_cifra.dart';

void main() {
  // Custo baixo de propósito: o teste mede o contrato, não a força da senha.
  final cofre = CofreDeBackup(iteracoes: iteracoesMinimas);

  test('cifra e decifra o mesmo texto com a senha certa', () async {
    const original = '{"secoes":{"pessoas":[]},"conferencia":{}}';

    final envelope = await cofre.cifrar(original, 'senha-de-teste');
    final voltou = await cofre.decifrar(envelope, 'senha-de-teste');

    expect(voltou, original);
    expect(envelope.dados, isNot(contains('secoes')));
    expect(envelope.iteracoes, iteracoesMinimas);
    expect(base64Decode(envelope.sal), hasLength(16));
    expect(base64Decode(envelope.nonce), hasLength(12));
    expect(base64Decode(envelope.mac), hasLength(16));
  });

  test('dois backups da mesma senha não são iguais (sal e nonce novos)',
      () async {
    final a = await cofre.cifrar('mesmo texto', 'senha-de-teste');
    final b = await cofre.cifrar('mesmo texto', 'senha-de-teste');

    expect(a.sal, isNot(b.sal));
    expect(a.nonce, isNot(b.nonce));
    expect(a.dados, isNot(b.dados));
    expect(await cofre.decifrar(a, 'senha-de-teste'), 'mesmo texto');
    expect(await cofre.decifrar(b, 'senha-de-teste'), 'mesmo texto');
  });

  test('senha errada é recusada com recado claro', () async {
    final envelope = await cofre.cifrar('conteúdo', 'senha-de-teste');

    await expectLater(
      cofre.decifrar(envelope, 'outra-senha'),
      throwsA(isA<BackupProtegidoException>().having(
          (erro) => erro.mensagem, 'mensagem', contains('Senha incorreta'))),
    );
  });

  test('conteúdo adulterado não decifra (GCM confere a assinatura)', () async {
    final envelope = await cofre.cifrar('conteúdo', 'senha-de-teste');
    final bytes = base64Decode(envelope.dados);
    bytes[0] = bytes[0] ^ 0xFF;
    final adulterado = EnvelopeCifrado(
      iteracoes: envelope.iteracoes,
      sal: envelope.sal,
      nonce: envelope.nonce,
      dados: base64Encode(bytes),
      mac: envelope.mac,
    );

    await expectLater(
      cofre.decifrar(adulterado, 'senha-de-teste'),
      throwsA(isA<BackupProtegidoException>()),
    );
  });

  test('senha curta não cria backup', () async {
    await expectLater(
      cofre.cifrar('conteúdo', 'curta'),
      throwsA(isA<BackupProtegidoException>().having(
          (erro) => erro.mensagem, 'mensagem', contains('pelo menos 8'))),
    );
  });

  test('arquivo com custo de senha enfraquecido é recusado', () async {
    final envelope = await cofre.cifrar('conteúdo', 'senha-de-teste');
    final fraco = EnvelopeCifrado(
      iteracoes: 1000,
      sal: envelope.sal,
      nonce: envelope.nonce,
      dados: envelope.dados,
      mac: envelope.mac,
    );

    await expectLater(
      cofre.decifrar(fraco, 'senha-de-teste'),
      throwsA(isA<BackupProtegidoException>().having(
          (erro) => erro.mensagem, 'mensagem', contains('fora do aceito'))),
    );
  });

  test('o envelope do arquivo volta igual pelo mapa', () async {
    final envelope = await cofre.cifrar('conteúdo', 'senha-de-teste');
    final lido = EnvelopeCifrado.doMapa(envelope.paraMapa());

    expect(lido, isNotNull);
    expect(lido!.iteracoes, envelope.iteracoes);
    expect(lido.dados, envelope.dados);
    expect(await cofre.decifrar(lido, 'senha-de-teste'), 'conteúdo');
  });

  test('proteção de outro algoritmo não é aceita', () {
    expect(EnvelopeCifrado.doMapa(null), isNull);
    expect(
        EnvelopeCifrado.doMapa(<String, Object?>{
          'algoritmo': 'aes-128-cbc',
          'kdf': 'pbkdf2-sha256',
          'iteracoes': 120000,
          'sal': '',
          'nonce': '',
          'dados': '',
          'mac': '',
        }),
        isNull);
    expect(
        EnvelopeCifrado.doMapa(<String, Object?>{
          'algoritmo': algoritmoDeBackup,
          'kdf': kdfDeBackup,
          'iteracoes': 'muitas',
          'sal': '',
          'nonce': '',
          'dados': '',
          'mac': '',
        }),
        isNull);
  });
}

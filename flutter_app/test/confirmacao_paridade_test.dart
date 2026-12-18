import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/confirmacao.dart';

/// Lê um arquivo do repositório a partir do pacote Flutter.
String _ler(String caminho) {
  for (final arquivo in [File(caminho), File('../$caminho')]) {
    if (arquivo.existsSync()) return arquivo.readAsStringSync();
  }
  fail('não achei $caminho a partir de ${Directory.current.path}');
}

/// Itens de um `listOf("…")` do Kotlin, pela constante.
Set<String> _listaKotlin(String fonte, String marcador) {
  final inicio = fonte.indexOf(marcador);
  expect(inicio, greaterThanOrEqualTo(0),
      reason: 'a constante $marcador sumiu do Kotlin');
  final fim = fonte.indexOf(')', inicio);
  final bloco = fonte.substring(inicio, fim);
  return RegExp('"([^"]+)"').allMatches(bloco).map((m) => m.group(1)!).toSet();
}

void main() {
  final kotlin = _ler('android/JarvisConfirmacao.kt');
  final aparelho = _ler('android/JarvisAparelho.kt');
  final mensagens = _ler('android/JarvisMensagens.kt');
  final envio = _ler('android/JarvisEnvioSemToque.kt');
  final sistema = _ler('tool/prepare_android_sistema.py');
  final kws = _ler('tool/prepare_android_kws.py');

  test('os pacotes de telefone são os mesmos do segundo plano', () {
    expect(_listaKotlin(kotlin, 'val PACOTES_DE_CHAMADA = listOf('),
        pacotesDeChamada.toSet());
  });

  test('os sinais de chamada são os mesmos do segundo plano', () {
    expect(_listaKotlin(kotlin, 'val SINAIS_DE_CHAMADA = listOf('),
        sinaisDeChamada.toSet());
  });

  test('o APK declara a permissão de ligar nos dois preparadores', () {
    expect(sistema, contains('android.permission.CALL_PHONE'));
    expect(kws, contains('android.permission.CALL_PHONE'));
    // Declarada não basta: o preparador confere no manifesto final, e a
    // confirmação por leitura precisa ser copiada junto com o resto.
    expect(sistema, contains('"JarvisConfirmacao.kt"'));
    expect(sistema, contains('ANDROID / "JarvisConfirmacao.kt"'));
  });

  test('a ligação avisa o Flutter quando discou', () {
    expect(aparelho, contains('"discando" to true'));
    expect(aparelho, contains('"numero" to numero'));
    // Pedir a permissão guarda a ligação: o popup com "permitir" disca.
    expect(aparelho, contains('ligacaoEsperandoPermissao'));
  });

  test('o segundo plano confirma a ligação pela tela', () {
    final mensagens = _ler('android/JarvisMensagens.kt');
    expect(mensagens, contains('JarvisConfirmacao.chamada()'));
    expect(mensagens, contains('JarvisConfirmacao.frase('));
    // Contato salvo sem número tem resposta própria, não "não achei".
    expect(mensagens, contains('não tem telefone salvo'));
    expect(aparelho, contains('não tem telefone salvo'));
  });

  test('a busca de música toca o primeiro resultado', () {
    expect(sistema, contains('ANDROID / "JarvisBuscaNaTela.kt"'));
    expect(sistema, contains('"JarvisBuscaNaTela.kt"'));
    expect(aparelho, contains('JarvisBuscaNaTela.tocarPrimeiroResultado('));
    expect(aparelho, contains('spotify:search:'));
    // A conferência de faixa do Dart espelha a do Kotlin, que ouve a sessão.
    expect(aparelho, contains('private fun confereFaixa('));
    expect(aparelho, contains('private fun normalizarFaixa('));
  });

  test('o envio assistido respeita o Autopilot', () {
    expect(envio, contains('JarvisTelaVoz.executaSozinho(contexto)'));
    expect(envio, contains('"autopilot"'));
    // E o toque só conta como enviado quando o texto aparece na conversa.
    expect(envio, contains('"confirmado"'));
  });

  test('pedido direto de mensagem toca em Enviar mesmo no Autopilot Perguntar', () {
    expect(envio, contains('explicito: Boolean = false'));
    expect(aparelho, contains('explicito = true'));
    expect(mensagens, contains('explicito = true'));
  });

  test('ligar e mensagem pedem contatos antes de procurar o nome', () {
    expect(aparelho, contains('READ_CONTACTS'));
    expect(aparelho, contains('PEDIDO_CONTATOS'));
    expect(aparelho, contains('acaoEsperandoContatos'));
    expect(mensagens, contains('contatosPermitidos'));
    // O resultado de enviar é honesto: ok só com envio confirmado.
    expect(aparelho, contains('"ok" to envio.enviado'));
    // SMS usa a conversa pronta com toque assistido, sem pedir SEND_SMS.
    expect(aparelho, contains('smsto:'));
    expect(mensagens, contains('concluirEnvio'));
    expect(aparelho, contains('"ok" to envio.enviado'));
  });
}

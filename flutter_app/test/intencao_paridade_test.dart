import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/autopilot.dart';
import 'package:jarvis_nova/core/aparelho.dart';
import 'package:jarvis_nova/core/acessibilidade.dart';

/// Lê um arquivo do repositório Achando o caminho a partir do pacote Flutter.
String _ler(String caminho) {
  for (final arquivo in [File(caminho), File('../$caminho')]) {
    if (arquivo.existsSync()) return arquivo.readAsStringSync();
  }
  fail('não achei $caminho a partir de ${Directory.current.path}');
}

/// Verbos de um `Regex("...")` do Kotlin, a partir do marcador da constante.
List<String> _verbosKotlin(String fonte, String marcador) {
  final inicio = fonte.indexOf(marcador);
  expect(inicio, greaterThanOrEqualTo(0),
      reason: 'a constante $marcador sumiu do Kotlin');
  final fim = (inicio + 600).clamp(inicio, fonte.length);
  final trecho = fonte.substring(inicio, fim);
  final achado = RegExp(r'Regex\(\s*"([^"]+)"').firstMatch(trecho);
  expect(achado, isNotNull, reason: 'não achei o Regex de $marcador');
  final corpo = achado!.group(1)!;
  final grupo = RegExp(r'\(([^()]*)\)').firstMatch(corpo);
  final lista = (grupo?.group(1) ?? corpo)
      .replaceFirst(RegExp(r'^\?:'), '')
      .split('|');
  return [
    for (final item in lista)
      if (RegExp(r'^[a-z]+$').hasMatch(item.trim())) item.trim(),
  ];
}

void main() {
  final mensagens = _ler('android/JarvisMensagens.kt');
  final telaVoz = _ler('android/JarvisTelaVoz.kt');

  test('os verbos de ligação são os mesmos do segundo plano', () {
    final doKotlin = _verbosKotlin(mensagens, 'VERBO_LIGACAO');
    final doDart = verbosDeLigacao.split('|');

    expect(doKotlin, isNotEmpty, reason: 'a lista do Kotlin ficou vazia');
    expect(doKotlin.toSet(), doDart.toSet(),
        reason: 'Dart e Kotlin discordam sobre os verbos de ligação');
  });

  test('todo verbo de ligação do Kotlin liga também no Dart', () {
    for (final verbo in _verbosKotlin(mensagens, 'VERBO_LIGACAO')) {
      expect(interpretarLigacao('$verbo para a Ana'), isNotNull,
          reason: 'o Dart não reconhece "$verbo para a Ana"');
    }
  });

  test('o pedido pelo substantivo vale nos dois lados', () {
    for (final frase in const [
      'faz uma chamada para a Bia',
      'ligação para a Bia',
    ]) {
      expect(interpretarLigacao(frase), isNotNull, reason: frase);
    }
    // ...e o substantivo solto não disca: "recebi uma chamada" é conversa.
    expect(interpretarLigacao('recebi uma chamada da Ana'), isNull);
  });

  test('os verbos de toque na tela são os mesmos', () {
    for (final marcador in const ['TOQUE', 'APERTAR']) {
      final verbos = _verbosKotlin(telaVoz, marcador);
      expect(verbos, isNotEmpty, reason: 'a lista $marcador ficou vazia');
      for (final verbo in verbos) {
        expect(InterpretadorTela.interpretar('$verbo em Enviar'), isNotNull,
            reason: 'o Dart não reconhece "$verbo em Enviar"');
      }
    }
  });

  test('o nível do Autopilot usa a mesma preferência nos dois lados', () {
    expect(telaVoz, contains('"flutter.$chaveNivelAutopilot"'));
    expect(telaVoz, contains('NIVEL_PERGUNTAR = "perguntar"'));
    expect(telaVoz, contains('NIVEL_CONTAR = "${NivelAutopilot.executarEContar.id}"'));
    expect(
        telaVoz, contains('NIVEL_SILENCIOSO = "${NivelAutopilot.silencioso.id}"'));
  });

  test('as ações que nunca rodam sozinhas são as mesmas', () {
    final inicio = telaVoz.indexOf('val ACOES_SENSIVEIS = listOf(');
    expect(inicio, greaterThanOrEqualTo(0),
        reason: 'a lista ACOES_SENSIVEIS sumiu do Kotlin');
    final fim = telaVoz.indexOf(')', inicio);
    final bloco = telaVoz.substring(inicio, fim);
    final doKotlin = RegExp('"([^"]+)"')
        .allMatches(bloco)
        .map((m) => m.group(1)!)
        .toSet();

    expect(doKotlin, acoesQueNuncaRodamSozinhas.toSet(),
        reason: 'Dart e Kotlin discordam sobre o que é ação sensível');
  });
}

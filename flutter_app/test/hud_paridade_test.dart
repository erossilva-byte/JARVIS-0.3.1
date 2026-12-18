import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/hud.dart';

/// Lê um arquivo do repositório a partir do pacote Flutter.
String _ler(String caminho) {
  for (final arquivo in [File(caminho), File('../$caminho')]) {
    if (arquivo.existsSync()) return arquivo.readAsStringSync();
  }
  fail('não achei $caminho a partir de ${Directory.current.path}');
}

void main() {
  final hud = _ler('android/JarvisHud.kt');
  final atividade = _ler('android/MainActivity.kt');
  final acessibilidade = _ler('android/JarvisAcessibilidade.kt');
  final sistema = _ler('tool/prepare_android_sistema.py');
  final servico = _ler('lib/services/hud_service.dart');
  final app = _ler('lib/main.dart');

  test('as 13 ações são as mesmas do Kotlin', () {
    final inicio = hud.indexOf('val BOTOES = listOf(');
    expect(inicio, greaterThanOrEqualTo(0),
        reason: 'a lista BOTOES sumiu do JarvisHud');
    final bloco = hud.substring(inicio, hud.indexOf(')', inicio));
    final doKotlin = RegExp('"([^"]+)"')
        .allMatches(bloco)
        .map((m) => m.group(1)!)
        .toList();
    expect(doKotlin, acoesDoHud.map((a) => a.chave).toList());
  });

  test('o HUD é copiado e conferido no build', () {
    expect(sistema, contains('ANDROID / "JarvisHud.kt"'));
    expect(sistema, contains('"JarvisHud.kt"'));
  });

  test('a ponte é registrada na abertura do app', () {
    expect(atividade, contains('JarvisHud.registrar(this, flutterEngine)'));
    expect(hud, contains('"com.jarvis.nova/hud"'));
    expect(servico, contains("'com.jarvis.nova/hud'"));
  });

  test('a pílula pede as ações de app pelo canal certo', () {
    expect(hud, contains('invokeMethod("acao"'));
    expect(servico, contains("chamada.method != 'acao'"));
    expect(servico, contains('static void registrarAcoes('));
    expect(app, contains('HudControle.registrarAcoes(HudAcoes())'));
  });

  test('início e voltar usam o serviço de acessibilidade', () {
    expect(hud, contains('JarvisAcessibilidade.global('));
    expect(hud, contains('GLOBAL_ACTION_HOME'));
    expect(hud, contains('GLOBAL_ACTION_BACK'));
    expect(acessibilidade, contains('fun global(acao: Int)'));
  });

  test('a pílula não abre sem “Exibir sobre outros apps”', () {
    expect(hud, contains('Settings.canDrawOverlays'));
    expect(hud, contains('"sem_permissao"'));
    expect(hud, contains('TYPE_APPLICATION_OVERLAY'));
  });

  test('o relógio, o silêncio e a música são lidos do aparelho', () {
    expect(hud, contains('SimpleDateFormat("HH:mm"'));
    expect(hud, contains('RINGER_MODE_NORMAL'));
    expect(hud, contains('MEDIA_SESSION_SERVICE'));
    expect(hud, contains('METADATA_KEY_TITLE'));
  });

  test('o HUD é personalizável e o Dart e o Kotlin falam as mesmas chaves', () {
    expect(hud, contains('"aplicarConfig"'));
    expect(servico, contains("'aplicarConfig'"));
    for (final campo in const [
      'posicao',
      'escala',
      'opacidade',
      'mostrarHora',
      'animacoes',
      'botoes',
    ]) {
      expect(hud, contains('"$campo"'), reason: 'Kotlin sem $campo');
    }
    expect(servico, contains('paraMapa()'));
  });

  test('o HUD tem arrasto, animação e pulso no aparelho', () {
    expect(hud, contains('MotionEvent.ACTION_DOWN'));
    expect(hud, contains('MotionEvent.ACTION_MOVE'));
    expect(hud, contains('updateViewLayout'));
    expect(hud, contains('ValueAnimator'));
    expect(hud, contains('alternarPainel'));
    expect(hud, contains('"lanterna"'));
  });
}

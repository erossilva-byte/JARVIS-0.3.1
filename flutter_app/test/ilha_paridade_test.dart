import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/ilha.dart';

/// Lê um arquivo do repositório a partir do pacote Flutter.
String _ler(String caminho) {
  for (final arquivo in [
    File(caminho),
    File('../$caminho'),
    File('../flutter_app/$caminho'),
    File('flutter_app/$caminho'),
  ]) {
    if (arquivo.existsSync()) return arquivo.readAsStringSync();
  }
  fail('não achei $caminho a partir de ${Directory.current.path}');
}

void main() {
  final ilha = _ler('android/JarvisIlha.kt');
  final hud = _ler('android/JarvisHud.kt');
  final listener = _ler('android/JarvisNotificacaoListener.kt');
  final atividade = _ler('android/MainActivity.kt');
  final sistema = _ler('tool/prepare_android_sistema.py');
  final servico = _ler('lib/services/ilha_service.dart');
  final app = _ler('lib/main.dart');
  final conversa = _ler('lib/services/voice_conversation_page.dart');
  final nucleo = _ler('lib/nucleo/nucleo_page.dart');

  test('a ilha é copiada e conferida no build', () {
    expect(sistema, contains('ANDROID / "JarvisIlha.kt"'));
    expect(ilha, contains('package com.jarvis.nova'));
  });

  test('o canal, o registro e a ponte usam o mesmo nome', () {
    expect(ilha, contains('"com.jarvis.nova/ilha"'));
    expect(servico, contains("'com.jarvis.nova/ilha'"));
    expect(atividade, contains('JarvisIlha.registrar(this, flutterEngine)'));
    expect(app, contains('IlhaControle.mostrar(config: IlhaConfigStore.config)'));
    expect(app, contains('IlhaConfigStore.carregar()'));
  });

  test('todos os campos da configuração existem no Dart e no Kotlin', () {
    final campos = const ConfigIlha().paraMapa().keys.toList();
    expect(campos, contains('bordaEspessura'));
    expect(campos, contains('brilhoBorda'));
    expect(campos, contains('mostrarNotificacoes'));
    expect(campos, contains('autoRecolher'));
    expect(campos, contains('seguirPersona'));
    expect(campos, contains('movel'));
    expect(campos, contains('mostrarAcoes'));
    expect(campos, contains('acaoLanterna'));
    expect(campos, contains('acaoMusica'));
    expect(campos, contains('acaoMicrofone'));
    expect(campos, contains('acaoJarvis'));
    expect(campos.length, 23);
    for (final campo in campos) {
      expect(ilha, contains('"$campo"'), reason: '$campo falta no Kotlin');
    }
    final prefs = [
      'largura',
      'altura',
      'alturaExpandida',
      'raio',
      'opacidade',
      'bordaEspessura',
      'brilhoBorda',
      'mostrarHora',
      'mostrarMidia',
      'mostrarNotificacoes',
      'mostrarVoz',
      'animacoes',
      'pulsarComMusica',
      'expandirAoTocar',
      'autoRecolher',
      'seguirPersona',
      'movel',
      'mostrarAcoes',
      'acaoLanterna',
      'acaoMusica',
      'acaoMicrofone',
      'acaoJarvis',
    ];
    for (final campo in prefs) {
      expect(ilha, contains('"$campo"'), reason: '$campo falta na preferência');
    }
  });

  test('a ilha não abre sem “Exibir sobre outros apps”', () {
    expect(ilha, contains('Settings.canDrawOverlays'));
    expect(ilha, contains('TYPE_APPLICATION_OVERLAY'));
    expect(ilha, contains('"sem_permissao"'));
  });

  test('a ilha conversa com notificações e com a sessão de mídia', () {
    expect(listener, contains('JarvisIlha.aoReceberNotificacao('));
    expect(listener, contains('notificacao.contentIntent'));
    expect(ilha, contains('getActiveSessions('));
    expect(ilha, contains('transportControls'));
    expect(ilha, contains('skipToNext'));
    expect(ilha, contains('skipToPrevious'));
    expect(ilha, anyOf(contains('pending.send'), contains('intent.send()')));
  });

  test('o estado da voz do HUD também chega à ilha', () {
    expect(hud, contains('JarvisIlha.definirVoz(estadoVoz)'));
    expect(ilha, contains('fun definirVoz'));
  });

  test('o tema da ilha segue a persona: azul no JARVIS, vermelho no ULTRON', () {
    expect(ilha, contains('JarvisTema.ehUltron(base)'));
    expect(ilha, contains('seguirPersona'));
    expect(ilha, contains('Color.rgb(85, 223, 255)'));
    expect(ilha, contains('Color.rgb(255, 77, 61)'));
  });

  test('os glitches e o terminal de reparo estão na ilha e na conversa', () {
    expect(ilha, contains('fun definirGlitch'));
    expect(ilha, contains('fun definirReparo'));
    expect(ilha, contains('TERMINAL DE REPARO'));
    expect(ilha, contains('A ERA DE ULTRON'));
    expect(ilha, contains('ULTRON DOMINANDO'));
    expect(conversa, contains('_tratarFalaUltron'));
    expect(conversa, contains('CenaUltronOverlay'));
    expect(conversa, contains('IlhaControle.glitch('));
    expect(conversa, contains('IlhaControle.reparo('));
    expect(conversa, contains('AtivacaoUltronPage()'));
  });

  test('a tela da ilha é alcançável pelo Núcleo flutuante', () {
    expect(nucleo, contains('IlhaDinamicaPage()'));
    expect(nucleo, contains('Personalizar a ilha dinâmica'));
  });

  test('a ilha fica no topo, na base e nas laterais', () {
    for (final posicao in [
      'topoCentro',
      'topoEsquerda',
      'topoDireita',
      'baseCentro',
      'baseEsquerda',
      'baseDireita',
      'lateralEsquerda',
      'lateralDireita',
    ]) {
      expect(ilha, contains('"$posicao"'), reason: '$posicao falta no Kotlin');
      expect(_ler('lib/core/ilha.dart'), contains(posicao));
    }
    expect(ilha, contains('navigation_bar_height'));
    expect(ilha, contains('posicionar('));
  });

  test('a ilha é móvel e guarda onde ficou', () {
    expect(ilha, contains('iniciarArrasto'));
    expect(ilha, contains('moverArrasto'));
    expect(ilha, contains('soltarArrasto'));
    expect(ilha, contains('offsetX'));
    expect(ilha, contains('config.movel'));
    expect(_ler('lib/services/ilha_dinamica_page.dart'),
        contains("'ilha-movel'"));
  });

  test('a ilha tem ações rápidas: lanterna, Spotify, microfone e abrir o JARVIS', () {
    expect(ilha, contains('desenharPaginaAcoes'));
    expect(ilha, contains('executarAcaoRapida'));
    expect(ilha, contains('CameraManager'));
    expect(ilha, contains('setTorchMode'));
    expect(ilha, contains('com.spotify.music'));
    expect(ilha, contains('KEYCODE_MEDIA_PLAY'));
    expect(ilha, contains('getLaunchIntentForPackage(base.packageName)'));
    expect(ilha, contains('"acoes"'));
    expect(ilha, contains('"lanterna"'));
    expect(ilha, contains('"musica"'));
    expect(ilha, contains('"microfone"'));
    expect(ilha, contains('"jarvis"'));
    expect(ilha, contains('alternarMicrofone'));
    expect(ilha, contains('KwsForegroundService.definirMudo'));
    final tela = _ler('lib/services/ilha_dinamica_page.dart');
    for (final chave in [
      'ilha-acoes',
      'ilha-acao-lanterna',
      'ilha-acao-musica',
      'ilha-acao-microfone',
      'ilha-acao-jarvis',
    ]) {
      expect(tela, contains(chave));
    }
  });

  test('a irritação do ULTRON e os pequenos terminais estão ligados', () {
    expect(conversa, contains('EventoUltron.irritado'));
    expect(conversa, contains('EventoUltron.irritar'));
    expect(conversa, contains('_iniciarIrritacaoUltron'));
    expect(conversa, contains('_reiniciarTimerReparoUltron'));
    expect(_ler('lib/services/ultron_cena.dart'),
        contains('pequenos-terminais-ultron'));
    expect(_ler('lib/services/ultron_cena.dart'), contains('iniciarIrritacao'));
    final cena = _ler('lib/services/ultron_cena.dart');
    expect(cena, contains('terminal-pequeno-'));
    expect(_ler('lib/core/sequencia_ultron.dart'), contains('mencoesJarvis'));
  });

  test('a ativação mostra o núcleo do ULTRON atacando com raios', () {
    final ativacao = _ler('lib/services/ativacao_ultron_page.dart');
    expect(ativacao, contains('_desenharUltronERaios'));
    expect(ativacao, contains('raiosUltronAtivos'));
    expect(ativacao, contains('Ponta grudada no núcleo do JARVIS'));
  });

  test('a ilha não usa shell nem código arbitrário', () {
    expect(ilha, isNot(contains('Runtime.getRuntime')));
    expect(ilha, isNot(contains('GlobalScope')));
  });
}

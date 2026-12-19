import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Lê um arquivo do repositório a partir do pacote Flutter.
String _ler(String caminho) {
  for (final arquivo in [File(caminho), File('../$caminho')]) {
    if (arquivo.existsSync()) return arquivo.readAsStringSync();
  }
  fail('não achei $caminho a partir de ${Directory.current.path}');
}

void main() {
  final voz = _ler('android/JarvisVoz.kt');
  final fala = _ler('lib/services/fala_jarvis.dart');
  final externa = _ler('lib/services/voz_externa_service.dart');

  test('quem fala pede o foco de áudio e devolve depois', () {
    expect(voz, contains('import android.media.AudioFocusRequest'));
    expect(voz, contains('AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK'));
    expect(voz, contains('requestAudioFocus'));
    expect(voz, contains('abandonAudioFocusRequest'));
    // Perder o foco (chamada, outro app) cala o JARVIS em vez de falar por cima.
    expect(voz, contains('AUDIOFOCUS_LOSS'));
  });

  test('o volume do canal de mídia não é mexido na mão', () {
    // A voz do JARVIS toca no mesmo canal; mexer no volume abaixava a própria
    // fala. O ducking fica por conta do foco de áudio pedido acima.
    expect(voz, isNot(contains('setStreamVolume')));
    expect(voz, isNot(contains('volumeDoUsuario')));
  });

  test('as duas vozes não falam ao mesmo tempo', () {
    // Voz local assume: o MP3 anterior para.
    expect(voz, contains('pararAudio()\n        assumirAudio()'));
    // MP3 assume: a síntese anterior para, e a fala cortada avisa quem esperava.
    expect(voz, contains('tts?.stop()'));
    expect(voz, contains('override fun onStop('));
  });

  test('o plano da fala carrega "sempre externa" e o prazo escolhido', () {
    expect(fala, contains('forcarExterna: VozExternaConfig.sempre'));
    expect(fala, contains('VozExternaConfig.prazo'));
    expect(_ler('lib/core/plano_fala.dart'), contains('forcarExterna'));
    expect(_ler('lib/core/plano_fala.dart'), contains('prazosDeVozExterna'));
  });

  test('o cache da voz externa usa o perfil na chave', () {
    expect(externa, contains('chaveCacheFala(limpo, voz: id)'));
    expect(_ler('lib/core/plano_fala.dart'), contains('String voz'));
  });
}

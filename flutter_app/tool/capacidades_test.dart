// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/capacidades.dart';

void main() {
  final env = {
    'window': {
      'MediaRecorder': () {},
      'AudioContext': () {},
      'speechSynthesis': {},
      'SpeechSynthesisUtterance': () {},
      'Notification': () {},
      'localStorage': {'setItem': () {}, 'getItem': () {}},
    },
    'navigator': {
      'mediaDevices': {'getUserMedia': () {}, 'getDisplayMedia': () {}},
      'share': () {},
      'clipboard': {'writeText': () {}},
      'storage': {'estimate': () {}},
      'onLine': true,
      'vibrate': () {},
      'wakeLock': {'request': () {}},
      'geolocation': {'getCurrentPosition': () {}},
    },
  };
  final s = sondarCapacidades(env);
  assert(podeCapacidades(s, 'microfone') == true);
  assert(podeCapacidades(s, 'fala') == true);
  assert(exigirCapacidades(s, ['microfone', 'fala'])['ok'] == true);
  assert(exigirCapacidades(s, ['microfone', 'rede'])['ok'] == true);
  final r = exigirCapacidades(s, ['microfone', 'gravador']);
  assert(r['ok'] == true);
  assert(mensagemCapacidades(s, ['microfone'], 'ok') == 'ok');
  assert(listarCapacidades(s).isNotEmpty);
  assert(textoResumoCapacidades(s).contains('Recursos disponíveis'));
  // missing
  final s2 = sondarCapacidades({});
  assert(podeCapacidades(s2, 'microfone') == false);
  assert(motivoCapacidades(s2, 'microfone').isNotEmpty);
  assert(mensagemCapacidades(s2, ['microfone'], 'ok').contains('Indisponível'));
  print('ok capacidades');
}

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/escuta.dart';

void main() {
  final e = criarEscuta();
  assert(e.estado() == 'aguardando');
  final chunk = List<double>.filled(1600, 0.5);
  final r = e.processar(chunk, 16000);
  assert(r['sampleRate'] == 16000);
  // rms helper
  assert(rmsEscuta(<double>[0.5, 0.5]) > 0);
  // detector
  final d = criarDetectorRmsEscuta();
  final s = d.processar(0.0, 0);
  assert(s['ouviu'] == false);
  print('ok escuta');
}

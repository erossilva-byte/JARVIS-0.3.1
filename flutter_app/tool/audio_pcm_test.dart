// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/audio_pcm.dart';

void main() {
  final pcm = pcm16AudioPcm(<Object?>[0.0, 0.5, -0.5, 1.0, -1.0]);
  assert(pcm.length == 5);
  assert(pcm[0] == 0);
  assert(pcm[3] == 32767);
  assert(pcm[4] == -32768);

  final wav = wavAudioPcm(<Object?>[0.0, 0.5], 16000);
  assert(wav.length == 44 + 4);
  // RIFF header
  assert(wav[0] == 0x52 && wav[1] == 0x49 && wav[2] == 0x46 && wav[3] == 0x46);

  assert(duracaoMsAudioPcm(<Object?>[1, 2, 3], 1000) == 3);

  final re = reamostrarAudioPcm(<Object?>[0.0, 0.5, 1.0], 16000, 8000);
  assert(re.length == 1);

  print('ok audio_pcm');
}

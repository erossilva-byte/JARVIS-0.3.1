/// PCM/WAV local — Dart puro.
///
/// Converte amostras Float (double) já capturadas para WAV PCM 16-bit mono.
/// Não grava, não envia e não toca áudio. Sem Flutter, sem rede, sem aparelho.
library;

int _limitarPcm(double v) {
  if (!v.isFinite) return 0;
  final c = v < -1.0 ? -1.0 : (v > 1.0 ? 1.0 : v);
  return c < 0 ? (c * 32768).round() : (c * 32767).round();
}

List<int> pcm16AudioPcm(List<Object?>? samples) {
  final a = samples ?? <Object?>[];
  final out = List<int>.filled(a.length, 0);
  for (var i = 0; i < a.length; i++) {
    final v = (a[i] is num) ? (a[i] as num).toDouble() : double.tryParse(a[i]?.toString() ?? '') ?? 0.0;
    out[i] = _limitarPcm(v);
  }
  return out;
}

int _sampleRateAudioPcm(Object? sr) {
  var n = 16000;
  if (sr is num) {
    n = sr.toInt();
  } else {
    final p = int.tryParse(sr?.toString() ?? '');
    if (p != null) n = p;
  }
  if (n < 8000) n = 8000;
  if (n > 96000) n = 96000;
  return n;
}

List<int> wavAudioPcm(List<Object?>? samples, Object? sampleRate) {
  final sr = _sampleRateAudioPcm(sampleRate);
  final pcm = pcm16AudioPcm(samples);
  final bytes = pcm.length * 2;
  final out = List<int>.filled(44 + bytes, 0);
  // RIFF
  out[0] = 0x52; out[1] = 0x49; out[2] = 0x46; out[3] = 0x46; // RIFF
  _writeUint32(out, 4, 36 + bytes);
  out[8] = 0x57; out[9] = 0x41; out[10] = 0x56; out[11] = 0x45; // WAVE
  out[12] = 0x66; out[13] = 0x6d; out[14] = 0x74; out[15] = 0x20; // fmt
  _writeUint32(out, 16, 16);
  _writeUint16(out, 20, 1);
  _writeUint16(out, 22, 1);
  _writeUint32(out, 24, sr);
  _writeUint32(out, 28, sr * 2);
  _writeUint16(out, 32, 2);
  _writeUint16(out, 34, 16);
  out[36] = 0x64; out[37] = 0x61; out[38] = 0x74; out[39] = 0x61; // data
  _writeUint32(out, 40, bytes);
  for (var i = 0; i < pcm.length; i++) {
    _writeInt16(out, 44 + i * 2, pcm[i]);
  }
  return out;
}

void _writeUint16(List<int> b, int off, int v) {
  b[off] = v & 0xff;
  b[off + 1] = (v >> 8) & 0xff;
}

void _writeUint32(List<int> b, int off, int v) {
  b[off] = v & 0xff;
  b[off + 1] = (v >> 8) & 0xff;
  b[off + 2] = (v >> 16) & 0xff;
  b[off + 3] = (v >> 24) & 0xff;
}

void _writeInt16(List<int> b, int off, int v) {
  final u = v & 0xffff;
  b[off] = u & 0xff;
  b[off + 1] = (u >> 8) & 0xff;
}

List<double> reamostrarAudioPcm(List<Object?>? samples, Object? sampleRate, Object? targetRate) {
  final a = samples ?? <Object?>[];
  final n = a.length;
  final sr = _sampleRateAudioPcm(sampleRate);
  final alvo = _sampleRateAudioPcm(targetRate);
  final nums = a.map((e) => (e is num) ? e.toDouble() : (double.tryParse(e?.toString() ?? '') ?? 0.0)).toList();
  if (n == 0) return <double>[];
  if (sr == alvo) return List<double>.from(nums);
  if (alvo < sr) {
    final razao = sr / alvo;
    final m = (n / razao).floor();
    final mm = m < 1 ? 1 : m;
    final out = List<double>.filled(mm, 0);
    for (var i = 0; i < mm; i++) {
      final ini = (i * razao).floor();
      var fim = ((i + 1) * razao).floor();
      if (fim <= ini) fim = (n < ini + 1) ? n : ini + 1;
      if (fim > n) fim = n;
      double soma = 0;
      for (var j = ini; j < fim; j++) {
        soma += nums[j];
      }
      out[i] = soma / ((fim - ini) < 1 ? 1 : (fim - ini));
    }
    return out;
  }
  final k = sr / alvo;
  final upLen = (n / k).floor();
  final len = upLen < 1 ? 1 : upLen;
  final up = List<double>.filled(len, 0);
  for (var q = 0; q < len; q++) {
    final pos = q * k;
    final aIdx = pos.floor();
    final frac = pos - aIdx;
    final v0 = nums[aIdx];
    final v1 = (aIdx + 1 < n) ? nums[aIdx + 1] : v0;
    up[q] = v0 + (v1 - v0) * frac;
  }
  return up;
}

int duracaoMsAudioPcm(List<Object?>? samples, Object? sampleRate) {
  final sr = (sampleRate is num) ? sampleRate.toDouble() : (double.tryParse(sampleRate?.toString() ?? '') ?? 16000.0);
  final n = samples?.length ?? 0;
  if (sr <= 0) return 0;
  return (n * 1000 / sr).round();
}

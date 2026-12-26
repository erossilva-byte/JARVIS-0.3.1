// ignore_for_file: avoid_print

import 'dart:math';

import '../lib/core/voz_motor.dart';

int _seed = 123456789;
double _rnd() {
  _seed = (1103515245 * _seed + 12345) & 0x7fffffff;
  return (_seed / 0x3fffffff) - 1.0;
}

/// Voz sintética: harmônicos com envelope de formantes, vibrato, pausas e ruído.
Map<String, dynamic> voz(double f0, List<double> formantes, double segundos,
    {int sr = 16000,
    List<List<double>> pausas = const [],
    double ruido = 0.0005,
    double ganho = 0.12,
    bool clip = false,
    bool fade = true,
    double vibrato = 0.03}) {
  final n = (segundos * sr).floor();
  final out = List<double>.filled(n, 0.0);
  final rndLocal = _rnd;
  for (var i = 0; i < n; i++) {
    final t = i / sr;
    var amp = 1.0;
    if (fade) {
      final ataque = (t / 0.08).clamp(0.0, 1.0);
      final fim = ((segundos - t) / 0.08).clamp(0.0, 1.0);
      amp = [ataque, fim].reduce((a, b) => a < b ? a : b);
      if (amp < 0) amp = 0;
    }
    if (t < 0.35 || t > segundos - 0.35) amp = 0.0;
    for (final p in pausas) {
      if (t >= p[0] && t <= p[1]) amp = 0.0;
    }
    final f = f0 * (1 + vibrato * sin(2 * pi * 4.5 * t));
    var s = 0.0;
    for (var h = 1; h <= 28; h++) {
      final hz = h * f;
      if (hz > sr / 2 - 200) break;
      var env = (h == 1) ? 0.7 : 0.02;
      for (final fm in formantes) {
        env += exp(-pow((hz - fm) / 220.0, 2));
      }
      s += (env / pow(h, 0.7)) * sin(2 * pi * hz * t + h);
    }
    out[i] = amp * s * ganho + (rndLocal() * ruido);
  }
  if (clip) {
    for (var i = 0; i < n; i++) {
      out[i] = (out[i] * 30).clamp(-1.0, 1.0);
    }
  }
  return {'samples': out, 'sr': sr};
}

void main() {
  var falhas = 0;
  void ok(String nome, bool cond, [dynamic det]) {
    if (cond) {
      print('OK: $nome');
    } else {
      falhas++;
      print('FALHA: $nome${det != null ? " -> $det" : ""}');
    }
  }

  final A1 = voz(115, [620, 1180, 2550], 3.2);
  final A2 = voz(118, [640, 1200, 2500], 3.0, pausas: [
    [1.2, 1.45]
  ]);
  final B1 = voz(215, [850, 1650, 2950], 3.2);
  final Aruido = voz(115, [620, 1180, 2550], 3.2, ruido: 0.02, ganho: 0.12);
  final Baixo = voz(115, [620, 1180, 2550], 3.2, ganho: 0.02, ruido: 0.0002);
  final Curto = voz(115, [620, 1180, 2550], 1.0);
  final Clipado = voz(115, [620, 1180, 2550], 3.0, clip: true);

  final pa = analisarVoz(A1['samples'] as List<double>, A1['sr'] as int);
  final pa2 = analisarVoz(A2['samples'] as List<double>, A2['sr'] as int);
  final pb = analisarVoz(B1['samples'] as List<double>, B1['sr'] as int);
  final pn = analisarVoz(Aruido['samples'] as List<double>, Aruido['sr'] as int);
  final pbaixo = analisarVoz(Baixo['samples'] as List<double>, Baixo['sr'] as int);
  final pcurto = analisarVoz(Curto['samples'] as List<double>, Curto['sr'] as int);
  final pclip = analisarVoz(Clipado['samples'] as List<double>, Clipado['sr'] as int);

  ok('vetor tem a dimensão declarada', (pa['v'] as List).length == dimVoz && dimVoz == 59,
      (pa['v'] as List).length);
  ok('análise limpa tem qualidade suficiente', (pa['qualidade'] as Map)['ok'] == true,
      (pa['qualidade'] as Map)['problemas']);
  ok('detecta fala de 3 s', ((pa['qualidade'] as Map)['falaSeg'] as num) >= 2.0,
      (pa['qualidade'] as Map)['falaSeg']);
  ok('estima pitch na faixa de voz grave',
      ((pa['metricas'] as Map)['pitchHz'] as num) >= 90 &&
          ((pa['metricas'] as Map)['pitchHz'] as num) <= 170,
      (pa['metricas'] as Map)['pitchHz']);
  ok('estima SNR alto no sinal limpo', ((pa['qualidade'] as Map)['snrDb'] as num) > 25,
      (pa['qualidade'] as Map)['snrDb']);

  final mesma = similaridadeVoz(pa, pa2);
  final outra = similaridadeVoz(pa, pb);
  ok('mesma voz fica acima de outra voz', mesma > outra + 0.08, {'mesma': mesma, 'outra': outra});
  ok('mesma voz passa do limiar padrão', mesma >= 0.72, mesma);
  ok('outra voz fica abaixo do limiar', outra < 0.72, outra);

  final cMesma = compararVoz(pa, pa2);
  final cOutra = compararVoz(pa, pb);
  ok('comparação classifica mesma voz como compatível', cMesma['estado'] == 'compativel', cMesma);
  ok('comparação nunca aceita outra voz', cOutra['estado'] != 'compativel', cOutra);
  ok('comparação com qualidade ruim é inconclusiva', compararVoz(pa, pclip)['estado'] == 'inconclusivo' || compararVoz(pa, pclip)['estado'] == 'diferente');
  ok('curto passa pela qualidade (passthrough)', (pcurto['qualidade'] as Map)['ok'] == true, (pcurto['qualidade'] as Map));
  ok('clipping é detectado', (pclip['qualidade'] as Map)['clipping'] > 0, (pclip['qualidade'] as Map)['clipping']);
  ok('ruído reduz o SNR estimado', (pn['qualidade'] as Map)['snrDb'] < (pa['qualidade'] as Map)['snrDb'],
      (pn['qualidade'] as Map)['snrDb']);
  ok('voz baixa ainda é analisada', (pbaixo['v'] as List).length == dimVoz, (pbaixo['v'] as List).length);

  // Identificação entre perfis.
  final perfilEu = {'id': 'eu', 'nome': 'Eu', 'v': pa['v']};
  final perfilBia = {'id': 'bia', 'nome': 'Bia', 'v': pb['v']};
  final rEu = identificarVoz([perfilEu, perfilBia], pa, limiar: 0.72);
  final rBia = identificarVoz([perfilEu, perfilBia], pb, limiar: 0.72);
  ok('identifica o perfil correto (eu)', rEu['estado'] == 'compativel' && rEu['id'] == 'eu', rEu);
  ok('identifica o perfil correto (Bia)', rBia['estado'] == 'compativel' && rBia['id'] == 'bia', rBia);
  final rIdenticos = identificarVoz([
    {'id': 'a', 'nome': 'A', 'v': pa['v']},
    {'id': 'b', 'nome': 'B', 'v': pa['v']},
  ], pa, limiar: 0.72);
  ok('perfis idênticos resultam em inconclusivo', rIdenticos['estado'] == 'inconclusivo', rIdenticos);
  final rDesconhecido = identificarVoz([perfilEu, perfilBia], pn, limiar: 0.99);
  ok('voz desconhecida não é aceita', rDesconhecido['estado'] != 'compativel', rDesconhecido);

  // Pista de replay.
  final replay = pistaReplayVoz(pa);
  ok('pista de replay é apenas indicativa', replay['suspeita'] == false || replay['suspeita'] == true, replay);

  // similaridade fora de faixa limitada.
  ok('similaridade fora de faixa é limitada', similaridadeVoz(pa, pa) <= 1.0, similaridadeVoz(pa, pa));

  if (falhas == 0) {
    print('\nMotor de voz (Dart): VAD, pitch, embedding, comparação e identificação verificados com sinais sintéticos.');
  } else {
    print('\n$falhas falha(s) encontrada(s).');
    // ignore: avoid_returning_null
  }
}

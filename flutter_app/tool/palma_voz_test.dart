// ignore_for_file: avoid_print

import 'dart:io';

import 'dart:math' as math;

import 'package:jarvis_nova/core/palma_voz.dart';

int okCount = 0;
int falhas = 0;

void ok(String nome, bool cond, [Object? detalhe]) {
  if (cond) {
    okCount++;
  } else {
    falhas++;
    print('FALHA: $nome${detalhe != null ? ' -> $detalhe' : ''}');
  }
}

const taxa = 16000;

List<double> bloco(double ms, dynamic valor) {
  final n = (taxa * ms / 1000).round();
  return List<double>.generate(n, (i) {
    if (valor is double) return valor;
    return valor(i, n) as double;
  });
}

List<double> juntar(List<List<double>> partes) =>
    [for (final p in partes) ...p];

List<double> ruido(double ms) => bloco(ms, (i, n) {
      final x = math.sin(i * 12.9898) * 43758.5453;
      return (x - x.floorToDouble()) * 0.002;
    });

List<double> palma(double ms) => bloco(ms, (i, n) {
      final base = 0.9 * (1 - i / n);
      final sinal = (i % 2 == 1) ? 1.0 : -1.0;
      return math.max(0.02, base * sinal);
    });

void main() {
  // 1. Detector de palma em sinais sintéticos (mesmos casos do test_palma.js).
  final sinal = juntar([ruido(120), palma(30), ruido(200)]);
  final r = detectarPalma(sinal, sampleRate: taxa.toDouble());
  ok('detecta palma entre silêncio antes e depois', r['palma'] == true, r);
  ok('pico é forte', (r['pico'] as double) >= 0.35, r['pico']);
  ok('posição fica entre 100 e 220 ms', (r['posicaoMs'] as int) >= 100 && (r['posicaoMs'] as int) <= 220, r['posicaoMs']);
  ok('posição usa o início da janela', (r['posicaoMs'] as int) % 20 == 0, r['posicaoMs']);
  ok('db do evento é coerente', (r['db'] as double) < 0 && (r['db'] as double) > -30, r['db']);

  final tom = bloco(400, (i, n) => 0.5 * math.sin(2 * math.pi * 440 * i / taxa));
  final tomR = detectarPalma(juntar([ruido(120), tom, ruido(200)]), sampleRate: taxa.toDouble());
  ok('não confunde tom contínuo com palma', tomR['palma'] == false, tomR);
  ok('sem palma devolve posição -1', tomR['posicaoMs'] == -1 && tomR['pico'] == 0 && tomR['db'] == dbMinimoPalma, tomR);

  final fraco = detectarPalma(juntar([ruido(120), bloco(30, 0.1), ruido(200)]), sampleRate: taxa.toDouble());
  ok('não dispara com som fraco', fraco['palma'] == false, fraco);
  final silencio = detectarPalma(ruido(500), sampleRate: taxa.toDouble());
  ok('não dispara com silêncio', silencio['palma'] == false, silencio);

  final fala = bloco(200, (i, n) => 0.4 * math.sin(2 * math.pi * 300 * i / taxa));
  final semSilencio = detectarPalma(juntar([fala, palma(30), ruido(200)]), sampleRate: taxa.toDouble());
  ok('não dispara sem silêncio antes (sobre fala alta)', semSilencio['palma'] == false, semSilencio);

  // 2. Tempo refratário: duas palmas seguidas não disparam duas vezes.
  final det = DetectorPalma();
  final duplas = juntar([ruido(120), palma(30), ruido(60), palma(30), ruido(200)]);
  var eventos = 0;
  var inicio = 0;
  while (inicio + 320 <= duplas.length) {
    final resp = det.processar(duplas.sublist(inicio, inicio + 320), taxa.toDouble());
    if (resp['palma'] == true) eventos++;
    inicio += 320;
  }
  ok('duas palmas seguidas disparam uma vez', eventos == 1, eventos);
  ok('estado inicial do detector é repouso', DetectorPalma().estado()['estado'] == 'repouso');
  ok('estado após queda volta a repouso', det.estado()['estado'] == 'repouso', det.estado());
  final est = det.estado();
  ok('estado informa ruído e tempo', est['ruidoDb'] is double && est['emMs'] is num && (est['emMs'] as num) > 0, est);

  // 3. Nível RMS e pico.
  final vazio = nivelAudioPalma(const []);
  ok('nível de bloco vazio é o mínimo', vazio.db == dbMinimoPalma && vazio.pico == 0, vazio);
  final cte = nivelAudioPalma(List<double>.filled(160, 0.5));
  ok('pico absoluto é 0,5', cte.pico == 0.5, cte.pico);
  ok('db de 0,5 é cerca de -6 dB', cte.db >= -6.1 && cte.db <= -6.0, cte.db);
  final amp = nivelAudioPalma([1.0, -1.0, 1.0, -1.0]);
  ok('pico considera valor absoluto e db é limitado a 0', amp.pico == 1.0 && amp.db == 0.0, amp);
  final pequeno = nivelAudioPalma(List<double>.filled(16, 1e-8));
  ok('db nunca fica abaixo de -100', pequeno.db == dbMinimoPalma, pequeno.db);

  // 4. Detector incremental: evento acontece na queda, com pico guardado.
  final detPico = DetectorPalma();
  Map<String, dynamic>? ultima;
  final blocos = juntar([ruido(120), palma(30), ruido(200)]);
  for (var i = 0; i + 320 <= blocos.length; i += 320) {
    final resp = detPico.processar(blocos.sublist(i, i + 320), taxa.toDouble());
    if (resp['palma'] == true) {
      ultima = resp;
      break;
    }
  }
  ok('evento incremental é detectado', ultima != null && ultima['palma'] == true, ultima);
  ok('evento devolve o pico guardado', ultima != null && (ultima['pico'] as double) >= 0.35, ultima?['pico']);
  ok('evento devolve ruído suavizado e tempo', ultima != null && ultima['ruidoDb'] is double && (ultima['emMs'] as int) > 0, ultima);

  // 5. Opções do detector.
  final semPalma = detectarPalma(sinal, sampleRate: taxa.toDouble(), limiarPico: 0.99);
  ok('limiar de pico mais alto recusa a palma', semPalma['palma'] == false, semPalma);
  final semSubida = detectarPalma(sinal, sampleRate: taxa.toDouble(), subidaDb: 90);
  ok('subida mínima maior recusa a palma', semSubida['palma'] == false, semSubida);
  final janelaGrande = detectarPalma(sinal, sampleRate: taxa.toDouble(), janelaMs: 50);
  ok('janela maior ainda detecta a palma', janelaGrande['palma'] == true, janelaGrande);
  final quedaLonga = detectarPalma(sinal, sampleRate: taxa.toDouble(), quedaMs: 400);
  ok('queda longa ainda detecta a palma', quedaLonga['palma'] == true, quedaLonga);

  final detRuidoAlto = DetectorPalma(ruidoInicialDb: 0);
  final rRuidoAlto = detRuidoAlto.processar(ruido(20), taxa.toDouble());
  ok('ruído inicial alto impede subida de 18 dB', rRuidoAlto['palma'] == false, rRuidoAlto);

  final detRefratario = DetectorPalma(refratarioMs: 0);
  ok('refratarioMs zero usa o padrão 700 no JS', detRefratario.refratarioMs == 700, detRefratario.refratarioMs);
  final detQueda = DetectorPalma(quedaMs: 5);
  ok('quedaMs tem piso de 20 ms', detQueda.quedaMs == 20, detQueda.quedaMs);
  final detSilencio = DetectorPalma(silencioAntesMs: 1);
  ok('silencioAntesMs tem piso de 20 ms', detSilencio.silencioAntesMs == 20, detSilencio.silencioAntesMs);
  final detPadrao = DetectorPalma();
  ok('padrões do detector iguais ao JS',
      detPadrao.limiarPico == 0.35 &&
          detPadrao.subidaDb == 18 &&
          detPadrao.quedaMs == 140 &&
          detPadrao.silencioAntesMs == 60 &&
          detPadrao.refratarioMs == 700,
      [detPadrao.limiarPico, detPadrao.subidaDb, detPadrao.quedaMs, detPadrao.silencioAntesMs, detPadrao.refratarioMs]);

  // 6. Taxa de amostragem e entradas vazias/curtas.
  final det48 = DetectorPalma();
  final r48 = det48.processar(const [], 48000);
  ok('bloco vazio não dispara e tem db mínimo', r48['palma'] == false && r48['db'] == dbMinimoPalma && r48['pico'] == 0, r48);
  final detTaxaPadrao = DetectorPalma();
  detTaxaPadrao.processar(List<double>.filled(960, 0.0));
  ok('sem taxa usa 48 kHz (20 ms)', detTaxaPadrao.estado()['emMs'] == 20, detTaxaPadrao.estado());
  final detTaxaZero = DetectorPalma();
  detTaxaZero.processar(List<double>.filled(960, 0.0), 0);
  ok('taxa zero também usa 48 kHz', detTaxaZero.estado()['emMs'] == 20, detTaxaZero.estado());

  final curto = detectarPalma(const [0.9, -0.9], sampleRate: taxa.toDouble());
  ok('trecho menor que a janela não é analisado', curto['palma'] == false && curto['posicaoMs'] == -1, curto);
  final vazioD = detectarPalma(const []);
  ok('trecho vazio devolve resultado honesto', vazioD['palma'] == false && vazioD['pico'] == 0 && vazioD['posicaoMs'] == -1, vazioD);
  final semTaxa = detectarPalma(sinal);
  ok('detectarPalma sem taxa usa 16 kHz', semTaxa['palma'] == true, semTaxa);

  // 7. Uma palma isolada em 48 kHz também é detectada.
  final sinal48 = <double>[];
  for (var i = 0; i < 4800; i++) {
    sinal48.add(math.sin(i * 12.9898) * 0.0005);
  }
  for (var i = 0; i < 900; i++) {
    final base = 0.9 * (1 - i / 900);
    sinal48.add(math.max(0.02, base * ((i % 2 == 1) ? 1 : -1)));
  }
  for (var i = 0; i < 6000; i++) {
    sinal48.add(math.sin(i * 12.9898) * 0.0005);
  }
  final r48Sinal = detectarPalma(sinal48, sampleRate: 48000);
  ok('palma em 48 kHz é detectada', r48Sinal['palma'] == true, r48Sinal);
  ok('posição em 48 kHz é coerente', (r48Sinal['posicaoMs'] as int) >= 80 && (r48Sinal['posicaoMs'] as int) <= 140, r48Sinal['posicaoMs']);

  // 8. Palma ligada ao Flutter: regra de conflito, chave e detector por PCM16.
  ok('chave da palma é a mesma do PC (palma_ativar)', chavePalmaAtivar == 'palma_ativar', chavePalmaAtivar);
  ok('palma só fica armada quando ligada e sem conflito',
      palmaPermitida(ligada: true, ocupado: false, wakeLigado: false, escutaGroqLigada: false, mudo: false));
  ok('desligada por padrão não arma',
      !palmaPermitida(ligada: false, ocupado: false, wakeLigado: false, escutaGroqLigada: false, mudo: false));
  ok('não roda junto com KWS', !palmaPermitida(ligada: true, ocupado: false, wakeLigado: true, escutaGroqLigada: false, mudo: false));
  ok('não roda junto com a escuta Groq', !palmaPermitida(ligada: true, ocupado: false, wakeLigado: false, escutaGroqLigada: true, mudo: false));
  ok('não roda com microfone ocupado', !palmaPermitida(ligada: true, ocupado: true, wakeLigado: false, escutaGroqLigada: false, mudo: false));
  ok('não roda com microfone mudo', !palmaPermitida(ligada: true, ocupado: false, wakeLigado: false, escutaGroqLigada: false, mudo: true));

  List<int> pcm16De(List<double> amostras) {
    final bytes = <int>[];
    for (final v in amostras) {
      var n = (v.clamp(-1.0, 1.0) * 32767).round();
      if (n < 0) n += 65536;
      bytes.add(n & 0xff);
      bytes.add((n >> 8) & 0xff);
    }
    return bytes;
  }

  final bytesPalma = pcm16De(juntar([ruido(120), palma(30), ruido(200)]));
  final pcm = DetectorPalmaPcm();
  Map<String, dynamic>? eventoPcm;
  for (var i = 0; i < bytesPalma.length; i += 257) {
    final fim = i + 257 > bytesPalma.length ? bytesPalma.length : i + 257;
    eventoPcm ??= pcm.alimentar(bytesPalma.sublist(i, fim));
  }
  ok('PCM16 fatiado em pedaços ímpares detecta a palma', eventoPcm != null && eventoPcm['palma'] == true, eventoPcm);
  ok('evento PCM16 guarda pico forte', eventoPcm != null && (eventoPcm['pico'] as double) >= 0.35, eventoPcm?['pico']);
  ok('PCM16 de silêncio não dispara', DetectorPalmaPcm().alimentar(pcm16De(ruido(400))) == null);
  final pcmUmByte = DetectorPalmaPcm();
  Map<String, dynamic>? eventoUmByte;
  for (final b in bytesPalma) {
    eventoUmByte ??= pcmUmByte.alimentar(<int>[b]);
  }
  ok('byte ímpar entre pedaços não perde a amostra', eventoUmByte != null && eventoUmByte['palma'] == true, eventoUmByte);
  final pcmLimpo = DetectorPalmaPcm();
  pcmLimpo.alimentar(bytesPalma.sublist(0, 200));
  pcmLimpo.limpar();
  ok('limpar zera o resto entre blocos', pcmLimpo.alimentar(<int>[]) == null);

  if (falhas == 0) {
    print('OK: detector de palma Dart ($okCount verificações) — paridade com escuta_voz.js');
  } else {
    print('$falhas falha(s) de ${okCount + falhas} verificações.');
    exitCode = 1;
  }
}

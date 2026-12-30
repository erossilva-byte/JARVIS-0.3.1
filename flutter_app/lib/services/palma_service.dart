import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:record/record.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/palma_voz.dart';

/// Microfone usado pela palma. Os testes injetam uma fonte falsa.
abstract interface class FonteMicrofonePalma {
  Future<bool> temPermissao();
  Future<Stream<Uint8List>> iniciar();
  Future<void> parar();
}

/// Microfone real: PCM16, 16 kHz, canal único, sem ganho automático (igual ao PC).
class GravadorMicrofonePalma implements FonteMicrofonePalma {
  final AudioRecorder _gravador = AudioRecorder();

  @override
  Future<bool> temPermissao() => _gravador.hasPermission();

  @override
  Future<Stream<Uint8List>> iniciar() => _gravador.startStream(const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: 16000,
        numChannels: 1,
        echoCancel: true,
        noiseSuppress: false,
        autoGain: false,
      ));

  @override
  Future<void> parar() async {
    try {
      await _gravador.stop();
    } catch (_) {
      // Já parado ou sem permissão: nada a fazer.
    }
  }
}

/// Acordar com uma palma no Flutter — paridade com `armarPalma`/`fecharPalma`
/// do PC. Opcional e desligado por padrão; guarda a opção em `palma_ativar`,
/// a mesma chave do PC. Recebe os blocos do microfone, usa `DetectorPalmaPcm`
/// e, ao detectar a palma, solta o microfone antes de chamar [aoDetectar].
class PalmaController extends ChangeNotifier {
  PalmaController({FonteMicrofonePalma? fonte, this.aoDetectar})
      : fonte = fonte ?? GravadorMicrofonePalma();

  final FonteMicrofonePalma fonte;

  /// Chamado quando uma palma é detectada (som, vibração e abrir a conversa).
  void Function(Map<String, dynamic> evento)? aoDetectar;

  bool ligada = false;
  bool armada = false;
  String? erro;
  StreamSubscription<Uint8List>? _sub;
  DetectorPalmaPcm? _detector;
  bool _carregada = false;
  bool _armando = false;

  /// Lê a opção gravada no aparelho (padrão: desligada).
  Future<void> carregar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      ligada = (prefs.getString(chavePalmaAtivar) ?? '0') == '1';
    } catch (_) {
      ligada = false;
    }
    _carregada = true;
    notifyListeners();
  }

  /// Grava a opção no aparelho e solta o microfone ao desligar.
  Future<void> definirLigada(bool valor) async {
    ligada = valor;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(chavePalmaAtivar, valor ? '1' : '0');
    } catch (_) {
      // Sem preferências (teste sem mock): fica valendo nesta sessão.
    }
    if (!valor) await parar();
    notifyListeners();
  }

  /// Arma só quando permitido: ligada, sem KWS nem Groq, sem mudo e sem outro
  /// uso do microfone. Se a condição deixar de valer, solta o microfone.
  Future<void> atualizar({
    required bool ocupado,
    required bool wakeLigado,
    required bool escutaGroqLigada,
    required bool mudo,
  }) async {
    if (!_carregada) await carregar();
    final pode = palmaPermitida(
      ligada: ligada,
      ocupado: ocupado,
      wakeLigado: wakeLigado,
      escutaGroqLigada: escutaGroqLigada,
      mudo: mudo,
    );
    if (!pode) {
      if (armada) await parar();
      return;
    }
    if (armada || _armando) return;
    await armar();
  }

  /// Abre o microfone em espera e começa a escutar palmas.
  Future<void> armar() async {
    if (armada || _armando) return;
    _armando = true;
    erro = null;
    try {
      if (!await fonte.temPermissao()) {
        erro = 'Permissão de microfone negada. Autorize o microfone para acordar com uma palma.';
        notifyListeners();
        return;
      }
      final stream = await fonte.iniciar();
      if (!ligada) return;
      _detector = DetectorPalmaPcm();
      armada = true;
      notifyListeners();
      _sub = stream.listen((bytes) {
        if (!armada) return;
        final evento = _detector?.alimentar(bytes);
        if (evento != null) unawaited(_disparar(evento));
      }, onError: (Object e) {
        erro = 'Palma indisponível: $e';
        armada = false;
        notifyListeners();
      });
    } catch (e) {
      erro = 'Palma indisponível: $e';
      armada = false;
      notifyListeners();
    } finally {
      _armando = false;
    }
  }

  Future<void> _disparar(Map<String, dynamic> evento) async {
    await parar();
    aoDetectar?.call(evento);
  }

  /// Fecha o microfone da palma na hora (fim da espera ou conflito).
  Future<void> parar() async {
    final estavaArmada = armada;
    armada = false;
    _detector = null;
    final sub = _sub;
    _sub = null;
    await sub?.cancel();
    if (estavaArmada) {
      try {
        await fonte.parar();
      } catch (_) {
        // Já parado.
      }
    }
    notifyListeners();
  }

  @override
  void dispose() {
    unawaited(parar());
    super.dispose();
  }
}

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/avatar_facial.dart';

typedef FonteAmplitude = Stream<double> Function();

class AvatarMicrofoneService {
  FonteAmplitude _fonte = _fonteNativa;
  Stream<double>? _streamFixo;

  AvatarMicrofoneService({
    Object? fonteOuStream,
    FonteAmplitude? fonte,
    FonteAmplitude? fonteAmplitude,
    FonteAmplitude? fonteDeAmplitude,
    FonteAmplitude? captura,
    FonteAmplitude? capturaAmplitude,
    FonteAmplitude? source,
    Stream<double>? amplitudeStream,
    Stream<double>? stream,
    Stream<double>? streamAmplitude,
    Stream<double>? amplitudeSource,
  }) {
    // Fonte por função.
    if (fonte != null) {
      _fonte = fonte;
    } else if (fonteAmplitude != null) {
      _fonte = fonteAmplitude;
    } else if (fonteDeAmplitude != null) {
      _fonte = fonteDeAmplitude;
    } else if (captura != null) {
      _fonte = captura;
    } else if (capturaAmplitude != null) {
      _fonte = capturaAmplitude;
    } else if (source != null) {
      _fonte = source;
    }

    // Fonte por stream direto.
    final candidatosStream = <Stream<double>?>[
      amplitudeStream,
      stream,
      streamAmplitude,
      amplitudeSource,
    ];
    for (final s in candidatosStream) {
      if (s != null) {
        _streamFixo = s;
        _fonte = () => s;
        break;
      }
    }

    // Primeiro argumento posicional.
    if (fonteOuStream != null) {
      if (fonteOuStream is Stream<double>) {
        _streamFixo = fonteOuStream;
        _fonte = () => fonteOuStream;
      } else if (fonteOuStream is FonteAmplitude) {
        _fonte = fonteOuStream;
      } else {
        try {
          final resultado = (fonteOuStream as dynamic).call();
          if (resultado is Stream<double>) {
            _streamFixo = resultado;
            _fonte = () => resultado;
          }
        } catch (_) {
          try {
            final resultado = (fonteOuStream as dynamic)();
            if (resultado is Stream<double>) {
              _streamFixo = resultado;
              _fonte = () => resultado;
            }
          } catch (_) {}
        }
      }
    }
  }

  final ValueNotifier<BlendShapesFacial> blendShapes =
      ValueNotifier<BlendShapesFacial>(const BlendShapesFacial());
  final ValueNotifier<bool> ativo = ValueNotifier<bool>(false);
  final ValueNotifier<double> amplitude =
      ValueNotifier<double>(0.0);

  StreamSubscription<double>? _sub;
  double _amplitudeSuavizada = 0;
  bool _rodando = false;

  static Stream<double> _fonteNativa() {
    return const Stream<double>.empty();
  }

  bool get rodando => _rodando;
  bool get ligado => _rodando;
  bool get ativoValor => ativo.value;
  BlendShapesFacial get atual => blendShapes.value;
  BlendShapesFacial get current => blendShapes.value;

  ValueNotifier<BlendShapesFacial> get blend => blendShapes;
  ValueNotifier<BlendShapesFacial> get shapes => blendShapes;
  ValueNotifier<BlendShapesFacial> get blendShapesNotifier => blendShapes;
  ValueNotifier<BlendShapesFacial> get estado => blendShapes;
  ValueNotifier<BlendShapesFacial> get facial => blendShapes;

  ValueNotifier<bool> get ativoNotifier => ativo;
  ValueNotifier<double> get nivel => amplitude;
  ValueNotifier<double> get amplitudeNotifier => amplitude;

  Stream<double> Function() get fonte => _fonte;

  Future<void> iniciar() async => start();
  Future<void> parar() async => stop();

  Future<void> start() async {
    if (_rodando) return;
    _rodando = true;
    ativo.value = true;
    try {
      final stream = _streamFixo ?? _fonte();
      _sub = stream.listen((amp) {
        final novo = amp.clamp(0.0, 1.0).toDouble();
        _amplitudeSuavizada = suavizarAmplitude(_amplitudeSuavizada, novo, 0.3);
        amplitude.value = _amplitudeSuavizada;
        blendShapes.value = blendShapesDeAmplitude(_amplitudeSuavizada);
      });
    } catch (_) {
      _rodando = false;
      ativo.value = false;
    }
  }

  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
    _rodando = false;
    ativo.value = false;
    _amplitudeSuavizada = 0;
    amplitude.value = 0;
    blendShapes.value = const BlendShapesFacial();
  }

  Future<void> ligar() async => start();
  Future<void> desligar() async => stop();
  Future<void> ativar() async => start();
  Future<void> desativar() async => stop();

  void dispose() {
    stop();
    blendShapes.dispose();
    ativo.dispose();
    amplitude.dispose();
  }
}

typedef AvatarMicService = AvatarMicrofoneService;
typedef MicrofoneAvatarService = AvatarMicrofoneService;
typedef AvatarMicrophoneService = AvatarMicrofoneService;

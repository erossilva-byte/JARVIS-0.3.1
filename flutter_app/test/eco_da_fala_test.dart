import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/estado_voz.dart';
import 'package:jarvis_nova/services/fala_jarvis.dart';
import 'package:jarvis_nova/services/kws_bridge.dart';
import 'package:jarvis_nova/services/kws_controller.dart';
import 'package:jarvis_nova/services/voz_jarvis.dart';

/// Voz local que só termina quando o teste mandar.
class _LocalQueFala extends VozJarvis {
  _LocalQueFala() : super(channel: const MethodChannel('teste/sem_canal'));

  final termina = Completer<bool>();
  bool parou = false;

  @override
  Future<bool> falar(String texto) => termina.future;

  @override
  Future<void> parar() async {
    parou = true;
  }
}

/// Ponte KWS falsa: o teste publica os eventos que o Android mandaria.
class _KwsFalso implements KwsGateway {
  final eventos = StreamController<String>.broadcast();
  final comandos = StreamController<KwsCommandEvent>.broadcast();
  final statusAtual = const KwsStatus(
    available: true,
    listening: true,
    engine: 'sherpa-onnx',
  );

  @override
  Stream<String> get wakeEvents => eventos.stream;

  @override
  Stream<KwsCommandEvent> get commandEvents => comandos.stream;

  @override
  Future<KwsStatus> status() async => statusAtual;

  @override
  Future<KwsStatus> start() async => statusAtual;

  @override
  Future<KwsStatus> stop() async => statusAtual;

  @override
  Future<KwsStatus> startTest({int seconds = 20}) async => statusAtual;

  @override
  Future<KwsStatus> definirSensibilidade(int valor) async => statusAtual;

  @override
  Future<KwsStatus> aplicarHotword() async => statusAtual;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    FalaJarvis.reiniciarFalaParaTeste();
    EstadoVoz.reiniciarParaTeste();
  });

  test('palavra de ativação no meio da fala cala o TTS e zera falando',
      () async {
    FalaJarvis.reiniciarFalaParaTeste();
    final local = _LocalQueFala();
    final fala = FalaJarvis(local: local, externaPronta: () => false);
    final ponte = _KwsFalso();
    var paradas = 0;
    final kws = KwsController(
      gateway: ponte,
      pararFala: () async {
        paradas++;
        await fala.parar();
      },
    );
    await kws.initialize();

    unawaited(fala.falar('uma resposta longa'));
    await Future<void>.delayed(Duration.zero);
    expect(FalaJarvis.falando, isTrue);

    ponte.eventos.add('Jarvis');
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(paradas, 1, reason: 'o microfone abriu com o JARVIS falando');
    expect(local.parou, isTrue);
    expect(FalaJarvis.falando, isFalse);
    expect(kws.capturando, isTrue);

    await ponte.eventos.close();
    await ponte.comandos.close();
    kws.dispose();
  });

  test('status “Ouvindo…” com a captura já aberta não cala a fala de novo',
      () async {
    FalaJarvis.reiniciarFalaParaTeste();
    final local = _LocalQueFala();
    final fala = FalaJarvis(local: local, externaPronta: () => false);
    final ponte = _KwsFalso();
    var paradas = 0;
    final kws = KwsController(
      gateway: ponte,
      pararFala: () async {
        paradas++;
        await fala.parar();
      },
    );
    await kws.initialize();

    unawaited(fala.falar('outra frase'));
    await Future<void>.delayed(Duration.zero);
    ponte.eventos.add('Jarvis');
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(paradas, 1);

    // Nova fala impossível com o microfone aberto (o anti-eco segura); mesmo
    // que o estado diga falando, a captura já aberta não cala de novo.
    FalaJarvis.reiniciarFalaParaTeste();
    await fala.falar('bloqueada');
    ponte.comandos.add(const KwsCommandEvent(
        type: 'command_status',
        message: 'Ouvindo sua pergunta ou comando em português…'));
    await Future<void>.delayed(Duration.zero);
    expect(paradas, 1, reason: 'a captura já estava aberta');

    await ponte.eventos.close();
    await ponte.comandos.close();
    kws.dispose();
  });

  test('sem fala em andamento o acordar não chama parar', () async {
    FalaJarvis.reiniciarFalaParaTeste();
    final ponte = _KwsFalso();
    var paradas = 0;
    final kws = KwsController(
      gateway: ponte,
      pararFala: () async {
        paradas++;
      },
    );
    await kws.initialize();

    ponte.eventos.add('Jarvis');
    await Future<void>.delayed(Duration.zero);
    expect(paradas, 0);
    expect(kws.capturando, isTrue);

    await ponte.eventos.close();
    await ponte.comandos.close();
    kws.dispose();
  });
}

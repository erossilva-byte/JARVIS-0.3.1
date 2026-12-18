import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/ambiente_da_pilula.dart';
import 'package:jarvis_nova/core/aparelho.dart';
import 'package:jarvis_nova/core/estado_voz.dart';
import 'package:jarvis_nova/core/ilha.dart';
import 'package:jarvis_nova/services/comandos_android_service.dart';
import 'package:jarvis_nova/services/fala_jarvis.dart';
import 'package:jarvis_nova/services/kws_bridge.dart';
import 'package:jarvis_nova/services/kws_controller.dart';
import 'package:jarvis_nova/services/pilula_service.dart';
import 'package:jarvis_nova/services/voz_jarvis.dart';

/// Voz local que só termina quando o teste mandar.
class _LocalLento extends VozJarvis {
  _LocalLento() : super(channel: const MethodChannel('teste/sem_canal'));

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

PilulaService _servico({
  required bool Function() falando,
  required bool Function() ouvindo,
  bool tocando = true,
}) =>
    PilulaService(
      relogio: () => DateTime(2026, 12, 16, 10, 0),
      faseEscuta: () => 'listening',
      lerAparelho: () async => const EstadoAparelho(bateria: 50),
      lerMidia: () async => ResultadoAparelho(
        ok: true,
        mensagem: '',
        detalhes: tocando
            ? const {'tocando': true, 'titulo': 'Tempo Perdido'}
            : const {},
      ),
      lerComandos: () async => const EstadoDosComandos(),
      lerAmbiente: () async => const AmbienteDaPilula(),
      lerUltimosComandos: () async => const [],
      lerUsoDoDia: () async => null,
      falando: falando,
      ouvindo: ouvindo,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    FalaJarvis.reiniciarFalaParaTeste();
    EstadoVoz.reiniciarParaTeste();
    PilulaService.reiniciarParaTeste();
  });

  test('FalaJarvis marca falando durante a fala e avisa ao começar e acabar',
      () async {
    FalaJarvis.reiniciarFalaParaTeste();
    final local = _LocalLento();
    final fala = FalaJarvis(local: local, externaPronta: () => false);
    var avisos = 0;
    FalaJarvis.aoMudarFala = () => avisos++;

    expect(FalaJarvis.falando, isFalse);
    final futuro = fala.falar('olá');
    await Future<void>.delayed(Duration.zero);
    expect(FalaJarvis.falando, isTrue,
        reason: 'enquanto a voz fala a pílula mostra falando');
    expect(avisos, 1);

    local.termina.complete(true);
    expect(await futuro, isTrue);
    expect(FalaJarvis.falando, isFalse);
    expect(avisos, 2);
  });

  test('parar a fala zera o estado falando na hora', () async {
    FalaJarvis.reiniciarFalaParaTeste();
    final local = _LocalLento();
    final fala = FalaJarvis(local: local, externaPronta: () => false);
    var avisos = 0;
    FalaJarvis.aoMudarFala = () => avisos++;

    unawaited(fala.falar('olá'));
    await Future<void>.delayed(Duration.zero);
    expect(FalaJarvis.falando, isTrue);

    await fala.parar();
    expect(FalaJarvis.falando, isFalse);
    expect(local.parou, isTrue);
    expect(avisos, 2);
  });

  test('KwsController marca capturando do acordar até o resultado do comando',
      () async {
    final ponte = _KwsFalso();
    final kws = KwsController(gateway: ponte);
    await kws.initialize();
    expect(kws.capturando, isFalse);
    expect(EstadoVoz.microfoneAberto, isFalse);

    ponte.eventos.add('Jarvis');
    await Future<void>.delayed(Duration.zero);
    expect(kws.capturando, isTrue);
    expect(EstadoVoz.microfoneAberto, isTrue);

    ponte.comandos.add(const KwsCommandEvent(
        type: 'command_status',
        message: 'Ouvindo sua pergunta ou comando em português…'));
    await Future<void>.delayed(Duration.zero);
    expect(kws.capturando, isTrue);

    ponte.comandos.add(const KwsCommandEvent(
        type: 'command_status', message: 'Processando transcrição local…'));
    await Future<void>.delayed(Duration.zero);
    expect(kws.capturando, isFalse,
        reason: 'processar transcrição já é microfone fechado');

    ponte.eventos.add('Jarvis');
    await Future<void>.delayed(Duration.zero);
    expect(kws.capturando, isTrue);
    ponte.comandos.add(
        const KwsCommandEvent(type: 'command_result', text: 'que horas são'));
    await Future<void>.delayed(Duration.zero);
    expect(kws.capturando, isFalse);
    expect(EstadoVoz.microfoneAberto, isFalse);

    ponte.eventos.add('Jarvis');
    await Future<void>.delayed(Duration.zero);
    ponte.comandos.add(const KwsCommandEvent(
        type: 'command_error', message: 'Não entendi.'));
    await Future<void>.delayed(Duration.zero);
    expect(kws.capturando, isFalse);

    await ponte.eventos.close();
    await ponte.comandos.close();
    kws.dispose();
  });

  test('pílula mostra falando e ouvindo por cima da música', () async {
    final falando = await _servico(falando: () => true, ouvindo: () => false)
        .lerRetrato();
    expect(falando.audio, EstadoDeAudio.falando);
    expect(falando.audioTexto, 'falando');

    final ouvindo = await _servico(falando: () => false, ouvindo: () => true)
        .lerRetrato();
    expect(ouvindo.audio, EstadoDeAudio.ouvindo);
    expect(ouvindo.audioTexto, 'ouvindo');

    final soMusica = await _servico(falando: () => false, ouvindo: () => false)
        .lerRetrato();
    expect(soMusica.audio, EstadoDeAudio.tocando);
    expect(soMusica.audioTexto, 'Tempo Perdido');

    final parado = await _servico(
      falando: () => false,
      ouvindo: () => false,
      tocando: false,
    ).lerRetrato();
    expect(parado.audio, EstadoDeAudio.silencio);
    expect(parado.audioTexto, 'quieto');
  });
}

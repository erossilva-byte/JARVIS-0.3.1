import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/services/kws_bridge.dart';
import 'package:jarvis_nova/services/kws_controller.dart';
import 'package:jarvis_nova/services/kws_settings_page.dart';
import 'package:jarvis_nova/services/palma_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FonteFalsa implements FonteMicrofonePalma {
  final StreamController<Uint8List> eventos =
      StreamController<Uint8List>.broadcast();
  bool permissao = true;
  int inicios = 0;
  int paradas = 0;

  @override
  Future<bool> temPermissao() async => permissao;

  @override
  Future<Stream<Uint8List>> iniciar() async {
    inicios++;
    return eventos.stream;
  }

  @override
  Future<void> parar() async {
    paradas++;
  }
}

class _GatewayFalso implements KwsGateway {
  KwsStatus atual = const KwsStatus(
    available: true,
    listening: false,
    engine: 'sherpa-onnx KWS',
    detail: 'em espera',
  );

  @override
  Stream<String> get wakeEvents => const Stream<String>.empty();
  @override
  Stream<KwsCommandEvent> get commandEvents =>
      const Stream<KwsCommandEvent>.empty();
  @override
  Future<KwsStatus> status() async => atual;
  @override
  Future<KwsStatus> start() async => atual;
  @override
  Future<KwsStatus> stop() async => atual;
  @override
  Future<KwsStatus> startTest({int seconds = 20}) async => atual;
  @override
  Future<KwsStatus> definirSensibilidade(int valor) async => atual;
  @override
  Future<KwsStatus> aplicarHotword() async => atual;
  @override
  Future<KwsStatus> definirMudo(bool mudo) async => atual;
}

const _taxa = 16000;

Uint8List _pcm16De(List<double> amostras) {
  final bytes = BytesBuilder();
  for (final v in amostras) {
    var n = (v.clamp(-1.0, 1.0) * 32767).round();
    if (n < 0) n += 65536;
    bytes.add(<int>[n & 0xff, (n >> 8) & 0xff]);
  }
  return bytes.toBytes();
}

List<double> _ruido(int ms) {
  final n = (_taxa * ms / 1000).round();
  return List<double>.generate(n, (i) {
    final x = math.sin(i * 12.9898) * 43758.5453;
    return (x - x.floorToDouble()) * 0.002;
  });
}

List<double> _palma(int ms) {
  final n = (_taxa * ms / 1000).round();
  return List<double>.generate(n, (i) {
    final base = 0.9 * (1 - i / n);
    return math.max(0.02, base * (i % 2 == 1 ? 1 : -1));
  });
}

Uint8List _sinalComPalma() =>
    _pcm16De(<double>[..._ruido(120), ..._palma(30), ..._ruido(200)]);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('P1: opção desligada por padrão, salvada em palma_ativar', () async {
    final palma = PalmaController(fonte: _FonteFalsa());
    await palma.carregar();
    expect(palma.ligada, isFalse);
    expect(palma.armada, isFalse);

    await palma.definirLigada(true);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('palma_ativar'), '1');
    expect(palma.ligada, isTrue);

    await palma.definirLigada(false);
    expect(prefs.getString('palma_ativar'), '0');
  });

  test('P1: detector recebe o áudio do microfone e dispara uma vez', () async {
    final fonte = _FonteFalsa();
    final eventos = <Map<String, dynamic>>[];
    final palma = PalmaController(
      fonte: fonte,
      aoDetectar: (evento) => eventos.add(evento),
    );
    await palma.carregar();
    await palma.definirLigada(true);
    await palma.atualizar(
      ocupado: false,
      wakeLigado: false,
      escutaGroqLigada: false,
      mudo: false,
    );
    expect(palma.armada, isTrue);
    expect(fonte.inicios, 1);

    fonte.eventos.add(_sinalComPalma());
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(eventos, hasLength(1));
    expect(eventos.single['palma'], isTrue);
    expect((eventos.single['pico'] as double) >= 0.35, isTrue);
    expect(palma.armada, isFalse);
    expect(fonte.paradas, 1);
  });

  test('P1: não roda junto com KWS, Groq, mudo ou microfone ocupado', () async {
    final fonte = _FonteFalsa();
    final palma = PalmaController(fonte: fonte);
    await palma.carregar();
    await palma.definirLigada(true);

    await palma.atualizar(
        ocupado: false, wakeLigado: true, escutaGroqLigada: false, mudo: false);
    expect(palma.armada, isFalse);
    await palma.atualizar(
        ocupado: false, wakeLigado: false, escutaGroqLigada: true, mudo: false);
    expect(palma.armada, isFalse);
    await palma.atualizar(
        ocupado: true, wakeLigado: false, escutaGroqLigada: false, mudo: false);
    expect(palma.armada, isFalse);
    await palma.atualizar(
        ocupado: false, wakeLigado: false, escutaGroqLigada: false, mudo: true);
    expect(palma.armada, isFalse);
    expect(fonte.inicios, 0);

    await palma.atualizar(
        ocupado: false, wakeLigado: false, escutaGroqLigada: false, mudo: false);
    expect(palma.armada, isTrue);
    expect(fonte.inicios, 1);

    // KWS ligou depois: a palma solta o microfone na hora.
    await palma.atualizar(
        ocupado: false, wakeLigado: true, escutaGroqLigada: false, mudo: false);
    expect(palma.armada, isFalse);
    expect(fonte.paradas, 1);
  });

  test('P1: sem permissão de microfone, avisa e não arma', () async {
    final fonte = _FonteFalsa()..permissao = false;
    final palma = PalmaController(fonte: fonte);
    await palma.carregar();
    await palma.definirLigada(true);
    await palma.atualizar(
        ocupado: false, wakeLigado: false, escutaGroqLigada: false, mudo: false);
    expect(palma.armada, isFalse);
    expect(palma.erro, contains('Permissão de microfone negada'));
  });

  testWidgets('P1: tela Voz e palavra de ativação mostra e salva a palma',
      (tester) async {
    final gateway = _GatewayFalso();
    final kws = KwsController(gateway: gateway);
    await kws.refresh();
    final fonte = _FonteFalsa();
    final palma = PalmaController(fonte: fonte);

    await tester.pumpWidget(MaterialApp(
      home: KwsSettingsPage(controller: kws, palma: palma),
    ));
    await tester.pumpAndSettle();

    final switchPalma = find.byKey(const ValueKey('palma-ativar'));
    await tester.dragUntilVisible(
        switchPalma, find.byType(ListView), const Offset(0, -300));
    await tester.ensureVisible(switchPalma);
    await tester.pumpAndSettle();
    expect(find.text('Acordar com uma palma'), findsOneWidget);
    await tester.tap(switchPalma);
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('palma_ativar'), '1');
    expect(palma.ligada, isTrue);
    expect(fonte.inicios, 1);
    expect(find.textContaining('Palma ligada'), findsOneWidget);

    // KWS está ouvindo: a palma não pode armar junto.
    gateway.atual = const KwsStatus(
      available: true,
      listening: true,
      engine: 'sherpa-onnx KWS',
      detail: 'escuta ativa',
    );
    await kws.refresh();
    expect(palma.armada, isFalse);
  });

}

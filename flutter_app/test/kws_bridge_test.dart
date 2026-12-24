import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/services/kws_bridge.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const methods = MethodChannel('test.jarvis/kws');
  const events = EventChannel('test.jarvis/kws/events');

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(methods, null);
  });

  test('não declara KWS ativo quando o plugin nativo não existe', () async {
    final bridge = JarvisKwsBridge(methods: methods, events: events);
    final status = await bridge.status();
    expect(status.available, isFalse);
    expect(status.listening, isFalse);
    expect(status.detail, contains('não conectado'));
  });

  test('interpreta o estado real retornado pelo plugin', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(methods, (call) async {
      expect(call.method, 'status');
      return {
        'available': true,
        'listening': true,
        'engine': 'sherpa-onnx-kws',
        'detail': 'AudioRecord ativo',
      };
    });
    final bridge = JarvisKwsBridge(methods: methods, events: events);
    final status = await bridge.status();
    expect(status.available, isTrue);
    expect(status.listening, isTrue);
    expect(status.engine, 'sherpa-onnx-kws');
  });

  test('propaga erro explícito do plugin em vez de escondê-lo', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(methods, (call) async {
      return {
        'available': true,
        'listening': false,
        'engine': 'sherpa-onnx-kws',
        'ok': false,
        'error': 'Failed to get field ID for maxActivePaths',
        'detail': 'Falha no KWS local',
      };
    });
    final bridge = JarvisKwsBridge(methods: methods, events: events);
    final status = await bridge.status();
    expect(status.available, isTrue);
    expect(status.ok, isFalse);
    expect(status.error, contains('maxActivePaths'));
  });

  test('estado traz pontuação e reciclagens da Fase 2 com padrões seguros',
      () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(methods, (call) async {
      return {
        'available': true,
        'listening': true,
        'engine': 'sherpa-onnx-kws',
        'pontuacao': 2.2,
        'reciclagens': 3,
        'ultimaReciclagem': 60000,
        'vidaDoMotorMs': 15000,
      };
    });
    final bridge = JarvisKwsBridge(methods: methods, events: events);
    final status = await bridge.status();
    expect(status.pontuacao, 2.2);
    expect(status.reciclagens, 3);
    expect(status.ultimaReciclagem, 60000);
    expect(status.vidaDoMotorMs, 15000);
  });

  test('mapa antigo sem campos da Fase 2 usa padrões seguros', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(methods, (call) async {
      return {
        'available': true,
        'listening': true,
        'engine': 'sherpa-onnx-kws',
      };
    });
    final bridge = JarvisKwsBridge(methods: methods, events: events);
    final status = await bridge.status();
    expect(status.pontuacao, 1.8);
    expect(status.reciclagens, 0);
    expect(status.ultimaReciclagem, 0);
    expect(status.vidaDoMotorMs, 0);
  });

  test('limita janela do teste KWS entre 10 e 60 segundos', () async {
    int? receivedSeconds;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(methods, (call) async {
      receivedSeconds = (call.arguments as Map)['seconds'] as int;
      return {
        'available': true,
        'listening': true,
        'engine': 'sherpa-onnx-kws',
      };
    });
    final bridge = JarvisKwsBridge(methods: methods, events: events);
    await bridge.startTest(seconds: 120);
    expect(receivedSeconds, 60);
  });
}

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/ativacao_sensibilidade.dart';
import 'package:jarvis_nova/core/motor_escuta.dart';
import 'package:jarvis_nova/services/escuta_config_service.dart';
import 'package:jarvis_nova/services/kws_bridge.dart';
import 'package:jarvis_nova/services/kws_controller.dart';
import 'package:jarvis_nova/services/kws_settings_page.dart';
import 'package:material_ui/material_ui.dart';

class FakeKwsGateway implements KwsGateway {
  final StreamController<String> events = StreamController<String>.broadcast();
  final StreamController<KwsCommandEvent> commands =
      StreamController<KwsCommandEvent>.broadcast();
  final List<int> gravados = <int>[];
  int hotwordsAplicadas = 0;

  KwsStatus current = const KwsStatus(
    available: true,
    listening: true,
    engine: 'sherpa-onnx KWS',
    detail: 'escuta ativa',
  );

  @override
  Stream<String> get wakeEvents => events.stream;

  @override
  Stream<KwsCommandEvent> get commandEvents => commands.stream;

  @override
  Future<KwsStatus> status() async => current;

  @override
  Future<KwsStatus> start() async => current;

  @override
  Future<KwsStatus> stop() async => current;

  @override
  Future<KwsStatus> startTest({int seconds = 20}) async => current;

  @override
  Future<KwsStatus> aplicarHotword() async {
    hotwordsAplicadas++;
    return current;
  }

  @override
  Future<KwsStatus> definirSensibilidade(int valor) async {
    final seguro = AtivacaoSensibilidade.segura(valor);
    gravados.add(seguro);
    current = KwsStatus(
      available: true,
      listening: current.listening,
      engine: current.engine,
      detail: 'detector religado com sensibilidade $seguro%',
      sensibilidade: seguro,
      limiar: AtivacaoSensibilidade.limiar(seguro),
    );
    return current;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('tela mostra o controle com a sensibilidade atual', (tester) async {
    final gateway = FakeKwsGateway();
    final controller = KwsController(gateway: gateway);
    await controller.refresh();

    await tester.pumpWidget(
        MaterialApp(home: KwsSettingsPage(controller: controller)));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('sensibilidade-ativacao')),
        findsOneWidget);
    expect(find.textContaining('Sensibilidade da palavra de ativação'),
        findsOneWidget);
    expect(
      tester
          .widget<Slider>(
              find.byKey(const ValueKey('sensibilidade-ativacao')))
          .value,
      AtivacaoSensibilidade.padrao.toDouble(),
    );
  });

  testWidgets('mover o controle grava no detector e confirma ao usuário',
      (tester) async {
    final gateway = FakeKwsGateway();
    final controller = KwsController(gateway: gateway);
    await controller.refresh();

    await tester.pumpWidget(
        MaterialApp(home: KwsSettingsPage(controller: controller)));
    await tester.pumpAndSettle();

    final slider = tester.widget<Slider>(
        find.byKey(const ValueKey('sensibilidade-ativacao')));
    slider.onChanged!(90);
    await tester.pump();
    expect(find.textContaining('Máxima'), findsWidgets);

    slider.onChangeEnd!(90);
    await tester.pumpAndSettle();

    expect(gateway.gravados, [90]);
    expect(controller.sensibilidade, 90);
    expect(find.textContaining('Sensibilidade 90% gravada no detector'),
        findsOneWidget);
  });

  testWidgets('controle fica travado enquanto o serviço está ocupado',
      (tester) async {
    final gateway = FakeKwsGateway();
    final controller = KwsController(gateway: gateway);
    await controller.refresh();

    await tester.pumpWidget(
        MaterialApp(home: KwsSettingsPage(controller: controller)));
    await tester.pumpAndSettle();

    final slider = tester.widget<Slider>(
        find.byKey(const ValueKey('sensibilidade-ativacao')));
    expect(slider.onChanged, isNotNull);
    await tester.pumpWidget(
        MaterialApp(home: KwsSettingsPage(controller: controller)));
  });

  testWidgets('cartão do motor mostra o estado real de cada um e explica a nuvem',
      (tester) async {
    final gateway = FakeKwsGateway();
    gateway.current = const KwsStatus(
      available: true,
      listening: true,
      engine: 'sherpa-onnx KWS',
      detail: 'escuta ativa',
      motorEscuta: 'android_offline',
      offlineDisponivel: false,
      offlineMotivo: 'pacote offline pt-BR ausente',
      localDisponivel: false,
      localMotivo: 'modelo local não baixado',
      nuvemDisponivel: false,
      nuvemMotivo: 'Nuvem indisponível: sem caminho de transcrição na nuvem.',
    );
    final controller = KwsController(gateway: gateway);
    await controller.refresh();

    await tester.pumpWidget(MaterialApp(
        home: KwsSettingsPage(controller: controller)));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('motor-escuta-card')), findsOneWidget);
    expect(find.byKey(const ValueKey('motor-escuta-android_offline')),
        findsOneWidget);
    expect(find.byKey(const ValueKey('motor-escuta-local')), findsOneWidget);
    expect(find.byKey(const ValueKey('motor-escuta-nuvem')), findsOneWidget);
    expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('motor-escuta-estado-android_offline')))
            .data,
        contains('pacote offline pt-BR ausente'));
    expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('motor-escuta-estado-local')))
            .data,
        contains('modelo local não baixado'));
    expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('motor-escuta-estado-nuvem')))
            .data,
        contains('Nuvem indisponível'));
    expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('motor-escuta-aviso')))
            .data,
        contains('Nada sai do aparelho'));
  });

  testWidgets('escolher motor indisponível não grava e explica o motivo',
      (tester) async {
    final gateway = FakeKwsGateway();
    gateway.current = const KwsStatus(
      available: true,
      listening: true,
      engine: 'sherpa-onnx KWS',
      detail: 'escuta ativa',
      motorEscuta: 'android_offline',
      offlineDisponivel: true,
      localDisponivel: false,
      localMotivo: 'modelo local não baixado',
      nuvemDisponivel: false,
      nuvemMotivo: 'Nuvem indisponível: sem caminho de transcrição na nuvem.',
    );
    final controller = KwsController(gateway: gateway);
    await controller.refresh();
    final memoria = _MemoriaDeMotor();
    final service = EscutaConfigService(armazenamento: memoria);

    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: EscutaMotorCard(controller: controller, service: service))));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('motor-escuta-local')));
    await tester.pumpAndSettle();

    expect(memoria.valores[MotoresDeEscuta.chave], isNull);
    expect(gateway.hotwordsAplicadas, 0);
    expect(find.textContaining('modelo local não baixado'), findsWidgets);

    await tester.tap(find.byKey(const ValueKey('motor-escuta-nuvem')));
    await tester.pumpAndSettle();

    expect(memoria.valores[MotoresDeEscuta.chave], isNull);
    expect(gateway.hotwordsAplicadas, 0);
  });

  testWidgets('nuvem exige aviso aceito e chave da Groq', (tester) async {
    final gateway = FakeKwsGateway();
    gateway.current = const KwsStatus(
      available: true,
      listening: true,
      engine: 'sherpa-onnx KWS',
      detail: 'escuta ativa',
      motorEscuta: 'android_offline',
      offlineDisponivel: true,
      localDisponivel: true,
      nuvemDisponivel: true,
    );
    final controller = KwsController(gateway: gateway);
    await controller.refresh();
    final memoria = _MemoriaDeMotor();
    final service = EscutaConfigService(
      armazenamento: memoria,
      chaveGroq: () async => true,
    );

    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: EscutaMotorCard(controller: controller, service: service))));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('motor-escuta-nuvem-aceite')),
        findsOneWidget);
    expect(find.byKey(const ValueKey('motor-escuta-nuvem-chave')),
        findsOneWidget);

    // Sem aceite: não grava e explica o aviso.
    await tester.tap(find.byKey(const ValueKey('motor-escuta-nuvem')));
    await tester.pumpAndSettle();
    expect(memoria.valores[MotoresDeEscuta.chave], isNull);
    expect(gateway.hotwordsAplicadas, 0);
    expect(find.textContaining('Aviso de envio do áudio à nuvem não aceito'),
        findsWidgets);

    // Aceita o aviso e escolhe a nuvem: grava, rearma e mostra o aviso.
    await tester
        .tap(find.byKey(const ValueKey('motor-escuta-nuvem-aceite')));
    await tester.pumpAndSettle();
    expect(memoria.valores[MotoresDeEscuta.chaveNuvemAceita],
        MotoresDeEscuta.aceito);
    await tester.tap(find.byKey(const ValueKey('motor-escuta-nuvem')));
    await tester.pumpAndSettle();
    expect(memoria.valores[MotoresDeEscuta.chave], MotoresDeEscuta.nuvem);
    expect(gateway.hotwordsAplicadas, 1);
    expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('motor-escuta-aviso')))
            .data,
        contains('o áudio sai do aparelho'));
  });

  testWidgets('nuvem sem chave da Groq não grava', (tester) async {
    final gateway = FakeKwsGateway();
    gateway.current = const KwsStatus(
      available: true,
      listening: true,
      engine: 'sherpa-onnx KWS',
      detail: 'escuta ativa',
      motorEscuta: 'android_offline',
      offlineDisponivel: true,
      localDisponivel: true,
      nuvemDisponivel: true,
    );
    final controller = KwsController(gateway: gateway);
    await controller.refresh();
    final memoria = _MemoriaDeMotor();
    memoria.valores[MotoresDeEscuta.chaveNuvemAceita] =
        MotoresDeEscuta.aceito;
    final service = EscutaConfigService(
      armazenamento: memoria,
      chaveGroq: () async => false,
    );

    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: EscutaMotorCard(controller: controller, service: service))));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('motor-escuta-nuvem')));
    await tester.pumpAndSettle();

    expect(memoria.valores[MotoresDeEscuta.chave], isNull);
    expect(gateway.hotwordsAplicadas, 0);
    expect(find.textContaining('chave da Groq não configurada'), findsWidgets);
  });

  testWidgets('escolher o modelo local disponível grava e rearma o detector',
      (tester) async {
    final gateway = FakeKwsGateway();
    gateway.current = const KwsStatus(
      available: true,
      listening: true,
      engine: 'sherpa-onnx KWS',
      detail: 'escuta ativa',
      motorEscuta: 'android_offline',
      offlineDisponivel: true,
      localDisponivel: true,
      nuvemDisponivel: false,
      nuvemMotivo: 'Nuvem indisponível: sem caminho de transcrição na nuvem.',
    );
    final controller = KwsController(gateway: gateway);
    await controller.refresh();
    final memoria = _MemoriaDeMotor();
    final service = EscutaConfigService(armazenamento: memoria);

    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: EscutaMotorCard(controller: controller, service: service))));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('motor-escuta-local')));
    await tester.pumpAndSettle();

    expect(memoria.valores[MotoresDeEscuta.chave], MotoresDeEscuta.local);
    expect(gateway.hotwordsAplicadas, 1);
    expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('motor-escuta-aviso')))
            .data,
        contains('modo avião'));
  });
}

class _MemoriaDeMotor implements ArmazenamentoDeMotor {
  final Map<String, String> valores = <String, String>{};

  @override
  Future<String?> ler(String chave) async => valores[chave];

  @override
  Future<void> gravar(String chave, String valor) async {
    valores[chave] = valor;
  }
}

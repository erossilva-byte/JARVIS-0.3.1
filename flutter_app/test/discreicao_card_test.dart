import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/discreicao.dart';
import 'package:jarvis_nova/services/discreicao_card.dart';
import 'package:jarvis_nova/services/discreicao_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Pílula de mentira: registra a atualização e responde o que o teste mandar.
class GatewayFalso implements DiscreicaoGateway {
  GatewayFalso({this.ok = true});

  bool ok;
  int atualizacoes = 0;

  @override
  Future<bool> atualizarPilula() async {
    atualizacoes++;
    return ok;
  }
}

Future<void> abrir(WidgetTester tester, {DiscreicaoGateway? gateway}) async {
  tester.view.physicalSize = const Size(520, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: DiscreicaoCard(gateway: gateway ?? GatewayFalso()),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

bool lerSwitch(WidgetTester tester) => tester
    .widget<Switch>(find.byKey(const ValueKey('discreicao-switch')))
    .value;

void main() {
  setUp(() {
    Discreicao.reiniciarParaTeste();
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(Discreicao.reiniciarParaTeste);

  testWidgets('começa desligado, com voz e pílula normais', (tester) async {
    await abrir(tester);

    expect(find.byKey(const ValueKey('discreicao-card')), findsOneWidget);
    expect(lerSwitch(tester), isFalse);
    expect(find.textContaining('Desligado'), findsOneWidget);
    expect(find.textContaining('O QUE ELE NÃO FAZ'), findsOneWidget);
  });

  testWidgets('ligar grava, aplica na pílula e muda a voz', (tester) async {
    final gateway = GatewayFalso();
    await abrir(tester, gateway: gateway);

    await tester.tap(find.byKey(const ValueKey('discreicao-switch')));
    await tester.pumpAndSettle();

    expect(lerSwitch(tester), isTrue);
    expect(Discreicao.ativa, isTrue);
    expect(Discreicao.falaPermitida, isFalse);
    expect(await DiscreicaoStore().carregar(), isTrue);
    expect(gateway.atualizacoes, 1);
    expect(find.textContaining('A voz ficou muda'), findsOneWidget);
  });

  testWidgets('desligar volta a voz e a pílula ao normal', (tester) async {
    await DiscreicaoStore().salvar(true);
    final gateway = GatewayFalso();
    await abrir(tester, gateway: gateway);
    expect(lerSwitch(tester), isTrue);

    await tester.tap(find.byKey(const ValueKey('discreicao-switch')));
    await tester.pumpAndSettle();

    expect(lerSwitch(tester), isFalse);
    expect(Discreicao.falaPermitida, isTrue);
    expect(await DiscreicaoStore().carregar(), isFalse);
    expect(find.textContaining('voltaram ao normal'), findsOneWidget);
  });

  testWidgets('sem pílula ativa, o cartão diz em vez de fingir o cinza',
      (tester) async {
    await abrir(tester, gateway: GatewayFalso(ok: false));

    await tester.tap(find.byKey(const ValueKey('discreicao-switch')));
    await tester.pumpAndSettle();

    expect(Discreicao.ativa, isTrue, reason: 'a preferência foi gravada');
    expect(await DiscreicaoStore().carregar(), isTrue);
    expect(find.byKey(const ValueKey('discreicao-aviso')), findsOneWidget);
    expect(find.textContaining('pílula não está ativa'), findsOneWidget);
  });

  testWidgets('preferência já ligada aparece ao abrir', (tester) async {
    SharedPreferences.setMockInitialValues({Discreicao.chave: true});

    await abrir(tester);

    expect(lerSwitch(tester), isTrue);
    expect(find.textContaining('voz muda'), findsWidgets);
  });
}

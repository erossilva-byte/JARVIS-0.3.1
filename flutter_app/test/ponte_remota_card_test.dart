import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/services/ponte_remota_card.dart';
import 'package:jarvis_nova/services/ponte_remota_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> abrir(
  WidgetTester tester, {
  void Function(bool)? aoMudar,
}) async {
  tester.view.physicalSize = const Size(520, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: PonteRemotaCard(aoMudar: aoMudar),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

bool lerSwitch(WidgetTester tester) => tester
    .widget<Switch>(find.byKey(const ValueKey('ponte-remota-switch')))
    .value;

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('começa desligada, só com a rede local', (tester) async {
    expect(PonteRemotaStore.chave, 'jarvis.ponte.tunel');
    await abrir(tester);

    expect(find.byKey(const ValueKey('ponte-remota-card')), findsOneWidget);
    expect(lerSwitch(tester), isFalse);
    expect(find.textContaining('só a rede local fala'), findsOneWidget);
    expect(find.byKey(const ValueKey('ponte-remota-limite')), findsOneWidget);
  });

  testWidgets('ligar grava, avisa a tela e exige assinatura', (tester) async {
    bool? avisado;
    await abrir(tester, aoMudar: (valor) => avisado = valor);

    await tester.tap(find.byKey(const ValueKey('ponte-remota-switch')));
    await tester.pumpAndSettle();

    expect(lerSwitch(tester), isTrue);
    expect(avisado, isTrue);
    expect(await PonteRemotaStore().carregar(), isTrue);
    expect(find.textContaining('100.64.0.0/10'), findsOneWidget);
    expect(find.textContaining('*.ts.net'), findsOneWidget);
    expect(find.textContaining('HMAC-SHA256'), findsOneWidget);
  });

  testWidgets('desligar volta a recusar o túnel', (tester) async {
    SharedPreferences.setMockInitialValues({PonteRemotaStore.chave: true});
    await abrir(tester);
    expect(lerSwitch(tester), isTrue);

    await tester.tap(find.byKey(const ValueKey('ponte-remota-switch')));
    await tester.pumpAndSettle();

    expect(lerSwitch(tester), isFalse);
    expect(await PonteRemotaStore().carregar(), isFalse);
    expect(find.textContaining('só a rede local'), findsOneWidget);
  });

  testWidgets('o limite do PC que ainda não assina é dito', (tester) async {
    await abrir(tester);

    expect(find.textContaining('ainda fala jarvis/2'), findsOneWidget);
    expect(find.textContaining('nada executa sem a assinatura'), findsOneWidget);
  });
}

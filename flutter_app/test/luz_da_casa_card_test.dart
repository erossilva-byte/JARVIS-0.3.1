import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/luz_da_casa.dart';
import 'package:jarvis_nova/services/luz_da_casa_card.dart';
import 'package:jarvis_nova/services/luz_da_casa_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> abrir(WidgetTester tester) async {
  tester.view.physicalSize = const Size(520, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(const MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(child: LuzDaCasaCard()),
    ),
  ));
  await tester.pumpAndSettle();
}

bool marcado(WidgetTester tester, EscolhaDeLuz escolha) => tester
    .widget<ChoiceChip>(find.byKey(ValueKey('luz-escolha-${escolha.chave}')))
    .selected;

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('começa perguntando, sem lâmpada configurada', (tester) async {
    expect(LuzDaCasaStore.chaveEscolha, 'jarvis.luz.escolha');
    expect(LuzDaCasaStore.chaveHost, 'jarvis.luz.host');

    await abrir(tester);

    expect(find.byKey(const ValueKey('luz-da-casa-card')), findsOneWidget);
    expect(marcado(tester, EscolhaDeLuz.perguntar), isTrue);
    expect(find.textContaining('primeira vez ele pergunta'), findsOneWidget);
  });

  testWidgets('escolher lâmpada grava e avisa', (tester) async {
    await abrir(tester);

    await tester.tap(find.byKey(const ValueKey('luz-escolha-lampada')));
    await tester.pumpAndSettle();

    expect(marcado(tester, EscolhaDeLuz.lampada), isTrue);
    expect(await LuzDaCasaStore().carregarEscolha(), EscolhaDeLuz.lampada);
    expect(find.byKey(const ValueKey('luz-aviso')), findsOneWidget);
  });

  testWidgets('endereço inválido é recusado; válido é gravado',
      (tester) async {
    await abrir(tester);

    await tester.enterText(find.byKey(const ValueKey('luz-host')), '8.8.8.8');
    await tester.tap(find.byKey(const ValueKey('luz-salvar-host')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Endereço inválido'), findsOneWidget);

    await tester.enterText(
        find.byKey(const ValueKey('luz-host')), '192.168.0.50');
    await tester.tap(find.byKey(const ValueKey('luz-salvar-host')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Endereço da Shelly gravado'), findsOneWidget);
    expect(await LuzDaCasaStore().carregarHost(), '192.168.0.50');
  });
}

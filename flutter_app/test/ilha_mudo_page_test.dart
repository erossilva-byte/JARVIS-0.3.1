import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/services/ilha_dinamica_page.dart';
import 'package:jarvis_nova/services/ilha_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    IlhaConfigStore.reiniciarParaTeste();
  });

  testWidgets('controle da ilha liga e desliga a ação de mudo do microfone',
      (tester) async {
    tester.view.physicalSize = const Size(1000, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: IlhaDinamicaPage()));
    await tester.pump();
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)));
    await tester.pump();
    await tester.pumpAndSettle();

    final controle = find.byKey(const ValueKey('ilha-acao-microfone'));
    expect(controle, findsOneWidget);
    expect(IlhaConfigStore.config.acaoMicrofone, isTrue);

    final tile = tester.widget<SwitchListTile>(controle);
    expect(tile.onChanged, isNotNull);
    tile.onChanged!(false);
    await tester.pumpAndSettle();
    expect(IlhaConfigStore.config.acaoMicrofone, isFalse);

    tester.widget<SwitchListTile>(controle).onChanged!(true);
    await tester.pumpAndSettle();
    expect(IlhaConfigStore.config.acaoMicrofone, isTrue);
  });
}

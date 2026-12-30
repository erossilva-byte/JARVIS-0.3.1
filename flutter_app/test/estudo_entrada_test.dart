import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/drawer.dart';
import 'package:jarvis_nova/services/estudo_page.dart';
import 'package:material_ui/material_ui.dart';

/// Entrada visível do modo de estudo: item na gaveta e tela com os modos.
void main() {
  testWidgets('a gaveta abre o modo de estudo em um toque', (tester) async {
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var estudo = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        drawer: JarvisDrawer(
          onSelectTab: (_) {},
          onProviders: () {},
          onKws: () {},
          onVozExterna: () {},
          onNucleo: () {},
          onModule: (_) {},
          onSettings: () {},
          onTutorial: () {},
          onEstudo: () => estudo++,
          kwsLabel: 'PRONTO · EM ESPERA',
          kwsColor: const Color(0xFF64E6B1),
        ),
      ),
    ));

    tester.state<ScaffoldState>(find.byType(Scaffold)).openDrawer();
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('gaveta-estudo')), findsOneWidget);
    expect(find.text('Modo de estudo'), findsOneWidget);

    await tester.tap(find.text('Modo de estudo'));
    await tester.pumpAndSettle();
    expect(estudo, 1);
  });

  testWidgets('a tela do modo de estudo mostra os modos e o botão Executar',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: EstudoPage()));
    await tester.pumpAndSettle();

    expect(find.text('MODO DE ESTUDO'), findsOneWidget);
    for (final modo in <String>[
      'explicar',
      'resumir',
      'flashcards',
      'quiz',
      'plano',
      'progresso',
    ]) {
      expect(find.byKey(ValueKey('estudo-modo-$modo')), findsOneWidget);
    }
    expect(find.byKey(const ValueKey('estudo-executar')), findsOneWidget);
  });
}

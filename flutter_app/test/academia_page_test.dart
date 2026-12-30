import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/palco.dart';
import 'package:jarvis_nova/services/academia_store.dart';
import 'package:jarvis_nova/services/palco_service.dart';
import 'package:jarvis_nova/services/estudo_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Modo Academia dentro do Modo de estudo: entrada visível, treino por foco,
/// próximo exercício, imagem (pelo palco) e persistência no aparelho.
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  Future<void> abrirAcademia(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 4200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: EstudoPage()));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('estudo-modo-academia')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('estudo-modo-academia')));
    await tester.pumpAndSettle();
  }

  testWidgets('a aba Academia mostra a seção com foco, treino e imagem', (tester) async {
    await abrirAcademia(tester);
    expect(find.text('MODO ACADEMIA'), findsOneWidget);
    expect(find.byKey(const ValueKey('academia-foco')), findsOneWidget);
    expect(find.byKey(const ValueKey('academia-treino')), findsOneWidget);
    expect(find.byKey(const ValueKey('academia-montar')), findsOneWidget);
    expect(find.byKey(const ValueKey('academia-proximo')), findsOneWidget);
    expect(find.byKey(const ValueKey('academia-imagem')), findsOneWidget);
  });

  testWidgets('montar treino mostra o exercício e próximo exercício avança', (tester) async {
    await abrirAcademia(tester);

    await tester.tap(find.byKey(const ValueKey('academia-montar')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('academia-exercicio')), findsOneWidget);
    expect(find.text('Flexão de braço'), findsOneWidget);
    expect(find.textContaining('Exercício 1 de'), findsAtLeastNWidgets(1));
    final salva = await AcademiaStore.carregar();
    expect(salva, isNotNull);
    expect(salva!.foco, 'corpo todo');

    await tester.tap(find.byKey(const ValueKey('academia-proximo')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Exercício 2 de'), findsAtLeastNWidgets(1));
    final avancada = await AcademiaStore.carregar();
    expect(avancada!.indice, 1);
  });

  testWidgets('falha de imagem avisa sem apagar as instruções do exercício', (tester) async {
    tester.view.physicalSize = const Size(1200, 4200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MaterialApp(
      home: EstudoPage(
        iniciarEmAcademia: true,
        focoInicial: 'peito',
        buscarImagem: (PedidoPalco pedido) async =>
            throw const PalcoException('Sem internet agora.'),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Flexão de braço'), findsOneWidget);
    expect(find.textContaining('Exercício 1 de'), findsAtLeastNWidgets(1));

    await tester.tap(find.byKey(const ValueKey('academia-imagem')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('academia-erro')), findsOneWidget);
    expect(find.textContaining('instruções do exercício continuam valendo'), findsOneWidget);
    expect(find.text('Flexão de braço'), findsOneWidget);
  });
}

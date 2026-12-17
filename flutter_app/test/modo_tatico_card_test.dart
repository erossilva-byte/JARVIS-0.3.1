import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/modo_tatico.dart';
import 'package:jarvis_nova/services/modo_tatico_card.dart';
import 'package:jarvis_nova/services/modo_tatico_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> abrir(
  WidgetTester tester, {
  void Function(ModoTatico)? aoMudar,
}) async {
  tester.view.physicalSize = const Size(520, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: ModoTaticoCard(aoMudar: aoMudar),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

bool marcado(WidgetTester tester, ModoTatico modo) => tester
    .widget<ChoiceChip>(find.byKey(ValueKey('modo-tatico-${modo.name}')))
    .selected;

void main() {
  setUp(() {
    ModoTaticoAtivo.reiniciarParaTeste();
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(ModoTaticoAtivo.reiniciarParaTeste);

  testWidgets('começa no modo livre, com tudo liberado', (tester) async {
    expect(ModoTaticoStore.chave, 'jarvis.modo.tatico');
    await abrir(tester);

    expect(find.byKey(const ValueKey('modo-tatico-card')), findsOneWidget);
    expect(marcado(tester, ModoTatico.livre), isTrue);
    expect(find.textContaining('Tudo liberado'), findsOneWidget);
    expect(find.byKey(const ValueKey('modo-tatico-bloqueado')), findsNothing);
  });

  testWidgets('escolher engenharia grava, avisa a página e mostra o bloqueio',
      (tester) async {
    ModoTatico? avisado;
    await abrir(tester, aoMudar: (modo) => avisado = modo);

    await tester.tap(find.byKey(const ValueKey('modo-tatico-engenharia')));
    await tester.pumpAndSettle();

    expect(marcado(tester, ModoTatico.engenharia), isTrue);
    expect(avisado, ModoTatico.engenharia);
    expect(ModoTaticoAtivo.modo, ModoTatico.engenharia);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(ModoTaticoStore.chave), 'engenharia');
    expect(find.textContaining('Bloqueado neste modo'), findsOneWidget);
    expect(find.textContaining('fichas de pessoas'), findsWidgets);
    expect(find.byKey(const ValueKey('modo-tatico-aviso')), findsOneWidget);
  });

  testWidgets('modo gravado aparece marcado ao abrir', (tester) async {
    SharedPreferences.setMockInitialValues({ModoTaticoStore.chave: 'estudos'});

    await abrir(tester);

    expect(marcado(tester, ModoTatico.estudos), isTrue);
    expect(find.textContaining('Memória, arquivos, palco'), findsOneWidget);
  });

  testWidgets('o sistema fica liberado em qualquer modo', (tester) async {
    await abrir(tester);

    await tester.tap(find.byKey(const ValueKey('modo-tatico-casa')));
    await tester.pumpAndSettle();

    final liberado = tester.widget<Text>(
        find.byKey(const ValueKey('modo-tatico-liberado')));
    expect(liberado.data, contains('sistema e ajustes'));
  });

  testWidgets('o cartão diz que as ações do aparelho entram no filtro',
      (tester) async {
    await abrir(tester);

    expect(find.textContaining('ações do aparelho pedidas por voz'),
        findsOneWidget);
    expect(find.byKey(const ValueKey('modo-tatico-limite-acoes')),
        findsOneWidget);
    expect(find.textContaining('toque direto nas telas'), findsOneWidget);
  });
}

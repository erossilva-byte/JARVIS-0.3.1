import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/medicao_escuta.dart';
import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/services/diagnostico_escuta_card.dart';
import 'package:jarvis_nova/services/medicao_escuta_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> abrir(WidgetTester tester) async {
  tester.view.physicalSize = const Size(500, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(const MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(child: DiagnosticoEscutaCard()),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('sem amostra, mostra o texto honesto e não oferece engano',
      (tester) async {
    await abrir(tester);

    expect(find.byKey(const ValueKey('diagnostico-escuta-card')),
        findsOneWidget);
    expect(find.textContaining('Sem medição'), findsOneWidget);
    expect(find.byKey(const ValueKey('diagnostico-escuta-engano')),
        findsNothing);
  });

  testWidgets('numeros gravados aparecem e limpar zera a medição',
      (tester) async {
    await MedicaoEscutaStore().registrar(AmostraDaEscuta(
      momento: DateTime.now().subtract(const Duration(minutes: 1)),
      persona: Persona.jarvis,
      motor: 'androidOffline',
      duracaoMs: 420,
      resultado: 'ok',
      reciclagens: 1,
      locutor: 'compativel',
    ));
    await abrir(tester);

    expect(find.textContaining('1 ativação(ões)'), findsOneWidget);
    expect(find.textContaining('420 ms'), findsWidgets);
    expect(find.byKey(const ValueKey('diagnostico-escuta-engano')),
        findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('diagnostico-escuta-limpar')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Sem medição'), findsOneWidget);
    expect((await MedicaoEscutaStore().carregar()).total, 0);
  });

  testWidgets('marcar último disparo como engano grava a marca',
      (tester) async {
    await MedicaoEscutaStore().registrar(AmostraDaEscuta(
      momento: DateTime.now().subtract(const Duration(minutes: 1)),
      persona: Persona.ultron,
      duracaoMs: 300,
    ));
    await abrir(tester);

    await tester.tap(find.byKey(const ValueKey('diagnostico-escuta-engano')));
    await tester.pumpAndSettle();

    expect(find.textContaining('enganos 1'), findsOneWidget);
    final salvo = await MedicaoEscutaStore().carregar();
    expect(salvo.amostras.last.engano, isTrue);
  });

  testWidgets('o cartão diz que nenhum áudio ou texto falado é guardado',
      (tester) async {
    await abrir(tester);
    expect(find.textContaining('Nenhum áudio ou texto'), findsOneWidget);
  });
}

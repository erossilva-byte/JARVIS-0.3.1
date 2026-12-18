import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/medicao_ativacao.dart';
import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/services/medicao_ativacao_card.dart';
import 'package:jarvis_nova/services/medicao_ativacao_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> abrir(WidgetTester tester, {Persona? persona}) async {
  tester.view.physicalSize = const Size(500, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: MedicaoAtivacaoCard(persona: persona),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    PersonaAtiva.reiniciarParaTeste();
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(PersonaAtiva.reiniciarParaTeste);

  testWidgets('sem tentativa, mostra o alvo e a taxa vazia', (tester) async {
    await abrir(tester, persona: Persona.ultron);

    expect(find.byKey(const ValueKey('medicao-ativacao-card')), findsOneWidget);
    expect(find.textContaining('Medir a palavra do ULTRON'), findsOneWidget);
    expect(find.textContaining('Sem tentativas ainda'), findsOneWidget);
    expect(find.textContaining('50'), findsWidgets);
  });

  testWidgets('tocar em acordou grava a tentativa e atualiza a taxa',
      (tester) async {
    await abrir(tester, persona: Persona.ultron);

    await tester.tap(find.byKey(const ValueKey('medicao-acertou')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('medicao-acertou')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('medicao-falhou')));
    await tester.pumpAndSettle();

    expect(find.textContaining('3 de 50'), findsOneWidget);
    expect(find.textContaining('2 acerto(s)'), findsOneWidget);
    expect(find.textContaining('66.7%'), findsOneWidget);

    final salvo = await MedicaoAtivacaoStore().carregar();
    expect(salvo.totalDe(Persona.ultron), 3);
    expect(salvo.acertosDe(Persona.ultron), 2);
  });

  testWidgets('a tentativa fica no modo em vigor, não no outro', (tester) async {
    PersonaAtiva.definir(Persona.jarvis);
    await abrir(tester);

    await tester.tap(find.byKey(const ValueKey('medicao-falhou')));
    await tester.pumpAndSettle();

    final salvo = await MedicaoAtivacaoStore().carregar();
    expect(salvo.totalDe(Persona.jarvis), 1);
    expect(salvo.totalDe(Persona.ultron), 0);
  });

  testWidgets('recomeçar apaga a medição', (tester) async {
    await abrir(tester, persona: Persona.ultron);
    await tester.tap(find.byKey(const ValueKey('medicao-acertou')));
    await tester.pumpAndSettle();
    expect(find.textContaining('1 de 50'), findsOneWidget, reason: 'antes');

    await tester.tap(find.byKey(const ValueKey('medicao-limpar')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Sem tentativas'), findsOneWidget);
    expect((await MedicaoAtivacaoStore().carregar()).total, 0);
  });

  testWidgets('a medição já gravada aparece ao abrir', (tester) async {
    await MedicaoAtivacaoStore().registrar(Persona.ultron, true);
    await abrir(tester, persona: Persona.ultron);

    expect(find.textContaining('1 de 50'), findsOneWidget);
    expect(find.textContaining('100.0%'), findsOneWidget);
  });

  testWidgets('50 tentativas mostram a medição completa', (tester) async {
    final store = MedicaoAtivacaoStore();
    var medicao = MedicaoDaAtivacao.vazia;
    for (var i = 0; i < 50; i++) {
      medicao = medicao.comFala(FalaMedida(
        persona: Persona.ultron,
        acordou: i < 40,
        quando: DateTime(2026, 12, 10, 10, i),
      ));
    }
    await store.salvar(medicao);
    await abrir(tester, persona: Persona.ultron);

    expect(find.textContaining('medição completa'), findsOneWidget);
    expect(find.textContaining('80.0%'), findsOneWidget);
  });
}

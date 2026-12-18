import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/medicao_ativacao.dart';
import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/services/aparelho_do_teste_store.dart';
import 'package:jarvis_nova/services/medicao_ativacao_store.dart';
import 'package:jarvis_nova/services/wakelog_aparelhos_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

FalaMedida fala(Persona persona, String aparelho, bool acordou,
        [int minuto = 0]) =>
    FalaMedida(
      persona: persona,
      aparelho: aparelho,
      acordou: acordou,
      quando: DateTime(2026, 12, 11, 10, minuto),
    );

List<FalaMedida> lote(String aparelho, int total, int acertos,
        {Persona persona = Persona.jarvis, int inicio = 0}) =>
    [
      for (var i = 0; i < total; i++)
        fala(persona, aparelho, i < acertos, (inicio + i) % 60),
    ];

Future<void> abrir(WidgetTester tester, {Persona? persona}) async {
  tester.view.physicalSize = const Size(520, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: WakelogAparelhosCard(persona: persona),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

Future<void> gravar(List<FalaMedida> falas) async {
  await MedicaoAtivacaoStore().salvar(MedicaoDaAtivacao(falas));
}

void main() {
  setUp(() {
    PersonaAtiva.reiniciarParaTeste();
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(PersonaAtiva.reiniciarParaTeste);

  testWidgets('sem tentativa, o cartão diz e não elege aparelho',
      (tester) async {
    await abrir(tester, persona: Persona.ultron);

    expect(find.byKey(const ValueKey('wakelog-aparelhos-card')), findsOneWidget);
    expect(find.textContaining('Sem tentativas do ULTRON'), findsOneWidget);
    expect(find.textContaining('acordou mais'), findsNothing);
  });

  testWidgets('gravar o nome guarda no aparelho', (tester) async {
    await abrir(tester);

    await tester.enterText(
        find.byKey(const ValueKey('wakelog-aparelho-nome')), 'Moto G do João');
    await tester.tap(find.byKey(const ValueKey('wakelog-aparelho-salvar')));
    await tester.pumpAndSettle();

    expect(await AparelhoDoTesteStore().carregar(), 'Moto G do João');
    expect(find.textContaining('Nome gravado: Moto G do João'), findsOneWidget);
  });

  testWidgets('nome vazio é recusado com aviso', (tester) async {
    await abrir(tester);

    await tester.tap(find.byKey(const ValueKey('wakelog-aparelho-salvar')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Dê um nome ao aparelho'), findsOneWidget);
    expect(await AparelhoDoTesteStore().carregar(), '');
  });

  testWidgets('dois aparelhos com amostra aparecem lado a lado',
      (tester) async {
    await gravar([
      ...lote('Moto G', 20, 16),
      ...lote('Galaxy', 20, 12, inicio: 20),
    ]);
    await abrir(tester);

    expect(find.byKey(const ValueKey('wakelog-linha-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('wakelog-linha-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('wakelog-resumo')), findsOneWidget);
    expect(find.textContaining('Moto G: 16 de 20 (80.0%)'), findsWidgets);
    expect(find.textContaining('Moto G acordou mais'), findsOneWidget);
    expect(find.textContaining('20.0 pontos'), findsOneWidget);
  });

  testWidgets('um aparelho só pede o segundo, sem vencedor', (tester) async {
    await gravar(lote('Moto G', 25, 20));
    await abrir(tester);

    expect(find.textContaining('Só um aparelho medido'), findsOneWidget);
    expect(find.textContaining('segundo aparelho'), findsWidgets);
    expect(find.textContaining('acordou mais'), findsNothing);
  });

  testWidgets('amostra curta não compara', (tester) async {
    await gravar([
      ...lote('A', 3, 2),
      ...lote('B', 4, 1, inicio: 10),
    ]);
    await abrir(tester);

    expect(find.textContaining('amostra curta'), findsOneWidget);
    expect(find.textContaining('acordou mais'), findsNothing);
  });

  testWidgets('tentativa do JARVIS não entra na conta do ULTRON',
      (tester) async {
    await gravar([
      ...lote('Moto G', 20, 18),
      ...lote('Galaxy', 20, 5, inicio: 20),
    ]);
    await abrir(tester, persona: Persona.ultron);

    expect(find.textContaining('Sem tentativas do ULTRON'), findsOneWidget);
    expect(find.textContaining('Moto G acordou mais'), findsNothing);
  });
}

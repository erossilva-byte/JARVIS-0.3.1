import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/services/hotword_ultron_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> abrir(
  WidgetTester tester, {
  Persona? persona,
  bool? gravado = true,
}) async {
  tester.view.physicalSize = const Size(500, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: HotwordUltronCard(
          persona: persona,
          conjuntoUltronGravado: gravado,
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  setUp(PersonaAtiva.reiniciarParaTeste);
  tearDown(PersonaAtiva.reiniciarParaTeste);

  testWidgets('com o JARVIS no comando, o conjunto do ULTRON fica em espera',
      (tester) async {
    await abrir(tester, persona: Persona.jarvis);

    expect(find.byKey(const ValueKey('hotword-ultron-card')), findsOneWidget);
    expect(find.text('Palavra de ativação do ULTRON'), findsOneWidget);
    expect(find.text('em espera'), findsOneWidget);
    expect(find.textContaining('JARVIS está no comando'), findsOneWidget);
  });

  testWidgets('as três linhas do ULTRON aparecem com a dica de pronúncia',
      (tester) async {
    await abrir(tester, persona: Persona.jarvis);

    expect(find.byKey(const ValueKey('hotword-ultron-ultron')), findsOneWidget);
    expect(find.byKey(const ValueKey('hotword-ultron-utron')), findsOneWidget);
    expect(find.byKey(const ValueKey('hotword-ultron-altron')), findsOneWidget);
    expect(find.textContaining('Ultron —'), findsOneWidget);
    expect(find.textContaining('Altron —'), findsOneWidget);
    expect(find.textContaining('3 linha(s)'), findsOneWidget);
    expect(find.textContaining('65%'), findsOneWidget);
    expect(find.byKey(const ValueKey('hotword-ultron-confirmacao')),
        findsOneWidget);
    expect(find.textContaining('um toque curto e grave'), findsOneWidget);
  });

  testWidgets('com o ULTRON no comando, o conjunto dele fica armado',
      (tester) async {
    await abrir(tester, persona: Persona.ultron);

    expect(find.text('armado agora'), findsOneWidget);
    expect(find.textContaining('recusa "Jarvis"'), findsOneWidget);
  });

  testWidgets('a seção não promete um interruptor que o modo não permite',
      (tester) async {
    await abrir(tester, persona: Persona.jarvis);

    expect(find.byType(Switch), findsNothing);
    expect(find.textContaining('Um conjunto por vez'), findsOneWidget);
  });

  testWidgets('sem persona explícita, a seção segue a persona ativa',
      (tester) async {
    PersonaAtiva.definir(Persona.ultron);
    await abrir(tester, gravado: true);

    expect(find.text('armado agora'), findsOneWidget);
  });

  testWidgets('sem o conjunto gravado, avisa que o detector caiu para o JARVIS',
      (tester) async {
    await abrir(tester, persona: Persona.ultron, gravado: false);

    expect(find.text('caiu para o JARVIS'), findsOneWidget);
    expect(find.byKey(const ValueKey('hotword-ultron-queda')), findsOneWidget);
    expect(find.textContaining('não está gravado neste aparelho'),
        findsOneWidget);
    expect(find.textContaining('"Jarvis" ainda acorda'), findsOneWidget);
    expect(find.text('armado agora'), findsNothing,
        reason: 'não pode prometer um conjunto que o motor não está ouvindo');
  });

  testWidgets('com o conjunto gravado, não há aviso de queda', (tester) async {
    await abrir(tester, persona: Persona.ultron, gravado: true);

    expect(find.byKey(const ValueKey('hotword-ultron-queda')), findsNothing);
    expect(find.text('armado agora'), findsOneWidget);
  });

  testWidgets('no JARVIS, conjunto do ULTRON ausente não vira aviso',
      (tester) async {
    await abrir(tester, persona: Persona.jarvis, gravado: false);

    expect(find.byKey(const ValueKey('hotword-ultron-queda')), findsNothing);
    expect(find.text('em espera'), findsOneWidget);
  });

  testWidgets('sem valor injetado, a seção lê as preferências',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'jarvis.hotword.linhas.ultron': '▁ UL T RO N',
    });
    await abrir(tester, persona: Persona.ultron, gravado: null);

    expect(find.byKey(const ValueKey('hotword-ultron-queda')), findsNothing);
    expect(find.text('armado agora'), findsOneWidget);
  });
}

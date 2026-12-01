import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/paleta.dart';
import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/drawer.dart';
import 'package:jarvis_nova/tema.dart';
import 'package:jarvis_nova/services/persona_store.dart';
import 'package:jarvis_nova/ui_common.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// O tema trocável de ponta a ponta: paleta em vigor, `ThemeData` do Material,
/// cores lidas pelas telas e a gaveta que perdeu a cor fixa.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    // Sem isto, o canal de preferências fica sem resposta dentro do teste de
    // widget e `PersonaAtual.definir` espera para sempre.
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(PersonaAtual.reiniciarParaTeste);

  test('os nomes de antes continuam valendo e leem a paleta', () {
    PaletaAtual.reiniciarParaTeste();
    expect(cyan, Color(paletaJarvis.primaria));
    expect(bg, Color(paletaJarvis.fundo));
    expect(panel, Color(paletaJarvis.painel));
    expect(muted, Color(paletaJarvis.fraco));

    PaletaAtual.definirPorPersona(Persona.ultron);
    expect(cyan, Color(paletaUltron.primaria));
    expect(bg, Color(paletaUltron.fundo));
    expect(cyan, isNot(Color(paletaJarvis.primaria)));
  });

  test('o tema do Material acompanha a persona', () {
    final jarvis = temaDoApp(Persona.jarvis);
    final ultron = temaDoApp(Persona.ultron);
    expect(jarvis.scaffoldBackgroundColor, Color(paletaJarvis.fundo));
    expect(ultron.scaffoldBackgroundColor, Color(paletaUltron.fundo));
    expect(jarvis.colorScheme.primary, isNot(ultron.colorScheme.primary));
    expect(jarvis.brightness, Brightness.dark);
  });

  test('trocar a persona avisa quem escuta e muda a paleta na hora', () async {
    PersonaAtual.reiniciarParaTeste();
    final vistas = <Persona>[];
    void ouvinte() => vistas.add(PersonaAtual.mudancas.value);
    PersonaAtual.mudancas.addListener(ouvinte);
    addTearDown(() => PersonaAtual.mudancas.removeListener(ouvinte));

    await PersonaAtual.definir(Persona.ultron);
    expect(PersonaAtual.atual, Persona.ultron);
    expect(PaletaAtual.atual, paletaUltron);
    expect(vistas, [Persona.ultron]);

    await PersonaAtual.definir(Persona.jarvis);
    expect(PaletaAtual.atual, paletaJarvis);
    expect(vistas, [Persona.ultron, Persona.jarvis]);
  });

  testWidgets('um widget que usa cyan se repinta ao trocar o tema',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: ValueListenableBuilder<Persona>(
        valueListenable: PersonaAtual.mudancas,
        builder: (_, __, ___) => Container(
          key: const ValueKey('amostra'),
          color: cyan,
        ),
      ),
    ));
    Color? cor() =>
        tester.widget<Container>(find.byKey(const ValueKey('amostra'))).color;
    expect(cor(), Color(paletaJarvis.primaria));

    await PersonaAtual.definir(Persona.ultron);
    await tester.pump();
    expect(cor(), Color(paletaUltron.primaria));
  });

  testWidgets('a gaveta perdeu a cor fixa e segue a paleta', (tester) async {
    PaletaAtual.definirPorPersona(Persona.ultron);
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
          onUltron: () {},
          kwsLabel: 'KWS PRONTO',
          kwsColor: const Color(0xFF64E6B1),
        ),
      ),
    ));
    tester.state<ScaffoldState>(find.byType(Scaffold)).openDrawer();
    await tester.pumpAndSettle();

    final gaveta = tester.widget<Drawer>(find.byType(Drawer));
    expect(gaveta.backgroundColor, Color(paletaUltron.painel));
    expect(gaveta.backgroundColor, isNot(const Color(0xFF080F1B)),
        reason: 'a cor fixa antiga da gaveta voltou');
    expect(find.text('MODO ULTRON'), findsOneWidget);
  });
}

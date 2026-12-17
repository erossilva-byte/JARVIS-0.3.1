import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/core/troca_persona.dart';
import 'package:jarvis_nova/services/persona_service.dart';
import 'package:jarvis_nova/services/troca_ilha_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Prepara uma tela qualquer com o navegador do app e devolve o serviço.
Future<TrocaPelaIlhaService> preparar(
  WidgetTester tester, {
  Persona inicial = Persona.jarvis,
}) async {
  tester.view.physicalSize = const Size(500, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final navegador = GlobalKey<NavigatorState>();
  await tester.pumpWidget(MaterialApp(
    navigatorKey: navegador,
    home: const Scaffold(body: Text('tela do app')),
  ));
  return TrocaPelaIlhaService(inicial: inicial, navegador: navegador);
}

void main() {
  setUp(() {
    PersonaAtiva.reiniciarParaTeste();
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(PersonaAtiva.reiniciarParaTeste);

  testWidgets('o toque abre o takeover e aplica a persona ao pular',
      (tester) async {
    final servico = await preparar(tester);

    unawaited(servico.receber('trocarModo'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byKey(const Key('takeover-tela')), findsOneWidget);
    expect(find.byKey(const Key('takeover-pular')), findsOneWidget);
    expect(find.text('ULTRON'), findsWidgets);
    expect(PersonaAtiva.atual, Persona.jarvis,
        reason: 'a troca só vale no fim do takeover');

    await tester.tap(find.byKey(const Key('takeover-pular')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('takeover-tela')), findsNothing);
    expect(PersonaAtiva.atual, Persona.ultron);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(chavePersonaAtiva), 'ultron',
        reason: 'o app precisa abrir no modo escolhido pela pílula');
    // A tela do app continua onde estava.
    expect(find.text('tela do app'), findsOneWidget);
  });

  testWidgets('o takeover pela pílula termina sozinho e grava a persona',
      (tester) async {
    final servico = await preparar(tester);

    unawaited(servico.receber('trocarModo'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 2700));
    await tester.pumpAndSettle();

    expect(PersonaAtiva.atual, Persona.ultron);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(chavePersonaAtiva), 'ultron');
  });

  testWidgets('outro toque da pílula não abre takeover', (tester) async {
    final servico = await preparar(tester);

    expect(servico.entender('lanterna'), isNull);
    final resultado = await servico.receber('falarAgora');
    await tester.pumpAndSettle();

    expect(resultado, isNull);
    expect(find.byKey(const Key('takeover-tela')), findsNothing);
    expect(PersonaAtiva.atual, Persona.jarvis);
  });

  testWidgets('no ULTRON o toque volta ao JARVIS', (tester) async {
    PersonaAtiva.definir(Persona.ultron);
    final servico = await preparar(tester, inicial: Persona.ultron);

    unawaited(servico.receber('trocarModo'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 2700));
    await tester.pumpAndSettle();

    expect(PersonaAtiva.atual, Persona.jarvis);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(chavePersonaAtiva), 'jarvis');
  });

  testWidgets('o tile abre o takeover com origem própria e grava a persona',
      (tester) async {
    final servico = await preparar(tester);

    final plano = servico.entender('trocarModoTile');
    expect(plano?.origem, OrigemDaTroca.tileDeConfiguracoes,
        reason: 'o tile tem origem própria, como a pílula e o atalho');

    unawaited(servico.receber('trocarModoTile'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byKey(const Key('takeover-tela')), findsOneWidget);
    expect(PersonaAtiva.atual, Persona.jarvis,
        reason: 'a troca só vale no fim do takeover');

    await tester.tap(find.byKey(const Key('takeover-pular')));
    await tester.pumpAndSettle();

    expect(PersonaAtiva.atual, Persona.ultron);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(chavePersonaAtiva), 'ultron');
    expect(find.text('tela do app'), findsOneWidget);
  });

  testWidgets('no ULTRON o tile volta ao JARVIS', (tester) async {
    PersonaAtiva.definir(Persona.ultron);
    final servico = await preparar(tester, inicial: Persona.ultron);

    unawaited(servico.receber('trocarModoTile'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 2700));
    await tester.pumpAndSettle();

    expect(PersonaAtiva.atual, Persona.jarvis);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(chavePersonaAtiva), 'jarvis');
  });

  testWidgets('sem navegador pronto nada muda', (tester) async {
    final servico = TrocaPelaIlhaService(
      inicial: Persona.jarvis,
      navegador: GlobalKey<NavigatorState>(),
    );

    final resultado = await servico.receber('trocarModo');
    await tester.pump();

    expect(resultado, isNull);
    expect(servico.persona, Persona.jarvis);
    expect(PersonaAtiva.atual, Persona.jarvis);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(chavePersonaAtiva), isNull,
        reason: 'nada foi trocado, então nada é gravado');
  });
}

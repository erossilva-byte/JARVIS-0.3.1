import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/services/persona_service.dart';
import 'package:jarvis_nova/services/troca_ilha_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  testWidgets('o atalho abre o takeover com origem própria', (tester) async {
    final servico = await preparar(tester);

    final plano = servico.entender('trocarModoAtalho');
    expect(plano, isNotNull);
    expect(plano!.para, Persona.ultron);
    expect(plano.origem.name, 'atalho');

    unawaited(servico.receber('trocarModoAtalho'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byKey(const Key('takeover-tela')), findsOneWidget);
    expect(find.byKey(const Key('takeover-pular')), findsOneWidget);
    expect(PersonaAtiva.atual, Persona.jarvis,
        reason: 'a persona só muda no fim do takeover');

    await tester.tap(find.byKey(const Key('takeover-pular')));
    await tester.pumpAndSettle();

    expect(PersonaAtiva.atual, Persona.ultron);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(chavePersonaAtiva), 'ultron',
        reason: 'o atalho também grava a escolha');
  });

  testWidgets('o atalho no ULTRON volta ao JARVIS', (tester) async {
    PersonaAtiva.definir(Persona.ultron);
    final servico = await preparar(tester, inicial: Persona.ultron);

    final plano = servico.entender('trocarModoAtalho');
    expect(plano?.origem.name, 'atalho');
    expect(plano?.para, Persona.jarvis);

    unawaited(servico.receber('trocarModoAtalho'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 2700));
    await tester.pumpAndSettle();

    expect(PersonaAtiva.atual, Persona.jarvis);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(chavePersonaAtiva), 'jarvis');
  });

  test('atalho e pílula pedem a mesma troca, com origens diferentes', () async {
    PersonaAtiva.reiniciarParaTeste();
    final servico = TrocaPelaIlhaService(inicial: Persona.jarvis);

    final pilula = servico.entender('trocarModo');
    final atalho = servico.entender('trocarModoAtalho');
    expect(pilula?.origem.name, 'pilula');
    expect(atalho?.origem.name, 'atalho');
    expect(pilula?.para, atalho?.para);
    expect(servico.entender('lanterna'), isNull);
  });
}

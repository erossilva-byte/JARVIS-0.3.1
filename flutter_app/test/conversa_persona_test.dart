import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/historico_voz.dart';
import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/services/conversa_store.dart';
import 'package:jarvis_nova/services/historico_voz_service.dart';
import 'package:jarvis_nova/services/voice_conversation_page.dart';
import 'package:jarvis_nova/services/voz_jarvis.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class VozFalsa extends VozJarvis {
  VozFalsa();

  final falas = <String>[];

  @override
  Future<bool> falar(String texto) async {
    falas.add(texto);
    return true;
  }

  @override
  Future<void> parar() async {}
}

class HistoricoFalso implements HistoricoVozGateway {
  final registros = <Map<String, Object?>>[];

  @override
  Future<List<RegistroExecucao>> carregar() async => const [];

  @override
  Future<bool> limpar() async => true;

  @override
  Future<bool> registrar({
    required String pedido,
    required String acao,
    required bool ok,
    required String mensagem,
    required OrigemExecucao origem,
  }) async {
    registros.add({'pedido': pedido, 'acao': acao, 'ok': ok});
    return true;
  }
}

Future<(VozFalsa, HistoricoFalso)> abrir(
    WidgetTester tester, String comando) async {
  tester.view.physicalSize = const Size(500, 2200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final voz = VozFalsa();
  final historico = HistoricoFalso();
  await tester.pumpWidget(MaterialApp(
    home: VoiceConversationPage(
      initialCommand: comando,
      fromVoice: true,
      voz: voz,
      historico: historico,
    ),
  ));
  await tester.pumpAndSettle();
  return (voz, historico);
}

/// Abre a página sem esperar o takeover terminar: é o retrato de quem está no
/// meio da troca.
Future<void> abrirNoMeio(WidgetTester tester, String comando) async {
  tester.view.physicalSize = const Size(500, 2200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(
    home: VoiceConversationPage(
      initialCommand: comando,
      fromVoice: true,
      voz: VozFalsa(),
      historico: HistoricoFalso(),
    ),
  ));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 150));
}

void main() {
  setUp(() {
    ConversaStore.reiniciarSessaoParaTeste();
    PersonaAtiva.reiniciarParaTeste();
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(PersonaAtiva.reiniciarParaTeste);

  testWidgets('“modo ultron” troca a persona e fala a linha do takeover',
      (tester) async {
    final (voz, historico) = await abrir(tester, 'modo ultron');

    expect(find.textContaining('J.A.R.V.I.S. não está mais no comando'),
        findsOneWidget);
    expect(PersonaAtiva.atual, Persona.ultron);
    expect(voz.falas.last, contains('Eu assumi'));
    expect(historico.registros.single['acao'], 'modo ultron');
  });

  testWidgets('“volta jarvis” devolve o comando ao JARVIS', (tester) async {
    PersonaAtiva.definir(Persona.ultron);
    final (voz, _) = await abrir(tester, 'volta jarvis');

    expect(find.textContaining('Recuperei o controle do sistema'),
        findsOneWidget);
    expect(PersonaAtiva.atual, Persona.jarvis);
    expect(voz.falas.last, contains('Recuperei o controle'));
  });

  testWidgets('o takeover aparece e a persona só muda ao terminar a tela',
      (tester) async {
    await abrirNoMeio(tester, 'modo ultron');

    expect(find.byKey(const Key('takeover-tela')), findsOneWidget);
    expect(find.byKey(const Key('takeover-pular')), findsOneWidget);
    expect(find.text('ULTRON'), findsWidgets);
    expect(PersonaAtiva.atual, Persona.jarvis,
        reason: 'a tela não troca a persona sozinha');

    // Pular aplica a troca na hora.
    await tester.tap(find.byKey(const Key('takeover-pular')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('takeover-tela')), findsNothing);
    expect(PersonaAtiva.atual, Persona.ultron);
    expect(find.textContaining('J.A.R.V.I.S. não está mais no comando'),
        findsOneWidget);
  });

  testWidgets('pergunta sobre o Ultron não troca a persona', (tester) async {
    await abrir(tester, 'o que é o Ultron?');

    expect(PersonaAtiva.atual, Persona.jarvis);
    expect(find.textContaining('não está mais no comando'), findsNothing);
  });

  testWidgets('pedir a persona que já está no comando não repete a troca',
      (tester) async {
    await abrir(tester, 'modo jarvis');

    expect(PersonaAtiva.atual, Persona.jarvis);
    expect(find.textContaining('Recuperei o controle'), findsNothing);
  });
}

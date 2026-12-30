import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/historico_voz.dart';
import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/services/conversa_store.dart';
import 'package:jarvis_nova/services/historico_voz_service.dart';
import 'package:jarvis_nova/services/modo_chat_store.dart';
import 'package:jarvis_nova/services/provider_service.dart';
import 'package:jarvis_nova/services/voice_conversation_page.dart';
import 'package:jarvis_nova/services/voz_jarvis.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class VozFalsa extends VozJarvis {
  @override
  Future<bool> falar(String texto, {Persona persona = personaPadrao}) async => true;

  @override
  Future<void> parar() async {}
}

class HistoricoFalso implements HistoricoVozGateway {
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
  }) async =>
      true;
}

class _CofreVazio implements SecretStore {
  @override
  Future<String?> read(String key) async => null;
  @override
  Future<void> write(String key, String value) async {}
  @override
  Future<void> delete(String key) async {}
}

Future<void> abrirEnem(WidgetTester tester, String comando) async {
  tester.view.physicalSize = const Size(600, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(
    home: VoiceConversationPage(
      key: UniqueKey(),
      initialCommand: comando,
      fromVoice: true,
      voz: VozFalsa(),
      historico: HistoricoFalso(),
      provedor: ProviderService(secrets: _CofreVazio()),
    ),
  ));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 200));
}

/// Modo ENEM sem provedor de IA: matérias, temas, perguntas e contas passo a passo.
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    ConversaStore.reiniciarSessaoParaTeste();
  });

  testWidgets('“matérias do ENEM” lista as matérias mesmo fora do modo',
      (tester) async {
    await abrirEnem(tester, 'matérias do ENEM');
    expect(find.textContaining('Matérias do ENEM: Matemática, Português, Biologia'),
        findsOneWidget);
    expect(find.textContaining('Química e Redação'), findsOneWidget);
    expect(find.textContaining('Nenhum provedor configurado'), findsNothing);
  });

  testWidgets('no modo ENEM, “o que mais cai em matemática?” mostra os temas',
      (tester) async {
    SharedPreferences.setMockInitialValues(
        <String, Object>{ModoChatStore.chaveModo: 'enem'});
    await abrirEnem(tester, 'o que mais cai em matemática?');
    expect(find.textContaining('Principais temas de Matemática no ENEM:'),
        findsOneWidget);
    expect(find.textContaining('Porcentagem e juros simples'), findsOneWidget);
    expect(find.textContaining('Geometria plana'), findsOneWidget);
    expect(find.textContaining('Nenhum provedor configurado'), findsNothing);
  });

  testWidgets('no modo ENEM, “me dá uma pergunta de química” sugere perguntas',
      (tester) async {
    SharedPreferences.setMockInitialValues(
        <String, Object>{ModoChatStore.chaveModo: 'enem'});
    await abrirEnem(tester, 'me dá uma pergunta de química');
    expect(find.textContaining('Perguntas de Química no ENEM:'), findsOneWidget);
    expect(find.textContaining('Como resolver cálculo estequiométrico?'),
        findsOneWidget);
  });

  testWidgets('“sugere questões do enem” sem matéria sugere perguntas gerais',
      (tester) async {
    await abrirEnem(tester, 'sugere questões do enem');
    expect(find.textContaining('Sugestões de perguntas do ENEM: Matemática:'),
        findsOneWidget);
    expect(find.textContaining('Português:'), findsOneWidget);
    expect(find.textContaining('História:'), findsOneWidget);
  });

  testWidgets('no modo ENEM, conta de porcentagem sai passo a passo',
      (tester) async {
    SharedPreferences.setMockInitialValues(
        <String, Object>{ModoChatStore.chaveModo: 'enem'});
    await abrirEnem(tester, 'como resolver 25% de 80?');
    expect(find.textContaining('25% = 25/100 = 0,25.'), findsOneWidget);
    expect(find.textContaining('0,25 × 80 = 20.'), findsOneWidget);
    expect(find.textContaining('Resultado: 20.'), findsOneWidget);
  });

  testWidgets('no modo ENEM, expressão numérica sai com a ordem das operações',
      (tester) async {
    SharedPreferences.setMockInitialValues(
        <String, Object>{ModoChatStore.chaveModo: 'enem'});
    await abrirEnem(tester, 'quanto é 12 + 7 * 3');
    expect(find.textContaining('7 × 3 = 21.'), findsOneWidget);
    expect(find.textContaining('12 + 21 = 33.'), findsOneWidget);
    expect(find.textContaining('Resultado: 33.'), findsOneWidget);
  });

  testWidgets('“modo ENEM” ativa o modo e a mesma conversa já responde o ENEM',
      (tester) async {
    await abrirEnem(tester, 'modo ENEM');
    expect(await ModoChatStore.carregarModo(), 'enem');

    await abrirEnem(tester, 'contas do enem: quanto é 10% de 90');
    expect(find.textContaining('10% = 10/100 = 0,1.'), findsOneWidget);
    expect(find.textContaining('Resultado: 9.'), findsOneWidget);
  });

  testWidgets('sem provedor no modo ENEM, pergunta desconhecida usa o aviso do modo',
      (tester) async {
    SharedPreferences.setMockInitialValues(
        <String, Object>{ModoChatStore.chaveModo: 'enem'});
    await abrirEnem(tester, 'como cai porcentagem no ENEM?');
    expect(find.textContaining('Modo ENEM ativo'), findsWidgets);
    expect(find.textContaining('listar as matérias'), findsWidgets);
  });
}

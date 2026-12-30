import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/historico_voz.dart';
import 'package:jarvis_nova/core/modos_chat.dart';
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

/// P9: postura de conversa dos modos Estudo, ENEM, Investimento e Personal,
/// troca por texto/voz e resposta local quando não há provedor configurado.
Future<void> abrirConversa(WidgetTester tester, String comando,
    {ValueChanged<String>? onModoChat}) async {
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
      onModoChat: onModoChat,
    ),
  ));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 200));
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    ConversaStore.reiniciarSessaoParaTeste();
  });

  testWidgets('“modo estudo” por voz guarda o modo, avisa a tela e responde',
      (tester) async {
    String? avisado;
    await abrirConversa(tester, 'modo estudo', onModoChat: (m) => avisado = m);

    expect(avisado, 'estudo');
    expect(await ModoChatStore.carregarModo(), 'estudo');
    expect(find.textContaining('Modo Estudo ativado'), findsOneWidget);
    expect(find.textContaining('ensina'), findsWidgets);
  });

  testWidgets('“modo personal”, “modo ENEM” e “modo investimento” trocam pelo texto',
      (tester) async {
    await abrirConversa(tester, 'coloca o modo Personal');
    expect(await ModoChatStore.carregarModo(), 'personal');
    expect(find.textContaining('Modo Personal ativado'), findsOneWidget);

    await abrirConversa(tester, 'muda para o modo ENEM');
    expect(await ModoChatStore.carregarModo(), 'enem');

    await abrirConversa(tester, 'modo investimento');
    expect(await ModoChatStore.carregarModo(), 'investimento');
    expect(find.textContaining('Modo Investimento ativado'), findsOneWidget);
  });

  testWidgets('“volta para o normal” encerra o modo ativo', (tester) async {
    await ModoChatStore.salvarModo('personal');
    await abrirConversa(tester, 'volta para o normal');

    expect(await ModoChatStore.carregarModo(), 'normal');
    expect(find.textContaining('Modo Normal ativado'), findsOneWidget);
  });

  testWidgets('“desliga a troca automática de modo” guarda a preferência',
      (tester) async {
    await abrirConversa(tester, 'desliga a troca automática de modo');
    expect(await ModoChatStore.autoTrocaLigada(), isFalse);
    expect(find.textContaining('Troca automática de modo desligada'), findsOneWidget);

    await abrirConversa(tester, 'liga a troca automática de modo');
    expect(await ModoChatStore.autoTrocaLigada(), isTrue);
  });

  testWidgets('sem provedor, cada modo responde com regra local e avisa',
      (tester) async {
    final casos = <String, List<String>>{
      'estudo': ['me explique fotossíntese', 'Modo Estudo ativo'],
      'enem': ['como cai porcentagem no ENEM?', 'Modo ENEM ativo'],
      'investimento': ['explique renda fixa e renda variável', 'Modo Investimento ativo'],
      // “quero treinos dedicados para calistenia” virou comando do treino semanal (P10);
      // aqui a frase livre ainda cai na resposta local de postura do modo.
      'personal': ['como faço um treino de força?', 'Modo Personal ativo'],
    };
    for (final entrada in casos.entries) {
      SharedPreferences.setMockInitialValues(
          <String, Object>{ModoChatStore.chaveModo: entrada.key});
      await abrirConversa(tester, entrada.value.first);
      expect(find.textContaining(entrada.value.last), findsWidgets,
          reason: 'modo ${entrada.key} sem resposta local');
      expect(find.textContaining('Nenhum provedor configurado'), findsNothing,
          reason: 'modo ${entrada.key} não deve cair no aviso genérico');
    }
    // Investimento nunca promete rendimento e lembra do risco.
    SharedPreferences.setMockInitialValues(
        <String, Object>{ModoChatStore.chaveModo: 'investimento'});
    await abrirConversa(tester, 'explique renda fixa');
    expect(find.textContaining('risco'), findsWidgets);
    expect(find.textContaining('garantia de rendimento'), findsWidgets);
  });

  testWidgets('postura de cada modo tem instrução própria no prompt', (tester) async {
    expect(instrucaoModoChat('estudo'), contains('professor'));
    expect(instrucaoModoChat('enem'), contains('ENEM'));
    expect(instrucaoModoChat('investimento'), contains('Nunca prometa rendimento'));
    expect(instrucaoModoChat('personal'), contains('treinador'));
    expect(instrucaoModoChat('normal'), isEmpty);
  });
}

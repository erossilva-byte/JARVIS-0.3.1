import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/command_center.dart';
import 'package:jarvis_nova/core/historico_voz.dart';
import 'package:jarvis_nova/core/modos_chat.dart';
import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/core/treino_semanal.dart';
import 'package:jarvis_nova/services/conversa_store.dart';
import 'package:jarvis_nova/services/historico_voz_service.dart';
import 'package:jarvis_nova/services/modo_chat_store.dart';
import 'package:jarvis_nova/services/provider_service.dart';
import 'package:jarvis_nova/services/treino_semanal_page.dart';
import 'package:jarvis_nova/services/treino_semanal_store.dart';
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

class ObservadorRotas extends NavigatorObserver {
  final List<Route<dynamic>> rotas = <Route<dynamic>>[];
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => rotas.add(route);
}

Future<void> abrirConversa(WidgetTester tester, String comando,
    {ValueChanged<String>? onModoChat, VoidCallback? onAbrirTreinos}) async {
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
      onAbrirTreinos: onAbrirTreinos,
    ),
  ));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 200));
}

Future<void> enviarNaConversa(WidgetTester tester, String texto) async {
  await tester.enterText(find.byType(TextField).first, texto);
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 200));
}

/// P11: testes de fluxo dos modos e do treino semanal, juntando as peças das
/// fases P8, P9 e P10 sem abrir tela nova e sem provedor externo.
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    ConversaStore.reiniciarSessaoParaTeste();
  });

  testWidgets('P11: no modo Personal, o toque em Treinos da semana abre a aba sem trocar de tela',
      (tester) async {
    tester.view.physicalSize = const Size(900, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final composer = TextEditingController();
    addTearDown(composer.dispose);
    final observador = ObservadorRotas();
    var modo = modoChatPadrao;
    var verTreinos = false;

    await tester.pumpWidget(MaterialApp(
      navigatorObservers: [observador],
      home: Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) {
            if (verTreinos) {
              return TreinoSemanalPage(
                key: const ValueKey('fluxo-treino-page'),
                onVoltar: () => setState(() => verTreinos = false),
              );
            }
            return CommandCenter(
              animation: const AlwaysStoppedAnimation<double>(0),
              clock: '12:00',
              composer: composer,
              onConversation: (_) {},
              onVoiceStart: () {},
              mudo: false,
              onMute: () {},
              modo: modo,
              onModo: (novo) => setState(() => modo = novo),
              onTreinos: () => setState(() => verTreinos = true),
            );
          },
        ),
      ),
    ));
    await tester.pump();

    // No Normal a aba de treinos não aparece.
    expect(find.byKey(const ValueKey('aba-treinos')), findsNothing);
    final rotasAntes = observador.rotas.length;

    // Troca para Personal pelo chip e a aba aparece.
    await tester.ensureVisible(find.byKey(const ValueKey('modo-chat-personal')));
    await tester.tap(find.byKey(const ValueKey('modo-chat-personal')));
    await tester.pump();
    expect(modo, 'personal');
    expect(find.byKey(const ValueKey('aba-treinos')), findsOneWidget);

    // Tocar na aba abre a página de treinos na mesma tela (sem nova rota).
    await tester.ensureVisible(find.byKey(const ValueKey('aba-treinos')));
    await tester.tap(find.byKey(const ValueKey('aba-treinos')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const ValueKey('fluxo-treino-page')), findsOneWidget);
    expect(find.byKey(const ValueKey('treino-criar-perder-peso')), findsOneWidget);
    expect(observador.rotas.length, rotasAntes);

    // Voltar retorna à Central no modo Personal.
    await tester.tap(find.byKey(const ValueKey('treino-fechar')));
    await tester.pump();
    expect(find.byKey(const ValueKey('aba-treinos')), findsOneWidget);
  });

  testWidgets('P11: fluxo “modo Personal” e depois “monta meu treino” guarda e abre a aba',
      (tester) async {
    tester.view.physicalSize = const Size(600, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    String? avisado;
    var abriu = 0;
    await tester.pumpWidget(MaterialApp(
      home: VoiceConversationPage(
        key: UniqueKey(),
        initialCommand: 'modo Personal',
        fromVoice: true,
        voz: VozFalsa(),
        historico: HistoricoFalso(),
        provedor: ProviderService(secrets: _CofreVazio()),
        onModoChat: (m) => avisado = m,
        onAbrirTreinos: () => abriu++,
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 200));
    expect(avisado, 'personal');
    expect(await ModoChatStore.carregarModo(), 'personal');
    expect(find.textContaining('Modo Personal ativado'), findsWidgets);

    await enviarNaConversa(tester, 'monta meu treino');
    final plano = await TreinoSemanalStore.carregar();
    expect(plano, isNotNull);
    expect(plano!.objetivo, 'saúde e resistência');
    expect(plano.dias.length, 7);
    expect(plano.dias.where((d) => !d.descanso).length, 3);
    expect(abriu, 1);
    expect(find.textContaining('Treino semanal montado'), findsOneWidget);
  });

  testWidgets('P11: fluxo de voz monta calistenia, analisa e monta treino inspirado',
      (tester) async {
    var abriu = 0;
    await abrirConversa(tester, 'monta um treino para calistenia',
        onAbrirTreinos: () => abriu++);
    var plano = (await TreinoSemanalStore.carregar())!;
    expect(plano.objetivo, 'calistenia');
    expect(plano.dias.where((d) => !d.descanso).length, 4);
    expect(abriu, 1);

    await enviarNaConversa(tester, 'analisa meu treino');
    expect(find.textContaining('Análise local do treino'), findsWidgets);
    expect(find.textContaining('não substitui'), findsWidgets);

    await enviarNaConversa(tester, 'monta um treino inspirado no meu treino');
    plano = (await TreinoSemanalStore.carregar())!;
    expect(plano.origem, 'inspirado');
    expect(plano.anterior, isNotNull);
    expect(plano.anterior!.dias.where((d) => !d.descanso).length, 4);
    expect(abriu, 3);
  });

  testWidgets('P11: digitar comando de treino na conversa embutida não abre outra tela',
      (tester) async {
    tester.view.physicalSize = const Size(600, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final observador = ObservadorRotas();
    var abriu = 0;
    await tester.pumpWidget(MaterialApp(
      navigatorObservers: [observador],
      home: Scaffold(
        body: VoiceConversationPage(
          key: UniqueKey(),
          initialCommand: 'monta um treino para perder peso',
          fromVoice: true,
          embutida: true,
          voz: VozFalsa(),
          historico: HistoricoFalso(),
          provedor: ProviderService(secrets: _CofreVazio()),
          onAbrirTreinos: () => abriu++,
        ),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 200));
    expect(abriu, 1);
    expect(observador.rotas.length, 1);
    expect(find.byType(AppBar), findsNothing);
    final plano = await TreinoSemanalStore.carregar();
    expect(plano!.objetivo, 'perder peso');
  });

  test('P11: troca automática Normal → Personal tem aviso e comando de volta', () {
    expect(detectarModoPorAssunto('monta um treino para calistenia'), 'personal');
    expect(detectarModoPorAssunto('quero treinos dedicados para calistenia'), 'personal');
    expect(mensagemTrocaModoChat('personal'),
        'Modo Personal ativado porque o assunto é academia.');
    final volta = intencaoModoChat('volta para o normal')!;
    expect(volta.acao, 'modo');
    expect(volta.modo, 'normal');
    expect(intencaoModoChat('modo academia'), isNull);
    // “treino de peito” e “próximo exercício” não são treino semanal (ficam na Academia).
    expect(intencaoTreinoSemanal('treino de peito'), isNull);
    expect(intencaoTreinoSemanal('próximo exercício'), isNull);
  });
}

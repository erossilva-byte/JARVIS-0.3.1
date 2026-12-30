import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/command_center.dart';
import 'package:jarvis_nova/core/historico_voz.dart';
import 'package:jarvis_nova/core/modos_chat.dart';
import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/services/conversa_store.dart';
import 'package:jarvis_nova/services/historico_voz_service.dart';
import 'package:jarvis_nova/services/voice_conversation_page.dart';
import 'package:jarvis_nova/services/voz_jarvis.dart';
import 'package:material_ui/material_ui.dart';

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

class ObservadorRotas extends NavigatorObserver {
  final List<Route<dynamic>> rotas = <Route<dynamic>>[];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    rotas.add(route);
  }
}

/// P8: a tela principal tem a Área de Chat, os modos do JARVIS e o botão de
/// Mudo. Os cartões antigos saíram da tela principal (ficam no menu lateral).
void main() {
  setUp(ConversaStore.reiniciarSessaoParaTeste);

  testWidgets('Central mostra a Área de Chat, modos e Mudo; sem os cartões antigos',
      (tester) async {
    tester.view.physicalSize = const Size(900, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final composer = TextEditingController();
    addTearDown(composer.dispose);
    var mudo = false;
    var modo = modoChatPadrao;

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) => CommandCenter(
            animation: const AlwaysStoppedAnimation<double>(0),
            clock: '12:00',
            composer: composer,
            onConversation: (_) {},
            onVoiceStart: () {},
            mudo: mudo,
            onMute: () => setState(() => mudo = !mudo),
            modo: modo,
            onModo: (novo) => setState(() => modo = novo),
          ),
        ),
      ),
    ));
    await tester.pump();

    // Área de Chat e botão de Mudo presentes.
    expect(find.text('CONVERSA'), findsOneWidget);
    expect(find.byKey(const ValueKey('chat-area-principal')), findsOneWidget);
    expect(find.byKey(const ValueKey('composer-chat')), findsOneWidget);
    expect(find.byKey(const ValueKey('mute-button')), findsOneWidget);
    expect(find.byKey(const ValueKey('modos-chat')), findsOneWidget);

    // Cartões da área circulada saíram da tela principal.
    expect(find.text('Núcleo de IA'), findsNothing);
    expect(find.text('Voz e palavra de ativação'), findsNothing);
    expect(find.text('Módulos do sistema'), findsNothing);
    expect(find.text('COMANDOS RÁPIDOS'), findsNothing);
    expect(find.text('MICROFONE'), findsNothing);

    // Mudo continua funcionando.
    await tester.tap(find.byKey(const ValueKey('mute-button')));
    await tester.pump();
    expect(mudo, isTrue);
    expect(find.text('Tirar mudo'), findsOneWidget);

    // Normal é o padrão e Personal troca as sugestões.
    final normal = tester.widget<ChoiceChip>(
        find.byKey(const ValueKey('modo-chat-normal')));
    expect(normal.selected, isTrue);
    expect(find.text('Conte uma piada'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('modo-chat-personal')));
    await tester.pump();
    expect(modo, 'personal');
    expect(find.text('Conte uma piada'), findsNothing);
    expect(find.text('Meu foco é perder peso'), findsOneWidget);
  });

  testWidgets('enviar na Área de Chat chama a conversa sem abrir outra tela',
      (tester) async {
    tester.view.physicalSize = const Size(900, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final composer = TextEditingController();
    addTearDown(composer.dispose);
    final observador = ObservadorRotas();
    final enviados = <String>[];

    await tester.pumpWidget(MaterialApp(
      navigatorObservers: [observador],
      home: Scaffold(
        body: CommandCenter(
          animation: const AlwaysStoppedAnimation<double>(0),
          clock: '12:00',
          composer: composer,
          onConversation: enviados.add,
          onVoiceStart: () {},
          mudo: false,
          onMute: () {},
        ),
      ),
    ));
    await tester.pump();
    final rotasAntes = observador.rotas.length;

    await tester.enterText(
        find.byKey(const ValueKey('composer-chat')), 'Bom dia');
    await tester.tap(find.byKey(const ValueKey('enviar-chat')));
    await tester.pump();

    expect(enviados, ['Bom dia']);
    expect(observador.rotas.length, rotasAntes);
  });

  testWidgets('conversa embutida não tem AppBar própria e mostra a fala',
      (tester) async {
    tester.view.physicalSize = const Size(600, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: VoiceConversationPage(
          initialCommand: 'qual é a capital da França?',
          fromVoice: true,
          voz: VozFalsa(),
          historico: HistoricoFalso(),
          embutida: true,
        ),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.byType(AppBar), findsNothing);
    expect(find.textContaining('qual é a capital da França?'), findsWidgets);
  });
}

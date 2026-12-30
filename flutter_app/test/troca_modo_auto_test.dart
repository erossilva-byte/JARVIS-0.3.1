import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/modos_chat.dart';
import 'package:jarvis_nova/services/modo_chat_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Bancada mínima com a mesma regra da tela principal: detecta o assunto
/// saindo de qualquer modo, avisa e oferece voltar ao modo anterior.
class BancadaAuto extends StatefulWidget {
  final String modoInicial;
  const BancadaAuto(this.modoInicial, {super.key});
  @override
  State<BancadaAuto> createState() => _BancadaAutoState();
}

class _BancadaAutoState extends State<BancadaAuto> {
  late String modo = normalizarModoChat(widget.modoInicial);
  final TextEditingController texto = TextEditingController();

  @override
  void dispose() {
    texto.dispose();
    super.dispose();
  }

  void enviar(String t) {
    final atual = normalizarModoChat(modo);
    final detectado = detectarTrocaModoChat(t, atual);
    if (detectado.isEmpty) return;
    setState(() => modo = detectado);
    ModoChatStore.salvarModo(detectado);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(avisoTrocaModoChat(detectado, atual)),
      duration: const Duration(seconds: 6),
      action: SnackBarAction(
        label: rotuloVoltarModoChat(atual),
        onPressed: () {
          setState(() => modo = atual);
          ModoChatStore.salvarModo(atual);
        },
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(children: [
        Text('Modo atual: $modo'),
        TextField(key: const ValueKey('bancada-texto'), controller: texto),
        ElevatedButton(
          key: const ValueKey('bancada-enviar'),
          onPressed: () => enviar(texto.text),
          child: const Text('Enviar'),
        ),
      ]),
    );
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('P13: detecção de troca sai de qualquer modo, não troca no mesmo modo', () {
    expect(detectarTrocaModoChat('monta um treino para calistenia', 'normal'), 'personal');
    expect(detectarTrocaModoChat('me explique fotossíntese', 'personal'), 'estudo');
    expect(detectarTrocaModoChat('me explique fotossíntese', 'enem'), 'estudo');
    expect(detectarTrocaModoChat('explique renda fixa e renda variável', 'estudo'),
        'investimento');
    expect(detectarTrocaModoChat('qual a nota do ENEM?', 'personal'), 'enem');
    expect(detectarTrocaModoChat('monta um treino', 'personal'), '');
    expect(detectarTrocaModoChat('me explique fotossíntese', 'estudo'), '');
    expect(detectarTrocaModoChat('qual é a capital da França?', 'estudo'), '');
    expect(detectarTrocaModoChat('', 'normal'), '');
    expect(avisoTrocaModoChat('personal', 'estudo'),
        'Modo Personal ativado porque o assunto é academia. Toque em Estudo para voltar.');
    expect(rotuloVoltarModoChat('estudo'), 'Voltar ao Estudo');
    expect(rotuloVoltarModoChat('normal'), 'Voltar ao Normal');
  });

  testWidgets('P13: Estudo → Personal avisa, guarda e o botão volta ao Estudo',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(home: BancadaAuto('estudo')));
    await tester.enterText(find.byKey(const ValueKey('bancada-texto')),
        'monta um treino para calistenia');
    await tester.tap(find.byKey(const ValueKey('bancada-enviar')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Modo atual: personal'), findsOneWidget);
    expect(find.textContaining('Toque em Estudo para voltar.'), findsOneWidget);
    expect(find.text('Voltar ao Estudo'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 100));
    expect(await ModoChatStore.carregarModo(), 'personal');

    await tester.tap(find.text('Voltar ao Estudo'));
    await tester.pump();
    expect(find.text('Modo atual: estudo'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 100));
    expect(await ModoChatStore.carregarModo(), 'estudo');
    await tester.pump(const Duration(seconds: 7));
  });

  testWidgets('P13: ENEM → Estudo avisa e volta ao ENEM', (tester) async {
    tester.view.physicalSize = const Size(1400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(home: BancadaAuto('enem')));
    await tester.enterText(
        find.byKey(const ValueKey('bancada-texto')), 'me explique fotossíntese');
    await tester.tap(find.byKey(const ValueKey('bancada-enviar')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Modo atual: estudo'), findsOneWidget);
    expect(find.text('Modo Estudo ativado. Toque em ENEM para voltar.'), findsOneWidget);
    expect(find.text('Voltar ao ENEM'), findsOneWidget);

    await tester.tap(find.text('Voltar ao ENEM'));
    await tester.pump();
    expect(find.text('Modo atual: enem'), findsOneWidget);
    await tester.pump(const Duration(seconds: 7));
  });

  testWidgets('P13: assunto do próprio modo não troca nem mostra aviso',
      (tester) async {
    await tester.pumpWidget(MaterialApp(home: BancadaAuto('personal')));
    await tester.enterText(find.byKey(const ValueKey('bancada-texto')),
        'monta um treino para calistenia');
    await tester.tap(find.byKey(const ValueKey('bancada-enviar')));
    await tester.pump();

    expect(find.text('Modo atual: personal'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
  });
}

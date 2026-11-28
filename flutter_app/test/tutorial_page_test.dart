import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/services/tutorial_page.dart';
import 'package:material_ui/material_ui.dart';

const canal = MethodChannel('com.jarvis.nova/aparelho');
const canalSistema = MethodChannel('com.jarvis.nova/sistema');

Future<void> abrir(WidgetTester tester) async {
  tester.view.physicalSize = const Size(430, 3600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(const MaterialApp(home: TutorialPage()));
  await tester.pumpAndSettle();
}

List<MethodCall> instalarCanais({bool concedida = false}) {
  final chamadas = <MethodCall>[];
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(canal, (chamada) async {
    chamadas.add(chamada);
    switch (chamada.method) {
      case 'permissaoConcedida':
        return {'concedida': concedida};
      case 'pedirPermissao':
        return {'ok': true, 'mensagem': 'Permissão concedida.'};
      default:
        return {'ok': true, 'mensagem': 'ok'};
    }
  });
  messenger.setMockMethodCallHandler(canalSistema, (chamada) async {
    chamadas.add(chamada);
    return true;
  });
  addTearDown(() {
    messenger.setMockMethodCallHandler(canal, null);
    messenger.setMockMethodCallHandler(canalSistema, null);
  });
  return chamadas;
}

void main() {
  testWidgets('mostra chaves, permissões e funções', (tester) async {
    instalarCanais();
    await abrir(tester);

    expect(find.text('1. CHAVES DE IA'), findsOneWidget);
    expect(find.text('2. PERMISSÕES'), findsOneWidget);
    expect(find.text('3. O QUE ELE NÃO FAZ'), findsOneWidget);
    expect(find.text('4. O QUE O APP FAZ HOJE'), findsOneWidget);
    expect(find.byKey(const ValueKey('tutorial-chave-groq')), findsOneWidget);
    // O provedor sem chave não ganha botão de “pegar chave”.
    expect(find.byKey(const ValueKey('tutorial-chave-zerokey')), findsNothing);
    expect(find.byKey(const ValueKey('tutorial-permitir-contatos')),
        findsOneWidget);
    expect(find.text('Contatos'), findsOneWidget);
    expect(find.text('Acessibilidade'), findsOneWidget);
  });

  testWidgets('o link da chave abre o site oficial', (tester) async {
    final chamadas = instalarCanais();
    await abrir(tester);

    await tester.tap(find.byKey(const ValueKey('tutorial-chave-groq')));
    await tester.pumpAndSettle();

    final abertura = chamadas.firstWhere((c) => c.method == 'abrirUrl');
    expect((abertura.arguments as Map)['url'],
        'https://console.groq.com/keys');
    expect(find.byKey(const ValueKey('tutorial-aviso')), findsOneWidget);
  });

  testWidgets('pedir uma permissão vai ao Android, não finge', (tester) async {
    final chamadas = instalarCanais();
    await abrir(tester);

    await tester.tap(find.byKey(const ValueKey('tutorial-permitir-microfone')));
    await tester.pumpAndSettle();

    final pedido = chamadas
        .firstWhere((c) => c.method == 'pedirPermissao')
        .arguments as Map;
    expect(pedido['recurso'], 'microfone');
    expect(find.textContaining('Permissão concedida'), findsOneWidget);
  });
}
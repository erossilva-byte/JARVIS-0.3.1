import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/services/modo_confiante_card.dart';
import 'package:jarvis_nova/services/modo_confiante_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PreferenciaFalsa implements PreferenciaModoConfiante {
  PreferenciaFalsa(this.valor);
  bool valor;
  int gravacoes = 0;

  @override
  Future<bool> carregar() async => valor;

  @override
  Future<void> definir(bool ligado) async {
    valor = ligado;
    gravacoes++;
  }
}

Future<void> abrir(WidgetTester tester, PreferenciaModoConfiante store) async {
  tester.view.physicalSize = const Size(500, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(child: ModoConfianteCard(store: store)),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('desligado por padrão e diz o que não faz', (tester) async {
    await abrir(tester, PreferenciaFalsa(false));

    expect(find.byKey(const ValueKey('modo-confiante-card')), findsOneWidget);
    final interruptor = tester.widget<Switch>(
        find.byKey(const ValueKey('modo-confiante-interruptor')));
    expect(interruptor.value, isFalse);
    expect(find.textContaining('não dispensa a pergunta em enviar'),
        findsOneWidget);
    expect(find.textContaining('WhatsApp'), findsOneWidget);
  });

  testWidgets('ligar grava a preferência e avisa que só a navegação passa',
      (tester) async {
    final store = PreferenciaFalsa(false);
    await abrir(tester, store);

    await tester.tap(find.byKey(const ValueKey('modo-confiante-interruptor')));
    await tester.pumpAndSettle();

    expect(store.gravacoes, 1);
    expect(store.valor, isTrue);
    expect(
        find.byKey(const ValueKey('modo-confiante-aviso')), findsOneWidget);
    expect(find.textContaining('Modo confiante ligado'), findsOneWidget);
  });

  testWidgets('desligar volta a prometer a pergunta', (tester) async {
    final store = PreferenciaFalsa(true);
    await abrir(tester, store);

    await tester.tap(find.byKey(const ValueKey('modo-confiante-interruptor')));
    await tester.pumpAndSettle();

    expect(store.valor, isFalse);
    expect(find.textContaining('Todo toque volta a perguntar'), findsOneWidget);
  });

  testWidgets('usa a chave do armazenamento do aparelho', (tester) async {
    SharedPreferences.setMockInitialValues({chaveModoConfiante: true});
    await abrir(tester, ModoConfianteStore());

    final interruptor = tester.widget<Switch>(
        find.byKey(const ValueKey('modo-confiante-interruptor')));
    expect(interruptor.value, isTrue);
  });
}

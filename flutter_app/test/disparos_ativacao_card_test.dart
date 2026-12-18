import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/core/registro_ativacao.dart';
import 'package:jarvis_nova/services/disparos_ativacao_card.dart';
import 'package:material_ui/material_ui.dart';

class RegistroFalso implements RegistroDaAtivacao {
  RegistroFalso(this.lista);

  List<DisparoDaAtivacao> lista;
  int limpezas = 0;

  @override
  Future<List<DisparoDaAtivacao>> carregar() async => lista;

  @override
  Future<bool> registrar(DisparoDaAtivacao disparo) async {
    lista = RegistroDeDisparos.comNovo(lista, disparo);
    return true;
  }

  @override
  Future<bool> limpar() async {
    limpezas++;
    lista = const [];
    return true;
  }
}

DisparoDaAtivacao disparo(int segundo, Persona conjunto) => DisparoDaAtivacao(
      momento: DateTime(2026, 12, 9, 14, 32, segundo),
      palavra: conjunto == Persona.ultron ? 'Ultron' : 'Jarvis',
      conjunto: conjunto,
    );

Future<void> abrir(WidgetTester tester, RegistroFalso registro) async {
  tester.view.physicalSize = const Size(500, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: DisparosDaAtivacaoCard(registro: registro),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('sem disparos, o cartão diz isso em vez de ficar vazio',
      (tester) async {
    await abrir(tester, RegistroFalso(const []));

    expect(find.byKey(const ValueKey('disparos-card')), findsOneWidget);
    expect(find.textContaining('Nenhum disparo registrado'), findsOneWidget);
    expect(find.byKey(const ValueKey('disparos-limpar')), findsNothing);
  });

  testWidgets('mostra hora, palavra, conjunto armado e confiança honesta',
      (tester) async {
    await abrir(
      tester,
      RegistroFalso([
        disparo(7, Persona.ultron),
        disparo(5, Persona.jarvis),
      ]),
    );

    expect(find.byKey(const ValueKey('disparo-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('disparo-1')), findsOneWidget);
    expect(find.textContaining('14:32:07'), findsOneWidget);
    expect(find.textContaining('Ultron · conjunto do ULTRON'),
        findsOneWidget);
    expect(find.textContaining('confiança não informada'), findsWidgets);
    expect(find.textContaining('ULTRON: 1'), findsOneWidget);
  });

  testWidgets('limpar apaga o registro e volta ao estado vazio',
      (tester) async {
    final registro = RegistroFalso([disparo(3, Persona.jarvis)]);
    await abrir(tester, registro);

    await tester.tap(find.byKey(const ValueKey('disparos-limpar')));
    await tester.pumpAndSettle();

    expect(registro.limpezas, 1);
    expect(find.byKey(const ValueKey('disparo-0')), findsNothing);
    expect(find.textContaining('Nenhum disparo registrado'), findsOneWidget);
  });
}

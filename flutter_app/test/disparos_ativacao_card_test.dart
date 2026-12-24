import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/core/registro_ativacao.dart';
import 'package:jarvis_nova/services/disparos_ativacao_card.dart';
import 'package:jarvis_nova/services/identificar_pessoas_store.dart';
import 'package:material_ui/material_ui.dart';

class IdentificarFalso extends IdentificarPessoasStore {
  IdentificarFalso(this.ligado);

  bool ligado;
  int gravacoes = 0;

  @override
  Future<bool> carregar() async => ligado;

  @override
  Future<bool> definir(bool valor) async {
    gravacoes++;
    ligado = valor;
    return ligado;
  }
}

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

DisparoDaAtivacao disparo(
  int segundo,
  Persona conjunto, {
  String locutor = '',
  double? margem,
}) =>
    DisparoDaAtivacao(
      momento: DateTime(2026, 12, 9, 14, 32, segundo),
      palavra: conjunto == Persona.ultron ? 'Ultron' : 'Jarvis',
      conjunto: conjunto,
      locutor: locutor,
      margem: margem,
    );

Future<IdentificarFalso> abrir(
  WidgetTester tester,
  RegistroFalso registro, {
  bool identificar = true,
}) async {
  final identificarStore = IdentificarFalso(identificar);
  tester.view.physicalSize = const Size(500, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: DisparosDaAtivacaoCard(
          registro: registro,
          identificarStore: identificarStore,
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
  return identificarStore;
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

  testWidgets('identificar pessoas ligado mostra quem falou e a margem',
      (tester) async {
    await abrir(
      tester,
      RegistroFalso([
        disparo(7, Persona.jarvis, locutor: 'Ana', margem: 0.17),
      ]),
    );

    expect(find.byKey(const ValueKey('disparos-identificar-pessoas')),
        findsOneWidget);
    expect(find.textContaining('Identificar pessoas: ligado'), findsOneWidget);
    expect(find.textContaining('quem falou: Ana'), findsOneWidget);
    expect(find.textContaining('margem 0.17'), findsOneWidget);
  });

  testWidgets('identificar pessoas desligado não mostra nome nenhum',
      (tester) async {
    await abrir(
      tester,
      RegistroFalso([
        disparo(7, Persona.jarvis, locutor: 'Ana', margem: 0.17),
      ]),
      identificar: false,
    );

    expect(find.textContaining('Identificar pessoas: desligado'),
        findsOneWidget);
    expect(find.textContaining('quem falou'), findsNothing);
    expect(find.textContaining('Ana'), findsNothing);
  });

  testWidgets('alternar o interruptor grava a preferência e mostra o nome',
      (tester) async {
    final store = await abrir(
      tester,
      RegistroFalso([
        disparo(7, Persona.jarvis, locutor: 'Ana', margem: 0.17),
      ]),
      identificar: false,
    );

    await tester.tap(find.byKey(const ValueKey('disparos-identificar-pessoas')));
    await tester.pumpAndSettle();

    expect(store.gravacoes, 1);
    expect(store.ligado, isTrue);
    expect(find.textContaining('Identificar pessoas: ligado'), findsOneWidget);
    expect(find.textContaining('quem falou: Ana'), findsOneWidget);
  });
}

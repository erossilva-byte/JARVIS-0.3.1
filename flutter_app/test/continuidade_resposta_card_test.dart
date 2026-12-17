import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/continuidade_resposta.dart';
import 'package:jarvis_nova/services/continuidade_resposta_card.dart';
import 'package:jarvis_nova/services/continuidade_resposta_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const texto = 'Primeira frase falada. Segunda frase ficou de fora. '
    'Terceira frase também.';

final pendente = RespostaPendente(
  texto: texto,
  falado: 'Primeira frase falada.',
  quando: DateTime(2026, 12, 10, 11, 55),
);

/// Relógio fixo: o teste não depende da hora em que roda.
ContinuidadeRespostaStore storeFixo() =>
    ContinuidadeRespostaStore(agora: () => DateTime(2026, 12, 10, 12));

Future<void> abrir(
  WidgetTester tester, {
  RespostaPendente? dado,
  List<String>? falas,
  bool vozOk = true,
  bool usaStore = true,
}) async {
  tester.view.physicalSize = const Size(500, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: ContinuidadeRespostaCard(
          pendente: dado,
          store: usaStore ? storeFixo() : null,
          agora: DateTime(2026, 12, 10, 12),
          falar: (trecho) async {
            falas?.add(trecho);
            return vozOk;
          },
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('sem pendente, o cartão não ocupa a tela', (tester) async {
    await abrir(tester);

    expect(find.byKey(const ValueKey('continuidade-resposta-card')),
        findsNothing);
  });

  testWidgets('com pendente, mostra resumo, trecho e os dois botões',
      (tester) async {
    await abrir(tester, dado: pendente);

    expect(find.byKey(const ValueKey('continuidade-resposta-card')),
        findsOneWidget);
    expect(find.text('Resposta interrompida'), findsOneWidget);
    expect(find.byKey(const ValueKey('continuidade-resumo')), findsOneWidget);
    expect(find.textContaining('há 5 min'), findsOneWidget);
    expect(find.byKey(const ValueKey('continuidade-texto')), findsOneWidget);
    expect(find.byKey(const ValueKey('continuidade-continuar')), findsOneWidget);
    expect(find.byKey(const ValueKey('continuidade-descartar')), findsOneWidget);
  });

  testWidgets('continuar fala as partes e apaga o pendente', (tester) async {
    await storeFixo().guardar(pendente);
    final falas = <String>[];
    await abrir(tester, falas: falas);

    expect(falas, isEmpty);
    await tester.tap(find.byKey(const ValueKey('continuidade-continuar')));
    await tester.pumpAndSettle();

    expect(falas.length, greaterThanOrEqualTo(1));
    expect(falas.join(' '), contains('Segunda frase'));
    expect(falas.join(' '), isNot(contains('Primeira frase')));
    expect(find.byKey(const ValueKey('continuidade-resposta-card')),
        findsNothing);
    expect(await storeFixo().carregar(), isNull);
  });

  testWidgets('falha de voz mantém o pendente guardado', (tester) async {
    await storeFixo().guardar(pendente);
    await abrir(tester, vozOk: false);

    await tester.tap(find.byKey(const ValueKey('continuidade-continuar')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('continuidade-aviso')), findsOneWidget);
    expect(find.textContaining('continua guardado'), findsOneWidget);
    expect(await storeFixo().carregar(), isNotNull);
  });

  testWidgets('descartar apaga o pendente do armazenamento', (tester) async {
    await storeFixo().guardar(pendente);
    await abrir(tester);

    await tester.tap(find.byKey(const ValueKey('continuidade-descartar')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('continuidade-resposta-card')),
        findsNothing);
    expect(await storeFixo().carregar(), isNull);
  });

  testWidgets('pendente com mais de 20 minutos não aparece', (tester) async {
    final velho = RespostaPendente(
      texto: texto,
      falado: 'Primeira frase falada.',
      quando: DateTime(2026, 12, 10, 11, 20),
    );
    await storeFixo().guardar(velho);
    await abrir(tester);

    expect(find.byKey(const ValueKey('continuidade-resposta-card')),
        findsNothing);
    expect(await storeFixo().carregar(), isNull);
  });
}

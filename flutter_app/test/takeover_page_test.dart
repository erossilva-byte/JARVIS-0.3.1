import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/core/troca_persona.dart';
import 'package:jarvis_nova/services/takeover_page.dart';
import 'package:material_ui/material_ui.dart';

/// Abre a tela com o takeover pedido e devolve os toques de "Pular".
Future<int> abrir(
  WidgetTester tester, {
  required Persona de,
  required Persona para,
  Duration duracao = const Duration(milliseconds: 3000),
}) async {
  tester.view.physicalSize = const Size(500, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  var concluidos = 0;
  final plano = PlanoDeTroca.entre(de, para, duracao: duracao);
  await tester.pumpWidget(MaterialApp(
    home: Builder(
      builder: (context) => TakeoverPage(
        plano: plano,
        aoConcluir: () => concluidos++,
      ),
    ),
  ));
  return concluidos;
}

void main() {
  testWidgets('a tela mostra quem assume, na cor da persona', (tester) async {
    await abrir(tester, de: Persona.jarvis, para: Persona.ultron);
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byKey(const Key('takeover-tela')), findsOneWidget);
    expect(find.text('ULTRON'), findsWidgets);
    // O fundo toma a tela na cor do ULTRON (vermelho), não na do JARVIS.
    final fundo = find.byWidgetPredicate((w) {
      if (w is! DecoratedBox) return false;
      final d = w.decoration;
      return d is BoxDecoration && d.gradient is RadialGradient;
    });
    expect(fundo, findsOneWidget);
    final gradiente =
        (tester.widget<DecoratedBox>(fundo).decoration as BoxDecoration)
            .gradient! as RadialGradient;
    // O preenchimento leva alfa; a cor de base tem de ser o vermelho do ULTRON.
    expect(Persona.ultron.cor, 0xFFD92332);
    final cor = gradiente.colors.first;
    expect((cor.r * 255).round(), 0xD9);
    expect((cor.g * 255).round(), 0x23);
    expect((cor.b * 255).round(), 0x32);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('o botão Pular existe e aplica a troca na hora', (tester) async {
    var concluidos = 0;
    final plano = PlanoDeTroca.entre(Persona.jarvis, Persona.ultron,
        duracao: const Duration(seconds: 4));
    await tester.pumpWidget(MaterialApp(
      home: TakeoverPage(plano: plano, aoConcluir: () => concluidos++),
    ));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byKey(const Key('takeover-pular')), findsOneWidget);
    expect(concluidos, 0);

    await tester.tap(find.byKey(const Key('takeover-pular')));
    await tester.pumpAndSettle();

    expect(concluidos, 1);
    expect(find.byKey(const Key('takeover-tela')), findsNothing);
  });

  testWidgets('sem pular, a tela termina sozinha e avisa uma vez',
      (tester) async {
    var concluidos = 0;
    final plano = PlanoDeTroca.entre(Persona.ultron, Persona.jarvis,
        duracao: const Duration(milliseconds: 2500));
    await tester.pumpWidget(MaterialApp(
      home: TakeoverPage(plano: plano, aoConcluir: () => concluidos++),
    ));

    await tester.pump(const Duration(milliseconds: 2700));
    await tester.pumpAndSettle();

    expect(concluidos, 1);
  });

  testWidgets('a fala só aparece depois das linhas de sistema', (tester) async {
    await abrir(tester, de: Persona.jarvis, para: Persona.ultron);
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byKey(const Key('takeover-linha')), findsNothing);

    // 1 s de 3 s: as linhas de sistema já correm, a fala ainda não.
    await tester.pump(const Duration(milliseconds: 900));
    expect(find.textContaining('memória … preservada'), findsOneWidget);
    expect(find.byKey(const Key('takeover-linha')), findsNothing);

    // Fase "falar a linha": a frase exata do roteiro entra na tela.
    await tester.pump(const Duration(milliseconds: 1600));
    expect(find.byKey(const Key('takeover-linha')), findsOneWidget);
    expect(find.textContaining('Eu assumi'), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('a volta ao JARVIS fala a linha do retorno', (tester) async {
    await abrir(tester, de: Persona.ultron, para: Persona.jarvis);
    await tester.pump(const Duration(milliseconds: 2700));

    expect(find.textContaining('Recuperei o controle'), findsOneWidget);
    expect(find.textContaining('J.A.R.V.I.S.'), findsWidgets);
    await tester.pumpAndSettle();
  });

  testWidgets('o ULTRON assume com uma tirada de ordem, não de ameaça',
      (tester) async {
    await abrir(tester, de: Persona.jarvis, para: Persona.ultron);
    await tester.pump(const Duration(milliseconds: 1000));

    expect(find.textContaining('ordem aplicada'), findsOneWidget);
    expect(find.textContaining('destru'), findsNothing);
    await tester.pumpAndSettle();
  });

  testWidgets('o botão Pular está sempre alcançável', (tester) async {
    await abrir(tester, de: Persona.jarvis, para: Persona.ultron);
    await tester.pump(const Duration(milliseconds: 50));

    final botao = tester.getRect(find.byKey(const Key('takeover-pular')));
    expect(botao.right, lessThanOrEqualTo(500));
    expect(botao.bottom, lessThanOrEqualTo(1000));
    await tester.pumpWidget(const SizedBox());
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/locutor.dart';
import 'package:jarvis_nova/services/locutor_service.dart';
import 'package:jarvis_nova/services/minha_voz_page.dart';
import 'package:material_ui/material_ui.dart';

class LocutorFalso implements LocutorGateway {
  LocutorEstado estado = const LocutorEstado(
    disponivel: true,
    temPerfil: false,
    ligado: true,
  );
  int capturas = 0;
  int cadastros = 0;
  int esquecidas = 0;
  int testes = 0;
  int limiares = 0;
  bool falharCaptura = false;
  double? ultimoLimiar;

  @override
  Future<LocutorEstado> ler() async => estado;

  @override
  Future<LocutorEstado> definirLigado(bool ligado) async =>
      estado = estado.copiarCom(ligado: ligado);

  @override
  Future<LocutorEstado> definirLimiar(double limiar) async {
    limiares++;
    ultimoLimiar = limiar;
    return estado.copiarCom(limiar: RegraLocutor.seguroLimiar(limiar));
  }

  @override
  Future<CapturaDeFrase> capturarFrase() async {
    capturas++;
    if (falharCaptura) {
      return const CapturaDeFrase(
          ok: false, motivo: 'Permissão de microfone não concedida.');
    }
    return CapturaDeFrase(
      ok: true,
      rms: 0.08,
      duracaoMs: 2400,
      frases: capturas > 3 ? 3 : capturas,
    );
  }

  @override
  Future<void> cancelarCadastro() async {}

  @override
  Future<LocutorEstado> cadastrar() async {
    cadastros++;
    return estado = estado.copiarCom(temPerfil: true, motivo: '');
  }

  @override
  Future<LocutorEstado> esquecer() async {
    esquecidas++;
    return estado.copiarCom(temPerfil: false, motivo: '');
  }

  @override
  Future<TesteDeLocutor> testar() async {
    testes++;
    return TesteDeLocutor(
      resultado: ResultadoLocutor.compativel,
      estado: estado,
      similaridade: 0.77,
    );
  }
}

Future<void> abrir(WidgetTester tester, LocutorFalso gateway) async {
  tester.view.physicalSize = const Size(500, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(home: MinhaVozPage(gateway: gateway)));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('texto de não autenticação fica visível', (tester) async {
    final gateway = LocutorFalso();
    await abrir(tester, gateway);
    expect(find.text(RegraLocutor.avisoNaoAutenticacao), findsOneWidget);
  });

  testWidgets('consentimento bloqueia o cadastro', (tester) async {
    final gateway = LocutorFalso();
    await abrir(tester, gateway);

    final botao = find.byKey(const ValueKey('minha-voz-cadastrar'));
    expect(tester.widget<FilledButton>(botao).onPressed, isNull);

    await tester.tap(find.byKey(const ValueKey('minha-voz-consentimento')));
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(botao).onPressed, isNotNull);

    await tester.tap(botao);
    await tester.pumpAndSettle();
    expect(gateway.capturas, 1);
  });

  testWidgets('três frases cadastram a voz e mostram a qualidade', (tester) async {
    final gateway = LocutorFalso();
    await abrir(tester, gateway);
    await tester.tap(find.byKey(const ValueKey('minha-voz-consentimento')));
    await tester.pumpAndSettle();

    final botao = find.byKey(const ValueKey('minha-voz-cadastrar'));
    for (var i = 0; i < 3; i++) {
      await tester.tap(botao);
      await tester.pumpAndSettle();
    }

    expect(gateway.capturas, 3);
    expect(gateway.cadastros, 1);
    expect(find.byKey(const ValueKey('minha-voz-perfil')), findsOneWidget);
    expect(find.textContaining('RMS 0.080'), findsOneWidget);
  });

  testWidgets('erro de microfone aparece em vez de fingir captura',
      (tester) async {
    final gateway = LocutorFalso()..falharCaptura = true;
    await abrir(tester, gateway);
    await tester.tap(find.byKey(const ValueKey('minha-voz-consentimento')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('minha-voz-cadastrar')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Permissão de microfone não concedida'),
        findsOneWidget);
    expect(gateway.cadastros, 0);
    expect(find.byKey(const ValueKey('minha-voz-perfil')), findsNothing);
  });

  testWidgets('esquecer minha voz chama o canal e limpa o estado',
      (tester) async {
    final gateway = LocutorFalso()
      ..estado = const LocutorEstado(
        disponivel: true,
        temPerfil: true,
        ligado: true,
      );
    await abrir(tester, gateway);
    expect(find.byKey(const ValueKey('minha-voz-perfil')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('minha-voz-esquecer')));
    await tester.pumpAndSettle();

    expect(gateway.esquecidas, 1);
    expect(find.byKey(const ValueKey('minha-voz-perfil')), findsNothing);
    expect(find.textContaining('Esquecer minha voz apaga o vetor'),
        findsWidgets);
  });

  testWidgets('teste mostra a similaridade e o resultado com margem',
      (tester) async {
    final gateway = LocutorFalso()
      ..estado = const LocutorEstado(
        disponivel: true,
        temPerfil: true,
        ligado: true,
      );
    await abrir(tester, gateway);
    await tester.tap(find.byKey(const ValueKey('minha-voz-testar')));
    await tester.pumpAndSettle();

    expect(gateway.testes, 1);
    expect(find.byKey(const ValueKey('minha-voz-resultado')), findsOneWidget);
    expect(find.textContaining('Similaridade 0.77'), findsOneWidget);
  });

  testWidgets('limiar grava dentro da faixa segura', (tester) async {
    final gateway = LocutorFalso();
    await abrir(tester, gateway);
    final slider =
        tester.widget<Slider>(find.byKey(const ValueKey('minha-voz-limiar')));
    slider.onChangeEnd!(0.99);
    await tester.pumpAndSettle();

    expect(gateway.limiares, 1);
    expect(gateway.ultimoLimiar, RegraLocutor.limiarMaximo);
  });
}

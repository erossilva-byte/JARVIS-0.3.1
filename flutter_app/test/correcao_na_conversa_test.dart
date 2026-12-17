import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/historico_voz.dart';
import 'package:jarvis_nova/services/historico_voz_service.dart';
import 'package:jarvis_nova/services/voice_conversation_page.dart';
import 'package:jarvis_nova/services/voz_jarvis.dart';
import 'package:material_ui/material_ui.dart';

class _VozFalsa extends VozJarvis {
  _VozFalsa();

  final falas = <String>[];

  @override
  Future<bool> falar(String texto) async {
    falas.add(texto);
    return true;
  }

  @override
  Future<void> parar() async {}
}

class _HistoricoFalso implements HistoricoVozGateway {
  final registros = <Map<String, Object?>>[];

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
  }) async {
    registros.add({'pedido': pedido, 'acao': acao, 'ok': ok});
    return true;
  }
}

Future<(_VozFalsa, _HistoricoFalso)> _abrir(
    WidgetTester tester, String comando) async {
  tester.view.physicalSize = const Size(500, 2200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final voz = _VozFalsa();
  final historico = _HistoricoFalso();
  await tester.pumpWidget(MaterialApp(
    home: VoiceConversationPage(
      initialCommand: comando,
      fromVoice: true,
      voz: voz,
      historico: historico,
    ),
  ));
  await tester.pumpAndSettle();
  return (voz, historico);
}

void main() {
  testWidgets('“não, cancela” sem nada pendente avisa e não chama a IA',
      (tester) async {
    final (voz, historico) = await _abrir(tester, 'não, cancela');

    expect(find.text('Não há nada pendente para cancelar.'), findsOneWidget);
    expect(voz.falas, contains('Não há nada pendente para cancelar.'));
    expect(historico.registros.single['acao'], 'negação sem pendência');
  });

  testWidgets('“errado, era pra Ana” corrige o destino e pede o pedido de novo',
      (tester) async {
    final (voz, historico) = await _abrir(tester, 'errado, era pra Ana');

    const frase =
        'Entendi: era para ana. Diga o pedido de novo com esse nome.';
    expect(find.text(frase), findsOneWidget);
    expect(voz.falas, contains(frase));
    expect(historico.registros.single['acao'], 'correção de destino: ana');
  });

  testWidgets('“de novo” repete a última resposta do JARVIS', (tester) async {
    final (voz, _) = await _abrir(tester, 'que horas são');
    expect(voz.falas, isNotEmpty);
    final primeira = voz.falas.last;

    await tester.enterText(find.byType(TextField), 'de novo');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pumpAndSettle();

    expect(voz.falas.where((f) => f == primeira).length, greaterThanOrEqualTo(2));
    expect(find.text(primeira), findsWidgets);
  });
}

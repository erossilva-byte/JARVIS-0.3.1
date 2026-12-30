import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/academia.dart';
import 'package:jarvis_nova/core/historico_voz.dart';
import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/services/academia_store.dart';
import 'package:jarvis_nova/services/conversa_store.dart';
import 'package:jarvis_nova/services/estudo_page.dart';
import 'package:jarvis_nova/services/historico_voz_service.dart';
import 'package:jarvis_nova/services/voice_conversation_page.dart';
import 'package:jarvis_nova/services/voz_jarvis.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

/// Fluxo de voz do modo Academia: “treino de peito” e “próximo exercício”
/// passam pela conversa, guardam a sessão no aparelho e abrem o Modo de estudo
/// já na aba Academia, no exercício certo.
Future<void> abrirConversa(WidgetTester tester, String comando) async {
  tester.view.physicalSize = const Size(600, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(
    home: VoiceConversationPage(
      initialCommand: comando,
      fromVoice: true,
      voz: VozFalsa(),
      historico: HistoricoFalso(),
    ),
  ));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 200));
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    ConversaStore.reiniciarSessaoParaTeste();
  });

  testWidgets('“treino de peito” abre o EstudoPage no treino de peito',
      (tester) async {
    await abrirConversa(tester, 'treino de peito');

    expect(find.byType(EstudoPage), findsOneWidget);
    expect(find.text('MODO ACADEMIA'), findsOneWidget);
    expect(find.text('Flexão de braço'), findsOneWidget);
    expect(find.textContaining('Exercício 1 de 3'), findsAtLeastNWidgets(1));

    final sessao = await AcademiaStore.carregar();
    expect(sessao, isNotNull);
    expect(sessao!.foco, 'peito');
    expect(sessao.origem, 'foco');
    expect(sessao.indice, 0);
    expect(sessao.exercicios.length, 3);
    expect(sessao.exercicios.first.id, 'flexao');
  });

  testWidgets('“próximo exercício” avança o treino guardado e abre no exercício 2',
      (tester) async {
    final inicial = criarSessaoAcademia(foco: 'peito')!;
    await AcademiaStore.salvar(inicial);

    await abrirConversa(tester, 'próximo exercício');

    expect(find.byType(EstudoPage), findsOneWidget);
    expect(find.text('Flexão inclinada'), findsOneWidget);
    expect(find.textContaining('Exercício 2 de 3'), findsAtLeastNWidgets(1));

    final sessao = await AcademiaStore.carregar();
    expect(sessao, isNotNull);
    expect(sessao!.foco, 'peito');
    expect(sessao.indice, 1);
    expect(sessao.exercicios[sessao.indice].id, 'flexao-inclinada');
  });

  testWidgets('na tela aberta por “treino de peito”, Próximo exercício avança e guarda',
      (tester) async {
    await abrirConversa(tester, 'treino de peito');
    expect(find.byType(EstudoPage), findsOneWidget);
    expect(find.text('Flexão de braço'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('academia-proximo')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Flexão inclinada'), findsOneWidget);
    expect(find.textContaining('Exercício 2 de 3'), findsAtLeastNWidgets(1));

    final sessao = await AcademiaStore.carregar();
    expect(sessao, isNotNull);
    expect(sessao!.indice, 1);
    expect(sessao.exercicios[sessao.indice].id, 'flexao-inclinada');
  });
}

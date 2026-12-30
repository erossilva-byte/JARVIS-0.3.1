import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/historico_voz.dart';
import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/core/treino_semanal.dart';
import 'package:jarvis_nova/services/conversa_store.dart';
import 'package:jarvis_nova/services/historico_voz_service.dart';
import 'package:jarvis_nova/services/provider_service.dart';
import 'package:jarvis_nova/services/treino_semanal_page.dart';
import 'package:jarvis_nova/services/treino_semanal_store.dart';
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

class _CofreVazio implements SecretStore {
  @override
  Future<String?> read(String key) async => null;
  @override
  Future<void> write(String key, String value) async {}
  @override
  Future<void> delete(String key) async {}
}

Future<void> abrirTreinos(WidgetTester tester) async {
  tester.view.physicalSize = const Size(800, 4200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(const MaterialApp(
    home: Scaffold(body: TreinoSemanalPage(key: ValueKey('treino-page'))),
  ));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

Future<void> abrirConversa(WidgetTester tester, String comando,
    {VoidCallback? onAbrirTreinos}) async {
  tester.view.physicalSize = const Size(600, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(
    home: VoiceConversationPage(
      key: UniqueKey(),
      initialCommand: comando,
      fromVoice: true,
      voz: VozFalsa(),
      historico: HistoricoFalso(),
      provedor: ProviderService(secrets: _CofreVazio()),
      onAbrirTreinos: onAbrirTreinos,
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

  testWidgets('P10: monta, edita horário e intervalo, analisa e treino inspirado com voltar',
      (tester) async {
    await abrirTreinos(tester);

    await tester.tap(find.byKey(const ValueKey('treino-criar-perder-peso')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    var plano = await TreinoSemanalStore.carregar();
    expect(plano, isNotNull);
    expect(plano!.dias.where((d) => !d.descanso).length, 3);
    expect(find.textContaining('Circuito corpo todo'), findsWidgets);

    await tester.ensureVisible(find.byKey(const ValueKey('treino-horario-quarta')));
    await tester.enterText(find.byKey(const ValueKey('treino-horario-quarta')), '19:00');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    plano = await TreinoSemanalStore.carregar();
    expect(plano!.dias.firstWhere((d) => d.dia == 'quarta').horario, '19:00');

    await tester.ensureVisible(find.byKey(const ValueKey('treino-intervalo-segunda')));
    await tester.enterText(find.byKey(const ValueKey('treino-intervalo-segunda')), '45');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    plano = await TreinoSemanalStore.carregar();
    expect(plano!.dias.firstWhere((d) => d.dia == 'segunda').intervalo, 45);

    await tester.ensureVisible(find.byKey(const ValueKey('treino-analisar')));
    await tester.tap(find.byKey(const ValueKey('treino-analisar')));
    await tester.pump();
    expect(find.byKey(const ValueKey('treino-analise')), findsOneWidget);
    expect(find.textContaining('Análise local'), findsWidgets);

    await tester.ensureVisible(find.byKey(const ValueKey('treino-inspirado')));
    await tester.tap(find.byKey(const ValueKey('treino-inspirado')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    plano = await TreinoSemanalStore.carregar();
    expect(plano!.origem, 'inspirado');
    expect(plano.anterior, isNotNull);
    expect(find.byKey(const ValueKey('treino-voltar-anterior')), findsOneWidget);

    await tester.ensureVisible(find.byKey(const ValueKey('treino-voltar-anterior')));
    await tester.tap(find.byKey(const ValueKey('treino-voltar-anterior')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    plano = await TreinoSemanalStore.carregar();
    expect(plano!.origem, 'jarvis');
    expect(plano.anterior, isNull);
  });

  testWidgets('P10: remove, sugere outro exercício, sugere outro treino e adiciona exercício próprio',
      (tester) async {
    final inicial = montarTreinoSemanal('calistenia');
    await TreinoSemanalStore.salvar(inicial);
    await abrirTreinos(tester);

    final antesSexta = inicial.dias.firstWhere((d) => d.dia == 'sexta');
    await tester.ensureVisible(find.byKey(const ValueKey('treino-remover-ex-sexta-0')));
    await tester.tap(find.byKey(const ValueKey('treino-remover-ex-sexta-0')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    var plano = (await TreinoSemanalStore.carregar())!;
    expect(plano.dias.firstWhere((d) => d.dia == 'sexta').exercicios.length,
        antesSexta.exercicios.length - 1);
    expect(plano.dias.firstWhere((d) => d.dia == 'sexta').exercicios.any((e) => e.nome == antesSexta.exercicios.first.nome),
        isFalse);

    final primeira = plano.dias.firstWhere((d) => d.dia == 'sexta').exercicios.first.nome;
    await tester.ensureVisible(find.byKey(const ValueKey('treino-sugerir-ex-sexta-0')));
    await tester.tap(find.byKey(const ValueKey('treino-sugerir-ex-sexta-0')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    plano = (await TreinoSemanalStore.carregar())!;
    expect(plano.dias.firstWhere((d) => d.dia == 'sexta').exercicios.first.nome, isNot(primeira));

    final focoAntes = plano.dias.firstWhere((d) => d.dia == 'segunda').foco;
    await tester.ensureVisible(find.byKey(const ValueKey('treino-sugerir-treino-segunda')));
    await tester.tap(find.byKey(const ValueKey('treino-sugerir-treino-segunda')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    plano = (await TreinoSemanalStore.carregar())!;
    expect(plano.dias.firstWhere((d) => d.dia == 'segunda').foco, isNot(focoAntes));

    await tester.ensureVisible(find.byKey(const ValueKey('treino-adicionar-domingo')));
    await tester.tap(find.byKey(const ValueKey('treino-adicionar-domingo')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Flexão de braço').last);
    await tester.pumpAndSettle();
    plano = (await TreinoSemanalStore.carregar())!;
    final domingo = plano.dias.firstWhere((d) => d.dia == 'domingo');
    expect(domingo.descanso, isFalse);
    expect(domingo.exercicios.map((e) => e.id), contains('flexao'));
  });

  testWidgets('P10: voz “monta um treino para perder peso” guarda e abre a aba de treinos',
      (tester) async {
    var abriu = 0;
    await abrirConversa(tester, 'monta um treino para perder peso',
        onAbrirTreinos: () => abriu++);
    expect(abriu, 1);
    final plano = await TreinoSemanalStore.carregar();
    expect(plano, isNotNull);
    expect(plano!.objetivo, 'perder peso');
    expect(plano.dias.where((d) => !d.descanso).length, 3);
    expect(find.textContaining('Treino semanal montado'), findsOneWidget);
  });

  testWidgets('P10: voz edita horário, sugere, remove, analisa e monta treino inspirado',
      (tester) async {
    await TreinoSemanalStore.salvar(montarTreinoSemanal('calistenia'));
    await abrirConversa(tester, 'muda o treino de quarta para 19 horas');
    var plano = (await TreinoSemanalStore.carregar())!;
    expect(plano.dias.firstWhere((d) => d.dia == 'quarta').horario, '19:00');

    await abrirConversa(tester, 'aumenta o intervalo para 60 segundos');
    plano = (await TreinoSemanalStore.carregar())!;
    expect(plano.dias.where((d) => !d.descanso).every((d) => d.intervalo == 60), isTrue);

    await abrirConversa(tester, 'sugere outro exercício para sexta');
    await abrirConversa(tester, 'tira a flexão de sexta');
    plano = (await TreinoSemanalStore.carregar())!;
    expect(plano.dias.firstWhere((d) => d.dia == 'sexta').exercicios.any((e) => e.nome == 'Flexão de braço'),
        isFalse);
    expect(find.textContaining('sexta'), findsWidgets);

    await abrirConversa(tester, 'analisa meu treino');
    expect(find.textContaining('Análise local'), findsOneWidget);

    await abrirConversa(tester, 'monta um treino inspirado no meu treino');
    plano = (await TreinoSemanalStore.carregar())!;
    expect(plano.origem, 'inspirado');
    expect(plano.anterior, isNotNull);
  });

  testWidgets('P10: “treino de peito” e “próximo exercício” continuam indo para a Academia',
      (tester) async {
    expect(intencaoTreinoSemanal('treino de peito'), isNull);
    expect(intencaoTreinoSemanal('próximo exercício'), isNull);
    await abrirConversa(tester, 'meus treinos');
    expect(find.textContaining('Abrindo a aba de treinos'), findsOneWidget);
  });
}

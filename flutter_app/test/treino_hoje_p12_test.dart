import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/historico_voz.dart';
import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/core/treino_semanal.dart';
import 'package:jarvis_nova/services/academia_store.dart';
import 'package:jarvis_nova/services/conversa_store.dart';
import 'package:jarvis_nova/services/estudo_page.dart';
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
  tester.view.physicalSize = const Size(800, 5200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(const MaterialApp(
    home: Scaffold(body: TreinoSemanalPage(key: ValueKey('treino-page-p12'))),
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

/// Plano com os 7 dias de treino para que “hoje” seja sempre um dia de treino.
PlanoTreinoSemanal planoComTodosOsDias() {
  var plano = montarTreinoSemanal('calistenia');
  for (final dia in <String>['terca', 'quinta', 'domingo']) {
    plano = adicionarExercicioTreino(plano, dia, 'flexao');
  }
  return plano;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    ConversaStore.reiniciarSessaoParaTeste();
  });

  testWidgets('P12: cartão do treino de hoje mostra o dia da semana e troca pelo plano', (tester) async {
    final plano = montarTreinoSemanal('calistenia');
    await TreinoSemanalStore.salvar(plano);
    await abrirTreinos(tester);

    expect(find.byKey(const ValueKey('treino-hoje')), findsOneWidget);
    expect(find.byKey(const ValueKey('treino-hoje-mensagem')), findsOneWidget);
    final hoje = treinoDeHojeSemanal(plano, DateTime.now())!;
    expect(find.textContaining(hoje.rotulo), findsWidgets);

    // Escolhe um dia de treino diferente do dia de hoje.
    final treinos = plano.dias.where((d) => !d.descanso && d.exercicios.isNotEmpty).toList();
    final alvo = treinos.firstWhere((d) => d.dia != hoje.dia);
    await tester.ensureVisible(find.byKey(const ValueKey('treino-hoje-trocar')));
    await tester.tap(find.byKey(const ValueKey('treino-hoje-trocar')));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('${alvo.rotulo} · ').last);
    await tester.pumpAndSettle();

    final salvo = (await TreinoSemanalStore.carregar())!;
    expect(salvo.hojeDia, alvo.dia);
    expect(find.textContaining('Treino de hoje trocado para ${alvo.rotulo}'), findsOneWidget);
    expect(find.textContaining('Treino de hoje (${alvo.rotulo})'), findsOneWidget);
  });

  testWidgets('P12: descanso mostra o aviso e o próximo treino; dia de treino tem o botão de abrir', (tester) async {
    final plano = montarTreinoSemanal('calistenia');
    await TreinoSemanalStore.salvar(plano);
    await abrirTreinos(tester);

    final hoje = treinoDeHojeSemanal(plano, DateTime.now())!;
    if (hoje.descanso) {
      expect(find.textContaining('é dia de descanso no seu treino semanal'), findsOneWidget);
      expect(find.textContaining('Próximo treino: '), findsOneWidget);
      expect(find.byKey(const ValueKey('treino-abrir-hoje')), findsNothing);
    } else {
      expect(find.byKey(const ValueKey('treino-abrir-hoje')), findsOneWidget);
    }
  });

  testWidgets('P12: “Abrir treino de hoje” guarda a sessão do dia e abre a Academia', (tester) async {
    final plano = planoComTodosOsDias();
    await TreinoSemanalStore.salvar(plano);
    await abrirTreinos(tester);

    expect(find.byKey(const ValueKey('treino-abrir-hoje')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('treino-abrir-hoje')));
    await tester.tap(find.byKey(const ValueKey('treino-abrir-hoje')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final sessao = await AcademiaStore.carregar();
    expect(sessao, isNotNull);
    expect(sessao!.origem, 'semanal');
    final hoje = treinoDeHojeSemanal(plano, DateTime.now())!;
    expect(hoje.descanso, isFalse);
    expect(sessao.treino, hoje.nome);
    expect(sessao.exercicios, isNotEmpty);
    expect(find.byType(EstudoPage), findsOneWidget);
  });

  testWidgets('P12: voz “troca o treino de hoje para sexta” guarda a troca do dia', (tester) async {
    await TreinoSemanalStore.salvar(montarTreinoSemanal('calistenia'));
    await abrirConversa(tester, 'troca o treino de hoje para sexta');
    final plano = (await TreinoSemanalStore.carregar())!;
    expect(plano.hojeDia, 'sexta');
    expect(plano.hojeData, isNotEmpty);
    expect(find.textContaining('Treino de hoje trocado para Sexta'), findsOneWidget);

    await abrirConversa(tester, 'muda a sessão de hoje para quarta');
    expect((await TreinoSemanalStore.carregar())!.hojeDia, 'quarta');
  });

  testWidgets('P12: voz “treino de hoje” guarda a sessão da semana e abre a Academia', (tester) async {
    final plano = planoComTodosOsDias();
    await TreinoSemanalStore.salvar(plano);
    await abrirConversa(tester, 'treino de hoje');
    final sessao = await AcademiaStore.carregar();
    expect(sessao, isNotNull);
    expect(sessao!.origem, 'semanal');
    final hoje = treinoDeHojeSemanal(plano, DateTime.now())!;
    expect(sessao.treino, hoje.nome);
    expect(find.byType(EstudoPage), findsOneWidget);
  });

  testWidgets('P12: “treino de peito” continua indo para a Academia, não para o treino de hoje', (tester) async {
    expect(intencaoTreinoSemanal('treino de peito'), isNull);
    expect(intencaoTreinoSemanal('próximo exercício'), isNull);
    expect(intencaoTreinoSemanal('treino de hoje')!.acao, 'hoje');
    expect(intencaoTreinoSemanal('troca o treino de hoje para quinta')!.acao, 'trocarHoje');
  });
}

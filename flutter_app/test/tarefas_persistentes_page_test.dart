import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/agente_persistente.dart';
import 'package:jarvis_nova/services/agente_persistente_store.dart';
import 'package:jarvis_nova/services/tarefas_persistentes_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<AgentePersistenteStore> abrirCom(PlanoPersistente plano) async {
    final store = await AgentePersistenteStore.abrir();
    await store.salvar(plano);
    return store;
  }

  testWidgets('plano anda do início à conclusão passo a passo', (tester) async {
    final plano = criarPlano(
      id: 'p1',
      titulo: 'Organizar estudo',
      passos: const [PassoPlano(id: 'a', titulo: 'Ler o material')],
    );
    final store = await abrirCom(plano);
    await tester.pumpWidget(MaterialApp(
        home: TarefasPersistentesPage(store: store)));
    await tester.pumpAndSettle();

    expect(find.text('Organizar estudo'), findsOneWidget);
    // O rótulo aparece no plano e no passo; basta que um deles mostre o estado.
    expect(find.text('Pendente'), findsWidgets);

    await tester.tap(find.byKey(const ValueKey('plano-iniciar-p1')));
    await tester.pumpAndSettle();
    expect(find.text('Em andamento'), findsWidgets);

    await tester.tap(find.byKey(const ValueKey('plano-concluir-p1')));
    await tester.pumpAndSettle();
    expect(find.text('Concluída'), findsWidgets);
  });

  testWidgets('parar tudo guarda o ponto e retomar devolve o plano',
      (tester) async {
    final plano = criarPlano(
      id: 'p2',
      titulo: 'Viagem',
      passos: const [
        PassoPlano(id: 'a', titulo: 'Escolher datas'),
        PassoPlano(id: 'b', titulo: 'Comprar passagem'),
      ],
    );
    final store = await abrirCom(plano);
    await tester.pumpWidget(MaterialApp(
        home: TarefasPersistentesPage(store: store)));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('planos-parar-tudo')));
    await tester.pumpAndSettle();
    expect(find.text('Parado'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('plano-retomar-p2')));
    await tester.pumpAndSettle();
    expect(find.text('Parado'), findsNothing);
    expect(find.byKey(const ValueKey('plano-tentar-p2')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('plano-tentar-p2')));
    await tester.pumpAndSettle();
    expect(store.listar().single.tentativas, 1);
  });
}

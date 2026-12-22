import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/agente_persistente.dart';
import 'package:jarvis_nova/services/agente_persistente_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('salva, relê e para tudo mantendo o ponto onde parou', () async {
    final store = await AgentePersistenteStore.abrir();
    final plano = criarPlano(
      id: 'p1',
      titulo: 'Organizar estudo',
      passos: const [
        PassoPlano(id: 'a', titulo: 'Ler o material'),
        PassoPlano(id: 'b', titulo: 'Resumir em tópicos'),
      ],
      agora: DateTime(2026, 12, 22),
    );
    expect(await store.salvar(plano), isTrue);

    final lido = store.listar().single;
    expect(lido.titulo, 'Organizar estudo');
    expect(lido.passos, hasLength(2));

    expect(await store.pararTodos(), 1);
    final parado = store.listar().single;
    expect(parado.parado, isTrue);
    expect(parado.passos.map((p) => p.id).toList(), ['a', 'b']);
  });

  test('plano inválido não é gravado e remover apaga pelo id', () async {
    final store = await AgentePersistenteStore.abrir();
    final invalido = criarPlano(id: 'vazio', titulo: '', agora: DateTime(2026));
    expect(await store.salvar(invalido), isFalse);
    expect(store.listar(), isEmpty);

    final valido = criarPlano(
      id: 'p2',
      titulo: 'Plano',
      passos: const [PassoPlano(id: 'a', titulo: 'Passo')],
    );
    expect(await store.salvar(valido), isTrue);
    expect(await store.remover('p2'), isTrue);
    expect(store.listar(), isEmpty);
  });
}

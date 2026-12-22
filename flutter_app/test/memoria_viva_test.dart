import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/memoria.dart';
import 'package:jarvis_nova/services/memoria_store.dart';
import 'package:jarvis_nova/services/tarefas_da_voz.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('classifica os cinco tipos de memória viva por palavras-chave', () {
    expect(classificarMemoria('eu prefiro café sem açúcar'), 'preferencia');
    expect(classificarMemoria('meu irmão se chama João'), 'pessoa');
    expect(classificarMemoria('o projeto Casa Nova usa telha de barro'),
        'projeto');
    expect(classificarMemoria('consulta amanhã às 14h'), 'compromisso');
    expect(classificarMemoria('a senha do Wi-Fi fica na gaveta'), 'fato');
  });

  test('captura só pedido explícito e ignora pergunta', () {
    final pedido = analisarPedidoDeMemoria('Guarde que o projeto usa barro.');
    expect(pedido, isNotNull);
    expect(pedido!.tipo, 'projeto');
    expect(pedido.conteudo, 'o projeto usa barro');

    expect(analisarPedidoDeMemoria('Lembre que eu prefiro café?'), isNull);
    expect(analisarPedidoDeMemoria('Você lembra que eu prefiro café'), isNull);
    expect(analisarPedidoDeMemoria('me mostra o projeto'), isNull);
    expect(analisarPedidoDeMemoria('lembre que '), isNull);
  });

  test('voz ou texto guarda a memória no aparelho, sem duplicar', () async {
    final store = await MemoriaStore.abrir();
    final tarefas = TarefasDaVoz(memoriaNotas: () async => store);

    final primeira =
        await tarefas.executar('Lembre que eu prefiro café sem açúcar.');
    expect(primeira, isNotNull);
    expect(primeira!.ok, isTrue);
    expect(primeira.mensagem, contains('Lembrei (Preferência)'));
    expect(primeira.mensagem, contains('Memória'));
    expect(primeira.acao, 'guardar memória viva');

    final guardada = store.listar().single;
    expect(guardada.tipo, 'preferencia');
    expect(guardada.tema, 'preferencias');
    expect(guardada.texto, 'eu prefiro café sem açúcar');
    expect(guardada.extras['origem'], 'captura');

    final repetida =
        await tarefas.executar('Lembre que eu prefiro café sem açúcar.');
    expect(repetida!.ok, isTrue);
    expect(repetida.mensagem, contains('já estava guardado'));
    expect(store.listar(), hasLength(1));
  });

  test('tarefas da voz guardam cada tipo no campo certo', () async {
    final store = await MemoriaStore.abrir();
    final tarefas = TarefasDaVoz(memoriaNotas: () async => store);

    await tarefas.executar('Guarde que o projeto Casa Nova usa barro.');
    await tarefas.executar('Anote que a consulta é amanhã às 14h.');
    await tarefas.executar('Lembre que meu irmão se chama João.');
    await tarefas.executar('Anote que a senha do Wi-Fi fica na gaveta.');

    final porTipo = {for (final n in store.listar()) n.tipo: n};
    expect(porTipo.keys.toSet(),
        {'projeto', 'compromisso', 'pessoa', 'fato'});
    expect(porTipo['compromisso']!.importancia, 2);
    expect(porTipo['projeto']!.tema, 'projetos');
    expect(porTipo['pessoa']!.tema, 'pessoas');
    expect(porTipo['fato']!.tema, 'contextos');
  });
}

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/core/registro_ativacao.dart';
import 'package:jarvis_nova/services/registro_ativacao_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

DisparoDaAtivacao disparo(int segundo, {Persona conjunto = Persona.jarvis}) =>
    DisparoDaAtivacao(
      momento: DateTime(2026, 12, 9, 14, 32, segundo),
      palavra: conjunto == Persona.ultron ? 'Ultron' : 'Jarvis',
      conjunto: conjunto,
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('registrar guarda o disparo e carregar devolve na ordem', () async {
    const store = RegistroDeAtivacaoStore();

    expect(await store.registrar(disparo(1)), isTrue);
    expect(await store.registrar(disparo(2, conjunto: Persona.ultron)), isTrue);

    final lista = await store.carregar();
    expect(lista.length, 2);
    expect(lista.first.palavra, 'Ultron', reason: 'o mais novo vem primeiro');
    expect(lista.first.conjunto, Persona.ultron);
    expect(lista.last.palavra, 'Jarvis');
  });

  test('o registro para em vinte, descartando o mais antigo', () async {
    const store = RegistroDeAtivacaoStore();
    for (var i = 0; i < 25; i++) {
      await store.registrar(disparo(i % 60));
    }

    final lista = await store.carregar();
    expect(lista.length, RegistroDeDisparos.limite);
    expect(lista.first.horaTexto, '14:32:24');
    expect(lista.last.horaTexto, '14:32:05');
  });

  test('json corrompido devolve lista vazia, sem derrubar a escuta', () async {
    SharedPreferences.setMockInitialValues({
      chaveRegistroAtivacao: '{isso não é json',
    });
    const store = RegistroDeAtivacaoStore();

    expect(await store.carregar(), isEmpty);
  });

  test('json que não é lista também é descartado', () async {
    SharedPreferences.setMockInitialValues({
      chaveRegistroAtivacao: jsonEncode({'palavra': 'Jarvis'}),
    });
    expect(await const RegistroDeAtivacaoStore().carregar(), isEmpty);
  });

  test('limpar apaga o registro e mantém o resto das preferências', () async {
    SharedPreferences.setMockInitialValues({'outra.chave': 'fica'});
    const store = RegistroDeAtivacaoStore();
    await store.registrar(disparo(1));

    expect(await store.limpar(), isTrue);
    expect(await store.carregar(), isEmpty);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('outra.chave'), 'fica');
  });

  test('um mapa inválido no meio não apaga os válidos', () async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      chaveRegistroAtivacao,
      jsonEncode([
        disparo(2).paraMapa(),
        'lixo',
        {'sem': 'campos'},
        disparo(1).paraMapa(),
      ]),
    );

    final lista = await const RegistroDeAtivacaoStore().carregar();
    expect(lista.length, 2);
    expect(lista.map((d) => d.horaTexto), containsAll(['14:32:02', '14:32:01']));
  });
}

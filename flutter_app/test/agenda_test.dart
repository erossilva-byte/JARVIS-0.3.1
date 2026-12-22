import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/agenda.dart';
import 'package:jarvis_nova/services/agenda_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('salvar, remarcar, cancelar e registrar ação ficam no aparelho',
      () async {
    final agora = DateTime(2026, 12, 16, 10, 0);
    final store = AgendaStore(
      await SharedPreferences.getInstance(),
      agora: () => agora,
    );

    expect(store.listar(), isEmpty);

    final criado = await store.salvarCompromisso(Compromisso(
      id: '',
      titulo: '  Reunião   com Maria ',
      inicio: DateTime(2026, 12, 22, 15, 0),
      participantes: const ['Maria', ' Maria ', ''],
      criadoEm: agora,
      atualizadoEm: agora,
    ));
    expect(criado.ok, isTrue, reason: criado.erro);
    final compromisso = criado.valor!;
    expect(compromisso.id, isNotEmpty);
    expect(compromisso.titulo, 'Reunião com Maria');
    expect(compromisso.participantes, ['Maria']);

    final remarcado = await store.remarcar(
        compromisso.id, DateTime(2026, 12, 18, 9, 0));
    expect(remarcado.ok, isTrue, reason: remarcado.erro);
    expect(remarcado.valor!.inicio, DateTime(2026, 12, 18, 9, 0));
    expect(remarcado.valor!.criadoEm, agora);

    final doDia =
        store.entre(DateTime(2026, 12, 18), DateTime(2026, 12, 19));
    expect(doDia.single.id, compromisso.id);
    expect(store.entre(DateTime(2026, 12, 17), DateTime(2026, 12, 18)),
        isEmpty);

    expect(
      await store.registrar(
        tipo: 'compromisso',
        descricao: 'Novo compromisso preparado',
        situacao: situacaoPreparada,
      ),
      isTrue,
    );
    expect(
      await store.registrar(
        tipo: 'compromisso',
        descricao: 'Confirmado',
        situacao: situacaoExecutada,
      ),
      isTrue,
    );
    expect(store.acoes().first.situacao, situacaoExecutada);
    expect(store.acoes().last.situacao, situacaoPreparada);

    // A chave é própria e fica fora das preferências do backup.
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(AgendaStore.chave), contains('Reunião com Maria'));
    expect(prefs.getString(AgendaStore.chaveAcoes), contains('Confirmado'));

    expect(await store.cancelar(compromisso.id), isTrue);
    expect(store.listar(), isEmpty);
    expect(await store.cancelar(compromisso.id), isFalse);
    expect((await store.remarcar('nao-existe', agora)).ok, isFalse);
  });

  test('compromisso inválido e JSON corrompido não gravam lixo', () async {
    final agora = DateTime(2026, 12, 16, 10, 0);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AgendaStore.chave, 'isto não é json');
    final store = AgendaStore(prefs, agora: () => agora);
    expect(store.listar(), isEmpty);

    final semTitulo = await store.salvarCompromisso(Compromisso(
      id: '',
      titulo: '   ',
      inicio: agora,
      criadoEm: agora,
      atualizadoEm: agora,
    ));
    expect(semTitulo.ok, isFalse);
    expect(semTitulo.erro, contains('título'));

    final duracaoRuim = await store.salvarCompromisso(Compromisso(
      id: '',
      titulo: 'Reunião',
      inicio: agora,
      duracaoMinutos: 1,
      criadoEm: agora,
      atualizadoEm: agora,
    ));
    expect(duracaoRuim.ok, isFalse);
  });

  test('registro de ações respeita o teto de entradas', () async {
    final agora = DateTime(2026, 12, 16, 10, 0);
    final prefs = await SharedPreferences.getInstance();
    final store = AgendaStore(prefs, agora: () => agora);
    for (var i = 0; i < limiteRegistrosAcao + 5; i++) {
      await store.registrar(
        tipo: 'agenda',
        descricao: 'consulta $i',
        situacao: situacaoLida,
      );
    }
    final acoes = store.acoes();
    expect(acoes.length, limiteRegistrosAcao);
    expect(acoes.first.descricao, 'consulta ${limiteRegistrosAcao + 4}');
    expect(regsValidos(prefs.getString(AgendaStore.chaveAcoes)),
        limiteRegistrosAcao);
  });
}

int regsValidos(String? bruto) {
  final dados = jsonDecode(bruto!) as List;
  return dados.length;
}

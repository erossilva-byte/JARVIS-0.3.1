import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/conta_google.dart';
import 'package:jarvis_nova/services/conta_google_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _CofreFalso implements CofreGoogle {
  String? valor;
  bool apagou = false;
  bool falhar = false;

  @override
  Future<String?> ler() async {
    if (falhar) throw StateError('cofre indisponível');
    return valor;
  }

  @override
  Future<void> gravar(String v) async {
    if (falhar) throw StateError('cofre indisponível');
    valor = v;
  }

  @override
  Future<void> apagar() async {
    if (falhar) throw StateError('cofre indisponível');
    apagou = true;
    valor = null;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  final agora = DateTime(2026, 12, 16, 10, 0);

  ConexaoGoogle conexao() => ConexaoGoogle(
        accessToken: 'tok-1',
        refreshToken: 'ref-1',
        expiraEm: agora.add(const Duration(hours: 1)),
        escopos: escoposGoogle,
        email: 'maria@gmail.com',
        conectadaEm: agora,
      );

  test('guarda, lê e apaga a conexão no cofre seguro com chave própria', () async {
    expect(ContaGoogleStore.chave, 'jarvis.google.tokens.v1');
    final cofre = _CofreFalso();
    final store = ContaGoogleStore(cofre: cofre, agora: () => agora);

    expect(await store.ler(), isNull);

    expect(await store.salvar(conexao()), isTrue);
    expect(cofre.valor, isNotNull);
    expect(cofre.valor, isNot(contains('jarvis.google')),
        reason: 'o valor guardado é só a conexão, sem a chave');

    final lida = await store.ler();
    expect(lida, isNotNull);
    expect(lida!.accessToken, 'tok-1');
    expect(lida.refreshToken, 'ref-1');
    expect(lida.email, 'maria@gmail.com');
    expect(lida.escopos, escoposGoogle);
    expect(lida.expiraEm, agora.add(const Duration(hours: 1)));

    expect(await store.apagar(), isTrue);
    expect(cofre.apagou, isTrue);
    expect(await store.ler(), isNull);
  });

  test('valor quebrado no cofre vira “não conectada”, sem exceção', () async {
    final cofre = _CofreFalso()..valor = '{quebrado';
    final store = ContaGoogleStore(cofre: cofre);
    expect(await store.ler(), isNull);
    cofre.valor = jsonEncode({'accessToken': '', 'expiraEm': ''});
    expect(await store.ler(), isNull);
  });

  test('cofre indisponível não trava a conversa nem a tela', () async {
    final store = ContaGoogleStore(cofre: _CofreFalso()..falhar = true);
    expect(await store.ler(), isNull);
    expect(await store.salvar(conexao()), isFalse);
    expect(await store.apagar(), isFalse);
  });

  test('ID do cliente: busca no ambiente, valida e salva nas preferências',
      () async {
    final vazio = ConfiguracaoGoogle(clienteIdAmbiente: '');
    await vazio.preparar();
    expect(vazio.configurado, isFalse);
    expect(await vazio.salvarClienteId('GOCSPX-segredo'), isFalse);
    expect(await vazio.salvarClienteId('abc'), isFalse);
    expect(vazio.clienteId, isEmpty);

    final valido = '123-abc.apps.googleusercontent.com';
    expect(await vazio.salvarClienteId(valido), isTrue);
    expect(vazio.clienteId, valido);
    expect(vazio.configurado, isTrue);
    expect(erroDeClienteId(vazio.clienteId), isNull);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(ConfiguracaoGoogle.chave), valido);

    final doAmbiente = ConfiguracaoGoogle(clienteIdAmbiente: valido);
    await doAmbiente.preparar();
    expect(doAmbiente.clienteId, valido);

    // Salvo vence o ambiente; ambiente vazio cai no salvo.
    SharedPreferences.setMockInitialValues({
      ConfiguracaoGoogle.chave: '999-xyz.apps.googleusercontent.com',
    });
    final outro = ConfiguracaoGoogle(clienteIdAmbiente: 'ambiente');
    await outro.preparar();
    expect(outro.clienteId, '999-xyz.apps.googleusercontent.com');
  });
}

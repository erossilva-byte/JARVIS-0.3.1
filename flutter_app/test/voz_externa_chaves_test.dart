import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jarvis_nova/core/diagnostico_voz.dart';
import 'package:jarvis_nova/core/voz_externa.dart';
import 'package:jarvis_nova/services/provider_service.dart';
import 'package:jarvis_nova/services/voz_externa_service.dart';

/// Duas chaves Fish Audio no build (`FISHAUDIO_API_KEY_1/2`): rodízio entre
/// elas e troca de chave quando uma é recusada — sem tocar na chave guardada
/// no cofre, que continua valendo quando o build não traz nenhuma.

class _Segredos implements SecretStore {
  _Segredos([this.valor]);
  String? valor;

  @override
  Future<String?> read(String key) async => valor;

  @override
  Future<void> write(String key, String value) async => valor = value;

  @override
  Future<void> delete(String key) async => valor = null;
}

class _Loja implements VozExternaStore {
  String idSalvo = idVozPadrao;
  String? idUltronSalvo;
  bool ligada = true;
  bool sempreSalvo = false;
  int prazoSalvo = 6;

  @override
  Future<String> id() async => idSalvo;

  @override
  Future<void> gravarId(String id) async => idSalvo = id;

  @override
  Future<String?> idUltron() async => idUltronSalvo;

  @override
  Future<void> gravarIdUltron(String id) async => idUltronSalvo = id;

  @override
  Future<bool> ativa() async => ligada;

  @override
  Future<void> definirAtiva(bool ativa) async => ligada = ativa;

  @override
  Future<bool> sempre() async => sempreSalvo;

  @override
  Future<void> definirSempre(bool sempre) async => sempreSalvo = sempre;

  @override
  Future<int> prazoSegundos() async => prazoSalvo;

  @override
  Future<void> definirPrazoSegundos(int segundos) async =>
      prazoSalvo = segundos;
}

final _audio = Uint8List.fromList([1, 2, 3, 4]);

VozExternaService _servico(
  List<String> chaves,
  Future<http.Response> Function(http.Request) resposta, {
  String? chaveCofre,
}) =>
    VozExternaService(
      cliente: MockClient(resposta),
      segredos: _Segredos(chaveCofre),
      loja: _Loja(),
      chavesAmbiente: () => chaves,
    );

class _SemRede implements Exception {
  const _SemRede();
  @override
  String toString() => 'SocketException: sem rede (teste)';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    DiarioDaVoz.limparParaTeste();
    VozExternaService.zerarRodizio();
  });

  test('401 na primeira chave: a segunda gera o áudio', () async {
    final usadas = <String?>[];
    final servico = _servico(const ['chave-1', 'chave-2'], (pedido) async {
      usadas.add(pedido.headers['Authorization']);
      return usadas.length == 1
          ? http.Response('{"message":"invalid api key"}', 401)
          : http.Response.bytes(_audio, 200);
    });

    final resultado = await servico.gerar('Bom dia.');

    expect(resultado.ok, isTrue, reason: resultado.erro);
    expect(usadas, ['Bearer chave-1', 'Bearer chave-2']);
    expect(DiarioDaVoz.ultimo.status, 200);
  });

  test('rodízio: frases seguidas começam por chaves diferentes', () async {
    final usadas = <String?>[];
    final servico = _servico(const ['chave-1', 'chave-2'], (pedido) async {
      usadas.add(pedido.headers['Authorization']);
      return http.Response.bytes(_audio, 200);
    });

    expect((await servico.gerar('Primeira frase.')).ok, isTrue);
    expect((await servico.gerar('Segunda frase.')).ok, isTrue);

    expect(usadas, ['Bearer chave-1', 'Bearer chave-2']);
  });

  test('conexão fora na primeira: tenta a segunda antes de desistir', () async {
    var pedidos = 0;
    final usadas = <String?>[];
    final servico = _servico(const ['chave-1', 'chave-2'], (pedido) async {
      pedidos++;
      usadas.add(pedido.headers['Authorization']);
      if (pedidos == 1) throw const _SemRede();
      return http.Response.bytes(_audio, 200);
    });

    final resultado = await servico.gerar('Oi.');

    expect(resultado.ok, isTrue, reason: resultado.erro);
    expect(usadas, ['Bearer chave-1', 'Bearer chave-2']);
  });

  test('uma chave só: nada de segunda tentativa, comportamento de antes',
      () async {
    var pedidos = 0;
    final servico = _servico(const ['chave-unica'], (pedido) async {
      pedidos++;
      return http.Response('{"message":"invalid api key"}', 401);
    });

    final resultado = await servico.gerar('Oi.');

    expect(resultado.ok, isFalse);
    expect(pedidos, 1);
    expect(resultado.erro, contains('recusada'));
    expect(resultado.erro, isNot(contains('duas chaves')));
  });

  test('as duas chaves recusadas: erro diz que as duas foram tentadas',
      () async {
    var pedidos = 0;
    final servico = _servico(const ['chave-1', 'chave-2'], (pedido) async {
      pedidos++;
      return http.Response('{"message":"invalid api key"}', 401);
    });

    final resultado = await servico.gerar('Oi.');

    expect(resultado.ok, isFalse);
    expect(pedidos, 2);
    expect(resultado.erro, contains('duas chaves'));
  });

  test('422 não gasta a segunda chave: o problema é o pedido, não a chave',
      () async {
    var pedidos = 0;
    final servico = _servico(const ['chave-1', 'chave-2'], (pedido) async {
      pedidos++;
      return http.Response('{"message":"reference_id not found"}', 422);
    });

    final resultado = await servico.gerar('Oi.');

    expect(resultado.ok, isFalse);
    expect(pedidos, 1);
  });

  test('sem chave no build, vale a chave do cofre como antes', () async {
    String? autorizacao;
    final servico = _servico(
      const [],
      (pedido) async {
        autorizacao = pedido.headers['Authorization'];
        return http.Response.bytes(_audio, 200);
      },
      chaveCofre: 'chave-do-cofre',
    );

    final resultado = await servico.gerar('Oi.');

    expect(resultado.ok, isTrue, reason: resultado.erro);
    expect(autorizacao, 'Bearer chave-do-cofre');
  });

  test('três chaves: a terceira assume quando as duas primeiras falham',
      () async {
    final usadas = <String?>[];
    final servico =
        _servico(const ['chave-1', 'chave-2', 'chave-3'], (pedido) async {
      usadas.add(pedido.headers['Authorization']);
      if (usadas.length < 3) {
        return http.Response('{"message":"quota"}', 429);
      }
      return http.Response.bytes(_audio, 200);
    });

    final resultado = await servico.gerar('Oi.');

    expect(resultado.ok, isTrue, reason: resultado.erro);
    expect(usadas, [
      'Bearer chave-1',
      'Bearer chave-2',
      'Bearer chave-3',
    ]);
  });

  test('as três chaves recusadas: o erro diz que as três foram tentadas',
      () async {
    var pedidos = 0;
    final servico =
        _servico(const ['chave-1', 'chave-2', 'chave-3'], (pedido) async {
      pedidos++;
      return http.Response('{"message":"invalid api key"}', 401);
    });

    final resultado = await servico.gerar('Oi.');

    expect(resultado.ok, isFalse);
    expect(pedidos, 3);
    expect(resultado.erro, contains('três chaves'));
  });

  test('chave repetida no build não vira duas tentativas', () async {
    var pedidos = 0;
    final servico =
        _servico(const ['chave-1', 'chave-1'], (pedido) async {
      pedidos++;
      return http.Response('{"message":"invalid api key"}', 401);
    });

    await servico.gerar('Oi.');

    expect(pedidos, 1);
  });
}

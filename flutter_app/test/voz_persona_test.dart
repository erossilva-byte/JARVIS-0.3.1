import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/core/rotacao_voz.dart';
import 'package:jarvis_nova/core/voz_externa.dart';
import 'package:jarvis_nova/services/provider_service.dart';
import 'package:jarvis_nova/services/voz_externa_service.dart';

/// Cofre falso: guarda as duas chaves em memória, sem tocar no aparelho.
class _SegredosFalsos implements SecretStore {
  _SegredosFalsos(this.valores);

  final Map<String, String> valores;

  @override
  Future<String?> read(String key) async => valores[key];

  @override
  Future<void> write(String key, String value) async => valores[key] = value;

  @override
  Future<void> delete(String key) async => valores.remove(key);
}

/// Loja falsa com ID principal e ID próprio do ULTRON.
class _LojaFalsa implements VozExternaStore, VozExternaUltronStore {
  _LojaFalsa({this.idPrincipal = idVozPadrao, this.idDoUltron = ''});

  final String idPrincipal;
  final String idDoUltron;

  @override
  Future<String> id() async => idPrincipal;

  @override
  Future<void> gravarId(String id) async {}

  @override
  Future<String> idUltron() async => idDoUltron;

  @override
  Future<void> gravarIdUltron(String id) async {}

  @override
  Future<bool> ativa() async => true;

  @override
  Future<void> definirAtiva(bool ativa) async {}
}

void main() {
  setUp(PersonaAtiva.reiniciarParaTeste);
  tearDown(PersonaAtiva.reiniciarParaTeste);

  test('ULTRON cai para a chave principal quando a dele está sem cota',
      () async {
    final pedidos = <String>[];
    final cliente = MockClient((pedido) async {
      pedidos.add(pedido.headers['Authorization'] ?? '');
      if (pedidos.length == 1) {
        return http.Response('cota', 402);
      }
      return http.Response.bytes(Uint8List.fromList([1, 2, 3]), 200);
    });
    final servico = VozExternaService(
      cliente: cliente,
      segredos: _SegredosFalsos({
        chaveSegredoVozExterna: 'chave-principal',
        chaveSegredoVozUltron: 'chave-do-ultron',
      }),
      loja: _LojaFalsa(idDoUltron: 'abc123abc123abc1'),
    );

    final resultado = await servico.gerar('Bom dia', persona: Persona.ultron);

    expect(resultado.ok, isTrue);
    expect(resultado.qualChave, ChavesDeVoz.nomePrincipal);
    expect(resultado.personaUsada, Persona.ultron);
    expect(pedidos, ['Bearer chave-do-ultron', 'Bearer chave-principal']);
  });

  test('ULTRON sem ID próprio usa o ID principal no corpo', () async {
    String? corpo;
    final cliente = MockClient((pedido) async {
      corpo = pedido.body;
      return http.Response.bytes(Uint8List.fromList([1]), 200);
    });
    final servico = VozExternaService(
      cliente: cliente,
      segredos: _SegredosFalsos({chaveSegredoVozExterna: 'k'}),
      loja: _LojaFalsa(idPrincipal: 'principal12345678', idDoUltron: ''),
    );

    final resultado = await servico.gerar('oi', persona: Persona.ultron);

    expect(resultado.ok, isTrue);
    expect(resultado.qualChave, ChavesDeVoz.nomePrincipal);
    final dados = jsonDecode(corpo!) as Map<String, dynamic>;
    expect(dados['reference_id'], 'principal12345678');
  });

  test('JARVIS não gasta a chave do ULTRON', () async {
    final pedidos = <String>[];
    final cliente = MockClient((pedido) async {
      pedidos.add(pedido.headers['Authorization'] ?? '');
      return http.Response('limite', 429);
    });
    final servico = VozExternaService(
      cliente: cliente,
      segredos: _SegredosFalsos({
        chaveSegredoVozExterna: 'chave-principal',
        chaveSegredoVozUltron: 'chave-do-ultron',
      }),
      loja: _LojaFalsa(),
    );

    final resultado = await servico.gerar('Bom dia', persona: Persona.jarvis);

    expect(resultado.ok, isFalse);
    expect(resultado.erro, contains('cota'));
    expect(pedidos, ['Bearer chave-principal']);
  });

  test('as duas chaves sem cota desistem e dizem que tentaram as duas',
      () async {
    final pedidos = <String>[];
    final cliente = MockClient((pedido) async {
      pedidos.add(pedido.headers['Authorization'] ?? '');
      return http.Response('cota', 402);
    });
    final servico = VozExternaService(
      cliente: cliente,
      segredos: _SegredosFalsos({
        chaveSegredoVozExterna: 'chave-principal',
        chaveSegredoVozUltron: 'chave-do-ultron',
      }),
      loja: _LojaFalsa(),
    );

    final resultado = await servico.gerar('Bom dia', persona: Persona.ultron);

    expect(resultado.ok, isFalse);
    expect(resultado.erro, contains('Nenhuma das chaves'));
    expect(pedidos.length, 2);
  });

  test('chave recusada (401) não troca de chave', () async {
    var pedidos = 0;
    final cliente = MockClient((pedido) async {
      pedidos++;
      return http.Response('recusada', 401);
    });
    final servico = VozExternaService(
      cliente: cliente,
      segredos: _SegredosFalsos({
        chaveSegredoVozExterna: 'chave-principal',
        chaveSegredoVozUltron: 'chave-do-ultron',
      }),
      loja: _LojaFalsa(),
    );

    final resultado = await servico.gerar('oi', persona: Persona.ultron);

    expect(resultado.ok, isFalse);
    expect(resultado.erro, contains('recusada'));
    expect(resultado.qualChave, ChavesDeVoz.nomeSecundaria);
    expect(pedidos, 1);
  });

  test('sem chave para a persona, a chamada nem sai', () async {
    var pedidos = 0;
    final cliente = MockClient((pedido) async {
      pedidos++;
      return http.Response.bytes(Uint8List.fromList([1]), 200);
    });
    final servico = VozExternaService(
      cliente: cliente,
      segredos: _SegredosFalsos(const {}),
      loja: _LojaFalsa(),
    );

    final resultado = await servico.gerar('oi', persona: Persona.ultron);

    expect(resultado.ok, isFalse);
    expect(resultado.erro, contains('ULTRON'));
    expect(pedidos, 0);
  });

  test('configuração pronta respeita a persona', () {
    VozExternaConfig.reiniciarParaTeste();
    expect(VozExternaConfig.prontaPara(Persona.ultron), isFalse);

    VozExternaConfig.definir(
        ativa: true, temChave: false, temChaveUltron: true);
    expect(VozExternaConfig.pronta, isTrue);
    expect(VozExternaConfig.prontaPara(Persona.ultron), isTrue);
    expect(VozExternaConfig.prontaPara(Persona.jarvis), isFalse);

    VozExternaConfig.definir(
        ativa: false, temChave: true, temChaveUltron: true);
    expect(VozExternaConfig.prontaPara(Persona.ultron), isFalse);

    VozExternaConfig.reiniciarParaTeste();
  });
}

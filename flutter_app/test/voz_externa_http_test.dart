import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jarvis_nova/core/diagnostico_voz.dart';
import 'package:jarvis_nova/core/plano_fala.dart';
import 'package:jarvis_nova/core/voz_externa.dart';
import 'package:jarvis_nova/services/provider_service.dart';
import 'package:jarvis_nova/services/voz_externa_service.dart';

/// Cofre de mentira: guarda a chave na memória do teste.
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

  bool sempreSalvo = false;
  int prazoSalvo = 6;
}

VozExternaService _servico(
        Future<http.Response> Function(http.Request) resposta) =>
    VozExternaService(
      cliente: MockClient(resposta),
      segredos: _Segredos('chave-de-teste'),
      loja: _Loja(),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(DiarioDaVoz.limparParaTeste);

  test('o pedido leva o modelo explícito e a chave só no Authorization', () {
    final cabecalhos = cabecalhosVozExterna('  chave-de-teste  ');
    expect(cabecalhos['model'], modeloVozPadrao);
    expect(modeloVozPadrao, isNotEmpty);
    expect(cabecalhos['Authorization'], 'Bearer chave-de-teste');
    expect(cabecalhos['Accept'], 'audio/mpeg');
    expect(cabecalhos.keys.map((k) => k.toLowerCase()),
        isNot(contains('x-api-key')));
    expect(prazoVozExternaPadrao, const Duration(seconds: 6));
  });

  test('a recusa do serviço é traduzida com o que ele respondeu', () {
    expect(mensagemDoErroVozExterna(401, ''), contains('recusada'));
    expect(mensagemDoErroVozExterna(402, ''), contains('cota'));
    expect(mensagemDoErroVozExterna(429, ''), contains('cota'));
    final idInvalido = mensagemDoErroVozExterna(
        422, '{"status":422,"message":"reference_id not found"}');
    expect(idInvalido, contains('422'));
    expect(idInvalido, contains('reference_id not found'));
    expect(mensagemDoErroVozExterna(500, 'erro interno'),
        contains('erro interno'));
    expect(detalheDoServico('   '), '');
    final longo = detalheDoServico('x' * 400);
    expect(longo.length, lessThanOrEqualTo(180));
    expect(longo, endsWith('…'));
  });

  test('200: áudio ok, diagnóstico com status e tempo, sem motivo de fallback',
      () async {
    final servico = _servico((pedido) async {
      expect(pedido.headers['model'], modeloVozPadrao);
      expect(pedido.headers['Authorization'], 'Bearer chave-de-teste');
      final corpo = jsonDecode(pedido.body) as Map<String, dynamic>;
      expect(corpo['reference_id'], idVozPadrao);
      expect(corpo['format'], 'mp3');
      return http.Response.bytes(Uint8List.fromList([1, 2, 3, 4]), 200);
    });
    final ok = await servico.gerar('Bom dia.');
    expect(ok.ok, isTrue, reason: ok.erro);
    expect(ok.status, 200);
    expect(DiarioDaVoz.ultimo.status, 200);
    expect(DiarioDaVoz.ultimo.erro, isNull);
    expect(DiarioDaVoz.ultimo.latenciaMs, isNotNull);
  });

  for (final caso in const [
    (401, '{"message":"invalid api key"}', 'chave'),
    (402, '{"message":"insufficient balance"}', 'cota'),
    (422, '{"message":"reference_id not found"}', 'reference_id not found'),
  ]) {
    test('${caso.$1}: motivo com a resposta do serviço e recusa definitiva',
        () async {
      final servico =
          _servico((pedido) async => http.Response(caso.$2, caso.$1));
      final r = await servico.gerar('Oi.');
      expect(r.ok, isFalse);
      expect(r.erro, contains(caso.$3));
      expect(r.recusaDefinitiva, isTrue);
      expect(DiarioDaVoz.ultimo.status, caso.$1);
      expect(DiarioDaVoz.ultimo.erro, contains(caso.$3));
      expect(DiarioDaVoz.ultimo.respostaServico, isNotEmpty);
    });
  }

  test('sem rede: motivo claro, sem status e sem espera pendurada', () async {
    final servico = _servico((pedido) async {
      throw const _SemRede();
    });
    final r = await servico.gerar('Oi.');
    expect(r.ok, isFalse);
    expect(r.erro, contains('Sem resposta'));
    expect(r.recusaDefinitiva, isFalse);
    expect(DiarioDaVoz.ultimo.erro, contains('Sem resposta'));
  });

  test('sem chave: nem sai pedido', () async {
    var pedidos = 0;
    final servico = VozExternaService(
      cliente: MockClient((pedido) async {
        pedidos++;
        return http.Response('', 200);
      }),
      segredos: _Segredos(),
      loja: _Loja(),
    );
    final r = await servico.gerar('Oi.');
    expect(r.ok, isFalse);
    expect(pedidos, 0);
    expect(r.erro, contains('chave'));
  });

  test('o resumo do diagnóstico mostra o que a tela precisa e nunca a chave',
      () {
    DiarioDaVoz.registrarTentativa(
        status: 422,
        latenciaMs: 812,
        erro: 'recusou o pedido',
        respostaServico: 'x');
    DiarioDaVoz.registrarFala(VozDaFala.aparelho, motivo: 'passou do prazo');
    final resumo = resumoDoDiagnostico(DiarioDaVoz.ultimo,
        ativa: true, temChave: true, prazo: prazoVozExternaPadrao);
    for (final termo in [
      'salva no cofre',
      'ligado',
      '6000 ms',
      'HTTP 422',
      '812 ms',
      'recusou o pedido',
      'voz do aparelho',
      'passou do prazo',
    ]) {
      expect(resumo, contains(termo));
    }
    expect(resumo, isNot(contains('chave-de-teste')));
    final vazio = resumoDoDiagnostico(const DiagnosticoVoz(),
        ativa: false, temChave: false);
    expect(vazio, contains('não existe'));
    expect(vazio, contains('desligado'));
    expect(vazio, contains('Nenhuma tentativa'));
  });
}

class _SemRede implements Exception {
  const _SemRede();
  @override
  String toString() => 'SocketException: sem rede (teste)';
}

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:jarvis_nova/core/roteador_provedores.dart';
import 'package:jarvis_nova/services/provider_service.dart';

class _Segredos implements SecretStore {
  _Segredos([Map<String, String>? inicial])
      : valores = <String, String>{...?inicial};
  final Map<String, String> valores;
  @override
  Future<String?> read(String key) async => valores[key];
  @override
  Future<void> write(String key, String value) async => valores[key] = value;
  @override
  Future<void> delete(String key) async => valores.remove(key);
}

/// Cliente que responde conforme o provedor chamado pelo cabeçalho da chave.
class _ClientePorProvedor extends http.BaseClient {
  _ClientePorProvedor(this.respostas);
  final Map<String, List<int>> respostas;
  final List<String> chamados = <String>[];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final auth = request.headers['Authorization'] ?? '';
    final id = auth.contains('gsk_') ? 'groq' : 'openrouter';
    chamados.add(id);
    final status = respostas[id]![0];
    final corpo = status == 200
        ? '{"choices":[{"message":{"content":"resposta de $id"}}]}'
        : '{"error":"falha"}';
    return http.StreamedResponse(
      Stream<List<int>>.value(Uint8List.fromList(utf8.encode(corpo))),
      status,
      request: request,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('QuarentenaDeProvedores', () {
    test('429, 5xx, 401 e rede colocam em pausa com a duração certa', () {
      var agora = DateTime(2026, 12, 18, 12);
      final q = QuarentenaDeProvedores(agora: () => agora);

      expect(q.anotarFalha('groq', status: 429, agora: agora), isTrue);
      expect(q.restante('groq', agora: agora), duracaoQuarentenaCota);
      expect(q.motivo('groq', agora: agora), 'limite de requisições ou cota');
      expect(q.falhasSeguidas('groq'), 1);

      expect(q.anotarFalha('cerebras', status: 503, agora: agora), isTrue);
      expect(q.restante('cerebras', agora: agora), duracaoQuarentenaServidor);

      expect(q.anotarFalha('openrouter', status: 401, agora: agora), isTrue);
      expect(q.restante('openrouter', agora: agora), duracaoQuarentenaChave);

      expect(q.anotarFalha('mistral', rede: true, agora: agora), isTrue);
      expect(q.restante('mistral', agora: agora), duracaoQuarentenaRede);

      agora = agora.add(const Duration(minutes: 1, seconds: 1));
      expect(q.emQuarentena('mistral', agora: agora), isFalse);
      expect(q.emQuarentena('groq', agora: agora), isTrue);
    });

    test('Zero-Key usa a pausa de 45 segundos do limite público', () {
      final agora = DateTime(2026, 12, 18, 12);
      final q = QuarentenaDeProvedores(agora: () => agora);
      expect(
        q.anotarFalha('zerokey', status: 429, semChave: true, agora: agora),
        isTrue,
      );
      expect(q.restante('zerokey', agora: agora), duracaoQuarentenaZeroKey);
    });

    test('400 e 404 não colocam em pausa; 404 não impede tentar de novo', () {
      final agora = DateTime(2026, 12, 18, 12);
      final q = QuarentenaDeProvedores(agora: () => agora);
      expect(q.anotarFalha('groq', status: 404, agora: agora), isFalse);
      expect(q.anotarFalha('groq', status: 400, agora: agora), isFalse);
      expect(q.emQuarentena('groq', agora: agora), isFalse);
    });

    test('sucesso e troca de chave limpam a pausa', () {
      final agora = DateTime(2026, 12, 18, 12);
      final q = QuarentenaDeProvedores(agora: () => agora);
      q.anotarFalha('groq', status: 429, agora: agora);
      q.anotarSucesso('groq');
      expect(q.emQuarentena('groq', agora: agora), isFalse);
      expect(q.falhasSeguidas('groq'), 0);

      q.anotarFalha('groq', status: 401, agora: agora);
      q.limparPausa('groq');
      expect(q.emQuarentena('groq', agora: agora), isFalse);
    });

    test('ordena saudáveis primeiro e põe o pausado por último', () {
      final agora = DateTime(2026, 12, 18, 12);
      final q = QuarentenaDeProvedores(agora: () => agora);
      q.anotarFalha('groq', status: 429, agora: agora);

      final ordem = q.ordenar(
        ['groq', 'openrouter', 'mistral'],
        agora: agora,
        preferido: 'groq',
      );
      expect(ordem, ['openrouter', 'mistral', 'groq']);

      // Todos em pausa: o que sai mais cedo é tentado primeiro.
      q.anotarFalha('openrouter', status: 503, agora: agora);
      q.anotarFalha('mistral', rede: true, agora: agora);
      final todos = q.ordenar(
        ['groq', 'openrouter', 'mistral'],
        agora: agora,
      );
      expect(todos.first, 'mistral');
      expect(todos.length, 3);
    });
  });

  group('ProviderService com quarentena', () {
    test('429 no principal passa para o próximo na mesma pergunta', () async {
      var agora = DateTime(2026, 12, 18, 12);
      final segredos = _Segredos({
        'groq': 'gsk_teste_123456',
        'openrouter': 'or_teste_123456',
      });
      final cliente = _ClientePorProvedor({
        'groq': [429],
        'openrouter': [200],
      });
      final servico = ProviderService(
        secrets: segredos,
        client: cliente,
        agora: () => agora,
      );

      final resposta = await servico.completeComFallback([
        {'role': 'user', 'content': 'oi'},
      ]);
      expect(resposta.providerId, 'openrouter');
      expect(resposta.providerName, 'OpenRouter · DeepSeek');
      expect(resposta.text, 'resposta de openrouter');
      expect(cliente.chamados, ['groq', 'openrouter']);
      expect(servico.quarentena.emQuarentena('groq'), isTrue);

      // Na próxima pergunta o Groq em pausa nem é chamado primeiro.
      expect((await servico.firstConfiguredProvider())?.id, 'openrouter');
      expect((await servico.firstConfiguredProvider(preferido: 'groq'))?.id,
          'openrouter');

      // Passada a pausa, o Groq volta a ser a primeira escolha.
      agora = agora.add(const Duration(minutes: 10, seconds: 1));
      expect((await servico.firstConfiguredProvider())?.id, 'groq');
      servico.close();
    });

    test('sucesso depois de falha limpa a pausa do provedor', () async {
      final agora = DateTime(2026, 12, 18, 12);
      final segredos = _Segredos({'groq': 'gsk_teste_123456'});
      final cliente = _ClientePorProvedor({
        'groq': [503],
      });
      final servico = ProviderService(
        secrets: segredos,
        client: cliente,
        agora: () => agora,
      );

      await expectLater(
        servico.complete('groq', [
          {'role': 'user', 'content': 'oi'},
        ]),
        throwsA(isA<ProviderException>()),
      );
      expect(servico.quarentena.emQuarentena('groq'), isTrue);
      expect(servico.quarentena.motivo('groq'), 'serviço instável');

      // Trocar a chave limpa a pausa e permite testar de novo na hora.
      await servico.saveKey('groq', 'gsk_nova_chave_123456');
      expect(servico.quarentena.emQuarentena('groq'), isFalse);
      servico.quarentena.anotarFalha('groq', status: 429, agora: agora);
      cliente.respostas['groq'] = [200];
      final texto = await servico.complete('groq', [
        {'role': 'user', 'content': 'oi'},
      ]);
      expect(texto, 'resposta de groq');
      expect(servico.quarentena.emQuarentena('groq'), isFalse);
      servico.close();
    });

    test('quando todos falham, a mensagem diz o motivo de cada um', () async {
      final segredos = _Segredos({
        'groq': 'gsk_teste_123456',
        'openrouter': 'or_teste_123456',
      });
      final cliente = _ClientePorProvedor({
        'groq': [429],
        'openrouter': [503],
      });
      final servico = ProviderService(secrets: segredos, client: cliente);

      await expectLater(
        servico.completeComFallback([
          {'role': 'user', 'content': 'oi'},
        ]),
        throwsA(isA<ProviderException>().having(
          (e) => e.message,
          'message',
          allOf(contains('Nenhum provedor respondeu'),
              contains('Groq'), contains('OpenRouter')),
        )),
      );
      expect(cliente.chamados, ['groq', 'openrouter']);
      expect(servico.quarentena.emQuarentena('groq'), isTrue);
      expect(servico.quarentena.emQuarentena('openrouter'), isTrue);
      servico.close();
    });

    test('testConnection 429 coloca o provedor em pausa e sucesso limpa',
        () async {
      final segredos = _Segredos({'mistral': 'sk_teste_123456'});
      final clienteMistral = _ClienteMistral();
      final servico = ProviderService(
        secrets: segredos,
        client: clienteMistral,
      );
      final falha = await servico.testConnection('mistral');
      expect(falha.ok, isFalse);
      expect(falha.message, contains('sem cota'));
      expect(servico.quarentena.emQuarentena('mistral'), isTrue);

      clienteMistral.status = 200;
      final ok = await servico.testConnection('mistral');
      expect(ok.ok, isTrue);
      expect(servico.quarentena.emQuarentena('mistral'), isFalse);
      servico.close();
    });
  });
}

class _ClienteMistral extends http.BaseClient {
  int status = 429;
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final corpo = status == 200
        ? '{"choices":[{"message":{"content":"OK"}}]}'
        : '{"error":"rate"}';
    return http.StreamedResponse(
      Stream<List<int>>.value(Uint8List.fromList(utf8.encode(corpo))),
      status,
      request: request,
    );
  }
}

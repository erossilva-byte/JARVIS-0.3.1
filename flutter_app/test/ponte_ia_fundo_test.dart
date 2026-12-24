import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/services/ponte_ia_fundo.dart';
import 'package:jarvis_nova/services/provider_service.dart';
import 'package:jarvis_nova/services/transcricao_nuvem_service.dart';

class _SemChave implements SecretStore {
  @override
  Future<String?> read(String key) async => null;

  @override
  Future<void> write(String key, String value) async {}

  @override
  Future<void> delete(String key) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('sem chave cadastrada, a ponte avisa sem_provedor ao serviço', () async {
    final servico = ProviderService(secrets: _SemChave());
    await expectLater(
      PonteIaFundo.responderPergunta('como está tudo, Jarvis?',
          servico: servico),
      throwsA(isA<PlatformException>()
          .having((erro) => erro.code, 'código', 'sem_provedor')),
    );
  });

  test('nuvem sem chave da Groq devolve erro explícito sem fallback',
      () async {
    final transcricao = TranscricaoNuvemService(
      secrets: _SemChave(),
      avisoAceito: () async => true,
    );
    final resposta = await PonteIaFundo.transcreverNuvem(
      <String, Object?>{
        'pcm': <int>[0, 0, 1, 0, 2, 0, 3, 0],
        'taxa': 16000,
      },
      servico: transcricao,
    );
    expect(resposta['ok'], isFalse);
    expect(resposta['erro'], contains('Chave da Groq não configurada'));
  });
}

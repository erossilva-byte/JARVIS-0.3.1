import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/acessibilidade.dart';
import 'package:jarvis_nova/core/confirmacao.dart';
import 'package:jarvis_nova/core/tela_assistida.dart';
import 'package:jarvis_nova/services/acessibilidade_service.dart';
import 'package:jarvis_nova/services/acessibilidade_store.dart';
import 'package:jarvis_nova/services/aparelho_service.dart';

class ConsentimentoFalso implements ConsentimentoAcessibilidade {
  const ConsentimentoFalso([this.valor = true]);

  final bool valor;

  @override
  Future<bool> ativo() async => valor;

  @override
  Future<void> definir(bool ativo) async {}
}

TelaVista _tela(String pacote, List<String> textos) =>
    TelaVista.deElementos(
      pacote: pacote,
      elementos: [for (final texto in textos) ElementoDeTela(texto: texto)],
    );

AcessibilidadeService _acessibilidadeFalsa({
  required String pacote,
  required List<String> textos,
  void Function()? leu,
}) =>
    AcessibilidadeService(
      ativo: true,
      consentimento: const ConsentimentoFalso(),
      chamada: (metodo, _) async {
        leu?.call();
        if (metodo != 'ler') {
          return {'ok': false, 'erro': 'método inesperado: $metodo'};
        }
        return {
          'ok': true,
          'pacote': pacote,
          'nos': [
            for (final texto in textos) {'texto': texto, 'clicavel': false},
          ],
          'quantidade': textos.length,
          'limitado': false,
        };
      },
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('o contrato da confirmação está são', () {
    expect(problemasDaConfirmacao(), isEmpty);
  });

  test('sem leitura não existe confirmação', () {
    final semLeitura = confirmarChamada(null);
    expect(semLeitura.confirmado, isFalse);
    expect(semLeitura.motivo, 'sem_leitura');
    expect(
      fraseDaChamada(
          destino: 'Ana', numero: '11999998888', confirmacao: semLeitura),
      isNot(contains('Chamando')),
    );
  });

  test('a tela do telefone com sinal de chamada confirma', () {
    final confirmacao = confirmarChamada(
        _tela('com.android.dialer', ['Ana', 'Chamando…', 'Encerrar chamada']));
    expect(confirmacao.confirmado, isTrue);
    expect(confirmacao.motivo, 'confirmado');
    expect(
      fraseDaChamada(
          destino: 'Ana', numero: '11999998888', confirmacao: confirmacao),
      'Chamando Ana (11999998888) — confirmei no app de telefone.',
    );
  });

  test('outro app aberto não vira confirmação de chamada', () {
    final confirmacao =
        confirmarChamada(_tela('com.whatsapp', ['Conversas', 'Enviar']));
    expect(confirmacao.confirmado, isFalse);
    expect(confirmacao.motivo, 'fora_do_discador');
  });

  test('discador sem sinal de chamada não confirma', () {
    final confirmacao =
        confirmarChamada(_tela('com.google.android.dialer', ['Digite um número']));
    expect(confirmacao.confirmado, isFalse);
    expect(confirmacao.motivo, 'sem_sinal');
  });

  test('o pacote do telefone é reconhecido com sufixo', () {
    expect(ehDiscador('com.android.dialer'), isTrue);
    expect(ehDiscador('com.android.dialer.class'), isTrue);
    expect(ehDiscador('com.whatsapp'), isFalse);
    expect(ehDiscador(''), isFalse);
  });

  group('a ponte da ligação', () {
    const canal = MethodChannel('com.jarvis.nova/aparelho_teste');
    final mensageiro =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    void responder(Map<String, Object?> resposta, {void Function()? chamou}) {
      mensageiro.setMockMethodCallHandler(canal, (chamada) async {
        chamou?.call();
        if (chamada.method != 'ligar') return null;
        return resposta;
      });
    }

    tearDown(() => mensageiro.setMockMethodCallHandler(canal, null));

    test('discou e a tela confirmou: a frase diz "chamando"', () async {
      responder({
        'ok': true,
        'discando': true,
        'numero': '11999998888',
        'mensagem': 'Discando para Ana (11999998888).',
      });
      var leituras = 0;
      final servico = AparelhoService(
        canal: canal,
        acessibilidade: _acessibilidadeFalsa(
          pacote: 'com.android.dialer',
          textos: const ['Ana', 'Chamando…'],
          leu: () => leituras++,
        ),
      );

      final resultado = await servico.ligar('Ana');

      expect(resultado.ok, isTrue);
      expect(resultado.mensagem.contains('Chamando'), isTrue);
      expect(resultado.detalhes['confirmado'], isTrue);
      expect(leituras, 1);
    });

    test('a tela não mostrou a chamada: a frase não inventa', () async {
      responder({
        'ok': true,
        'discando': true,
        'numero': '11999998888',
        'mensagem': 'Discando para Ana (11999998888).',
      });
      final servico = AparelhoService(
        canal: canal,
        acessibilidade: _acessibilidadeFalsa(
          pacote: 'com.whatsapp',
          textos: const ['Conversas'],
        ),
      );

      final resultado = await servico.ligar('Ana');

      expect(resultado.ok, isTrue);
      expect(resultado.mensagem, isNot(contains('Chamando')));
      expect(resultado.mensagem.contains('Confira no aparelho'), isTrue);
      expect(resultado.detalhes['confirmado'], isFalse);
    });

    test('disquei sem a automação ligada: a resposta do Android fica', () async {
      responder({
        'ok': true,
        'discando': true,
        'numero': '11999998888',
        'mensagem': 'Discando para Ana (11999998888).',
      });
      final servico = AparelhoService(canal: canal);

      final resultado = await servico.ligar('Ana');

      expect(resultado.mensagem, 'Discando para Ana (11999998888).');
      expect(resultado.detalhes.containsKey('confirmado'), isFalse);
    });

    test('discador aberto (sem permissão) não pede confirmação', () async {
      responder({
        'ok': true,
        'mensagem': 'Abri o discador com o número de Ana (11999998888).',
      });
      var leituras = 0;
      final servico = AparelhoService(
        canal: canal,
        acessibilidade: _acessibilidadeFalsa(
          pacote: 'com.android.dialer',
          textos: const ['Chamando'],
          leu: () => leituras++,
        ),
      );

      final resultado = await servico.ligar('Ana');

      expect(resultado.mensagem, contains('Abri o discador'));
      expect(leituras, 0);
    });

    test('erro do Android não passa por confirmação', () async {
      responder({'ok': false, 'mensagem': 'Não achei o número de Ana.'});
      var leituras = 0;
      final servico = AparelhoService(
        canal: canal,
        acessibilidade: _acessibilidadeFalsa(
          pacote: 'com.android.dialer',
          textos: const ['Chamando'],
          leu: () => leituras++,
        ),
      );

      final resultado = await servico.ligar('Ana');

      expect(resultado.ok, isFalse);
      expect(resultado.mensagem, 'Não achei o número de Ana.');
      expect(leituras, 0);
    });
  });
}

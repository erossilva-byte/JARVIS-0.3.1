import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/aparelho.dart';
import 'package:jarvis_nova/core/confirmacao_de_apps.dart';
import 'package:jarvis_nova/core/rota_voz.dart';
import 'package:jarvis_nova/core/tela_assistida.dart';
import 'package:jarvis_nova/core/acessibilidade.dart';
import 'package:jarvis_nova/services/acessibilidade_service.dart';
import 'package:jarvis_nova/services/acessibilidade_store.dart';
import 'package:jarvis_nova/services/aparelho_service.dart';

class ConsentimentoFalso implements ConsentimentoAcessibilidade {
  const ConsentimentoFalso();
  @override
  Future<bool> ativo() async => true;
  @override
  Future<void> definir(bool ativo) async {}
}

TelaVista _tela(String pacote, List<String> textos) => TelaVista.deElementos(
      pacote: pacote,
      elementos: [for (final texto in textos) ElementoDeTela(texto: texto)],
    );

AcessibilidadeService _acessibilidadeFalsa(String pacote, List<String> textos) =>
    AcessibilidadeService(
      ativo: true,
      consentimento: const ConsentimentoFalso(),
      chamada: (metodo, _) async {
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

  test('o contrato da confirmação de apps está são', () {
    expect(problemasDaConfirmacaoDeApps(), isEmpty);
  });

  test('a faixa confere por título, por artista e por palavras', () {
    expect(faixasConferem(pedido: 'Tempo Perdido', titulo: 'Tempo Perdido'),
        isTrue);
    expect(
      faixasConferem(
          pedido: 'Legião Urbana',
          titulo: 'Tempo Perdido',
          artista: 'Legião Urbana'),
      isTrue,
    );
    expect(
      faixasConferem(
          pedido: 'Tempo Perdido', titulo: 'Tempo Perdido (Ao Vivo)'),
      isTrue,
    );
    expect(
      faixasConferem(pedido: 'Tempo Perdido', titulo: 'Será', artista: 'Legião'),
      isFalse,
    );
    expect(faixasConferem(pedido: '', titulo: 'Será'), isFalse);
    expect(faixasConferem(pedido: 'Será', titulo: ''), isFalse);
  });

  test('sem sessão, com pausa e com outra faixa não confirmam', () {
    final semSessao =
        confirmarFaixa(pedido: 'X', titulo: '', artista: '', tocando: false);
    expect(semSessao.confirmada, isFalse);
    expect(semSessao.motivo, 'sem_sessao');

    final emPausa = confirmarFaixa(
        pedido: 'Tempo Perdido', titulo: 'Tempo Perdido', artista: '', tocando: false);
    expect(emPausa.confirmada, isFalse);
    expect(emPausa.motivo, 'em_pausa');

    final outra = confirmarFaixa(
        pedido: 'Tempo Perdido', titulo: 'Será', artista: 'Legião Urbana', tocando: true);
    expect(outra.confirmada, isFalse);
    expect(outra.motivo, 'outra_faixa');

    final certa = confirmarFaixa(
        pedido: 'tempo perdido', titulo: 'Tempo Perdido', artista: 'Legião Urbana', tocando: true);
    expect(certa.confirmada, isTrue);
    expect(
      fraseDaFaixa(pedido: 'tempo perdido', confirmacao: certa, base: ''),
      'Tocando "Tempo Perdido", Legião Urbana no Spotify.',
    );
  });

  test('a frase da outra faixa não diz que tocou o pedido', () {
    final outra = confirmarFaixa(
        pedido: 'Tempo Perdido', titulo: 'Será', artista: 'Legião', tocando: true);
    final frase =
        fraseDaFaixa(pedido: 'Tempo Perdido', confirmacao: outra, base: '');
    expect(frase.contains('Tocando'), isFalse);
    expect(frase, contains('Mandei tocar "Tempo Perdido"'));
  });

  test('a rota confere pelo destino, por sinal de navegação e pelo app', () {
    final comDestino = confirmarRota(
      destino: 'Rua das Flores',
      tela: _tela('com.google.android.apps.maps',
          const ['Rua das Flores, 100', '12 min · 4,2 km']),
    );
    expect(comDestino.confirmada, isTrue);
    expect(comDestino.motivo, 'destino_na_tela');

    final semDestino = confirmarRota(
      destino: 'Shopping',
      tela: _tela('com.waze', const ['Navegando', '8 km']),
    );
    expect(semDestino.confirmada, isTrue);
    expect(semDestino.motivo, 'rota_na_tela');

    final outroApp = confirmarRota(
        destino: 'Shopping', tela: _tela('com.whatsapp', const ['Conversas']));
    expect(outroApp.confirmada, isFalse);
    expect(outroApp.motivo, 'fora_do_mapa');

    final semLeitura = confirmarRota(destino: 'Shopping', tela: null);
    expect(semLeitura.confirmada, isFalse);
    expect(semLeitura.motivo, 'sem_leitura');
  });

  test('as frases da rota não afirmam além do que foi visto', () {
    const rota = RotaPedida(app: AppDeRota.maps, destino: 'Shopping');
    expect(
      fraseDaRota(
          rota: rota,
          confirmacao: const ConfirmacaoDeRota(
              confirmada: true, motivo: 'rota_na_tela')),
      'Rota para Shopping aberta no Google Maps.',
    );
    expect(
      fraseDaRota(
          rota: rota,
          confirmacao: const ConfirmacaoDeRota(
              confirmada: false, motivo: 'sem_sinal')),
      contains('Confira no app'),
    );
  });

  group('a ponte do app', () {
    const canal = MethodChannel('com.jarvis.nova/app_teste');
    final mensageiro =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    tearDown(() => mensageiro.setMockMethodCallHandler(canal, null));

    void responder(String metodo, Map<String, Object?> resposta) {
      mensageiro.setMockMethodCallHandler(canal, (chamada) async {
        if (chamada.method != metodo) return null;
        return resposta;
      });
    }

    test('faixa confirmada pela sessão vira "tocando"', () async {
      responder('spotify', {
        'ok': true,
        'mensagem': 'Tocando "Tempo Perdido", no Spotify.',
        'titulo': 'Tempo Perdido',
        'artista': 'Legião Urbana',
        'estado': {'tocando': true},
      });
      final servico = AparelhoService(canal: canal);

      final resultado = await servico.spotify(
          const PedidoSpotify(AcaoSpotify.tocar, faixa: 'Tempo Perdido'));

      expect(resultado.mensagem,
          'Tocando "Tempo Perdido", Legião Urbana no Spotify.');
      expect(resultado.detalhes['confirmado'], isTrue);
    });

    test('outra faixa mantém a resposta honesta do Android', () async {
      const honesta = 'Mandei o Spotify tocar, mas nenhuma sessão apareceu.';
      responder('spotify', {
        'ok': false,
        'mensagem': honesta,
        'titulo': 'Será',
        'estado': {'tocando': true},
      });
      final servico = AparelhoService(canal: canal);

      final resultado = await servico.spotify(
          const PedidoSpotify(AcaoSpotify.tocar, faixa: 'Tempo Perdido'));

      expect(resultado.mensagem, honesta);
      expect(resultado.detalhes.containsKey('confirmado'), isFalse);
    });

    test('rota confirmada na tela do mapa', () async {
      responder('abrirComAcao', {
        'ok': true,
        'mensagem': 'Abri o mapa até Rua das Flores.',
      });
      final servico = AparelhoService(
        canal: canal,
        acessibilidade: _acessibilidadeFalsa(
            'com.google.android.apps.maps', const ['Rua das Flores, 100']),
      );

      final resultado = await servico.navegar(
          const RotaPedida(app: AppDeRota.maps, destino: 'Rua das Flores'));

      expect(resultado.mensagem, contains('Rota para Rua das Flores aberta'));
      expect(resultado.detalhes['confirmado'], isTrue);
    });

    test('rota sem leitura fica com a resposta do Android', () async {
      const android = 'Abri o mapa até Rua das Flores.';
      responder('abrirComAcao', {'ok': true, 'mensagem': android});
      final servico = AparelhoService(canal: canal);

      final resultado = await servico.navegar(
          const RotaPedida(app: AppDeRota.maps, destino: 'Rua das Flores'));

      expect(resultado.mensagem, android);
      expect(resultado.detalhes.containsKey('confirmado'), isFalse);
    });
  });
}

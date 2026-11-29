import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/controle_pc.dart';

const _token = '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';

Map<String, Object?> _corpo(Map<String, Object?> extra) => extra;

void main() {
  group('lista fechada', () {
    test('as ações são exatamente as combinadas com o PC', () {
      expect(acoesDoPc.map((a) => a.chave).toList(), [
        'midia',
        'volume',
        'abrir_programa',
        'bloquear_tela',
        'dormir',
        'desligar',
      ]);
    });

    test('ação desconhecida não vira padrão', () {
      expect(acaoDoPc('formatar_disco'), isNull);
      expect(acaoDoPc(''), isNull);
      expect(acaoDoPc(' midia '), isNotNull);
    });

    test('só dormir e desligar pedem confirmação no PC', () {
      final perigosas =
          acoesDoPc.where((a) => a.perigosa).map((a) => a.chave).toList();
      expect(perigosas, ['dormir', 'desligar']);
    });

    test('mídia aceita os quatro controles e nada além', () {
      final midia = acaoDoPc('midia')!;
      expect(midia.valores, ['tocar', 'pausar', 'proxima', 'anterior']);
      expect(midia.levaArgumento, isTrue);
    });
  });

  group('credencial de controle', () {
    test('lê porta e token válidos', () {
      final credencial = credencialDeControleDe(
          {'porta': 47601, 'token': _token, 'certificado': _token})!;
      expect(credencial.porta, 47601);
      expect(credencial.cabecalho, 'Bearer $_token');
      expect(credencial.canalSeguro, isTrue);
      expect(credencial.codigoCurto, '012-345');
    });

    test('campo torto devolve null em vez de meio pareado', () {
      expect(credencialDeControleDe(null), isNull);
      expect(credencialDeControleDe({'porta': 47601}), isNull);
      expect(credencialDeControleDe({'porta': 80, 'token': _token}), isNull);
      expect(credencialDeControleDe({'porta': 47601, 'token': 'curto'}), isNull);
      expect(
          credencialDeControleDe(
              {'porta': 47601, 'token': _token.replaceAll('a', 'z'), 'certificado': _token}),
          isNull);
      // Sem impressão do certificado não há canal seguro: pareamento antigo
      // continua só de leitura.
      expect(credencialDeControleDe({'porta': 47601, 'token': _token}), isNull);
      expect(
          credencialDeControleDe(
              {'porta': 47601, 'token': _token, 'certificado': 'curto'}),
          isNull);
    });
  });

  group('envelope do pedido', () {
    final agora = DateTime.utc(2026, 11, 29, 12, 0, 0);
    const id = 'abcdef0123456789abcdef0123456789';

    test('monta o envelope com protocolo, id, hora e ação', () {
      final pedido = pedidoDeControle(
          acao: 'volume', argumento: 'aumentar', agora: agora, id: id);
      expect(pedido['protocolo'], protocoloDoControle);
      expect(pedido['id'], id);
      expect(pedido['emitidoEm'], agora.toIso8601String());
      expect(pedido['acao'], 'volume');
      expect(pedido['argumentos'], {'argumento': 'aumentar'});
    });

    test('ação sem argumento vai com argumentos vazios', () {
      final pedido =
          pedidoDeControle(acao: 'bloquear_tela', agora: agora, id: id);
      expect(pedido['argumentos'], isEmpty);
    });

    test('recusa antes da rede: ação, argumento e id inválidos', () {
      expect(
          () => pedidoDeControle(acao: 'formatar', agora: agora, id: id),
          throwsArgumentError);
      expect(
          () => pedidoDeControle(
              acao: 'volume', argumento: 'no_talo', agora: agora, id: id),
          throwsArgumentError);
      expect(
          () => pedidoDeControle(
              acao: 'bloquear_tela', argumento: 'tela', agora: agora, id: id),
          throwsArgumentError);
      expect(
          () => pedidoDeControle(acao: 'volume', agora: agora, id: '123'),
          throwsArgumentError);
    });
  });

  group('resposta do PC', () {
    test('200 com ok true é executado com resultado', () {
      final r = lerRespostaDeControle(
          200, _corpo({'ok': true, 'id': 'x', 'resultado': 'volume: aumentar no PC'}));
      expect(r.estado, EstadoDoControle.executado);
      expect(r.mensagem, 'volume: aumentar no PC');
    });

    test('202 é pedido aguardando confirmação no PC', () {
      final r = lerRespostaDeControle(202, _corpo({'pendente': true, 'id': 'x'}));
      expect(r.estado, EstadoDoControle.aguardando);
      expect(r.mensagem.toLowerCase(), contains('confirma'));
      expect(r.resolvida, isFalse);
    });

    test('200 sem ok não vira sucesso inventado', () {
      final r = lerRespostaDeControle(200, _corpo({'resultado': 'algo'}));
      expect(r.estado, EstadoDoControle.falhou);
      expect(r.ok, isFalse);
    });

    test('estado recusado e expirado explicam o motivo', () {
      final recusado = lerRespostaDeControle(200, _corpo({
        'estado': 'recusado',
        'erro': 'A pessoa recusou na tela do computador.',
      }));
      expect(recusado.estado, EstadoDoControle.recusado);
      expect(recusado.mensagem, contains('recusou'));

      final expirado =
          lerRespostaDeControle(200, _corpo({'estado': 'expirado'}));
      expect(expirado.estado, EstadoDoControle.expirado);
      expect(expirado.mensagem, contains('30 s'));
    });

    test('401, 403 e 429 têm mensagem própria', () {
      expect(lerRespostaDeControle(401, null).estado, EstadoDoControle.recusado);
      expect(lerRespostaDeControle(401, null).mensagem, contains('pareie'));
      expect(lerRespostaDeControle(403, null).mensagem, contains('rede local'));
      expect(lerRespostaDeControle(429, null).mensagem, contains('demais'));
    });

    test('500 sem corpo explica em vez de dizer ok', () {
      final r = lerRespostaDeControle(500, null);
      expect(r.estado, EstadoDoControle.falhou);
      expect(r.mensagem, contains('HTTP 500'));
    });
  });
}

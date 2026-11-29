import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/anuncio.dart';

const _impressao =
    '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';

AnuncioDePareamento _anuncio() => const AnuncioDePareamento(
      nome: 'Celular da sala',
      porta: 47600,
      impressao: _impressao,
      versao: '2.2.0',
    );

void main() {
  test('o anúncio vai e volta com os campos combinados', () {
    final enviado = _anuncio();
    final texto = enviado.paraTexto();
    final lido = AnuncioDePareamento.deTexto(texto);

    expect(lido, isNotNull);
    expect(lido!.nome, 'Celular da sala');
    expect(lido.porta, 47600);
    expect(lido.impressao, _impressao);
    expect(lido.versao, '2.2.0');
    expect(lido.protocolo, 1);
    expect(lido.codigoCurto, '012-345');
    expect(texto, contains('"tls":true'));
    // O anúncio não carrega código de pareamento nem token.
    expect(texto, isNot(contains('codigo')));
    expect(texto, isNot(contains('token')));
  });

  test('anúncio torto é ignorado, não derruba a descoberta', () {
    final base = _anuncio().paraMapa();
    for (final torto in <Object?>[
      'não é json',
      '[]',
      {...base, 'servico': 'outro'},
      {...base, 'tipo': 'controle'},
      {...base, 'nome': ''},
      {...base, 'nome': 'x' * 81},
      {...base, 'porta': 80},
      {...base, 'porta': 70000},
      {...base, 'porta': '47600'},
      {...base, 'impressao': 'curta'},
      {'servico': 'jarvis', 'tipo': 'pareamento'},
      'x' * (tamanhoMaximoAnuncio + 1),
    ]) {
      final texto = torto is String ? torto : _json(torto);
      expect(AnuncioDePareamento.deTexto(texto), isNull,
          reason: 'aceitou anúncio torto: $texto');
    }
  });

  test('anúncio recebido vence depois do prazo', () {
    final recebido = AnuncioRecebido(
      anuncio: _anuncio(),
      endereco: '192.168.0.20',
      recebidoEm: DateTime.utc(2026, 11, 29, 12),
    );
    expect(
        recebido.venceu(DateTime.utc(2026, 11, 29, 12, 0,
            validadeAnuncioSegundos - 1)),
        isFalse);
    expect(
        recebido.venceu(DateTime.utc(2026, 11, 29, 12, 0,
            validadeAnuncioSegundos + 1)),
        isTrue);
    expect(recebido.paraMapa()['endereco'], '192.168.0.20');
    expect(recebido.paraMapa()['codigoCurto'], '012-345');
  });
}

String _json(Object? dados) {
  if (dados is Map) {
    final partes = dados.entries
        .map((e) => '"${e.key}":${e.value is num ? e.value : '"${e.value}"'}');
    return '{${partes.join(',')}}';
  }
  return '$dados';
}

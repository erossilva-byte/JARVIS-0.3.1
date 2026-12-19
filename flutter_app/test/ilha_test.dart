import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/ilha.dart';

void main() {
  test('o contrato da ilha está fechado', () {
    expect(problemasDaIlha(), isEmpty);
  });

  test('a configuração corta valores fora da faixa', () {
    final fora = const ConfigIlha(
      largura: 9999,
      altura: 1,
      alturaExpandida: 10,
      raio: -5,
      opacidade: 9,
      bordaEspessura: 99,
      brilhoBorda: 9,
      autoRecolher: 0,
    ).normalizada();
    expect(fora.largura, ConfigIlha.larguraMax);
    expect(fora.altura, ConfigIlha.alturaMin);
    expect(fora.alturaExpandida, ConfigIlha.alturaExpandidaMin);
    expect(fora.raio, ConfigIlha.raioMin);
    expect(fora.opacidade, ConfigIlha.opacidadeMax);
    expect(fora.bordaEspessura, ConfigIlha.bordaEspessuraMax);
    expect(fora.brilhoBorda, ConfigIlha.brilhoBordaMax);
    expect(fora.autoRecolher, ConfigIlha.autoRecolherMin);
    expect(fora.alturaExpandida, greaterThan(fora.altura));
  });

  test('a ida e volta pelo canal preserva a personalização', () {
    const original = ConfigIlha(
      posicao: PosicaoIlha.topoDireita,
      largura: 300,
      altura: 48,
      alturaExpandida: 190,
      raio: 12,
      opacidade: 0.7,
      bordaEspessura: 2.5,
      brilhoBorda: 0.4,
      mostrarHora: false,
      mostrarMidia: false,
      mostrarNotificacoes: false,
      mostrarVoz: false,
      animacoes: false,
      pulsarComMusica: false,
      expandirAoTocar: false,
      autoRecolher: 9,
      seguirPersona: false,
    );
    final redonda = ConfigIlha.deMapa(original.paraMapa());
    expect(redonda.posicao, PosicaoIlha.topoDireita);
    expect(redonda.largura, 300);
    expect(redonda.altura, 48);
    expect(redonda.alturaExpandida, 190);
    expect(redonda.raio, 12);
    expect(redonda.opacidade, 0.7);
    expect(redonda.bordaEspessura, 2.5);
    expect(redonda.brilhoBorda, 0.4);
    expect(redonda.mostrarHora, isFalse);
    expect(redonda.mostrarMidia, isFalse);
    expect(redonda.mostrarNotificacoes, isFalse);
    expect(redonda.mostrarVoz, isFalse);
    expect(redonda.animacoes, isFalse);
    expect(redonda.pulsarComMusica, isFalse);
    expect(redonda.expandirAoTocar, isFalse);
    expect(redonda.autoRecolher, 9);
    expect(redonda.seguirPersona, isFalse);
  });

  test('mapa vazio ou inválido cai no padrão', () {
    final padrao = ConfigIlha.deMapa(null);
    expect(padrao.posicao, PosicaoIlha.topoCentro);
    expect(padrao.largura, ConfigIlha.larguraPadrao);
    expect(padrao.bordaEspessura, ConfigIlha.bordaEspessuraPadrao);
    expect(padrao.seguirPersona, isTrue);
    final torto = ConfigIlha.deMapa({'posicao': 'naoLugar', 'largura': 'x'});
    expect(torto.posicao, PosicaoIlha.topoCentro);
    expect(torto.largura, ConfigIlha.larguraPadrao);
  });

  test('as páginas seguem o que está ligado e nunca ficam vazias', () {
    const padrao = ConfigIlha();
    expect(paginasDaIlha(padrao), ['midia', 'notificacao', 'relogio']);
    final soMusica = paginasDaIlha(const ConfigIlha(
        mostrarHora: false, mostrarNotificacoes: false));
    expect(soMusica, ['midia']);
    final nada = paginasDaIlha(const ConfigIlha(
        mostrarHora: false, mostrarMidia: false, mostrarNotificacoes: false));
    expect(nada, ['relogio']);
  });

  test('o estado chega do Android sem inventar dados', () {
    final estado = EstadoDaIlha.deMapa({
      'ativo': true,
      'permissao': true,
      'hora': '14:32',
      'faixa': 'Back in Black',
      'artista': 'AC/DC',
      'tocando': true,
      'voz': 'ouvindo',
      'notificacaoApp': 'WhatsApp',
      'notificacaoTitulo': 'Ana',
      'notificacaoTexto': 'Chego em 10 min',
      'glitch': 9,
      'reparando': true,
    });
    expect(estado.ativo, isTrue);
    expect(estado.faixa, 'Back in Black');
    expect(estado.artista, 'AC/DC');
    expect(estado.tocando, isTrue);
    expect(estado.voz, 'ouvindo');
    expect(estado.notificacaoTitulo, 'Ana');
    expect(estado.glitch, 3);
    expect(estado.reparando, isTrue);
    final vazio = EstadoDaIlha.deMapa(null);
    expect(vazio.motivo, 'sem_resposta');
    expect(vazio.ativo, isFalse);
  });
}

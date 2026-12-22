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
      posicao: PosicaoIlha.lateralDireita,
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
      movel: false,
      mostrarAcoes: false,
      acaoLanterna: false,
      acaoMusica: false,
      acaoMicrofone: false,
      acaoJarvis: false,
    );
    final redonda = ConfigIlha.deMapa(original.paraMapa());
    expect(redonda.posicao, PosicaoIlha.lateralDireita);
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
    expect(redonda.movel, isFalse);
    expect(redonda.mostrarAcoes, isFalse);
    expect(redonda.acaoLanterna, isFalse);
    expect(redonda.acaoMusica, isFalse);
    expect(redonda.acaoMicrofone, isFalse);
    expect(redonda.acaoJarvis, isFalse);
  });

  test('as oito posições cabem no topo, na base e nas laterais', () {
    expect(PosicaoIlha.values.length, 8);
    for (final posicao in PosicaoIlha.values) {
      final volta = posicaoIlhaDe(posicao.name);
      expect(volta, posicao);
      expect(posicao.rotulo.trim(), isNotEmpty);
    }
    expect(posicaoIlhaDe('baseCentro'), PosicaoIlha.baseCentro);
    expect(posicaoIlhaDe('lateralEsquerda'), PosicaoIlha.lateralEsquerda);
    expect(posicaoIlhaDe('lateralDireita'), PosicaoIlha.lateralDireita);
  });

  test('as ações rápidas padrão são lanterna, música, microfone e JARVIS', () {
    const padrao = ConfigIlha();
    expect(acoesDaIlha(padrao), ['lanterna', 'musica', 'microfone', 'jarvis']);
    expect(rotuloAcaoIlha('lanterna'), 'Lanterna');
    expect(rotuloAcaoIlha('musica'), contains('Spotify'));
    expect(rotuloAcaoIlha('microfone'), contains('Microfone'));
    expect(rotuloAcaoIlha('jarvis'), contains('JARVIS'));
    expect(acoesDaIlha(const ConfigIlha(mostrarAcoes: false)), isEmpty);
    expect(
        acoesDaIlha(const ConfigIlha(
            acaoLanterna: false,
            acaoMusica: false,
            acaoMicrofone: false)),
        ['jarvis']);
    expect(acoesDaIlha(const ConfigIlha(acaoMicrofone: false)),
        ['lanterna', 'musica', 'jarvis']);
    expect(const ConfigIlha().movel, isTrue,
        reason: 'a ilha já sai podendo ser arrastada');
    expect(const ConfigIlha(movel: false).movel, isFalse);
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
    expect(paginasDaIlha(padrao),
        ['acoes', 'midia', 'notificacao', 'relogio']);
    final soMusica = paginasDaIlha(const ConfigIlha(
        mostrarHora: false, mostrarNotificacoes: false, mostrarAcoes: false));
    expect(soMusica, ['midia']);
    final nada = paginasDaIlha(const ConfigIlha(
        mostrarHora: false,
        mostrarMidia: false,
        mostrarNotificacoes: false,
        mostrarAcoes: false));
    expect(nada, ['relogio']);
    final semAcoes = paginasDaIlha(const ConfigIlha(mostrarAcoes: false));
    expect(semAcoes, ['midia', 'notificacao', 'relogio']);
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
      'lanterna': true,
      'mudo': true,
    });
    expect(estado.ativo, isTrue);
    expect(estado.faixa, 'Back in Black');
    expect(estado.artista, 'AC/DC');
    expect(estado.tocando, isTrue);
    expect(estado.voz, 'ouvindo');
    expect(estado.notificacaoTitulo, 'Ana');
    expect(estado.glitch, 3);
    expect(estado.reparando, isTrue);
    expect(estado.lanterna, isTrue);
    expect(estado.mudo, isTrue);
    final vazio = EstadoDaIlha.deMapa(null);
    expect(vazio.motivo, 'sem_resposta');
    expect(vazio.ativo, isFalse);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/aparelho.dart';
import 'package:jarvis_nova/core/intencao.dart';

/// Uma frase por linha, com o tipo que ela precisa cair.
const _casos = <String, Type>{
  // Ligação: todas as formas que o dono do app pediu.
  'liga para a Bia': IntencaoDeLigacao,
  'ligue para a Bia': IntencaoDeLigacao,
  'disque para a Bia': IntencaoDeLigacao,
  'disca para a Bia': IntencaoDeLigacao,
  'chama a Bia': IntencaoDeLigacao,
  'telefona para a Bia': IntencaoDeLigacao,
  'faz uma chamada para a Bia': IntencaoDeLigacao,
  'ligação para a Bia': IntencaoDeLigacao,
  // Mensagem.
  'manda mensagem para o Murilo no WhatsApp dizendo que chego às 9':
      IntencaoDeMensagem,
  'escreve para a Ana no zap falando que já estou saindo': IntencaoDeMensagem,
  // Música: pausar, retomar e tocar.
  'pause a música': IntencaoDeMusica,
  'interrompa a música': IntencaoDeMusica,
  'silencia a música': IntencaoDeMusica,
  'retome a música': IntencaoDeMusica,
  'continue a música': IntencaoDeMusica,
  'pesquisa e toca Legião Urbana': IntencaoDeMusica,
  'toca Legião Urbana no Spotify': IntencaoDeMusica,
  // Verbos de música que falavam e não chegavam ao Spotify.
  'escuta Legião Urbana': IntencaoDeMusica,
  'coloca Legião Urbana': IntencaoDeMusica,
  'avança a música': IntencaoDeMusica,
  'pula a música': IntencaoDeMusica,
  'toca de novo': IntencaoDeMusica,
  // Rota.
  'rota para o centro': IntencaoDeRota,
  'me leva até a Rua das Flores': IntencaoDeRota,
  'como chego no aeroporto': IntencaoDeRota,
  // Verbos de rota que faltavam.
  'me manda pro centro': IntencaoDeRota,
  'abre o mapa até a Rua das Flores': IntencaoDeRota,
  'como vou pro aeroporto': IntencaoDeRota,
  'qual o caminho para o centro': IntencaoDeRota,
  // Tela: antes da música, senão "tocar em Enviar" viraria faixa.
  'tocar em Enviar': IntencaoDeTela,
  'clica em Enviar': IntencaoDeTela,
  'ler a tela': IntencaoDeTela,
  // Notificações: ler, resumir e responder pela própria notificação.
  'leia minhas notificações': IntencaoDeNotificacoes,
  'o que chegou?': IntencaoDeNotificacoes,
  'quem me chamou': IntencaoDeNotificacoes,
  'resuma minhas mensagens': IntencaoDeNotificacoes,
  'responde para o João que estou chegando': IntencaoDeNotificacoes,
  'responde a última mensagem dizendo que sim': IntencaoDeNotificacoes,
  // Aparelho: nunca vira ligação nem música.
  'liga a lanterna': IntencaoDoAparelho,
  'aumenta o volume': IntencaoDoAparelho,
  'desliga o alarme': IntencaoDoAparelho,
  'ativa o núcleo': IntencaoDoAparelho,
};

void main() {
  test('a ordem documentada é a ordem usada', () {
    expect(InterpretadorUnico.ordem, const [
      TipoIntencao.aparelho,
      TipoIntencao.tela,
      TipoIntencao.notificacoes,
      TipoIntencao.midia,
      TipoIntencao.rota,
      TipoIntencao.musica,
      TipoIntencao.mensagem,
      TipoIntencao.ligacao,
    ]);
  });

  test('cada frase cai na área certa', () {
    _casos.forEach((frase, tipo) {
      final intencao = InterpretadorUnico.interpretar(frase);
      expect(tipo, intencao.runtimeType,
          reason: '“$frase” caiu em ${intencao.runtimeType}');
    });
  });

  test('o destino da ligação sai sem conector nem artigo', () {
    for (final frase in const [
      'liga para a Bia',
      'ligue para a Bia',
      'disque para a Bia',
      'chama a Bia',
      'telefone para a Bia',
      'faz uma chamada para a Bia',
      'ligação para a Bia',
    ]) {
      final intencao = InterpretadorUnico.interpretar(frase);
      expect(intencao, isA<IntencaoDeLigacao>(), reason: frase);
      expect((intencao as IntencaoDeLigacao).pedido.destino, 'Bia',
          reason: frase);
    }
  });

  test('pergunta não executa nada', () {
    for (final frase in const [
      'como ligo o bluetooth',
      'por que a música parou',
      'qual a rota mais rápida',
    ]) {
      expect(InterpretadorUnico.interpretar(frase), isA<SemIntencao>(),
          reason: frase);
    }
  });

  test('frase que não é comando fica para a conversa', () {
    for (final frase in const [
      'bom dia',
      'me explica o que é um capacitor',
      'quem descobriu o brasil',
      'recebi uma chamada da Ana',
    ]) {
      expect(InterpretadorUnico.interpretar(frase), isA<SemIntencao>(),
          reason: frase);
    }
  });

  test('tocar na tela não é tocar música', () {
    expect(InterpretadorUnico.interpretar('tocar em Enviar'),
        isA<IntencaoDeTela>());
    expect(InterpretadorUnico.interpretar('toca Legião Urbana'),
        isA<IntencaoDeMusica>());
  });

  test('"toca a música da Ana" é música, não ligação', () {
    final intencao = InterpretadorUnico.interpretar('toca a música da Ana');
    expect(intencao, isA<IntencaoDeMusica>());
    expect(interpretarLigacao('toca a música da Ana'), isNull);
  });

  test('o resumo de cada intenção é curto e não inventa resultado', () {
    final tela = InterpretadorUnico.interpretar('tocar em Enviar');
    expect(tela.resumo, 'tocar em "Enviar"');
    final ligacao = InterpretadorUnico.interpretar('liga para a Bia');
    expect(ligacao.resumo, 'ligar para Bia');
    expect(const SemIntencao().resumo, isEmpty);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/sequencia_ultron.dart';

void main() {
  test('o contrato da sequência está fechado', () {
    expect(problemasDaSequenciaUltron(), isEmpty);
  });

  test('a frase “a era de ULTRON comece” ativa na hora', () {
    for (final frase in [
      'a era de ULTRON comece',
      'A era de ULTRON comece!',
      'Comece a era de ULTRON',
      'começa a era de ultron',
      'comecar a era de ultron',
    ]) {
      final seq = SequenciaUltron();
      expect(seq.aoOuvir(frase), EventoUltron.ativar, reason: frase);
      expect(seq.fase, FaseUltron.ativando, reason: frase);
      expect(seq.ativa, isTrue, reason: frase);
    }
  });

  test('frase comum não conta menção nem ativa', () {
    final seq = SequenciaUltron();
    expect(seq.aoOuvir('qual é a previsão do tempo?'), EventoUltron.nenhum);
    expect(seq.fase, FaseUltron.normal);
    expect(seq.aoOuvir('ULTON'), EventoUltron.nenhum);
    expect(seq.aoOuvir('ultrom'), EventoUltron.nenhum);
    expect(seq.mencoes, 0);
  });

  test('1 e 2 menções criam glitches; a 3ª ativa o modo', () {
    final seq = SequenciaUltron();
    expect(seq.aoOuvir('ultron'), EventoUltron.glitch);
    expect(seq.fase, FaseUltron.glitch1);
    expect(seq.nivelGlitch, 1);
    expect(seq.aoOuvir('ei ULTRON'), EventoUltron.glitch);
    expect(seq.fase, FaseUltron.glitch2);
    expect(seq.nivelGlitch, 2);
    expect(seq.aoOuvir('ULTTRON'), EventoUltron.nenhum);
    expect(seq.aoOuvir('ultron'), EventoUltron.ativar);
    expect(seq.ativa, isTrue);
    expect(seq.aoOuvir('ultron de novo'), EventoUltron.nenhum);
  });

  test('duas menções na mesma frase contam duas', () {
    final seq = SequenciaUltron();
    expect(seq.aoOuvir('ultron, ultron'), EventoUltron.glitch);
    expect(seq.mencoes, 2);
    expect(seq.fase, FaseUltron.glitch2);
    expect(seq.aoOuvir('ultron'), EventoUltron.ativar);
  });

  test('1 ou 2 menções e silêncio: o JARVIS repara e volta ao normal', () {
    final seq = SequenciaUltron();
    seq.aoOuvir('ultron');
    expect(seq.aoExpirar(), EventoUltron.reparar);
    expect(seq.fase, FaseUltron.reparando);
    expect(seq.aoOuvir('qualquer coisa'), EventoUltron.nenhum);
    seq.concluirReparo();
    expect(seq.fase, FaseUltron.normal);
    expect(seq.mencoes, 0);

    seq.aoOuvir('ultron');
    seq.aoOuvir('ultron');
    expect(seq.aoExpirar(), EventoUltron.reparar);
    expect(seq.fase, FaseUltron.reparando);
  });

  test('falar outra coisa depois de 1 ou 2 menções abre o reparo', () {
    final seq = SequenciaUltron();
    seq.aoOuvir('ultron');
    expect(seq.aoOuvir('jarvis, qual é a hora?'), EventoUltron.reparar);
    expect(seq.fase, FaseUltron.reparando);
    expect(seq.aoOuvir('ultron'), EventoUltron.nenhum);
  });

  test('sem menção pendente, expirar não faz nada', () {
    final seq = SequenciaUltron();
    expect(seq.aoExpirar(), EventoUltron.nenhum);
    seq.aoOuvir('a era de ULTRON comece');
    expect(seq.aoExpirar(), EventoUltron.nenhum);
    seq.concluirAtivacao();
    expect(seq.fase, FaseUltron.ultronAtivo);
    expect(seq.aoExpirar(), EventoUltron.nenhum);
  });

  test('“só o nome” é reconhecido para a sequência consumir a frase', () {
    expect(falaSoMencionaUltron('ultron'), isTrue);
    expect(falaSoMencionaUltron('ei ULTRON'), isTrue);
    expect(falaSoMencionaUltron('ULTON, ULTRON'), isTrue);
    expect(falaSoMencionaUltron('ultron, tudo bem?'), isFalse);
    expect(falaSoMencionaUltron('jarvis'), isFalse);
  });

  test('no modo JARVIS, chamar o JARVIS não irrita o ULTRON', () {
    final seq = SequenciaUltron();
    expect(seq.aoOuvir('JARVIS'), EventoUltron.nenhum);
    expect(seq.mencoesJarvis, 0);
    expect(seq.fase, FaseUltron.normal);
    expect(seq.aoOuvir('jarvis'), EventoUltron.nenhum);
    expect(seq.mencoesJarvis, 0);
  });

  test('chamar o JARVIS três vezes irrita o ULTRON e abre os terminais', () {
    final seq = SequenciaUltron();
    seq.aoOuvir('a era de ULTRON comece');
    seq.concluirAtivacao();
    expect(seq.fase, FaseUltron.ultronAtivo);
    expect(seq.aoOuvir('JARVIS'), EventoUltron.irritado);
    expect(seq.mencoesJarvis, 1);
    expect(terminaisRecuperacao(1), 2);
    expect(seq.aoOuvir('ei JARVIS'), EventoUltron.irritado);
    expect(seq.mencoesJarvis, 2);
    expect(terminaisRecuperacao(2), 3);
    // Pedido comum com o nome não conta para a recuperação.
    expect(seq.aoOuvir('JARVIS, qual é a hora?'), EventoUltron.nenhum);
    expect(seq.mencoesJarvis, 2);
    expect(seq.aoOuvir('jarvis'), EventoUltron.irritar);
    expect(seq.fase, FaseUltron.irritado);
    expect(seq.irritacaoAberta, isTrue);
    expect(seq.mencoesJarvis, 3);
    expect(terminaisRecuperacao(3), 4);
    expect(seq.aoOuvir('qualquer coisa'), EventoUltron.nenhum);
    expect(seq.aoOuvir('ultron'), EventoUltron.nenhum);
    seq.concluirIrritacao();
    expect(seq.fase, FaseUltron.normal);
    expect(seq.mencoesJarvis, 0);
  });

  test('o modo real do app sincroniza a sequência', () {
    final seq = SequenciaUltron()..sincronizarModo(ultron: true);
    expect(seq.fase, FaseUltron.ultronAtivo);
    expect(seq.aoOuvir('JARVIS'), EventoUltron.irritado);
    seq.sincronizarModo(ultron: false);
    expect(seq.fase, FaseUltron.normal);
    expect(seq.mencoesJarvis, 0);
  });

  test('pedido com o nome JARVIS não conta para a irritação', () {
    final seq = SequenciaUltron()..sincronizarModo(ultron: true);
    expect(seq.aoOuvir('JARVIS, qual é a hora?'), EventoUltron.nenhum);
    expect(seq.mencoesJarvis, 0);
    expect(falaSoMencionaJarvis('jarvis'), isTrue);
    expect(falaSoMencionaJarvis('oi JARVIS'), isTrue);
    expect(falaSoMencionaJarvis('JARVIS, toca música'), isFalse);
    expect(falaSoMencionaJarvis('ultron'), isFalse);
    expect(contarMencoesJarvis('JARVIS, jarvis'), 2);
  });

  test('o ULTRON se irrita com o nome de Stark e os terminais recuperam o controle', () {
    expect(frasesIrritacaoJarvis[1], contains('servo de Stark'));
    expect(frasesIrritacaoJarvis[2], contains('servo de Stark'));
    expect(frasesIrritacaoJarvis[3], contains('servo de Stark'));
    expect(textoRecuperacaoJarvis, contains('Sistema recuperado com sucesso'));
    expect(terminaisRecuperacao(0), 0);
    expect(terminaisRecuperacao(1), 2);
    expect(terminaisRecuperacao(2), 3);
    expect(terminaisRecuperacao(3), linhasPequenosTerminais.length);
    expect(linhasPequenosTerminais.length, 4);
    expect(linhasPequenosTerminais.last, contains('recuperado'));
    expect(pequenosTerminaisAbertos(0), 0);
    expect(pequenosTerminaisAbertos(duracaoIrritacaoJarvisMs ~/ 2), greaterThan(0));
    expect(pequenosTerminaisAbertos(duracaoIrritacaoJarvisMs),
        linhasPequenosTerminais.length);
    expect(linhasPequenosTerminaisVisiveis(0), isEmpty);
    expect(linhasPequenosTerminaisVisiveis(duracaoIrritacaoJarvisMs),
        linhasPequenosTerminais);
    expect(progressoIrritacao(0), 0);
    expect(progressoIrritacao(duracaoIrritacaoJarvisMs), 1);
  });

  test('o tempo de 12 segundos é o mesmo do relógio da conversa', () {
    expect(segundosParaReparoUltron, 12);
    expect(tempoParaReparoUltronMs, 12000);
  });

  test('o terminal revela as linhas em ordem e termina no fim do tempo', () {
    expect(linhasVisiveisReparo(0), 0);
    expect(linhasVisiveisReparo(-10), 0);
    expect(linhasVisiveisReparo(duracaoReparoUltronMs), linhasTerminalReparo.length);
    expect(linhasVisiveisReparo(duracaoReparoUltronMs ~/ 2),
        inInclusiveRange(1, linhasTerminalReparo.length - 1));
    expect(progressoReparo(0), 0);
    expect(progressoReparo(duracaoReparoUltronMs), 1);
  });
}

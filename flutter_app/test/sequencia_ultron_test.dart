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

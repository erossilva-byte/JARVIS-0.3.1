/// Teste da escolha de chip na ligação — bloco 176.
///
/// Roda com `dart run tool/chip_da_ligacao_test.dart`; Dart puro.
library;

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/aparelho.dart';
import 'package:jarvis_nova/core/chip_da_ligacao.dart';

int falhas = 0;
int verificacoes = 0;

void exigir(bool condicao, String mensagem) {
  verificacoes++;
  if (condicao) return;
  falhas++;
  print('FALHA: $mensagem');
}

void main() {
  // --------------------------------------------------- leitura da marca
  final chip2 = lerChip('liga para a Ana no chip 2');
  exigir(chip2.sim == 2, '«no chip 2» escolhe o chip 2');
  exigir(!chip2.invalido, '«no chip 2» é um pedido válido');
  exigir(chip2.semChip == 'liga para a Ana', 'a marca do chip sai do texto');

  exigir(lerChip('liga pra Bia pelo segundo chip').sim == 2,
      '«pelo segundo chip» escolhe o chip 2');
  exigir(lerChip('disca 11999998888 no sim 1').sim == 1,
      '«no sim 1» escolhe o chip 1');
  exigir(lerChip('chama o Murilo no chip dois').sim == 2,
      'o número pode ser dito por extenso');
  exigir(lerChip('liga para a Ana no primeiro chip').sim == 1,
      '«no primeiro chip» escolhe o chip 1');
  exigir(lerChip('liga para a Ana no chip um').sim == 1,
      '«no chip um» escolhe o chip 1');
  exigir(lerChip('liga para a Ana no cartão 2').sim == 2,
      '«cartão 2» vale como chip 2');
  exigir(lerChip('LIGA PARA A ANA NO CHIP 2').sim == 2,
      'a marca não depende de maiúsculas');

  // ------------------------------------------ texto sem marca de chip
  exigir(lerChip('liga para a Ana').sim == null,
      'sem marca de chip, nenhum chip é escolhido');
  exigir(lerChip('liga para a Ana').semChip == 'liga para a Ana',
      'sem marca de chip, o texto fica igual');
  exigir(!lerChip('liga para a Ana').invalido,
      'sem marca de chip não é recusa');
  exigir(lerChip('liga para o Chip').semChip == 'liga para o Chip',
      'nome com «Chip» e sem número não vira escolha de chip');
  exigir(lerChip('').semChip.isEmpty, 'texto vazio continua vazio');

  // ------------------------------------------------------- recusas
  final tres = lerChip('liga para a Ana no chip 3');
  exigir(tres.invalido, '«chip 3» é recusado');
  exigir(tres.erro.contains('chip 1 e o chip 2'), 'a recusa diz quais existem');
  exigir(tres.erro.contains('"3"'), 'a recusa repete o que foi pedido');
  exigir(tres.erro.contains('Nada foi discado'), 'a recusa diz que nada foi feito');
  exigir(lerChip('liga no chip 9').invalido, '«chip 9» é recusado');
  exigir(!lerChip('liga no chip da operadora').invalido,
      '«chip do wifi» e afins não são recusa de chip');
  exigir(lerChip('liga no chip da operadora').semChip ==
          'liga no chip da operadora',
      'texto sem chip escolhido fica inteiro');
  exigir(lerChip('liga no chip nove').invalido,
      'número por extenso fora da faixa é recusado');
  exigir(lerChip('liga no chip').invalido == false,
      '«no chip» sozinho não casa o padrão e não recusa o pedido');

  // -------------------------------------------------- nomes e frases
  exigir(nomeDoChip(1) == 'chip 1', 'o chip 1 tem nome curto');
  exigir(nomeDoChip(2) == 'chip 2', 'o chip 2 tem nome curto');
  exigir(chipsAceitos == 2, 'o app aceita exatamente dois chips');
  exigir(erroDeChip('3').contains('3'), 'a frase de erro repete o pedido');

  // ------------------------------------------------- ligação com chip
  final ligacao = interpretarLigacao('liga para a Ana no chip 2');
  exigir(ligacao != null, 'a ligação com chip é entendida');
  exigir(ligacao!.destino == 'Ana', 'o destino fica sem a marca do chip');
  exigir(ligacao.chip == 2, 'o chip chega ao pedido de ligação');
  exigir(ligacao.resumo == 'ligar para Ana pelo chip 2',
      'o resumo diz o chip');
  exigir(!ligacao.invalido, 'a ligação com chip válido não é recusa');

  final semChip = interpretarLigacao('liga para a Ana');
  exigir(semChip!.chip == null, 'sem chip, o pedido usa o padrão');
  exigir(semChip.resumo == 'ligar para Ana', 'sem chip, o resumo é o de antes');

  final numero = interpretarLigacao('disca 11999998888 no chip 1');
  exigir(numero!.destino == '11999998888', 'número puro continua inteiro');
  exigir(numero.chip == 1, 'número puro pode escolher chip');

  final invalida = interpretarLigacao('liga para a Ana no chip 3');
  exigir(invalida != null, 'o chip inválido é respondido, não ignorado');
  exigir(invalida!.invalido, 'o chip inválido vira recusa');
  exigir(invalida.erro.contains('chip 1 e o chip 2'),
      'a recusa chega ao pedido de ligação');
  exigir(invalida.destino.isEmpty, 'a recusa não inventa destino');

  // ---------------------------------------------- guardas que continuam
  exigir(interpretarLigacao('liga a lanterna') == null,
      '«liga a lanterna» não vira ligação');
  exigir(interpretarLigacao('desliga o chip do wifi') == null,
      'desligar não é ligar');
  exigir(interpretarLigacao('manda mensagem para o Murilo no chip 2') == null,
      'mensagem não vira ligação');
  exigir(interpretarLigacao('toca uma música') == null,
      'música não vira ligação');
  exigir(interpretarLigacao('como liga o bluetooth?') == null,
      'pergunta não disca');

  final apelido = interpretarLigacao('chama o Murilo no chip dois');
  exigir(apelido!.destino == 'Murilo', 'o conector sai e o nome fica');
  exigir(apelido.chip == 2, 'o chip por extenso chega ao pedido');

  print('$verificacoes verificações, $falhas falha(s).');
  if (falhas > 0) {
    throw StateError('chip da ligação: $falhas falha(s)');
  }
}

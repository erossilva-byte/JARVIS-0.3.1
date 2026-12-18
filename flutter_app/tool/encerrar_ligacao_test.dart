/// Teste do pedido de encerrar a ligação — bloco 178.
///
/// Roda com `dart run tool/encerrar_ligacao_test.dart`; Dart puro.
library;

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/encerrar_ligacao.dart';

int falhas = 0;
int verificacoes = 0;

void exigir(bool condicao, String mensagem) {
  verificacoes++;
  if (condicao) return;
  falhas++;
  print('FALHA: $mensagem');
}

void main() {
  // ------------------------------------------------- formas do léxico
  final desliga = interpretarEncerrarLigacao('desliga a ligação');
  exigir(desliga != null, '«desliga a ligação» é encerrar');
  exigir(desliga!.resumo == 'encerrar a ligação', 'o resumo é curto e direto');
  exigir(desliga.forma == 'desliga a ligacao',
      'a forma que casou vem do léxico, sem acento');

  exigir(interpretarEncerrarLigacao('desliga a ligacao') != null,
      'sem acento continua valendo');
  exigir(interpretarEncerrarLigacao('desligar a ligação') != null,
      '«desligar a ligação» vale');
  exigir(interpretarEncerrarLigacao('desligue a ligação') != null,
      '«desligue a ligação» vale');
  exigir(interpretarEncerrarLigacao('encerra a ligação') != null,
      '«encerra a ligação» vale');
  exigir(interpretarEncerrarLigacao('encerrar a ligação') != null,
      '«encerrar a ligação» vale');
  exigir(interpretarEncerrarLigacao('encerra a chamada') != null,
      '«encerra a chamada» vale');
  exigir(interpretarEncerrarLigacao('encerrar a chamada') != null,
      '«encerrar a chamada» vale');
  exigir(interpretarEncerrarLigacao('termina a ligação') != null,
      '«termina a ligação» vale');
  exigir(interpretarEncerrarLigacao('terminar a ligação') != null,
      '«terminar a ligação» vale');
  exigir(interpretarEncerrarLigacao('corta a ligação') != null,
      '«corta a ligação» vale');
  exigir(interpretarEncerrarLigacao('para a ligação') != null,
      '«para a ligação» vale');
  exigir(interpretarEncerrarLigacao('desliga a chamada') != null,
      '«desliga a chamada» vale');
  exigir(interpretarEncerrarLigacao('desliga o telefone') != null,
      '«desliga o telefone» vale');
  exigir(interpretarEncerrarLigacao('DESLIGA A LIGAÇÃO') != null,
      'maiúsculas não mudam o pedido');
  exigir(interpretarEncerrarLigacao('desliga a ligação por favor') != null,
      '«por favor» no fim não atrapalha');
  exigir(interpretarEncerrarLigacao('encerra a chamada agora') != null,
      '«agora» no fim não atrapalha');

  // ------------------------------------ o que não é encerrar chamada
  exigir(interpretarEncerrarLigacao('desliga a lanterna') == null,
      'lanterna não é chamada');
  exigir(interpretarEncerrarLigacao('desliga o wifi') == null,
      'wifi não é chamada');
  exigir(interpretarEncerrarLigacao('desliga a ligação do wifi') == null,
      '«ligação do wifi» não é chamada telefônica');
  exigir(interpretarEncerrarLigacao('desliga a ligação de dados') == null,
      '«ligação de dados» não é chamada telefônica');
  exigir(interpretarEncerrarLigacao('desliga o bluetooth') == null,
      'bluetooth não é chamada');
  exigir(interpretarEncerrarLigacao('pausa a música') == null,
      'pausar a música não encerra chamada');
  exigir(interpretarEncerrarLigacao('para a música') == null,
      '«para a música» é pausar, não encerrar');
  exigir(interpretarEncerrarLigacao('para tudo') == null,
      '«para tudo» não encerra chamada');
  exigir(interpretarEncerrarLigacao('liga para a Ana') == null,
      'ligar não é encerrar');
  exigir(interpretarEncerrarLigacao('desliga') == null,
      '«desliga» sozinho não basta');
  exigir(interpretarEncerrarLigacao('como desliga a ligação?') == null,
      'pergunta não encerra nada');
  exigir(interpretarEncerrarLigacao('toca uma música') == null,
      'música não encerra chamada');
  exigir(interpretarEncerrarLigacao('manda mensagem para o Murilo') == null,
      'mensagem não encerra chamada');
  exigir(interpretarEncerrarLigacao('') == null, 'texto vazio não encerra');
  exigir(interpretarEncerrarLigacao('   ') == null, 'só espaço não encerra');

  print('$verificacoes verificações, $falhas falha(s).');
  if (falhas > 0) {
    throw StateError('encerrar ligação: $falhas falha(s)');
  }
}

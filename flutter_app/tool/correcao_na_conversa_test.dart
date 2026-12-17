/// Teste da negação e correção na conversa — bloco 207 (Fase 2, item 5).
///
/// Roda com `dart run --enable-asserts tool/correcao_na_conversa_test.dart`;
/// Dart puro, sem emulador.
library;

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/correcao_na_conversa.dart';

int verificacoes = 0;
int falhas = 0;

void exigir(bool condicao, String mensagem) {
  verificacoes++;
  if (condicao) return;
  falhas++;
  print('FALHA: $mensagem');
}

void iguais(Object? esperado, Object? obtido, String mensagem) {
  verificacoes++;
  if (esperado == obtido) return;
  falhas++;
  print('FALHA: $mensagem (esperado: $esperado; obtido: $obtido)');
}

void main() {
  // ------------------------------------------------------------ cancelar
  final cancelaPendente =
      lerCorrecaoDaConversa('não, cancela', temPendente: true);
  iguais(AcaoDaCorrecao.cancelarPendente, cancelaPendente?.acao,
      '“não, cancela” com toque pendente cancela');
  iguais('Cancelado: não faço nada.', cancelaPendente?.frase(),
      'frase do cancelamento com pendência');

  final cancelaSemPendente =
      lerCorrecaoDaConversa('não, cancela', temPendente: false);
  iguais(AcaoDaCorrecao.nadaParaCancelar, cancelaSemPendente?.acao,
      '“não, cancela” sem pendência não finge que cancelou');
  iguais('Não há nada pendente para cancelar.', cancelaSemPendente?.frase(),
      'frase sem pendência');

  iguais(
      AcaoDaCorrecao.cancelarPendente,
      lerCorrecaoDaConversa('deixa pra lá', temPendente: true)?.acao,
      '“deixa pra lá” cancela');
  iguais(
      AcaoDaCorrecao.cancelarPendente,
      lerCorrecaoDaConversa('esquece isso', temPendente: true)?.acao,
      '“esquece isso” cancela');
  iguais(
      AcaoDaCorrecao.nadaParaCancelar,
      lerCorrecaoDaConversa('cancela', temPendente: false)?.acao,
      '“cancela” curto é correção, não comando');

  // Comandos de verdade não são sequestrados.
  iguais(null, lerCorrecaoDaConversa('cancela a música', temPendente: true),
      '“cancela a música” continua comando');
  iguais(null, lerCorrecaoDaConversa('cancela o alarme', temPendente: true),
      '“cancela o alarme” continua comando');
  iguais(null, lerCorrecaoDaConversa('para a música', temPendente: true),
      '“para a música” continua comando');
  iguais(null, lerCorrecaoDaConversa('cancela tudo', temPendente: true),
      '“cancela tudo” continua sendo parar tudo');

  // ------------------------------------------------------------ repetir
  final deNovo = lerCorrecaoDaConversa('de novo', temPendente: false);
  iguais(AcaoDaCorrecao.repetirResposta, deNovo?.acao,
      '“de novo” pede repetição');
  iguais('Que horas são?', deNovo?.frase(ultimaResposta: 'Que horas são?'),
      'repetir devolve a última resposta');
  iguais('Ainda não falei nada para repetir.',
      deNovo?.frase(ultimaResposta: null), 'sem resposta anterior avisa');
  iguais(
      AcaoDaCorrecao.repetirResposta,
      lerCorrecaoDaConversa('repete isso', temPendente: false)?.acao,
      '“repete isso” pede repetição');
  iguais(
      AcaoDaCorrecao.repetirResposta,
      lerCorrecaoDaConversa('outra vez', temPendente: false)?.acao,
      '“outra vez” pede repetição');
  iguais(null, lerCorrecaoDaConversa('toca de novo', temPendente: false),
      '“toca de novo” continua comando de música');
  iguais(null, lerCorrecaoDaConversa('faz de novo o circuito', temPendente: false),
      '“faz de novo o circuito” continua comando');

  // ------------------------------------------------------------ corrigir
  final eraAna =
      lerCorrecaoDaConversa('errado, era pra Ana', temPendente: false);
  iguais(AcaoDaCorrecao.corrigirDestino, eraAna?.acao,
      '“errado, era pra Ana” corrige o destino');
  iguais('ana', eraAna?.alvo, 'alvo normalizado');
  iguais(
    'Entendi: era para ana. Diga o pedido de novo com esse nome.',
    eraAna?.frase(),
    'frase da correção de destino',
  );
  final eraAnaSemErrado =
      lerCorrecaoDaConversa('era para Ana', temPendente: false);
  iguais(AcaoDaCorrecao.corrigirDestino, eraAnaSemErrado?.acao,
      '“era para Ana” também corrige');
  final quisDizer =
      lerCorrecaoDaConversa('quis dizer Murilo', temPendente: false);
  iguais('murilo', quisDizer?.alvo, '“quis dizer Murilo” devolve o alvo');
  iguais(null, lerCorrecaoDaConversa('toca era pra Ana', temPendente: false),
      'marcador no meio da frase não sequestra o comando');
  iguais(null, lerCorrecaoDaConversa('era pra mim', temPendente: true),
      '“era pra mim” sem alvo não é correção');
  iguais(null, lerCorrecaoDaConversa('bom dia', temPendente: false),
      'conversa comum fica de fora');
  iguais(null, lerCorrecaoDaConversa('', temPendente: false),
      'texto vazio fica de fora');
  iguais(null, lerCorrecaoDaConversa('   ', temPendente: true),
      'só espaços fica de fora');

  if (falhas > 0) {
    print('\n$falhas falha(s) em $verificacoes verificações.');
    throw StateError('correção na conversa com $falhas falha(s)');
  }
  print('OK: correção na conversa — $verificacoes verificações (negação, '
      'repetição, correção de destino e comandos preservados).');
}

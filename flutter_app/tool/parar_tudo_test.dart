/// Teste do “para tudo” — bloco 197.
///
/// Roda com `dart run --enable-asserts tool/parar_tudo_test.dart`; Dart puro.
/// Prende: o que é e o que não é pedido global de parar, o plano conforme a
/// música toca e a frase honesta do que parou ou falhou.
library;

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/parar_tudo.dart';

int falhas = 0;
int verificacoes = 0;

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
  // ------------------------------------------- reconhecimento do pedido
  for (final frase in [
    'para tudo',
    'parar tudo',
    'pare tudo',
    'cancela tudo',
    'cancelar tudo',
    'cancele tudo',
    'Jarvis, para tudo agora',
    'para tudo por favor',
    'PARA TUDO',
  ]) {
    exigir(pedidoDePararTudo(frase), '«$frase» é pedido de parar tudo');
  }
  for (final frase in [
    'para a automação',
    'para a música',
    'para a ligação',
    'cancela a automação',
    'não para tudo',
    'nem pense em parar tudo',
    'para tudo bem? não',
    'continua tudo',
    '',
  ]) {
    exigir(!pedidoDePararTudo(frase), '«$frase» não é pedido de parar tudo');
  }

  // ----------------------------------------------------------- plano
  final semMusica = PlanoDoParar.de(musicaTocando: false);
  exigir(semMusica.fala, 'a fala entra no plano mesmo sem música');
  exigir(!semMusica.musica, 'música parada não entra no plano');
  exigir(semMusica.automacao, 'a automação entra no plano');
  exigir(!semMusica.vazio, 'plano com fala e automação não está vazio');
  iguais('fala, automação', semMusica.alvos.join(', '),
      'alvos do plano sem música');
  iguais('parar fala, automação', semMusica.resumo,
      'resumo do plano sem música');

  final comMusica = PlanoDoParar.de(musicaTocando: true);
  iguais('fala, música, automação', comMusica.alvos.join(', '),
      'alvos do plano com música');
  iguais('parar fala, música, automação', comMusica.resumo,
      'resumo do plano com música');

  const vazio = PlanoDoParar(fala: false, musica: false, automacao: false);
  exigir(vazio.vazio, 'plano sem alvos é vazio');
  iguais('nada estava rodando', vazio.resumo, 'resumo do plano vazio');

  // ------------------------------------------------- exigir relato honesto
  iguais(
    'Tudo parado: fala, música, automação.',
    relatarPararTudo(comMusica,
        falaOk: true, musicaOk: true, automacaoOk: true),
    'tudo parada cita os três alvos',
  );
  iguais(
    'Tudo parado: fala, automação.',
    relatarPararTudo(semMusica,
        falaOk: true, musicaOk: true, automacaoOk: true),
    'sem música não cita música',
  );
  iguais(
    'Parei fala, música; não consegui parar automação.',
    relatarPararTudo(comMusica,
        falaOk: true, musicaOk: true, automacaoOk: false),
    'falha da automação aparece nomeada',
  );
  iguais(
    'Parei música; não consegui parar fala, automação.',
    relatarPararTudo(comMusica,
        falaOk: false, musicaOk: true, automacaoOk: false),
    'falha da fala e da automação aparece nomeada',
  );
  iguais(
    'Não consegui parar fala, música, automação.',
    relatarPararTudo(comMusica,
        falaOk: false, musicaOk: false, automacaoOk: false),
    'nada parado não finge sucesso',
  );
  iguais(
    'Nada estava rodando para parar.',
    relatarPararTudo(vazio, falaOk: true, musicaOk: true, automacaoOk: true),
    'plano vazio diz que nada estava rodando',
  );

  if (falhas > 0) {
    print('\n$falhas falha(s) em $verificacoes verificações.');
    throw StateError('parar tudo com $falhas falha(s)');
  }
  print('OK: parar tudo — $verificacoes verificações (reconhecimento, plano e '
      'relato honesto).');
}

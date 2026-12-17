/// Teste do modo discrição — bloco 168.
///
/// Roda com `dart run tool/discreicao_test.dart`; Dart puro.
library;

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/discreicao.dart';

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
  // ------------------------------------------------------------- desligado
  Discreicao.reiniciarParaTeste();
  exigir(!Discreicao.ativa, 'o padrão do app é desligado');
  exigir(Discreicao.falaPermitida, 'desligado, a voz pode falar');
  iguais('jarvis.discreicao.ativa', Discreicao.chave, 'a chave é estável');
  iguais('Modo discrição', Discreicao.rotulo, 'o rótulo é legível');
  exigir(Discreicao.resumo.startsWith('Desligado'),
      'o resumo desligado começa com Desligado');
  exigir(Discreicao.resumo.contains('normais'), 'o resumo diz normais');

  // -------------------------------------------------------------- ligado
  Discreicao.definir(true);
  exigir(Discreicao.ativa, 'ligar deixa o estado ativo');
  exigir(!Discreicao.falaPermitida, 'ligado, a voz não fala');
  exigir(Discreicao.resumo.startsWith('Ligado'),
      'o resumo ligado começa com Ligado');
  exigir(Discreicao.resumo.contains('voz muda'), 'o resumo diz voz muda');
  exigir(Discreicao.resumo.contains('cinza'), 'o resumo diz pílula cinza');

  // ----------------------------------------------------------- motivo
  exigir(Discreicao.motivoSilencio.contains('Modo discrição'),
      'o motivo nomeia o modo');
  exigir(Discreicao.motivoSilencio.contains('tela'),
      'o motivo diz que a resposta fica na tela');
  exigir(!Discreicao.motivoSilencio.contains('erro'),
      'discrição não é erro');

  // ------------------------------------------------------------ efeitos
  iguais(3, Discreicao.efeitos.length, 'três efeitos declarados');
  for (final efeito in Discreicao.efeitos) {
    exigir(efeito.trim().isNotEmpty, 'efeito vazio');
  }
  exigir(Discreicao.efeitos.any((e) => e.contains('voz')),
      'um efeito fala da voz');
  exigir(Discreicao.efeitos.any((e) => e.contains('pílula')),
      'um efeito fala da pílula');
  exigir(Discreicao.efeitos.any((e) => e.contains('continuam iguais')),
      'um efeito diz que a conversa continua');

  // ------------------------------------------------------------- limites
  iguais(4, Discreicao.limites.length, 'quatro limites declarados');
  for (final limite in Discreicao.limites) {
    exigir(limite.trim().isNotEmpty, 'limite vazio');
  }
  exigir(Discreicao.limites.any((l) => l.contains('ícone')),
      'o limite do ícone é dito');
  exigir(Discreicao.limites.any((l) => l.contains('notificação')),
      'o limite da notificação é dito');
  exigir(Discreicao.limites.any((l) => l.contains('modo de visita')),
      'o limite aponta o modo de visita para esconder dados');

  // --------------------------------------------------------- explicação
  final ligado = Discreicao.explicacao(true);
  final desligado = Discreicao.explicacao(false);
  exigir(ligado != desligado, 'as explicações diferem');
  exigir(ligado.contains('não fala'), 'a explicação ligada diz que não fala');
  exigir(desligado.contains('volta a falar'),
      'a explicação desligada diz que volta a falar');

  // ------------------------------------------------------------- volta
  Discreicao.definir(false);
  exigir(!Discreicao.ativa, 'desligar volta ao estado normal');
  exigir(Discreicao.falaPermitida, 'desligado, a voz volta');
  Discreicao.definir(true);
  Discreicao.reiniciarParaTeste();
  exigir(!Discreicao.ativa, 'reiniciarParaTeste volta ao padrão');

  // ------------------------------------------------------------------ fim
  if (falhas > 0) {
    print('\n$falhas falha(s) em $verificacoes verificações.');
    throw StateError('modo discrição com $falhas falha(s)');
  }
  print('OK: modo discrição — $verificacoes verificações (estado, voz, '
      'resumo, efeitos, limites e explicação).');
}

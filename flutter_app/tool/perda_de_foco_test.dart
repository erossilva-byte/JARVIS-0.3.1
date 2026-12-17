/// Teste da perda de foco de áudio — bloco 208 (Fase 3 do roteiro).
///
/// Roda com `dart run --enable-asserts tool/perda_de_foco_test.dart`; Dart
/// puro, sem emulador. Prende a regra: perda definitiva ou temporária pausa
/// a fala; abaixar, ganhar ou qualquer outra mudança não pausa.
library;

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/perda_de_foco.dart';

int verificacoes = 0;
int falhas = 0;

void iguais(Object? esperado, Object? obtido, String mensagem) {
  verificacoes++;
  if (esperado == obtido) return;
  falhas++;
  print('FALHA: $mensagem (esperado: $esperado; obtido: $obtido)');
}

void main() {
  // ------------------------------------------------------- perda pausa
  iguais(true, pausaAFalaNaMudancaDeFoco(MudancaDeFoco.perda),
      'perda definitiva pausa a fala');
  iguais(true, pausaAFalaNaMudancaDeFoco(MudancaDeFoco.perdaTemporaria),
      'perda temporária pausa a fala');
  iguais(AcaoNaMudancaDeFoco.pausar,
      acaoNaMudancaDeFoco(MudancaDeFoco.perda), 'perda vira pausar');
  iguais(AcaoNaMudancaDeFoco.pausar,
      acaoNaMudancaDeFoco(MudancaDeFoco.perdaTemporaria),
      'perda temporária vira pausar');

  // --------------------------------------------------- não pausa o resto
  iguais(false, pausaAFalaNaMudancaDeFoco(MudancaDeFoco.ganho),
      'ganho de foco não pausa');
  iguais(false, pausaAFalaNaMudancaDeFoco(MudancaDeFoco.perdaParaAbaixar),
      'abaixar não pausa: o outro app aceita o JARVIS baixo');
  iguais(false, pausaAFalaNaMudancaDeFoco(MudancaDeFoco.outra),
      'mudança desconhecida não pausa');
  iguais(AcaoNaMudancaDeFoco.nada,
      acaoNaMudancaDeFoco(MudancaDeFoco.ganho), 'ganho vira nada');
  iguais(AcaoNaMudancaDeFoco.nada,
      acaoNaMudancaDeFoco(MudancaDeFoco.perdaParaAbaixar),
      'abaixar vira nada');
  iguais(AcaoNaMudancaDeFoco.nada, acaoNaMudancaDeFoco(MudancaDeFoco.outra),
      'outra vira nada');

  // ------------------------------------------------ todas as mudanças
  for (final mudanca in MudancaDeFoco.values) {
    final acao = acaoNaMudancaDeFoco(mudanca);
    iguais(pausaAFalaNaMudancaDeFoco(mudanca),
        acao == AcaoNaMudancaDeFoco.pausar,
        'atalho e ação batem para $mudanca');
  }

  if (falhas > 0) {
    print('\n$falhas falha(s) em $verificacoes verificações.');
    throw StateError('perda de foco com $falhas falha(s)');
  }
  print('OK: perda de foco — $verificacoes verificações (perda pausa, '
      'abaixar e ganho não).');
}

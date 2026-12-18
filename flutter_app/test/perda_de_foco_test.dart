import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/perda_de_foco.dart';

void main() {
  test('perda definitiva e temporária pausam a fala', () {
    expect(pausaAFalaNaMudancaDeFoco(MudancaDeFoco.perda), isTrue);
    expect(pausaAFalaNaMudancaDeFoco(MudancaDeFoco.perdaTemporaria), isTrue);
    expect(acaoNaMudancaDeFoco(MudancaDeFoco.perda),
        AcaoNaMudancaDeFoco.pausar);
    expect(acaoNaMudancaDeFoco(MudancaDeFoco.perdaTemporaria),
        AcaoNaMudancaDeFoco.pausar);
  });

  test('abaixar e ganho não pausam a fala', () {
    expect(pausaAFalaNaMudancaDeFoco(MudancaDeFoco.perdaParaAbaixar), isFalse);
    expect(pausaAFalaNaMudancaDeFoco(MudancaDeFoco.ganho), isFalse);
    expect(acaoNaMudancaDeFoco(MudancaDeFoco.perdaParaAbaixar),
        AcaoNaMudancaDeFoco.nada);
    expect(acaoNaMudancaDeFoco(MudancaDeFoco.ganho),
        AcaoNaMudancaDeFoco.nada);
  });

  test('mudança desconhecida não pausa a fala', () {
    expect(pausaAFalaNaMudancaDeFoco(MudancaDeFoco.outra), isFalse);
  });
}

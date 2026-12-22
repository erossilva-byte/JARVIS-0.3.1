import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/proatividade.dart';
import 'package:jarvis_nova/services/proatividade_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('briefing do dia vai e volta e a edição é preservada', () async {
    final store = await ProatividadeStore.abrir();
    final dia = DateTime(2026, 12, 22, 8, 0);
    final briefing = montarBriefing(
      data: dia,
      agenda: const [ItemBriefing(titulo: 'Reunião', detalhe: '10:00')],
    );
    expect(await store.salvarBriefing(briefing), isTrue);
    expect(store.doDia(dia)?.agenda.single.titulo, 'Reunião');

    final editado = briefing.copiarCom(
      lembretes: const [ItemBriefing(titulo: 'Pagar conta', detalhe: 'hoje')],
    );
    expect(await store.editarBriefing(editado), isTrue);
    final lido = store.doDia(dia);
    expect(lido, isNotNull);
    expect(lido!.editado, isTrue);
    expect(lido.lembretes.single.titulo, 'Pagar conta');

    expect(store.doDia(DateTime(2026, 12, 23)), isNull);
  });

  test('estilo aprende correção e pode voltar ao padrão', () async {
    final store = await ProatividadeStore.abrir();
    expect(store.estilo().correcoes, 0);
    final estilo = aplicarCorrecao(
      const EstiloResposta(),
      tamanho: TamanhoResposta.curto,
      formalidade: FormalidadeResposta.formal,
    );
    expect(await store.salvarEstilo(estilo), isTrue);
    final lido = store.estilo();
    expect(lido.tamanho, TamanhoResposta.curto);
    expect(lido.formalidade, FormalidadeResposta.formal);
    expect(lido.correcoes, 1);

    expect(await store.salvarEstilo(reverterEstilo(lido)), isTrue);
    expect(store.estilo().correcoes, 0);
    expect(store.estilo().tamanho, TamanhoResposta.normal);
  });
}

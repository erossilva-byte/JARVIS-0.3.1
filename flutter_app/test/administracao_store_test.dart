import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/administracao.dart';
import 'package:jarvis_nova/services/administracao_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('pastas, cenas, plugins e política de modelo local vão e voltam',
      () async {
    final store = await AdministracaoStore.abrir();
    expect(store.pastas(), isEmpty);
    expect(store.politica().preferirLocal, isFalse);

    const pasta = PastaAutorizada(
      apelido: 'Notas',
      caminho: 'Cofre/Notas',
      permissoes: [PermissaoPasta.ler, PermissaoPasta.resumir],
    );
    expect(await store.salvarPastas([pasta]), isTrue);
    expect(store.pastas().single.caminho, 'Cofre/Notas');

    final cena = CenaCasa(
      id: 'c1',
      nome: 'Cinema',
      acoes: const [AcaoCasa(tipo: TipoAcaoCasa.luz, alvo: 'sala')],
    );
    expect(await store.salvarCenas([cena]), isTrue);
    expect(store.cenas().single.acoes.single.alvo, 'sala');

    const plugin = PluginHabilidade(
      id: 'notas-obsidian',
      nome: 'Notas Obsidian',
      escopos: ['ler_notas'],
    );
    expect(await store.salvarPlugins([plugin]), isTrue);
    expect(store.plugins().single.escopos, ['ler_notas']);

    const politica = PoliticaModeloLocal(
      preferirLocal: true,
      modeloLocal: 'modelo-pequeno',
      disponivel: true,
      permiteNuvem: false,
    );
    expect(await store.salvarPolitica(politica), isTrue);
    final lida = store.politica();
    expect(lida.preferirLocal, isTrue);
    expect(lida.modeloLocal, 'modelo-pequeno');
    expect(lida.disponivel, isTrue);
    expect(lida.permiteNuvem, isFalse);
  });

  test('lote de respostas preserva revisão item a item', () async {
    final store = await AdministracaoStore.abrir();
    var lote = criarLoteRespostas(
      id: 'l1',
      titulo: 'Convites',
      itens: [
        (destinatario: 'joao@exemplo.com', assunto: 'Reunião', corpo: 'Aceito.'),
        (destinatario: 'maria@exemplo.com', assunto: 'Proposta', corpo: 'Recuso.'),
      ],
    );
    expect(await store.salvarLotes([lote]), isTrue);
    lote = aprovarItemLote(store.lotes().single, 'item-1');
    expect(await store.salvarLotes([lote]), isTrue);
    final lido = store.lotes().single;
    expect(lido.aprovados, 1);
    expect(lido.pendentes, 1);
    expect(prepararLoteRespostas(lido).podePreparar, isFalse);
  });
}

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/aparelho.dart';
import 'package:jarvis_nova/core/historico_notificacoes.dart';
import 'package:jarvis_nova/services/historico_notificacoes_card.dart';
import 'package:jarvis_nova/services/historico_notificacoes_store.dart';
import 'package:material_ui/material_ui.dart';

ItemHistorico item(String app, String titulo, String texto,
        {String chave = '', DateTime? hora}) =>
    ItemHistorico(
      app: app,
      titulo: titulo,
      texto: texto,
      hora: hora ?? DateTime(2026, 12, 10, 12),
      chave: chave,
    );

HistoricoNotificacoesStore storeTemporario() {
  final pasta = Directory.systemTemp.createTempSync('jarvis-historico-');
  addTearDown(() => pasta.deleteSync(recursive: true));
  return HistoricoNotificacoesStore(
    File('${pasta.path}/historico.json'),
    agora: () => DateTime(2026, 12, 10, 12),
  );
}

/// A gravação do cartão é assíncrona e sai do relógio de frames: espera o
/// arquivo receber o trecho antes de conferir.
Future<void> esperarArquivo(
    WidgetTester tester, File arquivo, String trecho) async {
  await tester.runAsync(() async {
    for (var i = 0; i < 200; i++) {
      try {
        if (arquivo.readAsStringSync().contains(trecho)) return;
      } catch (_) {
        // Ainda não existe: tenta de novo.
      }
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  });
}

Future<void> abrir(
  WidgetTester tester, {
  List<ItemHistorico>? itens,
  RegrasDoHistorico? regras,
  HistoricoNotificacoesStore? store,
}) async {
  tester.view.physicalSize = const Size(500, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: HistoricoNotificacoesCard(
          itens: itens,
          regras: regras,
          store: store,
          agora: DateTime(2026, 12, 10, 12),
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('o cartão nasce em 7 dias, banco fora e vazio', (tester) async {
    await abrir(tester, itens: const [], regras: RegrasDoHistorico.padrao);

    expect(find.byKey(const ValueKey('historico-notificacoes-card')),
        findsOneWidget);
    expect(find.byKey(const ValueKey('historico-vazio')), findsOneWidget);
    final sete = tester
        .widget<ChoiceChip>(find.byKey(const ValueKey('historico-dias-7')));
    expect(sete.selected, isTrue);
    final banco = tester
        .widget<SwitchListTile>(find.byKey(const ValueKey('historico-bancos')));
    expect(banco.value, isFalse);
    expect(find.byKey(const ValueKey('historico-resumo')), findsOneWidget);
    expect(find.textContaining('0 guardada(s)'), findsOneWidget);
    expect(find.textContaining('bancos fora'), findsOneWidget);
  });

  testWidgets('escolher 14 dias grava nas regras do arquivo', (tester) async {
    final store = storeTemporario();
    await abrir(tester, store: store);

    await tester.tap(find.byKey(const ValueKey('historico-dias-14')));
    await tester.pumpAndSettle();
    await esperarArquivo(tester, store.arquivo, '"dias":14');

    expect((await store.carregarRegras()).dias, 14);
    final quatorze = tester
        .widget<ChoiceChip>(find.byKey(const ValueKey('historico-dias-14')));
    expect(quatorze.selected, isTrue);
  });

  testWidgets('ligar o banco grava e some do aviso do resumo', (tester) async {
    final store = storeTemporario();
    await abrir(tester, itens: const [], store: store);

    await tester.tap(find.byKey(const ValueKey('historico-bancos')));
    await tester.pumpAndSettle();
    await esperarArquivo(tester, store.arquivo, '"guardarBancos":true');

    expect((await store.carregarRegras()).guardarBancos, isTrue);
    expect(find.textContaining('bancos fora'), findsNothing);
  });

  testWidgets('os itens guardados aparecem e o resumo conta o dia',
      (tester) async {
    await abrir(
      tester,
      itens: [
        item('WhatsApp', 'Ana', 'chegou bem',
            chave: 'k1', hora: DateTime(2026, 12, 10, 9)),
        item('SMS', 'Mãe', 'ontem', chave: 'k2', hora: DateTime(2026, 12, 9, 9)),
      ],
      regras: RegrasDoHistorico.padrao,
    );

    expect(find.byKey(const ValueKey('historico-item-0')), findsOneWidget);
    expect(find.textContaining('Ana'), findsOneWidget);
    expect(find.textContaining('2 guardada(s)'), findsOneWidget);
    expect(find.textContaining('1 hoje'), findsOneWidget);
  });

  testWidgets('reciclar pela regra nova tira o item velho da tela',
      (tester) async {
    final store = storeTemporario();
    await abrir(
      tester,
      itens: [
        item('WhatsApp', 'Ana', 'oito dias atrás',
            chave: 'k1', hora: DateTime(2026, 12, 2, 9)),
      ],
      store: store,
    );

    await tester.tap(find.byKey(const ValueKey('historico-dias-7')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('historico-item-0')), findsNothing);
    expect(find.textContaining('0 guardada(s)'), findsOneWidget);
  });

  testWidgets('limpar apaga os itens e mantém as regras', (tester) async {
    final store = storeTemporario();
    await store.salvarRegras(const RegrasDoHistorico(dias: 30));
    await store.registrar([
      NotificacaoAparelho(
        app: 'WhatsApp',
        titulo: 'Ana',
        texto: 'chegou bem',
        hora: DateTime(2026, 12, 10, 9),
        chave: 'k1',
      ),
    ]);
    await abrir(tester, store: store);

    expect(find.byKey(const ValueKey('historico-item-0')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('historico-limpar')));
    await tester.pumpAndSettle();
    await esperarArquivo(tester, store.arquivo, '"itens":[]');

    expect(await store.carregar(), isEmpty);
    expect((await store.carregarRegras()).dias, 30);
    expect(find.byKey(const ValueKey('historico-vazio')), findsOneWidget);
  });
}

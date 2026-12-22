import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/services/documentos_android.dart';
import 'package:jarvis_nova/services/documentos_page.dart';
import 'package:jarvis_nova/services/documentos_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _ArquivosFalso implements ArquivoDocumentoStore {
  final Map<String, List<int>> arquivos = {};
  @override
  Future<bool> guardar(String id, List<int> bytes) async {
    arquivos[id] = List<int>.of(bytes);
    return true;
  }

  @override
  Future<List<int>?> ler(String id) async => arquivos[id];
  @override
  Future<void> apagar(String id) async {
    arquivos.remove(id);
  }

  @override
  Future<void> apagarTudo() async {
    arquivos.clear();
  }
}

Future<DocumentosStore> _abrirStore() async => DocumentosStore(
      await SharedPreferences.getInstance(),
      arquivos: _ArquivosFalso(),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('tela vazia explica o que importa e o limite local',
      (tester) async {
    final store = await _abrirStore();
    await tester.pumpWidget(MaterialApp(home: DocumentosPage(store: store)));
    await tester.pumpAndSettle();

    expect(find.text('Documentos locais'), findsOneWidget);
    expect(find.byKey(const ValueKey('documentos-explicacao')), findsOneWidget);
    expect(find.textContaining('Limite de 5 MB'), findsOneWidget);
    expect(find.text('Nenhum documento ainda'), findsOneWidget);
    expect(find.textContaining('PDF, DOCX, XLSX, CSV ou TXT'), findsOneWidget);
  });

  testWidgets('importa pelo seletor, abre o detalhe e apaga o documento',
      (tester) async {
    final store = await _abrirStore();
    await tester.pumpWidget(MaterialApp(
      home: DocumentosPage(
        store: store,
        escolher: () async => ResultadoEscolhaDocumento.ok(ArquivoEscolhido(
          nome: 'relatorio.txt',
          bytes: utf8.encode('Prazo: 10 dias.\nValor: 250 reais.'),
        )),
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('importar-documento')));
    await tester.pumpAndSettle();

    expect(store.listar(), hasLength(1));
    expect(find.text('relatorio.txt'), findsOneWidget);
    expect(find.textContaining('TXT · 1 trecho(s)'), findsOneWidget);

    await tester.tap(find.text('relatorio.txt'));
    await tester.pumpAndSettle();
    expect(find.text('linhas 1–2'), findsOneWidget);
    expect(find.textContaining('Prazo: 10 dias.'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('apagar-documento-relatorio.txt')));
    await tester.pumpAndSettle();
    expect(find.text('Apagar documento?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Apagar'));
    await tester.pumpAndSettle();

    expect(store.listar(), isEmpty);
    expect(find.text('Nenhum documento ainda'), findsOneWidget);
  });

  testWidgets('formato recusado mostra o motivo em vez de sumir',
      (tester) async {
    final store = await _abrirStore();
    await tester.pumpWidget(MaterialApp(
      home: DocumentosPage(
        store: store,
        escolher: () async => ResultadoEscolhaDocumento.ok(ArquivoEscolhido(
          nome: 'foto.jpg',
          bytes: const [1, 2, 3],
        )),
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('importar-documento')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('documentos-erro')), findsOneWidget);
    expect(find.textContaining('Formato não suportado'), findsOneWidget);
    expect(store.listar(), isEmpty);
  });

  testWidgets('apaga todos os documentos com confirmação', (tester) async {
    final store = await _abrirStore();
    await store.importar(
        nome: 'a.txt', bytes: utf8.encode('Documento A com texto.'));
    await store.importar(
        nome: 'b.txt', bytes: utf8.encode('Documento B com texto.'));
    await tester.pumpWidget(MaterialApp(home: DocumentosPage(store: store)));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('apagar-todos-documentos')));
    await tester.pumpAndSettle();
    expect(find.text('Apagar todos os documentos?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Apagar tudo'));
    await tester.pumpAndSettle();

    expect(store.listar(), isEmpty);
    expect(find.text('Nenhum documento ainda'), findsOneWidget);
  });

  testWidgets('planilha mostra resumo por coluna no detalhe', (tester) async {
    final store = await _abrirStore();
    await store.importar(
      nome: 'gastos.csv',
      bytes: utf8.encode('Item;Valor\nCafé;10\nPão;5\n'),
    );
    await tester.pumpWidget(MaterialApp(home: DocumentosPage(store: store)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('gastos.csv'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('documento-resumo-planilha')),
        findsOneWidget);
    expect(find.textContaining('soma 15'), findsOneWidget);
    expect(find.text('Voltar à lista'), findsOneWidget);
  });
}

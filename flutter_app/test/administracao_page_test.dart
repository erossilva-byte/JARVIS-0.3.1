import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/administracao.dart';
import 'package:jarvis_nova/services/administracao_page.dart';
import 'package:jarvis_nova/services/administracao_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<AdministracaoStore> abrir() => AdministracaoStore.abrir();

  void telaAlta(WidgetTester tester) {
    tester.view.physicalSize = const Size(800, 6000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets('pasta autorizada só entra com permissão escolhida',
      (tester) async {
    telaAlta(tester);
    final store = await abrir();
    await tester.pumpWidget(
        MaterialApp(home: AdministracaoPage(store: store)));
    await tester.pumpAndSettle();

    await tester.enterText(
        find.byKey(const ValueKey('admin-pasta-apelido')), 'Notas');
    await tester.enterText(
        find.byKey(const ValueKey('admin-pasta-caminho')), 'Cofre/Notas');
    await tester.tap(find.byKey(const ValueKey('admin-perm-resumir')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('admin-pasta-adicionar')));
    await tester.pumpAndSettle();

    final pastas = store.pastas();
    expect(pastas, hasLength(1));
    expect(pastas.single.caminho, 'Cofre/Notas');
    expect(pastas.single.permite(PermissaoPasta.ler), isTrue);
    expect(pastas.single.permite(PermissaoPasta.resumir), isTrue);
    expect(pastas.single.permite(PermissaoPasta.organizar), isFalse);
  });

  testWidgets('lote só fica pronto depois de revisar cada item', (tester) async {
    telaAlta(tester);
    final store = await abrir();
    await tester.pumpWidget(
        MaterialApp(home: AdministracaoPage(store: store)));
    await tester.pumpAndSettle();

    await tester.ensureVisible(
        find.byKey(const ValueKey('admin-lote-destinatario')));
    await tester.enterText(
        find.byKey(const ValueKey('admin-lote-destinatario')), 'joao@exemplo.com');
    await tester.enterText(
        find.byKey(const ValueKey('admin-lote-assunto')), 'Reunião');
    await tester.enterText(
        find.byKey(const ValueKey('admin-lote-corpo')), 'Aceito.');
    await tester.tap(find.byKey(const ValueKey('admin-lote-adicionar')));
    await tester.pumpAndSettle();
    expect(store.lotes().single.pendentes, 1);

    await tester.ensureVisible(
        find.byKey(const ValueKey('admin-lote-aprovar-item-1')));
    await tester.tap(find.byKey(const ValueKey('admin-lote-aprovar-item-1')));
    await tester.pumpAndSettle();
    expect(store.lotes().single.aprovados, 1);
    expect(find.textContaining('Pronto para preparar'), findsOneWidget);
    expect(find.textContaining('Nada é enviado sem o seu “sim”'), findsOneWidget);
  });

  testWidgets('cena só roda depois do confirmar', (tester) async {
    telaAlta(tester);
    final store = await abrir();
    await tester.pumpWidget(
        MaterialApp(home: AdministracaoPage(store: store)));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const ValueKey('admin-cena-nome')));
    await tester.enterText(
        find.byKey(const ValueKey('admin-cena-nome')), 'Cinema');
    await tester.enterText(
        find.byKey(const ValueKey('admin-cena-luz')), 'sala');
    await tester.tap(find.byKey(const ValueKey('admin-cena-adicionar')));
    await tester.pumpAndSettle();
    expect(store.cenas(), hasLength(1));
    final id = store.cenas().single.id;

    await tester.ensureVisible(find.byKey(ValueKey('admin-cena-pedir-$id')));
    await tester.tap(find.byKey(ValueKey('admin-cena-pedir-$id')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Nada muda sem o sim'), findsOneWidget);
    expect(find.byKey(const ValueKey('admin-cena-resultado')), findsNothing);

    await tester.ensureVisible(find.byKey(ValueKey('admin-cena-confirmar-$id')));
    await tester.tap(find.byKey(ValueKey('admin-cena-confirmar-$id')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Simulação local'), findsOneWidget);
  });

  testWidgets('plugin registrado com escopo permitido e política salva',
      (tester) async {
    telaAlta(tester);
    final store = await abrir();
    await tester.pumpWidget(
        MaterialApp(home: AdministracaoPage(store: store)));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const ValueKey('admin-plugin-id')));
    await tester.enterText(
        find.byKey(const ValueKey('admin-plugin-id')), 'notas-obsidian');
    await tester.enterText(
        find.byKey(const ValueKey('admin-plugin-nome')), 'Notas Obsidian');
    await tester.ensureVisible(
        find.byKey(const ValueKey('admin-escopo-ler_notas')));
    await tester.tap(find.byKey(const ValueKey('admin-escopo-ler_notas')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
        find.byKey(const ValueKey('admin-plugin-adicionar')));
    await tester.tap(find.byKey(const ValueKey('admin-plugin-adicionar')));
    await tester.pumpAndSettle();
    expect(store.plugins().single.id, 'notas-obsidian');
    expect(store.plugins().single.escopos, ['ler_notas']);

    await tester.ensureVisible(
        find.byKey(const ValueKey('admin-modelo-preferir')));
    await tester.tap(find.byKey(const ValueKey('admin-modelo-preferir')));
    await tester.pumpAndSettle();
    expect(store.politica().preferirLocal, isTrue);
  });
}

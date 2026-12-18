import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/aparelho.dart';
import 'package:jarvis_nova/core/triagem_notificacoes.dart';
import 'package:jarvis_nova/services/triagem_notificacoes_card.dart';
import 'package:jarvis_nova/services/triagem_notificacoes_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

NotificacaoAparelho nota(String app, String titulo, String texto) =>
    NotificacaoAparelho(
      app: app,
      titulo: titulo,
      texto: texto,
      hora: DateTime(2026, 12, 10, 12),
      chave: 'k-$app-$titulo',
      pacote: 'pkg.$app',
    );

Future<void> abrir(
  WidgetTester tester, {
  RegrasDaTriagem? regras,
  List<NotificacaoAparelho> notificacoes = const [],
}) async {
  tester.view.physicalSize = const Size(500, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: TriagemNotificacoesCard(
          regras: regras,
          notificacoes: notificacoes,
          agora: DateTime(2026, 12, 10, 12),
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('as duas regras aparecem ligadas/desligadas conforme o padrão',
      (tester) async {
    await abrir(tester);

    expect(find.byKey(const ValueKey('triagem-notificacoes-card')),
        findsOneWidget);
    expect(find.text('Modo noturno (22h–7h)'), findsOneWidget);
    expect(find.text('Falar só o urgente'), findsOneWidget);

    final noite = tester.widget<SwitchListTile>(
        find.byKey(const ValueKey('triagem-modo-noturno')));
    final soUrgente = tester.widget<SwitchListTile>(
        find.byKey(const ValueKey('triagem-so-urgente')));
    expect(noite.value, isTrue);
    expect(soUrgente.value, isFalse);
  });

  testWidgets('desligar o modo noturno grava nas preferências', (tester) async {
    await abrir(tester);

    await tester.tap(find.byKey(const ValueKey('triagem-modo-noturno')));
    await tester.pumpAndSettle();

    final salvas = await TriagemNotificacoesStore().carregar();
    expect(salvas.modoNoturno, isFalse);
  });

  testWidgets('ligar só urgente grava e aparece marcado', (tester) async {
    await abrir(tester);

    await tester.tap(find.byKey(const ValueKey('triagem-so-urgente')));
    await tester.pumpAndSettle();

    final tile = tester.widget<SwitchListTile>(
        find.byKey(const ValueKey('triagem-so-urgente')));
    expect(tile.value, isTrue);
    expect((await TriagemNotificacoesStore().carregar()).soUrgente, isTrue);
  });

  testWidgets('o resumo conta o que fala e o que cala', (tester) async {
    await abrir(tester, notificacoes: [
      nota('WhatsApp', 'Ana', 'chegou bem'),
      nota('WhatsApp', 'Ana', 'urgente, me liga'),
    ]);

    expect(find.byKey(const ValueKey('triagem-resumo')), findsOneWidget);
    expect(find.textContaining('2 para falar'), findsOneWidget);
    expect(find.textContaining('0 calada'), findsOneWidget);
  });

  testWidgets('remetente silenciado reduz o resumo', (tester) async {
    const regras = RegrasDaTriagem(remetentesSilenciados: {'Grupo'});
    await abrir(tester, regras: regras, notificacoes: [
      nota('Grupo', 'Tio', 'bom dia'),
      nota('WhatsApp', 'Ana', 'chegou bem'),
    ]);

    expect(find.textContaining('1 para falar'), findsOneWidget);
    expect(find.textContaining('1 calada'), findsOneWidget);
  });

  testWidgets('regras já carregadas não leem o armazenamento', (tester) async {
    const regras = RegrasDaTriagem(soUrgente: true, modoNoturno: false);
    await abrir(tester, regras: regras);

    expect((await TriagemNotificacoesStore().carregar()).soUrgente, isFalse,
        reason: 'nada foi gravado só por abrir o cartão');
    final tile = tester.widget<SwitchListTile>(
        find.byKey(const ValueKey('triagem-so-urgente')));
    expect(tile.value, isTrue);
  });
}

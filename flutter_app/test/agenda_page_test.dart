import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/agenda.dart';
import 'package:jarvis_nova/core/conta_google.dart';
import 'package:jarvis_nova/services/agenda_page.dart';
import 'package:jarvis_nova/services/agenda_store.dart';
import 'package:jarvis_nova/services/conta_google_store.dart';
import 'package:jarvis_nova/services/google_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _CofreGoogleFalso implements CofreGoogle {
  String? valor;

  @override
  Future<String?> ler() async => valor;

  @override
  Future<void> gravar(String v) async {
    valor = v;
  }

  @override
  Future<void> apagar() async {
    valor = null;
  }
}

ConexaoGoogle _conexaoGoogle({String email = 'maria@gmail.com'}) =>
    ConexaoGoogle(
      accessToken: 'tok-1',
      refreshToken: 'ref-1',
      expiraEm: DateTime(2026, 12, 16, 12, 0),
      escopos: escoposGoogle,
      email: email,
      conectadaEm: DateTime(2026, 12, 16, 10, 0),
    );

class _GoogleFalso extends GoogleService {
  // ignore: use_super_parameters
  _GoogleFalso({
    required this.cofre,
    SharedPreferences? prefs,
    DateTime Function()? agora,
  }) : super(
          conta: ContaGoogleStore(cofre: cofre, agora: agora),
          configuracao:
              ConfiguracaoGoogle(prefs: prefs, clienteIdAmbiente: ''),
          agora: agora,
          esperar: (_) async {},
        );

  final _CofreGoogleFalso cofre;
  Completer<ConexaoGoogle>? loginCompleter;
  int inicios = 0;
  bool revogou = false;
  bool revogarSemRede = false;

  @override
  Future<SolicitacaoDispositivo> iniciarLogin() async {
    inicios++;
    return SolicitacaoDispositivo(
      deviceCode: 'dev-1',
      userCode: 'ABCD-EFGH',
      urlVerificacao: urlVerificacaoGoogle,
      intervalo: const Duration(seconds: 1),
      expiraEm: agora.add(const Duration(minutes: 10)),
    );
  }

  @override
  Future<ConexaoGoogle> aguardarLogin(
    SolicitacaoDispositivo solicitacao, {
    bool Function()? ativo,
  }) async {
    final conexao = loginCompleter == null
        ? _conexaoGoogle()
        : await loginCompleter!.future;
    await cofre.gravar(jsonEncode(conexao.paraJson()));
    return conexao;
  }

  @override
  Future<bool> revogar() async {
    revogou = true;
    await cofre.apagar();
    return !revogarSemRede;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => EditableText.debugDeterministicCursor = true);

  final agora = DateTime(2026, 12, 16, 10, 0);

  Future<AgendaStore> abrirStore() async => AgendaStore(
        await SharedPreferences.getInstance(),
        agora: () => agora,
      );

  Future<void> abrirTela(WidgetTester tester, AgendaStore store,
      {GoogleService? google}) async {
    await tester.pumpWidget(MaterialApp(
        home: AgendaPage(
            store: store,
            agora: () => agora,
            google: google ??
                _GoogleFalso(
                  cofre: _CofreGoogleFalso(),
                  prefs: await SharedPreferences.getInstance(),
                  agora: () => agora,
                ))));
    await tester.pumpAndSettle();
  }

  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('tela vazia explica a aprovação e cria compromisso pelo formulário',
      (tester) async {
    final store = await abrirStore();
    await abrirTela(tester, store);

    expect(find.byKey(const ValueKey('agenda-explicacao')), findsOneWidget);
    expect(find.textContaining('só cria, remarca ou cancela depois do seu “sim”'),
        findsOneWidget);
    expect(find.byKey(const ValueKey('agenda-vazia')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('agenda-novo')));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('agenda-campo-titulo')), 'Reunião com Maria');
    await tester.enterText(
        find.byKey(const ValueKey('agenda-campo-quando')), '22/12/2026 15:00');
    await tester.enterText(
        find.byKey(const ValueKey('agenda-campo-pessoas')), 'Maria, João');
    await tester.tap(find.byKey(const ValueKey('agenda-salvar')));
    await tester.pumpAndSettle();

    expect(find.text('Reunião com Maria'), findsOneWidget);
    expect(find.text('terça, 22/12 às 15h'), findsOneWidget);
    expect(find.text('Com: Maria, João'), findsOneWidget);
    expect(store.listar().single.inicio, DateTime(2026, 12, 22, 15, 0));
  });

  testWidgets('data inválida mostra erro no formulário e não grava',
      (tester) async {
    final store = await abrirStore();
    await abrirTela(tester, store);

    await tester.tap(find.byKey(const ValueKey('agenda-novo')));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('agenda-campo-titulo')), 'Reunião');
    await tester.enterText(
        find.byKey(const ValueKey('agenda-campo-quando')), 'qualquer dia');
    await tester.tap(find.byKey(const ValueKey('agenda-salvar')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('agenda-form-erro')), findsOneWidget);
    expect(store.listar(), isEmpty);
  });

  testWidgets('editar e apagar compromisso, com confirmação e registro',
      (tester) async {
    final store = await abrirStore();
    final criado = await store.salvarCompromisso(Compromisso(
      id: '',
      titulo: 'Reunião com Maria',
      inicio: DateTime(2026, 12, 22, 15, 0),
      participantes: const ['Maria'],
      criadoEm: agora,
      atualizadoEm: agora,
    ));
    final id = criado.valor!.id;
    await abrirTela(tester, store);

    await tester.tap(find.byKey(ValueKey('compromisso-editar-$id')));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('agenda-campo-titulo')), 'Reunião com Ana');
    await tester.tap(find.byKey(const ValueKey('agenda-salvar')));
    await tester.pumpAndSettle();
    expect(store.listar().single.titulo, 'Reunião com Ana');
    expect(find.text('Reunião com Ana'), findsOneWidget);

    await tester.tap(find.byKey(ValueKey('compromisso-apagar-$id')));
    await tester.pumpAndSettle();
    expect(find.text('Apagar compromisso?'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('agenda-confirmar-apagar')));
    await tester.pumpAndSettle();

    expect(store.listar(), isEmpty);
    expect(find.byKey(const ValueKey('agenda-vazia')), findsOneWidget);
    expect(store.acoes().first.situacao, situacaoCancelada);
    expect(find.textContaining('cancelada · Compromisso apagado pela tela'),
        findsOneWidget);
  });

  testWidgets('registro de ações mostra o que a conversa preparou',
      (tester) async {
    final store = await abrirStore();
    await store.registrar(
      tipo: 'compromisso',
      descricao: 'Novo compromisso preparado: Reunião — terça, 22/12 às 15h',
      situacao: situacaoPreparada,
    );
    await abrirTela(tester, store);

    expect(find.text('REGISTRO DE AÇÕES'), findsOneWidget);
    expect(find.textContaining('preparada · Novo compromisso preparado'),
        findsOneWidget);
  });

  testWidgets('conexão opcional aparece sem conta e valida o ID do cliente',
      (tester) async {
    tester.view.physicalSize = const Size(600, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = await abrirStore();
    final prefs = await SharedPreferences.getInstance();
    final google = _GoogleFalso(
      cofre: _CofreGoogleFalso(),
      prefs: prefs,
      agora: () => agora,
    );
    await abrirTela(tester, store, google: google);

    expect(find.byKey(const ValueKey('google-conexao')), findsOneWidget);
    expect(find.textContaining('Não conectada.'), findsOneWidget);
    expect(find.textContaining('sem conta'), findsWidgets);
    expect(find.textContaining('opcional e grátis'), findsOneWidget);
    expect(
        find.textContaining(
            'Permissões mínimas: Ler e responder e-mails, criar rascunhos, enviar só depois do seu sim'),
        findsOneWidget);
    expect(find.byKey(const ValueKey('google-cliente-id')), findsOneWidget);

    await tester.enterText(
        find.byKey(const ValueKey('google-cliente-id')), 'abc');
    await tester.tap(find.byKey(const ValueKey('google-conectar')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('google-cliente-erro')), findsOneWidget);
    expect(find.textContaining('apps.googleusercontent.com'), findsWidgets);
    expect(google.inicios, 0);
    expect(prefs.getString(ConfiguracaoGoogle.chave), isNull);
  });

  testWidgets('conecta pelo código, mostra a conta e desconecta revogando',
      (tester) async {
    tester.view.physicalSize = const Size(600, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = await abrirStore();
    final prefs = await SharedPreferences.getInstance();
    final cofre = _CofreGoogleFalso();
    final google = _GoogleFalso(
      cofre: cofre,
      prefs: prefs,
      agora: () => agora,
    )..loginCompleter = Completer<ConexaoGoogle>();
    await abrirTela(tester, store, google: google);

    await tester.enterText(find.byKey(const ValueKey('google-cliente-id')),
        '123-abc.apps.googleusercontent.com');
    await tester.tap(find.byKey(const ValueKey('google-conectar')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('google-codigo')), findsOneWidget);
    expect(find.textContaining('ABCD-EFGH', findRichText: true),
        findsOneWidget);
    expect(
        find.textContaining('Aguardando você autorizar'), findsOneWidget);
    expect(
        prefs.getString(ConfiguracaoGoogle.chave),
        '123-abc.apps.googleusercontent.com');
    expect(cofre.valor, isNull, reason: 'nada guardado antes de autorizar');

    google.loginCompleter!.complete(_conexaoGoogle());
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('google-codigo')), findsNothing);
    expect(find.textContaining('Conectada como maria@gmail.com.'), findsOneWidget);
    expect(cofre.valor, isNotNull);

    await tester.tap(find.byKey(const ValueKey('google-desconectar')));
    await tester.pumpAndSettle();
    expect(find.text('Desconectar o Google?'), findsOneWidget);
    expect(google.revogou, isFalse);

    await tester.tap(find.byKey(const ValueKey('google-confirmar-desconectar')));
    await tester.pumpAndSettle();

    expect(google.revogou, isTrue);
    expect(cofre.valor, isNull);
    expect(find.textContaining('Não conectada.'), findsOneWidget);
    expect(store.acoes().first.situacao, situacaoCancelada);
    expect(store.acoes().first.descricao,
        contains('Conexão com o Google desconectada pela tela'));
  });

  testWidgets('desconectar sem avisar o Google ainda apaga os tokens e avisa',
      (tester) async {
    tester.view.physicalSize = const Size(600, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = await abrirStore();
    final cofre = _CofreGoogleFalso()
      ..valor = jsonEncode(_conexaoGoogle().paraJson());
    final google = _GoogleFalso(
      cofre: cofre,
      prefs: await SharedPreferences.getInstance(),
      agora: () => agora,
    )..revogarSemRede = true;
    await abrirTela(tester, store, google: google);

    expect(find.textContaining('Conectada como maria@gmail.com.'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('google-desconectar')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('google-confirmar-desconectar')));
    await tester.pumpAndSettle();

    expect(cofre.valor, isNull);
    expect(google.revogou, isTrue);
    expect(find.textContaining('Não consegui avisar o Google agora'),
        findsWidgets);
    expect(find.textContaining('Não conectada.'), findsOneWidget);
  });
}

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/agenda.dart';
import 'package:jarvis_nova/core/aparelho.dart';
import 'package:jarvis_nova/core/conta_google.dart';
import 'package:jarvis_nova/core/historico_voz.dart';
import 'package:jarvis_nova/core/palco.dart';
import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/core/documentos.dart';
import 'package:jarvis_nova/services/agenda_store.dart';
import 'package:jarvis_nova/services/anexo_arquivo.dart';
import 'package:jarvis_nova/services/conta_google_store.dart';
import 'package:jarvis_nova/services/documentos_store.dart';
import 'package:jarvis_nova/services/conversa_store.dart';
import 'package:jarvis_nova/services/google_service.dart';
import 'package:jarvis_nova/services/historico_voz_service.dart';
import 'package:jarvis_nova/services/provider_service.dart';
import 'package:jarvis_nova/services/voice_conversation_page.dart';
import 'package:jarvis_nova/services/voz_jarvis.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _agoraGoogle = DateTime(2026, 12, 16, 10, 0);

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
      expiraEm: _agoraGoogle.add(const Duration(hours: 2)),
      escopos: escoposGoogle,
      email: email,
      conectadaEm: _agoraGoogle,
    );

/// Serviço Google falso: nada sai para a rede; registra o que foi pedido.
class _GoogleFalso extends GoogleService {
  _GoogleFalso({required this.cofre})
      : super(
          conta: ContaGoogleStore(cofre: cofre, agora: () => _agoraGoogle),
          configuracao: ConfiguracaoGoogle(
              clienteIdAmbiente: '123-abc.apps.googleusercontent.com'),
          agora: () => _agoraGoogle,
          esperar: (_) async {},
        );

  final _CofreGoogleFalso cofre;
  final emails = <EmailImportante>[];
  final criados = <RascunhoEmail>[];
  final anexosCriados = <List<int>?>[];
  final enviados = <RascunhoEmail>[];
  final apagados = <String>[];
  final eventosLista = <Compromisso>[];
  final eventosCriados = <Compromisso>[];
  final eventosAtualizados = <Compromisso>[];
  final eventosCancelados = <String>[];
  bool revogou = false;
  bool falhar = false;

  void _talvezFalhar() {
    if (falhar) {
      throw const GoogleErro(
          'O Google não respondeu a tempo. Confira a conexão e tente de novo.',
          semRede: true);
    }
  }

  @override
  Future<List<EmailImportante>> emailsImportantes({DateTime? agora}) async {
    _talvezFalhar();
    return List<EmailImportante>.of(emails);
  }

  @override
  Future<String> criarRascunho(RascunhoEmail rascunho,
      {List<int>? anexoBytes}) async {
    _talvezFalhar();
    criados.add(rascunho);
    anexosCriados.add(anexoBytes);
    return 'draft-${criados.length}';
  }

  @override
  Future<String> enviarEmail(RascunhoEmail rascunho,
      {List<int>? anexoBytes}) async {
    _talvezFalhar();
    enviados.add(rascunho);
    return 'sent-${enviados.length}';
  }

  @override
  Future<void> apagarEmail(String id) async {
    _talvezFalhar();
    apagados.add(id);
  }

  @override
  Future<List<Compromisso>> eventos(DateTime inicio, DateTime fim) async {
    _talvezFalhar();
    return eventosLista
        .where((e) => !e.inicio.isBefore(inicio) && e.inicio.isBefore(fim))
        .toList();
  }

  @override
  Future<Compromisso> criarEvento(Compromisso c) async {
    _talvezFalhar();
    eventosCriados.add(c);
    return Compromisso(
      id: 'g-${eventosCriados.length}',
      titulo: c.titulo,
      inicio: c.inicio,
      duracaoMinutos: c.duracaoMinutos,
      participantes: c.participantes,
      local: c.local,
      notas: c.notas,
      criadoEm: c.criadoEm,
      atualizadoEm: c.atualizadoEm,
    );
  }

  @override
  Future<Compromisso> atualizarEvento(Compromisso c) async {
    _talvezFalhar();
    eventosAtualizados.add(c);
    return c;
  }

  @override
  Future<void> cancelarEvento(String id) async {
    _talvezFalhar();
    eventosCancelados.add(id);
  }

  @override
  Future<bool> revogar() async {
    revogou = true;
    await cofre.apagar();
    return true;
  }
}

class _VozFalsa extends VozJarvis {
  final falas = <String>[];
  @override
  Future<bool> falar(String texto, {Persona persona = personaPadrao}) async {
    falas.add(texto);
    return true;
  }

  @override
  Future<void> parar() async {}
}

class _CofreVazio implements SecretStore {
  @override
  Future<String?> read(String key) async => null;
  @override
  Future<void> write(String key, String value) async {}
  @override
  Future<void> delete(String key) async {}
}

class _ProvedorFalso extends ProviderService {
  _ProvedorFalso({this.resposta}) : super(secrets: _CofreVazio());
  final String? resposta;
  int chamadas = 0;

  @override
  Future<AiProvider?> firstConfiguredProvider() async => aiProviders.first;

  @override
  Future<RespostaIA> completeWithFallback(
    List<Map<String, String>> messages, {
    String? preferidoId,
  }) async {
    chamadas++;
    final texto = resposta;
    if (texto == null) {
      throw const ProviderException(
          'Nenhum provedor de IA está configurado. Cadastre uma chave.');
    }
    return RespostaIA(texto: texto, provedor: aiProviders.first);
  }

  @override
  Stream<String> streamComplete(
      String providerId, List<Map<String, String>> messages) async* {
    final texto = resposta;
    if (texto == null) {
      throw const ProviderException(
          'Nenhum provedor de IA está configurado. Cadastre uma chave.');
    }
    yield texto;
  }
}

class _HistoricoFalso implements HistoricoVozGateway {
  final registros = <Map<String, Object?>>[];
  @override
  Future<List<RegistroExecucao>> carregar() async => const [];
  @override
  Future<bool> limpar() async => true;
  @override
  Future<bool> registrar({
    required String pedido,
    required String acao,
    required bool ok,
    required String mensagem,
    required OrigemExecucao origem,
  }) async {
    registros.add({'pedido': pedido, 'acao': acao, 'ok': ok});
    return true;
  }
}

typedef _ChamadaEmail = ({
  String destinatario,
  String assunto,
  String corpo,
});

typedef _ChamadaAnexo = ({
  String destinatario,
  String assunto,
  String corpo,
  String anexoCaminho,
  String anexoNome,
  String anexoMime,
});

/// Guarda os arquivos originais em memória, sem tocar no aparelho.
class _ArquivosDocFalso implements ArquivoDocumentoStore {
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

/// Escreve o anexo temporário em memória e devolve um caminho de mentira.
class _AnexoArquivoFalso implements AnexoArquivo {
  final Map<String, List<int>> preparados = {};
  int _proximo = 1;

  @override
  Future<String?> preparar({
    required String nome,
    required List<int> bytes,
  }) async {
    final caminho = '/tmp/anexos/${_proximo++}_$nome';
    preparados[caminho] = List<int>.of(bytes);
    return caminho;
  }

  @override
  Future<void> limpar() async {
    preparados.clear();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ConversaStore.reiniciarSessaoParaTeste();
  });

  final agora = DateTime(2026, 12, 16, 10, 0);
  final chamadas = <_ChamadaEmail>[];
  final chamadasAnexo = <_ChamadaAnexo>[];

  Future<AgendaStore> abrirStore() async => AgendaStore(
        await SharedPreferences.getInstance(),
        agora: () => agora,
      );

  Future<void> abrirConversa(
    WidgetTester tester,
    AgendaStore store,
    String comando, {
    String? resposta,
    GoogleService? google,
    DocumentosStore? documentos,
    _AnexoArquivoFalso? anexos,
    _ProvedorFalso? provedor,
    Future<List<ItemPalco>> Function()? noticias,
    Future<String> Function()? abertura,
  }) async {
    chamadas.clear();
    chamadasAnexo.clear();
    final servicoGoogle = google ?? _GoogleFalso(cofre: _CofreGoogleFalso());
    tester.view.physicalSize = const Size(600, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
      home: VoiceConversationPage(
        initialCommand: comando,
        voz: _VozFalsa(),
        historico: _HistoricoFalso(),
        agenda: store,
        agora: () => agora,
        comporEmail: ({
          required String destinatario,
          required String assunto,
          required String corpo,
        }) async {
          chamadas.add(
              (destinatario: destinatario, assunto: assunto, corpo: corpo));
          return const ResultadoAparelho(
            ok: true,
            mensagem:
                'E-mail preparado no app de e-mail. Confira e toque em Enviar — o JARVIS não envia sozinho.',
          );
        },
        comporEmailComAnexo: ({
          required String destinatario,
          required String assunto,
          required String corpo,
          required String anexoCaminho,
          required String anexoNome,
          required String anexoMime,
        }) async {
          chamadasAnexo.add((
            destinatario: destinatario,
            assunto: assunto,
            corpo: corpo,
            anexoCaminho: anexoCaminho,
            anexoNome: anexoNome,
            anexoMime: anexoMime,
          ));
          return const ResultadoAparelho(
            ok: true,
            mensagem:
                'E-mail com anexo preparado no app de e-mail. Confira e toque em Enviar — o JARVIS não envia sozinho.',
          );
        },
        anexos: anexos ?? _AnexoArquivoFalso(),
        documentos: documentos,
        google: servicoGoogle,
        noticias: noticias,
        abertura: abertura,
        provedor: provedor ?? _ProvedorFalso(resposta: resposta),
      ),
    ));
    await tester.pump();
    for (var i = 0; i < 15; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> enviar(WidgetTester tester, String texto) async {
    await tester.enterText(find.byType(TextField).first, texto);
    await tester.pump();
    await tester.tap(find.byTooltip('Enviar mensagem'));
    await tester.pump();
    for (var i = 0; i < 15; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Future<AgendaStore> storeCom(Compromisso c) async {
    final store = await abrirStore();
    await store.salvarCompromisso(c);
    return store;
  }

  Future<DocumentosStore> documentosCom(
    List<({String nome, String texto})> docs, {
    _ArquivosDocFalso? arquivos,
  }) async {
    final store = DocumentosStore(
      await SharedPreferences.getInstance(),
      arquivos: arquivos ?? _ArquivosDocFalso(),
    );
    for (var i = 0; i < docs.length; i++) {
      final r = await store.importar(
        nome: docs[i].nome,
        bytes: utf8.encode(docs[i].texto),
        agora: DateTime(2026, 12, 10, 10, i),
      );
      expect(r.ok, isTrue, reason: r.erro);
    }
    return store;
  }

  testWidgets('pergunta antes de salvar e só cria depois do “sim”',
      (tester) async {
    final store = await abrirStore();
    await abrirConversa(
        tester, store, 'marque reunião com Maria na terça às 15h');

    expect(find.byKey(const ValueKey('aprovacao-pendente')), findsOneWidget);
    expect(find.textContaining('Confirma?'), findsOneWidget);
    expect(find.textContaining('Reunião'), findsWidgets);
    expect(find.textContaining('terça, 22/12 às 15h'), findsWidgets);
    expect(find.textContaining('Com: Maria'), findsWidgets);
    expect(store.listar(), isEmpty);

    await enviar(tester, 'sim');

    final salvo = store.listar().single;
    expect(salvo.titulo, 'Reunião');
    expect(salvo.inicio, DateTime(2026, 12, 22, 15, 0));
    expect(salvo.participantes, ['Maria']);
    expect(find.byKey(const ValueKey('aprovacao-pendente')), findsNothing);
    expect(find.textContaining('Compromisso salvo'), findsWidgets);
    final situacoes = store.acoes().map((r) => r.situacao).toList();
    expect(situacoes, contains(situacaoPreparada));
    expect(situacoes, contains(situacaoConfirmada));
    expect(situacoes, contains(situacaoExecutada));
  });

  testWidgets('“não” cancela sem salvar e registra o cancelamento',
      (tester) async {
    final store = await abrirStore();
    await abrirConversa(
        tester, store, 'marque reunião com Maria na sexta às 10h');

    await enviar(tester, 'não');

    expect(store.listar(), isEmpty);
    expect(find.byKey(const ValueKey('aprovacao-pendente')), findsNothing);
    expect(find.textContaining('Cancelado. Nada foi salvo'), findsOneWidget);
    expect(store.acoes().first.situacao, situacaoCancelada);
  });

  testWidgets('assunto novo descarta a pendência sem salvar', (tester) async {
    final store = await abrirStore();
    await abrirConversa(
        tester, store, 'marque reunião com Maria na sexta às 10h');

    await enviar(tester, 'qual é a capital da França?');

    expect(store.listar(), isEmpty);
    expect(find.byKey(const ValueKey('aprovacao-pendente')), findsNothing);
    final descartado = store.acoes().first;
    expect(descartado.situacao, situacaoCancelada);
    expect(descartado.descricao, contains('Descartado por assunto novo'));
  });

  testWidgets('consulta responde o que tenho amanhã pelo armazenamento local',
      (tester) async {
    final store = await storeCom(Compromisso(
      id: '',
      titulo: 'Consulta médica',
      inicio: DateTime(2026, 12, 17, 9, 0),
      participantes: const ['Dra. Ana'],
      criadoEm: agora,
      atualizadoEm: agora,
    ));
    await abrirConversa(tester, store, 'o que tenho amanhã?');

    expect(find.textContaining('Compromissos de amanhã (1)'), findsOneWidget);
    expect(find.textContaining('Consulta médica'), findsWidgets);
    expect(find.textContaining('quinta, 17/12 às 9h'), findsWidgets);
    expect(store.acoes().first.situacao, situacaoLida);
  });

  testWidgets('remarcar mostra de/para e só altera depois do “sim”',
      (tester) async {
    final store = await storeCom(Compromisso(
      id: '',
      titulo: 'Reunião',
      inicio: DateTime(2026, 12, 22, 15, 0),
      participantes: const ['Maria'],
      criadoEm: agora,
      atualizadoEm: agora,
    ));
    await abrirConversa(
        tester, store, 'remarque a reunião com Maria para quinta às 10h');

    expect(find.byKey(const ValueKey('aprovacao-pendente')), findsOneWidget);
    expect(find.textContaining('De: terça, 22/12 às 15h'), findsWidgets);
    expect(find.textContaining('Para: quinta, 17/12 às 10h'), findsWidgets);
    expect(store.listar().single.inicio, DateTime(2026, 12, 22, 15, 0));

    await enviar(tester, 'sim');

    expect(store.listar().single.inicio, DateTime(2026, 12, 17, 10, 0));
    expect(find.textContaining('Compromisso remarcado para'), findsWidgets);
  });

  testWidgets('cancelar pergunta antes e só apaga depois do “sim”',
      (tester) async {
    final store = await storeCom(Compromisso(
      id: '',
      titulo: 'Reunião',
      inicio: DateTime(2026, 12, 22, 15, 0),
      participantes: const ['Maria'],
      criadoEm: agora,
      atualizadoEm: agora,
    ));
    await abrirConversa(tester, store, 'cancele a reunião com Maria');

    expect(find.textContaining('Cancelar “Reunião”'), findsWidgets);
    expect(store.listar(), hasLength(1));

    await enviar(tester, 'sim');

    expect(store.listar(), isEmpty);
    expect(find.textContaining('Compromisso cancelado'), findsWidgets);
  });

  testWidgets('e-mail com endereço só abre o app depois do “sim”',
      (tester) async {
    final store = await abrirStore();
    await abrirConversa(tester, store,
        'responda para maria@exemplo.com dizendo que aceito a reunião');

    expect(find.textContaining('Para: maria@exemplo.com'), findsWidgets);
    expect(find.textContaining('Assunto: Resposta'), findsWidgets);
    expect(find.textContaining('Aceito a reunião.'), findsWidgets);
    expect(chamadas, isEmpty);

    await enviar(tester, 'sim');

    expect(chamadas, hasLength(1));
    expect(chamadas.single.destinatario, 'maria@exemplo.com');
    expect(chamadas.single.assunto, 'Resposta');
    expect(chamadas.single.corpo, 'Aceito a reunião.');
    expect(find.textContaining('O JARVIS não envia sozinho'), findsWidgets);
    expect(store.acoes().first.situacao, situacaoExecutada);
  });

  testWidgets('e-mail só com nome pergunta o endereço e confirma no botão',
      (tester) async {
    final store = await abrirStore();
    await abrirConversa(
        tester, store, 'responda ao João dizendo que aceito a reunião');
    expect(find.textContaining('Não tenho o e-mail de “João”'), findsOneWidget);
    expect(chamadas, isEmpty);

    await enviar(tester, 'joao@exemplo.com');
    expect(find.textContaining('Para: João <joao@exemplo.com>'), findsWidgets);
    expect(chamadas, isEmpty);

    await tester.tap(find.byKey(const ValueKey('confirmar-acao-pendente')));
    await tester.pump();
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }

    expect(chamadas, hasLength(1));
    expect(chamadas.single.destinatario, 'joao@exemplo.com');
    expect(chamadas.single.corpo, 'Aceito a reunião.');
    expect(find.byKey(const ValueKey('aprovacao-pendente')), findsNothing);
  });

  // ------------------------------------------------ conexão opcional Google

  Future<_GoogleFalso> googleConectado() async {
    final cofre = _CofreGoogleFalso()
      ..valor = jsonEncode(_conexaoGoogle().paraJson());
    return _GoogleFalso(cofre: cofre);
  }

  testWidgets('resumo de e-mails com conta conectada lista o que cada um quer',
      (tester) async {
    final store = await abrirStore();
    final google = await googleConectado();
    google.emails.addAll(const [
      EmailImportante(
        remetente: 'Maria Silva',
        emailRemetente: 'maria@exemplo.com',
        assunto: 'Reunião de quinta',
        resumo: 'Você pode confirmar?',
        pedeResposta: true,
      ),
      EmailImportante(
        remetente: 'Loja',
        assunto: 'Novidades',
        resumo: 'Ofertas da semana',
      ),
    ]);
    await abrirConversa(tester, store, 'resuma os e-mails importantes de hoje',
        google: google);

    expect(find.textContaining('E-mails importantes hoje (16/12) (2):'),
        findsOneWidget);
    expect(
        find.textContaining(
            'Maria Silva <maria@exemplo.com> — Reunião de quinta'),
        findsOneWidget);
    expect(find.textContaining('Você pode confirmar?'), findsOneWidget);
    expect(find.textContaining('Pedem resposta: Maria Silva.'), findsOneWidget);
    expect(store.acoes().first.situacao, situacaoLida);
    expect(store.acoes().first.descricao, contains('2 encontrado(s) no Gmail'));
  });

  testWidgets('sem conta conectada, resumo explica a opção e mantém o local',
      (tester) async {
    final store = await abrirStore();
    final google = _GoogleFalso(cofre: _CofreGoogleFalso());
    await abrirConversa(tester, store, 'resuma os e-mails importantes de hoje',
        google: google);

    expect(find.textContaining('não está conectada'), findsOneWidget);
    expect(find.textContaining('opcional e gratuita'), findsOneWidget);
    expect(
        find.textContaining('responda ao João dizendo que…'), findsOneWidget);
    expect(find.textContaining('E-mails importantes hoje'), findsNothing);
  });

  testWidgets(
      'com conta conectada, e-mail vira rascunho no Gmail só após “sim”',
      (tester) async {
    final store = await abrirStore();
    final google = await googleConectado();
    await abrirConversa(tester, store,
        'responda para maria@exemplo.com dizendo que aceito a reunião',
        google: google);

    expect(find.textContaining('Para: maria@exemplo.com'), findsWidgets);
    expect(find.textContaining('Assunto: Resposta'), findsWidgets);
    expect(find.textContaining('rascunho é criado no Gmail'), findsWidgets);
    expect(google.criados, isEmpty);
    expect(chamadas, isEmpty,
        reason: 'app de e-mail não abre com conta Google');

    await enviar(tester, 'sim');

    expect(google.criados, hasLength(1));
    expect(google.criados.single.email, 'maria@exemplo.com');
    expect(google.criados.single.assunto, 'Resposta');
    expect(google.criados.single.corpo, 'Aceito a reunião.');
    expect(chamadas, isEmpty);
    expect(
        find.textContaining('Rascunho criado no Gmail para maria@exemplo.com'),
        findsWidgets);
    expect(find.textContaining('o JARVIS não enviou nada'), findsWidgets);
    expect(store.acoes().first.situacao, situacaoExecutada);
  });

  testWidgets('com conta conectada, enviar e-mail só manda depois do “sim”',
      (tester) async {
    final store = await abrirStore();
    final google = await googleConectado();
    await abrirConversa(tester, store,
        'envie um e-mail para maria@exemplo.com dizendo que aceito a reunião',
        google: google);

    expect(find.textContaining('Para: maria@exemplo.com'), findsWidgets);
    expect(find.textContaining('é enviado agora pelo Gmail'), findsWidgets);
    expect(google.enviados, isEmpty, reason: 'não pode enviar antes do sim');
    expect(google.criados, isEmpty);

    await enviar(tester, 'sim');

    expect(google.enviados, hasLength(1));
    expect(google.enviados.single.email, 'maria@exemplo.com');
    expect(google.enviados.single.corpo, 'Aceito a reunião.');
    expect(google.criados, isEmpty);
    expect(chamadas, isEmpty);
    expect(find.textContaining('E-mail enviado para maria@exemplo.com'),
        findsWidgets);
    expect(store.acoes().first.situacao, situacaoExecutada);
  });

  testWidgets(
      'com conta conectada, apagar e-mail move para a lixeira só após “sim”',
      (tester) async {
    final store = await abrirStore();
    final google = await googleConectado();
    google.emails.add(const EmailImportante(
      id: 'm1',
      remetente: 'Maria Silva',
      emailRemetente: 'maria@exemplo.com',
      assunto: 'Proposta de contrato',
    ));
    await abrirConversa(tester, store, 'apague o e-mail da Maria',
        google: google);

    expect(find.textContaining('mover para a lixeira'), findsWidgets);
    expect(find.textContaining('Proposta de contrato'), findsWidgets);
    expect(google.apagados, isEmpty, reason: 'não pode apagar antes do sim');

    await enviar(tester, 'sim');

    expect(google.apagados, ['m1']);
    expect(find.textContaining('movido para a lixeira do Gmail'), findsWidgets);
    expect(store.acoes().first.situacao, situacaoExecutada);
  });

  testWidgets('abrir o chat mostra o alerta de abertura uma vez',
      (tester) async {
    final store = await abrirStore();
    await abrirConversa(tester, store, '',
        abertura: () async =>
            'Você tem 1 e-mail novo desde a última vez que abriu o JARVIS:\n'
            '• Maria <maria@exemplo.com> — Proposta\n\n'
            'Notícias recentes agora:\n• Manchete de teste — Portal');
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.textContaining('Você tem 1 e-mail novo'), findsWidgets);
    expect(find.textContaining('Manchete de teste'), findsWidgets);
    expect(chamadas, isEmpty, reason: 'abertura não abre app de e-mail');
  });

  testWidgets('“quais as notícias de hoje?” responde com as manchetes recentes',
      (tester) async {
    final store = await abrirStore();
    await abrirConversa(tester, store, 'quais as notícias de hoje?',
        noticias: () async => [
              const ItemPalco(
                  tipo: TipoPalco.noticia,
                  titulo: 'Manchete recente de teste',
                  url: 'https://exemplo.com/n',
                  fonte: 'Portal de teste',
                  detalhe: 'há 1 hora'),
            ]);

    expect(find.textContaining('Notícias recentes'), findsWidgets);
    expect(find.textContaining('Manchete recente de teste'), findsWidgets);
    expect(find.textContaining('Portal de teste'), findsWidgets);
  });

  testWidgets('pedido de notícias com tema não é roubado pelo resumo geral',
      (tester) async {
    final store = await abrirStore();
    await abrirConversa(tester, store, 'quais as notícias sobre a inflação?',
        noticias: () async => [
              const ItemPalco(
                  tipo: TipoPalco.noticia,
                  titulo: 'Manchete que não devia aparecer',
                  url: 'https://exemplo.com/x'),
            ]);
    // A frase não é pedido geral: segue para o palco (não responde o resumo).
    expect(
        find.textContaining('Manchete que não devia aparecer'), findsNothing);
  });

  testWidgets(
      'com conta conectada, marcar reunião cria no Google só após “sim”',
      (tester) async {
    final store = await abrirStore();
    final google = await googleConectado();
    await abrirConversa(
        tester, store, 'marque reunião com Maria na terça às 15h',
        google: google);

    expect(find.textContaining('Onde: Google Agenda'), findsWidgets);
    expect(find.textContaining('Nada é salvo no Google Agenda sem o seu sim.'),
        findsWidgets);
    expect(google.eventosCriados, isEmpty);
    expect(store.listar(), isEmpty);

    await enviar(tester, 'sim');

    expect(google.eventosCriados, hasLength(1));
    expect(google.eventosCriados.single.titulo, 'Reunião');
    expect(google.eventosCriados.single.inicio, DateTime(2026, 12, 22, 15, 0));
    expect(google.eventosCriados.single.participantes, ['Maria']);
    expect(store.listar(), isEmpty, reason: 'agenda local não é tocada');
    expect(find.textContaining('Evento criado no Google Agenda'), findsWidgets);
    final situacoes = store.acoes().map((r) => r.situacao).toList();
    expect(situacoes, contains(situacaoPreparada));
    expect(situacoes, contains(situacaoConfirmada));
    expect(situacoes, contains(situacaoExecutada));
  });

  testWidgets('com conta conectada, consulta mostra os eventos do Google',
      (tester) async {
    final store = await abrirStore();
    final google = await googleConectado();
    google.eventosLista.add(Compromisso(
      id: 'ev-1',
      titulo: 'Consulta médica',
      inicio: DateTime(2026, 12, 17, 9, 0),
      participantes: const ['Dra. Ana'],
      criadoEm: agora,
      atualizadoEm: agora,
    ));
    await abrirConversa(tester, store, 'o que tenho amanhã?', google: google);

    expect(find.textContaining('Compromissos de amanhã (1)'), findsOneWidget);
    expect(find.textContaining('Consulta médica'), findsWidgets);
    expect(find.textContaining('quinta, 17/12 às 9h'), findsWidgets);
    expect(find.textContaining('Fonte: Google Agenda.'), findsWidgets);
    expect(store.acoes().first.descricao,
        contains('Consulta no Google Agenda (amanhã): 1 evento(s)'));
  });

  testWidgets('com conta conectada, remarcar e cancelar evento pedem “sim”',
      (tester) async {
    final store = await abrirStore();
    Compromisso reuniao() => Compromisso(
          id: 'ev-1',
          titulo: 'Reunião',
          inicio: DateTime(2026, 12, 22, 15, 0),
          participantes: const ['Maria'],
          criadoEm: agora,
          atualizadoEm: agora,
        );

    final google = await googleConectado();
    google.eventosLista.add(reuniao());
    await abrirConversa(
        tester, store, 'remarque a reunião com Maria para quinta às 10h',
        google: google);

    expect(find.textContaining('Remarcar no Google Agenda “Reunião”'),
        findsWidgets);
    expect(find.textContaining('De: terça, 22/12 às 15h'), findsWidgets);
    expect(find.textContaining('Para: quinta, 17/12 às 10h'), findsWidgets);
    expect(google.eventosAtualizados, isEmpty);

    await enviar(tester, 'sim');

    expect(google.eventosAtualizados, hasLength(1));
    expect(google.eventosAtualizados.single.id, 'ev-1');
    expect(
        google.eventosAtualizados.single.inicio, DateTime(2026, 12, 17, 10, 0));
    expect(
        find.textContaining('Evento remarcado no Google Agenda'), findsWidgets);
  });

  testWidgets('com conta conectada, “não” cancela o cancelamento do evento',
      (tester) async {
    final store = await abrirStore();
    final google = await googleConectado();
    google.eventosLista.add(Compromisso(
      id: 'ev-1',
      titulo: 'Reunião',
      inicio: DateTime(2026, 12, 22, 15, 0),
      participantes: const ['Maria'],
      criadoEm: agora,
      atualizadoEm: agora,
    ));
    await abrirConversa(tester, store, 'cancele a reunião com Maria',
        google: google);
    expect(find.textContaining('Cancelar no Google Agenda “Reunião”'),
        findsWidgets);
    expect(google.eventosCancelados, isEmpty);

    await enviar(tester, 'não');

    expect(google.eventosCancelados, isEmpty);
    expect(find.textContaining('Cancelado. Nada foi salvo'), findsOneWidget);
  });

  testWidgets('com conta conectada, cancelar apaga o evento só depois do “sim”',
      (tester) async {
    final store = await abrirStore();
    final google = await googleConectado();
    google.eventosLista.add(Compromisso(
      id: 'ev-1',
      titulo: 'Reunião',
      inicio: DateTime(2026, 12, 22, 15, 0),
      participantes: const ['Maria'],
      criadoEm: agora,
      atualizadoEm: agora,
    ));
    await abrirConversa(tester, store, 'cancele a reunião com Maria',
        google: google);
    expect(google.eventosCancelados, isEmpty);

    await enviar(tester, 'sim');

    expect(google.eventosCancelados, ['ev-1']);
    expect(
        find.textContaining('Evento cancelado no Google Agenda'), findsWidgets);
  });

  testWidgets('desconectar o Google pede confirmação e apaga os tokens',
      (tester) async {
    final store = await abrirStore();
    final google = await googleConectado();
    await abrirConversa(tester, store, 'desconecte o Gmail', google: google);

    expect(find.textContaining('Desconectar a conta Google (maria@gmail.com)'),
        findsWidgets);
    expect(find.textContaining('Nada é apagado sem o seu sim'), findsWidgets);
    expect(google.revogou, isFalse);
    expect(google.cofre.valor, isNotNull);

    await enviar(tester, 'sim');

    expect(google.revogou, isTrue);
    expect(google.cofre.valor, isNull);
    expect(find.textContaining('Google desconectado'), findsWidgets);
    expect(store.acoes().first.situacao, situacaoExecutada);
  });

  testWidgets('desconectar sem conta conectada avisa que não há nada a revogar',
      (tester) async {
    final store = await abrirStore();
    final google = _GoogleFalso(cofre: _CofreGoogleFalso());
    await abrirConversa(tester, store, 'desconecte o Gmail', google: google);

    expect(find.textContaining('Nenhuma conta Google está conectada'),
        findsOneWidget);
    expect(google.revogou, isFalse);
  });

  testWidgets('falha ao ler e-mails do Google é mostrada sem inventar resumo',
      (tester) async {
    final store = await abrirStore();
    final google = await googleConectado()
      ..falhar = true;
    await abrirConversa(tester, store, 'resuma os e-mails importantes de hoje',
        google: google);
    expect(
        find.textContaining('O Google não respondeu a tempo'), findsOneWidget);
    expect(find.textContaining('E-mails importantes hoje'), findsNothing);
  });

  testWidgets('falha ao criar evento no Google não salva nem finge sucesso',
      (tester) async {
    final store = await abrirStore();
    final google = await googleConectado()
      ..falhar = true;
    await abrirConversa(
        tester, store, 'marque reunião com Maria na terça às 15h',
        google: google);
    await enviar(tester, 'sim');
    expect(google.eventosCriados, isEmpty);
    expect(store.listar(), isEmpty);
    expect(find.textContaining('O Google não respondeu a tempo'), findsWidgets);
    expect(store.acoes().first.situacao, situacaoConfirmada);
  });

  // ------------------------------------------ anexo de documento no e-mail

  testWidgets(
      'sem conta: anexo só abre o app de e-mail com o arquivo depois do “sim”',
      (tester) async {
    final store = await abrirStore();
    final docs = await documentosCom([
      (
        nome: 'proposta.txt',
        texto: 'Proposta comercial com valor de 100 reais.'
      ),
    ]);
    final anexos = _AnexoArquivoFalso();
    await abrirConversa(tester, store,
        'responda para maria@exemplo.com dizendo que segue a proposta, anexe a proposta.txt',
        documentos: docs, anexos: anexos);

    expect(find.textContaining('Para: maria@exemplo.com'), findsWidgets);
    expect(find.textContaining('Anexo: proposta.txt'), findsWidgets);
    expect(find.textContaining('Segue a proposta.'), findsWidgets);
    expect(chamadas, isEmpty);
    expect(chamadasAnexo, isEmpty);
    expect(anexos.preparados, isEmpty);

    await enviar(tester, 'sim');

    expect(chamadasAnexo, hasLength(1));
    expect(chamadas, isEmpty);
    final chamada = chamadasAnexo.single;
    expect(chamada.destinatario, 'maria@exemplo.com');
    expect(chamada.assunto, 'Resposta');
    expect(chamada.corpo, 'Segue a proposta.');
    expect(chamada.anexoNome, 'proposta.txt');
    expect(chamada.anexoMime, 'text/plain');
    expect(anexos.preparados[chamada.anexoCaminho],
        utf8.encode('Proposta comercial com valor de 100 reais.'));
    expect(find.textContaining('E-mail com anexo preparado'), findsWidgets);
    expect(store.acoes().first.situacao, situacaoExecutada);
  });

  testWidgets(
      'anexo depois do rascunho pronto mantém a aprovação e só sai no “sim”',
      (tester) async {
    final store = await abrirStore();
    final docs = await documentosCom([
      (
        nome: 'proposta.txt',
        texto: 'Proposta comercial com valor de 100 reais.'
      ),
    ]);
    await abrirConversa(tester, store,
        'responda para maria@exemplo.com dizendo que aceito a reunião',
        documentos: docs);
    expect(find.textContaining('Anexo:'), findsNothing);
    expect(chamadas, isEmpty);
    expect(chamadasAnexo, isEmpty);

    await enviar(tester, 'anexe a proposta.txt');

    expect(find.textContaining('Anexo adicionado: proposta.txt'), findsWidgets);
    expect(find.textContaining('Anexo: proposta.txt'), findsWidgets);
    expect(find.textContaining('Aceito a reunião.'), findsWidgets);
    expect(find.byKey(const ValueKey('aprovacao-pendente')), findsOneWidget);
    expect(chamadas, isEmpty);
    expect(chamadasAnexo, isEmpty);

    await enviar(tester, 'sim');

    expect(chamadasAnexo, hasLength(1));
    expect(chamadasAnexo.single.anexoNome, 'proposta.txt');
    expect(chamadasAnexo.single.corpo, 'Aceito a reunião.');
    expect(chamadas, isEmpty);
  });

  testWidgets(
      'com conta conectada, anexo vai no rascunho do Gmail só depois do “sim”',
      (tester) async {
    final store = await abrirStore();
    final docs = await documentosCom([
      (
        nome: 'proposta.txt',
        texto: 'Proposta comercial com valor de 100 reais.'
      ),
    ]);
    final google = await googleConectado();
    await abrirConversa(tester, store,
        'responda para maria@exemplo.com dizendo que segue a proposta, anexe a proposta.txt',
        google: google, documentos: docs);

    expect(find.textContaining('Anexo: proposta.txt'), findsWidgets);
    expect(google.criados, isEmpty);
    expect(google.anexosCriados, isEmpty);
    expect(chamadas, isEmpty);

    await enviar(tester, 'sim');

    expect(google.criados, hasLength(1));
    expect(google.criados.single.anexo?.nome, 'proposta.txt');
    expect(google.anexosCriados.single,
        utf8.encode('Proposta comercial com valor de 100 reais.'));
    expect(chamadas, isEmpty);
    expect(chamadasAnexo, isEmpty);
    expect(find.textContaining('Anexo: proposta.txt.'), findsWidgets);
    expect(find.textContaining('o JARVIS não enviou nada'), findsWidgets);
    expect(store.acoes().first.situacao, situacaoExecutada);
  });

  testWidgets(
      'documento sem arquivo original prepara o e-mail sem anexo e avisa',
      (tester) async {
    final store = await abrirStore();
    final docs = DocumentosStore(
      await SharedPreferences.getInstance(),
      arquivos: _ArquivosDocFalso(),
    );
    await docs.salvar(DocumentoLocal(
      id: 'antigo',
      nome: 'antigo.txt',
      formato: 'txt',
      tamanhoBytes: 20,
      criadoEm: DateTime(2026, 11, 1),
      trechos: const [
        TrechoDocumento(numero: 1, rotulo: 'trecho 1', texto: 'Texto antigo.'),
      ],
    ));
    await abrirConversa(tester, store,
        'responda para maria@exemplo.com dizendo que segue o resumo, anexe o antigo.txt',
        documentos: docs);

    expect(
        find.textContaining('não está guardado neste aparelho'), findsWidgets);
    expect(find.textContaining('Anexo: '), findsNothing);
    expect(find.byKey(const ValueKey('aprovacao-pendente')), findsOneWidget);

    await enviar(tester, 'sim');
    expect(chamadas, hasLength(1));
    expect(chamadasAnexo, isEmpty);
  });

  testWidgets('anexo sem e-mail preparado explica o passo e não abre nada',
      (tester) async {
    final store = await abrirStore();
    await abrirConversa(tester, store, 'anexe o contrato.pdf',
        documentos: await documentosCom(const []));
    expect(
        find.textContaining(
            'Para anexar um documento, primeiro prepare o e-mail'),
        findsWidgets);
    expect(find.byKey(const ValueKey('aprovacao-pendente')), findsNothing);
    expect(chamadas, isEmpty);
    expect(chamadasAnexo, isEmpty);
  });

  testWidgets('anexo com nome errado ou ambíguo não escolhe no chute',
      (tester) async {
    final store = await abrirStore();
    final docs = await documentosCom([
      (
        nome: 'proposta.txt',
        texto: 'Proposta comercial com valor de 100 reais.'
      ),
      (nome: 'contrato.txt', texto: 'Contrato de prestação de serviços.'),
    ]);
    await abrirConversa(tester, store,
        'responda para maria@exemplo.com dizendo que aceito a reunião',
        documentos: docs);

    await enviar(tester, 'anexe o relatorio.pdf');
    expect(find.textContaining('Não achei'), findsWidgets);
    expect(find.textContaining('O e-mail continua preparado, sem anexo.'),
        findsWidgets);
    expect(find.byKey(const ValueKey('aprovacao-pendente')), findsOneWidget);

    await enviar(tester, 'anexe o documento');
    expect(find.textContaining('Tenho mais de um documento parecido'),
        findsWidgets);
    expect(find.byKey(const ValueKey('aprovacao-pendente')), findsOneWidget);
    expect(chamadas, isEmpty);
    expect(chamadasAnexo, isEmpty);

    await enviar(tester, 'anexe o contrato');
    expect(find.textContaining('Anexo: contrato.txt'), findsWidgets);
    await enviar(tester, 'sim');
    expect(chamadasAnexo, hasLength(1));
    expect(chamadasAnexo.single.anexoNome, 'contrato.txt');
  });

  // -------------------------------------- sugestão de resposta (Fase 3)

  final emailJoao = EmailImportante(
    remetente: 'João',
    emailRemetente: 'joao@exemplo.com',
    assunto: 'Proposta',
    resumo: 'Pode revisar a proposta?',
    pedeResposta: true,
  );

  testWidgets('resumo mostra sugestão local simples quando não há provedor',
      (tester) async {
    final store = await abrirStore();
    final google = await googleConectado();
    google.emails.addAll(const [
      EmailImportante(
        remetente: 'Maria Silva',
        emailRemetente: 'maria@exemplo.com',
        assunto: 'Reunião de quinta',
        resumo: 'Você pode confirmar?',
        pedeResposta: true,
      ),
      EmailImportante(
        remetente: 'Loja',
        emailRemetente: 'ofertas@loja.com',
        assunto: 'Novidades',
        resumo: 'Ofertas da semana',
      ),
    ]);
    final provedor = _ProvedorFalso();
    await abrirConversa(tester, store, 'resuma os e-mails importantes de hoje',
        google: google, provedor: provedor);

    expect(
        find.textContaining(
            'Resposta sugerida: Olá, Maria! Recebi seu e-mail sobre “Reunião de quinta” e vou verificar.'),
        findsOneWidget);
    expect(find.textContaining('confirmado'), findsNothing);
    expect(provedor.chamadas, 1,
        reason: 'sem provedor, tenta uma vez e cai no local');
    expect(store.acoes().first.situacao, situacaoLida);
  });

  testWidgets('resumo usa IA em até três e-mails e completa com sugestão local',
      (tester) async {
    final store = await abrirStore();
    final google = await googleConectado();
    for (var i = 1; i <= 5; i++) {
      google.emails.add(EmailImportante(
        remetente: 'Pessoa $i',
        emailRemetente: 'pessoa$i@exemplo.com',
        assunto: 'Assunto $i',
        resumo: 'Pode responder?',
        pedeResposta: true,
      ));
    }
    final provedor = _ProvedorFalso(resposta: 'Olá! Sugestão da IA.');
    await abrirConversa(tester, store, 'resuma os e-mails importantes de hoje',
        google: google, provedor: provedor);

    expect(provedor.chamadas, 3,
        reason: 'no máximo três e-mails usam o provedor de IA');
    expect(find.textContaining('Resposta sugerida: Olá! Sugestão da IA.'),
        findsOneWidget);
    expect(
        find.textContaining(
            'Resposta sugerida: Olá, Pessoa! Recebi seu e-mail sobre “Assunto 4”'),
        findsOneWidget);
    expect(store.acoes().first.situacao, situacaoLida);
  });

  testWidgets('“responda ao João com a sugestão” sem conta explica a conexão',
      (tester) async {
    final store = await abrirStore();
    await abrirConversa(tester, store, 'responda ao João com a sugestão',
        google: _GoogleFalso(cofre: _CofreGoogleFalso()));

    expect(
        find.textContaining('Para sugerir uma resposta, preciso ler o e-mail'),
        findsOneWidget);
    expect(find.textContaining('responda ao João dizendo que'), findsWidgets);
    expect(find.byKey(const ValueKey('aprovacao-pendente')), findsNothing);
    expect(chamadas, isEmpty);
    expect(chamadasAnexo, isEmpty);
  });

  testWidgets(
      'com conta, “responda ao João com a sugestão” prepara rascunho só após “sim”',
      (tester) async {
    final store = await abrirStore();
    final google = await googleConectado();
    google.emails.add(emailJoao);
    await abrirConversa(tester, store, 'responda ao João com a sugestão',
        google: google);

    expect(find.textContaining('Para: João <joao@exemplo.com>'), findsWidgets);
    expect(find.textContaining('Assunto: Re: Proposta'), findsWidgets);
    expect(
        find.textContaining(
            'Olá, João! Recebi seu e-mail sobre “Proposta” e vou verificar.'),
        findsWidgets);
    expect(find.textContaining('Confirma? Responda sim ou não.'), findsWidgets);
    expect(google.criados, isEmpty);
    expect(chamadas, isEmpty);
    expect(chamadasAnexo, isEmpty);

    await enviar(tester, 'sim');

    expect(google.criados, hasLength(1));
    expect(google.criados.single.email, 'joao@exemplo.com');
    expect(google.criados.single.assunto, 'Re: Proposta');
    expect(
        google.criados.single.corpo,
        'Olá, João! Recebi seu e-mail sobre “Proposta” e vou verificar. '
        'Respondo em breve.');
    expect(chamadas, isEmpty);
    expect(chamadasAnexo, isEmpty);
    expect(find.textContaining('Rascunho criado no Gmail para João'),
        findsWidgets);
    expect(find.textContaining('o JARVIS não enviou nada'), findsWidgets);
    expect(store.acoes().first.situacao, situacaoExecutada);
  });

  testWidgets('responda com a sugestão usa o provedor de IA e só cria no “sim”',
      (tester) async {
    final store = await abrirStore();
    final google = await googleConectado();
    google.emails.add(emailJoao);
    final provedor = _ProvedorFalso(
        resposta:
            'Resposta sugerida: Olá, João! Vou verificar a proposta e respondo em breve.');
    await abrirConversa(tester, store, 'responda ao João com a sugestão',
        google: google, provedor: provedor);

    expect(provedor.chamadas, 1);
    expect(
        find.textContaining(
            'Olá, João! Vou verificar a proposta e respondo em breve.'),
        findsWidgets);
    expect(find.textContaining('Resposta sugerida:'), findsNothing,
        reason: 'o rótulo do provedor não entra no corpo do rascunho');
    expect(google.criados, isEmpty);

    await enviar(tester, 'sim');

    expect(google.criados.single.corpo,
        'Olá, João! Vou verificar a proposta e respondo em breve.');
    expect(chamadas, isEmpty);
  });

  testWidgets('responda com a sugestão aceita anexo e só cria no “sim”',
      (tester) async {
    final store = await abrirStore();
    final docs = await documentosCom([
      (
        nome: 'proposta.txt',
        texto: 'Proposta comercial com valor de 100 reais.'
      ),
    ]);
    final google = await googleConectado();
    google.emails.add(emailJoao);
    await abrirConversa(
        tester, store, 'responda ao João com a sugestão, anexe a proposta.txt',
        google: google, documentos: docs);

    expect(find.textContaining('Assunto: Re: Proposta'), findsWidgets);
    expect(find.textContaining('Anexo: proposta.txt'), findsWidgets);
    expect(google.criados, isEmpty);

    await enviar(tester, 'sim');

    expect(google.criados.single.anexo?.nome, 'proposta.txt');
    expect(google.anexosCriados.single,
        utf8.encode('Proposta comercial com valor de 100 reais.'));
    expect(chamadas, isEmpty);
    expect(chamadasAnexo, isEmpty);
  });

  testWidgets('sugestão para remetente desconhecido mostra quem escreveu',
      (tester) async {
    final store = await abrirStore();
    final google = await googleConectado();
    google.emails.add(const EmailImportante(
      remetente: 'Maria Silva',
      emailRemetente: 'maria@exemplo.com',
      assunto: 'Reunião',
      resumo: 'Pode confirmar?',
      pedeResposta: true,
    ));
    await abrirConversa(tester, store, 'responda ao Pedro com a sugestão',
        google: google);

    expect(find.textContaining('Não achei um e-mail de hoje de “Pedro”'),
        findsOneWidget);
    expect(find.textContaining('Maria Silva'), findsWidgets);
    expect(find.textContaining('responda ao Pedro dizendo que'), findsWidgets);
    expect(find.byKey(const ValueKey('aprovacao-pendente')), findsNothing);
    expect(google.criados, isEmpty);
  });
}

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/historico_voz.dart';
import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/services/conversa_store.dart';
import 'package:jarvis_nova/services/documentos_store.dart';
import 'package:jarvis_nova/services/historico_voz_service.dart';
import 'package:jarvis_nova/services/provider_service.dart';
import 'package:jarvis_nova/services/voice_conversation_page.dart';
import 'package:jarvis_nova/services/voz_jarvis.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  @override
  Future<RespostaIA> completeWithFallback(
    List<Map<String, String>> messages, {
    String? preferidoId,
  }) async {
    final texto = resposta;
    if (texto == null) {
      throw const ProviderException(
          'Nenhum provedor de IA está configurado. Cadastre uma chave.');
    }
    return RespostaIA(texto: texto, provedor: aiProviders.first);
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

Future<void> _abrirConversa(
  WidgetTester tester,
  DocumentosStore store,
  String comando, {
  String? resposta,
}) async {
  tester.view.physicalSize = const Size(600, 2200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(
    home: VoiceConversationPage(
      initialCommand: comando,
      voz: _VozFalsa(),
      historico: _HistoricoFalso(),
      documentos: store,
      provedor: _ProvedorFalso(resposta: resposta),
    ),
  ));
  await tester.pump();
  for (var i = 0; i < 15; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ConversaStore.reiniciarSessaoParaTeste();
  });

  testWidgets('pergunta na conversa usa o documento local e mostra citação',
      (tester) async {
    final store = await _abrirStore();
    await store.importar(
      nome: 'contrato.txt',
      bytes: utf8.encode('Contrato de serviço\nPrazo de entrega: 10 dias.\n'
          'Valor total: 250 reais.\n'),
    );

    await _abrirConversa(tester, store, 'quais são os prazos e os valores?');

    expect(find.text('Documentos usados:'), findsOneWidget);
    expect(find.textContaining('Sem provedor de IA configurado'), findsWidgets);
    expect(find.textContaining('contrato.txt'), findsWidgets);
    expect(find.textContaining('Prazo de entrega: 10 dias'), findsWidgets);
    expect(find.textContaining('[Doc 1 · linhas 1'), findsOneWidget);
  });

  testWidgets('citação é clicável e abre o documento no trecho', (tester) async {
    final store = await _abrirStore();
    await store.importar(
      nome: 'proposta.txt',
      bytes: utf8.encode('Proposta comercial\nPrazo: 15 dias.'),
    );

    await _abrirConversa(tester, store, 'resuma o documento');

    final citacao = find.textContaining('proposta.txt · linhas 1').first;
    await tester.tap(citacao);
    await tester.pumpAndSettle();

    expect(find.text('Documentos locais'), findsOneWidget);
    expect(find.text('Voltar à lista'), findsOneWidget);
    expect(find.text('linhas 1–2'), findsOneWidget);
    expect(find.textContaining('Prazo: 15 dias.'), findsOneWidget);
  });

  testWidgets('sem documento guardado o pedido explica onde importar',
      (tester) async {
    final store = await _abrirStore();
    await _abrirConversa(tester, store, 'resuma o documento');

    expect(find.textContaining('Nenhum documento local ainda'), findsOneWidget);
    expect(find.textContaining('Documentos usados:'), findsNothing);
  });

  testWidgets('com provedor, a resposta usa os trechos e a citação abre o doc',
      (tester) async {
    final store = await _abrirStore();
    await store.importar(
      nome: 'contrato.txt',
      bytes: utf8.encode('Contrato\nPrazo: 10 dias.'),
    );
    await _abrirConversa(tester, store, 'resuma o documento',
        resposta: 'O prazo é de 10 dias [Doc 1 · linhas 1–2].');

    expect(find.text('O prazo é de 10 dias [Doc 1 · linhas 1–2].'), findsOneWidget);
    expect(find.text('Documentos usados:'), findsOneWidget);
    await tester.tap(find.textContaining('contrato.txt · linhas 1'));
    await tester.pumpAndSettle();
    expect(find.text('linhas 1–2'), findsOneWidget);
  });
}

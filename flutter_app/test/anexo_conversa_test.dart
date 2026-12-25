import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:jarvis_nova/core/historico_voz.dart';
import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/core/visao.dart';
import 'package:jarvis_nova/services/consentimento_visao.dart';
import 'package:jarvis_nova/services/conversa_store.dart';
import 'package:jarvis_nova/services/documentos_android.dart';
import 'package:jarvis_nova/services/documentos_store.dart';
import 'package:jarvis_nova/services/historico_voz_service.dart';
import 'package:jarvis_nova/services/provider_service.dart';
import 'package:jarvis_nova/services/visao_service.dart';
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
  _ProvedorFalso() : super(secrets: _CofreVazio());

  @override
  Future<RespostaIA> completeWithFallback(
    List<Map<String, String>> messages, {
    String? preferidoId,
  }) async {
    throw const ProviderException(
        'Nenhum provedor de IA está configurado. Cadastre uma chave.');
  }
}

class _VisaoFalsa implements AnalisadorVisao {
  final perguntas = <String>[];

  @override
  Future<String?> provedorAtual() async => 'Gemini 2.5 Flash';

  @override
  Future<String> analisar({
    required ImagemParaAnalise imagem,
    String pergunta = '',
  }) async {
    perguntas.add(pergunta);
    return '{"summary":"Uma xícara sobre a mesa."}';
  }

  @override
  void fechar() {}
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

Future<void> _esperar(WidgetTester tester) async {
  for (var i = 0; i < 15; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

Future<void> _abrirConversa(
  WidgetTester tester,
  DocumentosStore store, {
  Future<ResultadoEscolhaDocumento> Function()? escolherArquivo,
  Future<ImagemParaAnalise?> Function()? escolherFoto,
  AnalisadorVisao? visao,
}) async {
  tester.view.physicalSize = const Size(600, 2200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(
    home: VoiceConversationPage(
      initialCommand: '',
      voz: _VozFalsa(),
      historico: _HistoricoFalso(),
      documentos: store,
      provedor: _ProvedorFalso(),
      abertura: () async => '',
      escolherArquivo: escolherArquivo,
      escolherFoto: escolherFoto,
      analisadorVisao: visao,
    ),
  ));
  await tester.pump();
  await _esperar(tester);
}

Future<void> _tocarMenu(WidgetTester tester, String chave) async {
  await tester.tap(find.byKey(const ValueKey('anexar-no-chat')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(ValueKey(chave)));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ConversaStore.reiniciarSessaoParaTeste();
  });

  testWidgets('anexar arquivo importa e responde com trechos citados',
      (tester) async {
    final store = await _abrirStore();
    await _abrirConversa(tester, store,
        escolherArquivo: () async => ResultadoEscolhaDocumento.ok(
            ArquivoEscolhido(
                nome: 'contrato.txt',
                bytes: utf8.encode(
                    'Contrato de serviço\nPrazo de entrega: 10 dias.'))));

    await _tocarMenu(tester, 'anexar-documento');
    await _esperar(tester);

    expect(store.listar().map((d) => d.nome), contains('contrato.txt'));
    expect(find.textContaining('Prazo de entrega: 10 dias'), findsWidgets);
    expect(find.text('Documentos usados:'), findsOneWidget);
  });

  testWidgets('foto com autorização é analisada no chat e não é guardada',
      (tester) async {
    SharedPreferences.setMockInitialValues({'visao_consentimento_v1': true});
    final store = await _abrirStore();
    final visao = _VisaoFalsa();
    await _abrirConversa(tester, store,
        visao: visao,
        escolherFoto: () async => ImagemParaAnalise(
            bytes: Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xD9]),
            mime: 'image/jpeg',
            nome: 'mesa.jpg'));

    await tester.enterText(find.byType(TextField), 'o que tem na foto?');
    await _tocarMenu(tester, 'anexar-foto');
    await _esperar(tester);

    expect(visao.perguntas, ['o que tem na foto?']);
    expect(find.textContaining('Uma xícara sobre a mesa'), findsOneWidget);
    expect(find.textContaining('Foto “mesa.jpg”'), findsOneWidget);
    expect(store.listar(), isEmpty);
  });

  testWidgets('sem autorização, a foto não sai e o pedido é feito no chat',
      (tester) async {
    final store = await _abrirStore();
    final visao = _VisaoFalsa();
    await _abrirConversa(tester, store,
        visao: visao,
        escolherFoto: () async => ImagemParaAnalise(
            bytes: Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xD9]),
            mime: 'image/jpeg',
            nome: 'mesa.jpg'));

    await _tocarMenu(tester, 'anexar-foto');
    await tester.pumpAndSettle();
    expect(find.text('Enviar foto para análise?'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(visao.perguntas, isEmpty);
    expect(find.textContaining('Uma xícara sobre a mesa'), findsNothing);

    await _tocarMenu(tester, 'anexar-foto');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('autorizar-foto')));
    await _esperar(tester);

    expect(visao.perguntas, hasLength(1));
    expect(find.textContaining('Uma xícara sobre a mesa'), findsOneWidget);
    expect(await ConsentimentoVisao.ler(), isTrue);
  });

  testWidgets('imagem escolhida como arquivo segue para a análise de foto',
      (tester) async {
    SharedPreferences.setMockInitialValues({'visao_consentimento_v1': true});
    final store = await _abrirStore();
    final visao = _VisaoFalsa();
    final png = img.encodePng(img.Image(width: 4, height: 4));
    await _abrirConversa(tester, store,
        visao: visao,
        escolherArquivo: () async => ResultadoEscolhaDocumento.ok(
            ArquivoEscolhido(nome: 'foto.png', bytes: png)));

    await _tocarMenu(tester, 'anexar-documento');
    await _esperar(tester);

    expect(visao.perguntas, hasLength(1));
    expect(find.textContaining('Uma xícara sobre a mesa'), findsOneWidget);
    expect(store.listar(), isEmpty);
  });

  testWidgets('arquivo não suportado mostra o motivo e nada é importado',
      (tester) async {
    final store = await _abrirStore();
    await _abrirConversa(tester, store,
        escolherArquivo: () async => ResultadoEscolhaDocumento.ok(
            ArquivoEscolhido(
                nome: 'programa.exe', bytes: utf8.encode('MZ programa'))));

    await _tocarMenu(tester, 'anexar-documento');
    await _esperar(tester);

    expect(find.textContaining('Formato não suportado'), findsOneWidget);
    expect(find.text('Documentos usados:'), findsNothing);
    expect(store.listar(), isEmpty);
  });
}

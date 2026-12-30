import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/mapa_voz.dart';
import 'package:jarvis_nova/core/visao.dart';
import 'package:jarvis_nova/core/visao_estruturada.dart';
import 'package:jarvis_nova/services/visao_camera.dart';
import 'package:jarvis_nova/services/visao_page.dart';
import 'package:jarvis_nova/services/visao_service.dart';
import 'package:material_ui/material_ui.dart';

final _png = Uint8List.fromList(base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
));

const _jsonEstruturado = '''
```json
{
  "summary": "Uma caneca branca sobre a mesa.",
  "objects": [
    {"label": "caneca", "confidence": 0.92, "bbox": [0.1, 0.1, 0.25, 0.25]},
    {"label": "mulher", "confidence": 0.88, "bbox": [0.5, 0.2, 0.2, 0.4]}
  ],
  "text": ["CAFÉ"]
}
```
''';

class _AnalisadorFalso implements AnalisadorVisao {
  _AnalisadorFalso({this.nome = 'Gemini 2.5 Flash'});

  String? nome;
  String resposta = _jsonEstruturado;
  ImagemParaAnalise? recebida;

  @override
  Future<String?> provedorAtual() async => nome;

  @override
  Future<String> analisar(
      {required ImagemParaAnalise imagem, String pergunta = ''}) async {
    recebida = imagem;
    return resposta;
  }

  @override
  void fechar() {}
}

class _CameraFalsa implements CameraVisao {
  bool _disponivel = false;

  @override
  bool get disponivel => _disponivel;
  @override
  bool get gravando => false;
  @override
  bool get temFlash => false;
  @override
  bool get flashLigado => false;
  @override
  bool get suportada => true;
  @override
  double get zoom => 1;
  @override
  double get zoomMin => 1;
  @override
  double get zoomMax => 5;
  @override
  int get totalCameras => 1;
  @override
  String? get erro => null;

  @override
  Future<void> inicializar() async => _disponivel = true;
  @override
  Future<void> liberar() async => _disponivel = false;
  @override
  Widget construirPreview() => const ColoredBox(color: Colors.black);
  @override
  Future<Uint8List> tirarFoto() async => _png;
  @override
  Future<void> alternarCamera() async {}
  @override
  Future<void> alternarFlash() async {}
  @override
  Future<void> definirZoom(double valor) async {}
  @override
  Future<void> iniciarVideo() async {}
  @override
  Future<String> pararVideo() async => '/tmp/video.mp4';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('P2: frases do chat visual e resumo falado', () {
    for (final frase in frasesChatVisual) {
      expect(pedeChatVisual(frase), isTrue, reason: '“$frase” não pediu a visão');
    }
    expect(pedeChatVisual('como faço um bolo'), isFalse);
    expect(pedeChatVisual(''), isFalse);

    const analise = AnaliseVisao(
      resumo: 'Uma caneca branca sobre a mesa.',
      objetos: [
        ObjetoVisao(rotulo: 'caneca'),
        ObjetoVisao(rotulo: 'Pessoa'),
      ],
    );
    expect(resumoFaladoVisao(analise),
        'Uma caneca branca sobre a mesa. Identifiquei 2 objetos: caneca e Pessoa.');
    expect(resumoFaladoVisao(const AnaliseVisao(resumo: '', objetos: [])),
        contains('Não identifiquei objetos reconhecíveis'));
  });

  testWidgets('P2: “o que você vê” abre a câmera, analisa, mostra balões e fala',
      (tester) async {
    final analisador = _AnalisadorFalso();
    final camera = _CameraFalsa();
    final falas = <String>[];
    await tester.pumpWidget(MaterialApp(
      home: VisaoPage(
        analisador: analisador,
        consentimentoInicial: true,
        camera: camera,
        analisarAoAbrir: true,
        falar: (texto) async => falas.add(texto),
      ),
    ));
    await tester.pumpAndSettle();

    expect(analisador.recebida, isNotNull);
    expect(find.byKey(const ValueKey('balao-0')), findsOneWidget);
    expect(falas, hasLength(1));
    expect(falas.single, contains('Identifiquei'));
    expect(falas.single, contains('caneca'));
  });

  testWidgets('P2: sem consentimento, não olha e orienta a autorizar',
      (tester) async {
    final analisador = _AnalisadorFalso();
    final falas = <String>[];
    await tester.pumpWidget(MaterialApp(
      home: VisaoPage(
        analisador: analisador,
        consentimentoInicial: false,
        camera: _CameraFalsa(),
        analisarAoAbrir: true,
        falar: (texto) async => falas.add(texto),
      ),
    ));
    await tester.pumpAndSettle();

    expect(analisador.recebida, isNull);
    expect(falas.single, contains('autorize o envio de imagens'));
  });

  testWidgets('P2: sem provedor de visão, não olha e avisa', (tester) async {
    final analisador = _AnalisadorFalso(nome: null);
    final falas = <String>[];
    await tester.pumpWidget(MaterialApp(
      home: VisaoPage(
        analisador: analisador,
        consentimentoInicial: true,
        camera: _CameraFalsa(),
        analisarAoAbrir: true,
        falar: (texto) async => falas.add(texto),
      ),
    ));
    await tester.pumpAndSettle();

    expect(analisador.recebida, isNull);
    expect(falas.single, contains('Nenhum provedor com visão está configurado'));
  });
}

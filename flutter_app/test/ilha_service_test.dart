import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/ilha.dart';
import 'package:jarvis_nova/services/ilha_service.dart';

/// Canal da pílula simulado: nada aqui declara que a pílula apareceu sem a
/// resposta do Android.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const canal = MethodChannel('com.jarvis.nova/ilha');
  final chamadas = <MethodCall>[];

  Future<void> responder(
      Future<Object?> Function(MethodCall chamada) resposta) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(canal, (chamada) async {
      chamadas.add(chamada);
      return resposta(chamada);
    });
  }

  setUp(() {
    chamadas.clear();
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(canal, null);
  });

  RetratoDaIlha retrato() => RetratoDaIlha(
        momento: DateTime(2026, 12, 8, 14, 5),
        bateria: 70,
        audio: EstadoDeAudio.tocando,
        faixa: const FaixaNaIlha(
          titulo: 'Tempo Perdido',
          artista: 'Legião Urbana',
          posicao: Duration(seconds: 30),
          duracao: Duration(seconds: 120),
        ),
        musicaTocando: true,
      );

  test('ligar manda o retrato e devolve o estado do Android', () async {
    await responder((chamada) async => {
          'ativo': true,
          'permissao': true,
          'visivel': true,
          'iniciado': true,
          'motivo': '',
        });
    final servico = IlhaService(canal: canal);
    final estado = await servico.ligar(retrato());

    expect(estado.iniciado, isTrue);
    expect(estado.ativo, isTrue);
    expect(estado.permissao, isTrue);
    expect(chamadas.single.method, 'iniciar');
    final enviado = (chamadas.single.arguments as Map)['retrato'] as Map;
    expect(enviado['hora'], '14:05');
    expect(enviado['audioTexto'], 'Tempo Perdido — Legião Urbana');
    expect(enviado['bateria'], 70);
    expect(enviado['tituloFaixa'], 'Tempo Perdido — Legião Urbana');
    expect(enviado['fracaoFaixa'], 0.25);
    expect((enviado['botoes'] as List).length, 4);
  });

  test('ligar sem permissão devolve o motivo sem inventar sucesso', () async {
    await responder((chamada) async => {
          'ativo': false,
          'permissao': false,
          'iniciado': false,
          'motivo': 'sem_permissao',
        });
    final servico = IlhaService(canal: canal);
    final estado = await servico.ligar(retrato());

    expect(estado.iniciado, isFalse);
    expect(estado.semPermissao, isTrue);
    expect(estado.explicacao, contains('Exibir sobre outros apps'));
  });

  test('atualizar devolve false quando a pílula não está na tela', () async {
    await responder((chamada) async => {'atualizado': false});
    final servico = IlhaService(canal: canal);

    expect(await servico.atualizar(retrato()), isFalse);
    expect(chamadas.single.method, 'atualizar');
  });

  test('atualizar devolve true quando o Android aplicou', () async {
    await responder((chamada) async => {'atualizado': true, 'ativo': true});
    final servico = IlhaService(canal: canal);

    expect(await servico.atualizar(retrato()), isTrue);
  });

  test('desligar usa o método único parar', () async {
    await responder((chamada) async => {'ativo': false, 'permissao': true});
    final servico = IlhaService(canal: canal);
    final estado = await servico.desligar();

    expect(chamadas.single.method, DesligamentoDaIlha.metodo);
    expect(estado.ativo, isFalse);
  });

  test('visibilidade manda o booleano e devolve o estado', () async {
    await responder((chamada) async => {
          'ativo': true,
          'permissao': true,
          'visivel': false,
          'discreta': true,
        });
    final servico = IlhaService(canal: canal);
    final estado = await servico.definirVisivel(false);

    expect(chamadas.single.method, 'visivel');
    expect((chamadas.single.arguments as Map)['visivel'], isFalse);
    expect(estado.discreta, isTrue);
    expect(estado.visivel, isFalse);
  });

  test('abrir a autorização devolve o que o Android respondeu', () async {
    await responder((chamada) async => {'aberto': true});
    final servico = IlhaService(canal: canal);

    expect(await servico.abrirAjusteSobreposicao(), isTrue);
    expect(chamadas.single.method, 'abrirAjusteSobreposicao');
  });

  test('toque em botão chega pelo canal como ação', () async {
    final recebidas = <String>[];
    final servico = IlhaService(canal: canal);
    servico.aoAcao = recebidas.add;

    final dados = const StandardMethodCodec()
        .encodeMethodCall(const MethodCall('acao', {'acao': 'musica'}));
    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(canal.name, dados, (_) {});

    expect(recebidas, ['musica']);
  });

  test('gesto chega pelo canal com o id do gesto', () async {
    final recebidas = <String>[];
    final servico = IlhaService(canal: canal);
    servico.aoAcao = recebidas.add;

    final dados = const StandardMethodCodec().encodeMethodCall(
        const MethodCall('acao', {'acao': 'proximaFaixa'}));
    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(canal.name, dados, (_) {});

    expect(recebidas, ['proximaFaixa']);
  });

  test('ação desconhecida não vira comando', () async {
    final recebidas = <String>[];
    final servico = IlhaService(canal: canal);
    servico.aoAcao = recebidas.add;

    final dados = const StandardMethodCodec()
        .encodeMethodCall(const MethodCall('outraCoisa', {'acao': 'x'}));
    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(canal.name, dados, (_) {});

    expect(recebidas, isEmpty);
  });

  test('sem a ponte nativa a pílula é indisponível, não ligada', () async {
    final servico = IlhaService(canal: canal);

    await expectLater(
      servico.estado(),
      throwsA(isA<IlhaIndisponivel>().having(
        (erro) => erro.mensagem,
        'mensagem',
        contains('não tem a pílula'),
      )),
    );
  });

  test('erro do Android vira IlhaIndisponivel com a frase do Android', () async {
    await responder((chamada) async {
      throw PlatformException(
          code: 'sem_janela', message: 'O Android recusou a pílula agora.');
    });
    final servico = IlhaService(canal: canal);

    await expectLater(
      servico.ligar(retrato()),
      throwsA(isA<IlhaIndisponivel>().having(
        (erro) => erro.mensagem,
        'mensagem',
        'O Android recusou a pílula agora.',
      )),
    );
  });

  test('a frase do botão é a mesma que o executor entende', () {
    expect(
        IlhaService.fraseDoBotao(
          AcaoDaIlha.musica,
          lanternaAcesa: false,
          musicaTocando: true,
          mudo: false,
        ),
        'pausa a música');
    expect(
        IlhaService.fraseDoBotao(
          AcaoDaIlha.silencio,
          lanternaAcesa: false,
          musicaTocando: false,
          mudo: true,
        ),
        'volume em 50');
    expect(
        IlhaService.fraseDoBotao(
          AcaoDaIlha.falarAgora,
          lanternaAcesa: false,
          musicaTocando: false,
          mudo: false,
        ),
        isNull);
  });
}

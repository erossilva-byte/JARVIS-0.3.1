import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/locutor.dart';
import 'package:jarvis_nova/services/locutor_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const canal = MethodChannel('test.jarvis/locutor');

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(canal, null);
  });

  test('canal ausente devolve estado honesto, sem fingir perfil', () async {
    final servico = LocutorService(methods: canal);
    final estado = await servico.ler();
    expect(estado.disponivel, isFalse);
    expect(estado.temPerfil, isFalse);
    expect(estado.ligado, isFalse);
    expect(estado.motivo, contains('indisponível'));
    expect(estado.pronto, isFalse);
  });

  test('lê estado real e grava ligado/desligado nas preferências', () async {
    final chamadas = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(canal, (call) async {
      chamadas.add(call.method);
      return {
        'disponivel': true,
        'temPerfil': true,
        'ligado': false,
        'limiar': 0.7,
        'margemMinima': 0.08,
        'frasesCadastro': 3,
        'frasesCapturadas': 0,
        'modelo': RegraLocutor.modeloNome,
        'modeloSha256': RegraLocutor.modeloSha256,
        'motivo': '',
      };
    });
    final servico = LocutorService(methods: canal);
    final estado = await servico.ler();
    expect(estado.disponivel, isTrue);
    expect(estado.temPerfil, isTrue);
    expect(estado.limiar, 0.7);
    expect(estado.ligado, isFalse);

    final ligado = await servico.definirLigado(true);
    expect(ligado.ligado, isTrue);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(LocutorService.chaveLigado), isTrue);
    expect(chamadas, contains('estado'));
  });

  test('limiar inválido é preso à faixa antes de ir ao canal', () async {
    double? enviado;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(canal, (call) async {
      if (call.method == 'definirLimiar') {
        enviado = (call.arguments['valor'] as num).toDouble();
      }
      return {
        'disponivel': true,
        'temPerfil': true,
        'ligado': false,
        'limiar': enviado ?? RegraLocutor.limiarPadrao,
        'motivo': '',
      };
    });
    final servico = LocutorService(methods: canal);
    final estado = await servico.definirLimiar(9.0);
    expect(enviado, RegraLocutor.limiarMaximo);
    expect(estado.limiar, RegraLocutor.limiarMaximo);
  });

  test('capturar, cadastrar, testar e esquecer interpretam o canal', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(canal, (call) async {
      switch (call.method) {
        case 'capturar':
          return {
            'ok': true,
            'rms': 0.05,
            'duracaoMs': 2400,
            'frases': 2,
            'motivo': '',
          };
        case 'cadastrar':
          return {
            'disponivel': true,
            'temPerfil': true,
            'ligado': true,
            'limiar': 0.62,
            'motivo': '',
          };
        case 'testar':
          return {
            'disponivel': true,
            'temPerfil': true,
            'ligado': true,
            'limiar': 0.62,
            'resultado': 'inconclusivo',
            'similaridade': 0.57,
            'motivo': '',
          };
        case 'esquecer':
          return {
            'disponivel': true,
            'temPerfil': false,
            'ligado': true,
            'limiar': 0.62,
            'motivo': '',
          };
      }
      return null;
    });
    final servico = LocutorService(methods: canal);
    final captura = await servico.capturarFrase();
    expect(captura.ok, isTrue);
    expect(captura.frases, 2);
    expect(captura.duracaoMs, 2400);

    final cadastrado = await servico.cadastrar();
    expect(cadastrado.temPerfil, isTrue);

    final teste = await servico.testar();
    expect(teste.resultado, ResultadoLocutor.inconclusivo);
    expect(teste.similaridade, 0.57);

    final esquecido = await servico.esquecer();
    expect(esquecido.temPerfil, isFalse);
  });
}

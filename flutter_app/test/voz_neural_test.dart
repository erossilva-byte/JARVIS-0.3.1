import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/core/plano_fala.dart';
import 'package:jarvis_nova/services/fala_jarvis.dart';
import 'package:jarvis_nova/services/voz_externa_service.dart';
import 'package:jarvis_nova/services/voz_jarvis.dart';
import 'package:jarvis_nova/services/voz_neural_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _LocalFalso extends VozJarvis {
  _LocalFalso() : super(channel: const MethodChannel('teste/sem_canal'));
  int falas = 0;

  @override
  Future<bool> falar(String texto, {Persona persona = personaPadrao}) async {
    falas++;
    return true;
  }

  @override
  Future<bool> falarEmFila(String texto,
      {Persona persona = personaPadrao}) async {
    falas++;
    return true;
  }

  @override
  Future<void> parar() async {}
}

class _ExternaFalsa extends VozExternaService {
  _ExternaFalsa({this.erro});
  final String? erro;

  @override
  Future<ResultadoVozExterna> gerar(String texto,
      {Persona persona = personaPadrao}) async {
    if (erro != null) return ResultadoVozExterna(erro: erro);
    return ResultadoVozExterna(audio: Uint8List.fromList([1, 2, 3]));
  }

  @override
  Future<bool> tocar(Uint8List audio) async => true;

  @override
  Future<bool> tocarEAguardar(Uint8List audio) async => true;

  @override
  Future<void> parar() async {}
}

class _NeuralFalso extends VozNeural {
  _NeuralFalso({this.toca = true});
  bool toca;
  int falas = 0;
  Persona? ultimaPersona;
  int paradas = 0;

  @override
  Future<bool> falar(String texto, {Persona persona = personaPadrao}) async {
    falas++;
    ultimaPersona = persona;
    return toca;
  }

  @override
  Future<void> parar() async {
    paradas++;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    VozExternaConfig.reiniciarParaTeste();
    VozNeuralConfig.reiniciarParaTeste();
  });
  tearDown(VozNeuralConfig.reiniciarParaTeste);

  test('voz externa e "sempre externa" ficam ligadas por padrão', () async {
    SharedPreferences.setMockInitialValues({});
    final loja = PreferencesVozExterna();
    expect(await loja.ativa(), isTrue);
    expect(await loja.sempre(), isTrue);
    await loja.definirAtiva(false);
    await loja.definirSempre(false);
    expect(await loja.ativa(), isFalse);
    expect(await loja.sempre(), isFalse);
  });

  test('status neural lê modelos, progresso e instalação', () {
    final status = VozNeuralStatus.deMapa({
      'suportado': true,
      'modelos': [
        {
          'id': 'cadu',
          'nome': 'Cadu',
          'bytes': 67207562,
          'instalado': true,
          'baixando': false,
        },
        {
          'id': 'faber',
          'nome': 'Faber',
          'bytes': 67183065,
          'instalado': false,
          'baixando': true,
          'recebido': 100,
          'total': 200,
          'porcentagem': 50,
        },
      ],
    });
    expect(status.suportado, isTrue);
    expect(status.temInstalada, isTrue);
    expect(status.modelos.first.downloadMB, 64);
    expect(status.porId('faber')!.temProgresso, isTrue);
    expect(status.porId('faber')!.porcentagem, 50);
  });

  test('escolha de voz neural é separada por persona', () async {
    SharedPreferences.setMockInitialValues({});
    await VozNeuralConfig.definirModelo(Persona.jarvis, 'cadu');
    await VozNeuralConfig.definirModelo(Persona.ultron, 'faber');
    expect(VozNeuralConfig.modeloPara(Persona.jarvis), 'cadu');
    expect(VozNeuralConfig.modeloPara(Persona.ultron), 'faber');
  });

  test('falha da externa cai na neural antes da voz do celular', () async {
    VozNeuralConfig.definir(disponivel: true);
    final local = _LocalFalso();
    final neural = _NeuralFalso();
    final fala = FalaJarvis(
      local: local,
      externa: _ExternaFalsa(erro: 'sem rede'),
      neural: neural,
      externaPronta: () => true,
      estado: () => const EstadoDaVoz(),
      microfoneAberto: () => false,
    );
    expect(await fala.falar('Bom dia.', persona: Persona.ultron), isTrue);
    expect(neural.falas, 1);
    expect(neural.ultimaPersona, Persona.ultron);
    expect(local.falas, 0, reason: 'a voz do celular não devia falar');
    expect(fala.ultimaVoz, VozDaFala.neural);
  });

  test('externa boa nem chama a neural nem a voz do celular', () async {
    VozNeuralConfig.definir(disponivel: true);
    final local = _LocalFalso();
    final neural = _NeuralFalso();
    final fala = FalaJarvis(
      local: local,
      externa: _ExternaFalsa(),
      neural: neural,
      externaPronta: () => true,
      estado: () => const EstadoDaVoz(),
      microfoneAberto: () => false,
    );
    expect(await fala.falar('Bom dia.'), isTrue);
    expect(neural.falas, 0);
    expect(local.falas, 0);
    expect(fala.ultimaVoz, VozDaFala.externa);
  });

  test('sem neural instalada, a voz do celular é o último recurso', () async {
    VozNeuralConfig.definir(disponivel: true);
    final local = _LocalFalso();
    final neural = _NeuralFalso(toca: false);
    final fala = FalaJarvis(
      local: local,
      externa: _ExternaFalsa(erro: 'sem rede'),
      neural: neural,
      externaPronta: () => true,
      estado: () => const EstadoDaVoz(),
      microfoneAberto: () => false,
    );
    expect(await fala.falar('Bom dia.'), isTrue);
    expect(neural.falas, 1);
    expect(local.falas, 1);
    expect(fala.ultimaVoz, VozDaFala.aparelho);
  });
}

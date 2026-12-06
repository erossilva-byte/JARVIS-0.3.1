import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/core/plano_fala.dart';
import 'package:jarvis_nova/core/voz_externa.dart';
import 'package:jarvis_nova/services/fala_jarvis.dart';
import 'package:jarvis_nova/services/voz_externa_service.dart';
import 'package:jarvis_nova/services/voz_jarvis.dart';

class _LocalFalso extends VozJarvis {
  _LocalFalso() : super(channel: const MethodChannel('teste/sem_canal'));

  int falas = 0;

  @override
  Future<bool> falar(String texto, {Persona persona = personaPadrao}) async {
    falas++;
    return true;
  }

  @override
  Future<bool> falarEmFila(String texto, {Persona persona = personaPadrao}) async {
    falas++;
    return true;
  }
}

class _ExternaFalsa extends VozExternaService {
  int gerados = 0;
  int tocados = 0;

  @override
  Future<ResultadoVozExterna> gerar(String texto,
      {Persona persona = personaPadrao}) async {
    gerados++;
    return ResultadoVozExterna(audio: Uint8List.fromList([1, 2, 3]));
  }

  @override
  Future<bool> tocar(Uint8List audio) async {
    tocados++;
    return true;
  }

  @override
  Future<bool> tocarEAguardar(Uint8List audio) async {
    tocados++;
    return true;
  }
}

void main() {
  setUp(VozExternaConfig.reiniciarParaTeste);

  test('com "sempre externa" a economia não troca a voz', () {
    const economico = EstadoDaVoz(
      externaPronta: true,
      redeMovel: true,
      bateria: 12,
      carregando: false,
    );
    final semForcar = planejarFala(economico, caracteres: 300);
    expect(semForcar.voz, VozDaFala.aparelho);

    final forcado = planejarFala(
        economico.copiarCom(forcarExterna: true), caracteres: 300);
    expect(forcado.voz, VozDaFala.externa);
    expect(forcado.limiteCaracteres, limiteFalaNormal);
    expect(forcado.aviso, contains('não troca a voz'));
  });

  test('"sempre externa" não inventa voz sem chave nem sem motor', () {
    final semChave = planejarFala(
        const EstadoDaVoz(externaPronta: false, forcarExterna: true),
        caracteres: 40);
    expect(semChave.voz, VozDaFala.aparelho);

    final semMotor = planejarFala(
        const EstadoDaVoz(
            externaPronta: false, motorPronto: false, forcarExterna: true),
        caracteres: 40);
    expect(semMotor.voz, VozDaFala.nenhuma);
    expect(semMotor.aviso, isNotEmpty);
  });

  test('o prazo aceita só os valores oferecidos e cai no padrão', () {
    expect(prazosDeVozExterna, const [3, 6, 10]);
    expect(prazoDeSegundos(3), const Duration(seconds: 3));
    expect(prazoDeSegundos(10), const Duration(seconds: 10));
    expect(prazoDeSegundos(7), prazoVozExternaPadrao);
    expect(prazoDeSegundos(0), prazoVozExternaPadrao);
  });

  test('o cache é por perfil: mesma frase, vozes diferentes, arquivos diferentes',
      () {
    final jarvis = chaveCacheFala('Bom dia.', voz: '1111111111111111');
    final jarvis2 = chaveCacheFala('Bom dia.', voz: '1111111111111111');
    final ultron = chaveCacheFala('Bom dia.', voz: '2222222222222222');
    final outraFrase = chaveCacheFala('Boa noite.', voz: '1111111111111111');

    expect(jarvis, jarvis2);
    expect(jarvis, isNot(ultron));
    expect(jarvis, isNot(outraFrase));
    // Sem voz, continua sendo uma chave estável (caminho antigo).
    expect(chaveCacheFala('Bom dia.'), chaveCacheFala('Bom dia.'));
  });

  test('a configuração carrega "sempre" e prazo inválido vira o padrão', () async {
    VozExternaConfig.definir(
        ativa: true, temChave: true, sempre: true, prazoSegundos: 10);
    expect(VozExternaConfig.sempre, isTrue);
    expect(VozExternaConfig.prazo, const Duration(seconds: 10));

    VozExternaConfig.definir(
        ativa: true, temChave: true, prazoSegundos: 99);
    expect(VozExternaConfig.prazo, prazoVozExternaPadrao);
    expect(VozExternaConfig.sempre, isTrue, reason: 'não mexer no que não veio');
  });

  test('a fala obedece ao "sempre externa" mesmo em rede móvel', () async {
    VozExternaConfig.definir(
        ativa: true, temChave: true, sempre: true);
    final local = _LocalFalso();
    final externa = _ExternaFalsa();
    final fala = FalaJarvis(
      local: local,
      externa: externa,
      externaPronta: () => true,
      estado: () => const EstadoDaVoz(externaPronta: true, redeMovel: true),
      microfoneAberto: () => false,
    );

    expect(await fala.falar('Bom dia.'), isTrue);
    expect(externa.tocados, 1);
    expect(local.falas, 0);

    // Sem "sempre externa", a economia volta a valer.
    VozExternaConfig.definir(ativa: true, temChave: true, sempre: false);
    expect(await fala.falar('Bom dia.'), isTrue);
    expect(local.falas, 1);
  });

  test('o prazo do plano vale quando ninguém passa outro', () async {
    VozExternaConfig.definir(
        ativa: true, temChave: true, prazoSegundos: 3);
    final fala = FalaJarvis(
      local: _LocalFalso(),
      externa: _ExternaFalsa(),
      externaPronta: () => true,
      estado: () => const EstadoDaVoz(externaPronta: true),
      microfoneAberto: () => false,
    );
    expect(fala.prazoExterna, isNull);
    expect(VozExternaConfig.prazo, const Duration(seconds: 3));
  });
}

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/discreicao.dart';
import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/core/plano_fala.dart';
import 'package:jarvis_nova/services/fala_jarvis.dart';
import 'package:jarvis_nova/services/voz_externa_service.dart';
import 'package:jarvis_nova/services/voz_jarvis.dart';

class _LocalFalso extends VozJarvis {
  _LocalFalso() : super(channel: const MethodChannel('teste/sem_canal'));

  int falas = 0;
  int filas = 0;
  int liberacoes = 0;
  bool parou = false;
  String ultimoTexto = '';

  @override
  Future<bool> falar(String texto) async {
    falas++;
    ultimoTexto = texto;
    return true;
  }

  @override
  Future<bool> falarEmFila(String texto) async {
    filas++;
    ultimoTexto = texto;
    return true;
  }

  @override
  Future<bool> liberarMotor() async {
    liberacoes++;
    return true;
  }

  @override
  Future<void> parar() async {
    parou = true;
  }
}

class _ExternaFalsa extends VozExternaService {
  _ExternaFalsa({this.erro, this.toca = true});

  String? erro;
  bool toca;
  int gerados = 0;
  int aguardados = 0;
  bool parou = false;
  String ultimoTexto = '';
  Uint8List? tocado;

  @override
  Future<bool> tocarEAguardar(Uint8List audio) async {
    aguardados++;
    tocado = audio;
    return toca;
  }

  @override
  Future<ResultadoVozExterna> gerar(String texto, {Persona? persona}) async {
    gerados++;
    ultimoTexto = texto;
    if (erro != null) return ResultadoVozExterna(erro: erro);
    return ResultadoVozExterna(audio: Uint8List.fromList([1, 2, 3]));
  }

  @override
  Future<bool> tocar(Uint8List audio) async {
    tocado = audio;
    return toca;
  }

  @override
  Future<void> parar() async {
    parou = true;
  }
}

/// Voz externa que nunca responde no prazo: simula a nuvem lenta.
class _ExternaLenta extends VozExternaService {
  int gerados = 0;
  final pendentes = <Completer<ResultadoVozExterna>>[];

  @override
  Future<ResultadoVozExterna> gerar(String texto, {Persona? persona}) {
    gerados++;
    final espera = Completer<ResultadoVozExterna>();
    pendentes.add(espera);
    return espera.future;
  }

  @override
  Future<bool> tocar(Uint8List audio) async => true;

  @override
  Future<bool> tocarEAguardar(Uint8List audio) async => true;

  @override
  Future<void> parar() async {}
}

void main() {
  setUp(() {
    VozExternaConfig.reiniciarParaTeste();
    Discreicao.reiniciarParaTeste();
  });

  tearDown(() {
    VozExternaConfig.reiniciarParaTeste();
    Discreicao.reiniciarParaTeste();
  });

  test('desligada, fala só pela voz do aparelho', () async {
    final local = _LocalFalso();
    final externa = _ExternaFalsa();
    final fala =
        FalaJarvis(local: local, externa: externa, externaPronta: () => false);

    expect(await fala.falar('olá'), isTrue);
    expect(local.falas, 1);
    expect(externa.gerados, 0);
    expect(local.liberacoes, 0,
        reason: 'sem voz externa o motor do aparelho não é desligado');
    expect(fala.ultimoErro, isNull);
  });

  test('ligada, gera e toca pelo Fish Audio sem chamar a voz local', () async {
    final local = _LocalFalso();
    final externa = _ExternaFalsa();
    final fala =
        FalaJarvis(local: local, externa: externa, externaPronta: () => true);

    expect(await fala.falar('**olá** mundo'), isTrue);
    expect(externa.gerados, 1);
    expect(externa.ultimoTexto, 'olá mundo');
    expect(externa.tocado, isNotNull);
    expect(local.falas, 0);
    expect(local.liberacoes, 1,
        reason: 'com a voz externa falando o motor do aparelho é desligado');
    expect(fala.ultimoErro, isNull);
  });

  test('erro de chave ou rede cai para a voz local e explica', () async {
    final local = _LocalFalso();
    final externa = _ExternaFalsa(erro: 'A chave do Fish Audio foi recusada.');
    final fala =
        FalaJarvis(local: local, externa: externa, externaPronta: () => true);

    expect(await fala.falar('olá'), isTrue);
    expect(local.falas, 1);
    expect(local.liberacoes, 0,
        reason: 'quando a externa falha o motor do aparelho fica ligado');
    expect(fala.ultimoErro, contains('recusada'));
  });

  test('áudio gerado que não toca também cai para a voz local', () async {
    final local = _LocalFalso();
    final externa = _ExternaFalsa(toca: false);
    final fala =
        FalaJarvis(local: local, externa: externa, externaPronta: () => true);

    expect(await fala.falar('olá'), isTrue);
    expect(local.falas, 1);
    expect(fala.ultimoErro, contains('não conseguiu tocar'));
  });

  test('fala em fluxo espera o áudio externo terminar', () async {
    final local = _LocalFalso();
    final externa = _ExternaFalsa();
    final fala =
        FalaJarvis(local: local, externa: externa, externaPronta: () => true);

    expect(await fala.falarEmFluxo('primeira frase'), isTrue);
    expect(externa.aguardados, 1);
    expect(local.filas, 0);
    expect(local.liberacoes, 1,
        reason: 'no fluxo, a externa falando também libera o motor local');
  });

  test('fala em fluxo sem voz externa entra na fila do aparelho', () async {
    final local = _LocalFalso();
    final externa = _ExternaFalsa();
    final fala =
        FalaJarvis(local: local, externa: externa, externaPronta: () => false);

    expect(await fala.falarEmFluxo('primeira frase'), isTrue);
    expect(local.filas, 1);
    expect(externa.gerados, 0);
  });

  test('parar interrompe as duas vozes', () async {
    final local = _LocalFalso();
    final externa = _ExternaFalsa();
    final fala =
        FalaJarvis(local: local, externa: externa, externaPronta: () => true);

    await fala.parar();
    expect(externa.parou, isTrue);
    expect(local.parou, isTrue);
  });

  test('configuração só fica pronta com voz ligada e chave', () {
    expect(VozExternaConfig.pronta, isFalse);
    VozExternaConfig.definir(ativa: true, temChave: false);
    expect(VozExternaConfig.pronta, isFalse);
    VozExternaConfig.definir(ativa: true, temChave: true);
    expect(VozExternaConfig.pronta, isTrue);
    VozExternaConfig.definir(ativa: false, temChave: true);
    expect(VozExternaConfig.pronta, isFalse);
  });

  test('preparar já gera a frase seguinte, sem chamar duas vezes', () async {
    final local = _LocalFalso();
    final externa = _ExternaFalsa();
    final fala =
        FalaJarvis(local: local, externa: externa, externaPronta: () => true);

    fala.preparar('primeira frase');
    expect(await fala.falarEmFluxo('primeira frase'), isTrue);
    expect(externa.gerados, 1, reason: 'a geração adiantada foi refeita');
    expect(externa.aguardados, 1);
  });

  test('nuvem lenta não segura a fala: o aparelho fala e explica', () async {
    final local = _LocalFalso();
    final externa = _ExternaLenta();
    final fala = FalaJarvis(
      local: local,
      externa: externa,
      externaPronta: () => true,
      prazoExterna: const Duration(milliseconds: 40),
    );

    expect(await fala.falarEmFluxo('primeira frase'), isTrue);
    expect(local.filas, 1, reason: 'a voz do aparelho não falou na hora');
    expect(fala.ultimoErro, contains('prazo'));

    // O resto da mesma resposta fica na voz do aparelho, sem trocar no meio.
    expect(await fala.falarEmFluxo('segunda frase'), isTrue);
    expect(externa.gerados, 1, reason: 'tentou a nuvem de novo na mesma resposta');
    expect(local.filas, 2);
  });

  test('parar volta a tentar a voz externa na resposta seguinte', () async {
    final local = _LocalFalso();
    final externa = _ExternaLenta();
    final fala = FalaJarvis(
      local: local,
      externa: externa,
      externaPronta: () => true,
      prazoExterna: const Duration(milliseconds: 30),
    );

    await fala.falar('olá');
    expect(externa.gerados, 1);
    await fala.parar();
    await fala.falar('olá');
    expect(externa.gerados, 2, reason: 'parar deveria liberar a nuvem de novo');
  });

  test('discrição ligada não fala nem chama a nuvem', () async {
    Discreicao.definir(true);
    final local = _LocalFalso();
    final externa = _ExternaFalsa();
    final fala =
        FalaJarvis(local: local, externa: externa, externaPronta: () => true);

    expect(await fala.falar('olá'), isFalse);
    expect(await fala.falarEmFluxo('primeira frase'), isFalse);
    expect(local.falas, 0);
    expect(local.filas, 0);
    expect(externa.gerados, 0);
    expect(fala.ultimaVoz, VozDaFala.nenhuma);
    expect(fala.ultimoErro, Discreicao.motivoSilencio);
  });

  test('desligar a discrição devolve a voz', () async {
    Discreicao.definir(true);
    final local = _LocalFalso();
    final fala = FalaJarvis(
        local: local, externa: _ExternaFalsa(), externaPronta: () => false);
    expect(await fala.falar('olá'), isFalse);

    Discreicao.definir(false);
    expect(await fala.falar('olá'), isTrue);
    expect(local.falas, 1);
  });

  test('texto vazio não chama serviço nenhum', () async {
    final local = _LocalFalso();
    final externa = _ExternaFalsa();
    final fala =
        FalaJarvis(local: local, externa: externa, externaPronta: () => true);

    expect(await fala.falar('   '), isFalse);
    expect(local.falas, 0);
    expect(externa.gerados, 0);
  });
}

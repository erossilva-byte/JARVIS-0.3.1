import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/core/registro_ativacao.dart';
import 'package:jarvis_nova/services/kws_bridge.dart';
import 'package:jarvis_nova/services/kws_controller.dart';

class PonteFalsa implements KwsGateway {
  final eventos = StreamController<String>.broadcast();

  @override
  Stream<String> get wakeEvents => eventos.stream;

  @override
  Stream<KwsCommandEvent> get commandEvents =>
      const Stream<KwsCommandEvent>.empty();

  @override
  Future<KwsStatus> status() async => _pronto;

  @override
  Future<KwsStatus> start() async => _pronto;

  @override
  Future<KwsStatus> stop() async => _pronto;

  @override
  Future<KwsStatus> startTest({int seconds = 20}) async => _pronto;

  @override
  Future<KwsStatus> definirSensibilidade(int valor) async => _pronto;

  @override
  Future<KwsStatus> aplicarHotword() async => _pronto;

  static const _pronto = KwsStatus(
      available: true, listening: true, engine: 'falso', detail: 'escutando');
}

class RegistroFalso implements RegistroDaAtivacao {
  final List<DisparoDaAtivacao> registrados = [];
  List<DisparoDaAtivacao> guardados = [];

  @override
  Future<List<DisparoDaAtivacao>> carregar() async => guardados;

  @override
  Future<bool> registrar(DisparoDaAtivacao disparo) async {
    registrados.add(disparo);
    guardados = RegistroDeDisparos.comNovo(guardados, disparo);
    return true;
  }

  @override
  Future<bool> limpar() async {
    guardados = [];
    return true;
  }
}

void main() {
  setUp(PersonaAtiva.reiniciarParaTeste);
  tearDown(PersonaAtiva.reiniciarParaTeste);

  test('cada ativação entra no registro com a palavra e o conjunto', () async {
    final ponte = PonteFalsa();
    final registro = RegistroFalso();
    final controlador = KwsController(gateway: ponte, registro: registro);
    await controlador.initialize();

    ponte.eventos.add('▁ JA R VI S');
    await Future<void>.delayed(Duration.zero);

    expect(registro.registrados.length, 1);
    expect(registro.registrados.single.palavra, 'Jarvis',
        reason: 'o registro guarda a palavra legível, não a linha de tokens');
    expect(registro.registrados.single.conjunto, Persona.jarvis);
    expect(registro.registrados.single.confianca, isNull,
        reason: 'o motor não manda nota; o registro não inventa');

    controlador.dispose();
    await ponte.eventos.close();
  });

  test('no ULTRON, o disparo é registrado com o conjunto do ULTRON', () async {
    PersonaAtiva.definir(Persona.ultron);
    final ponte = PonteFalsa();
    final registro = RegistroFalso();
    final controlador = KwsController(gateway: ponte, registro: registro);
    await controlador.initialize();

    ponte.eventos.add('▁ UL T RO N');
    await Future<void>.delayed(Duration.zero);

    expect(registro.registrados.single.palavra, 'Ultron');
    expect(registro.registrados.single.conjunto, Persona.ultron);
    expect(registro.registrados.single.conjuntoTexto, 'conjunto do ULTRON');

    controlador.dispose();
    await ponte.eventos.close();
  });
}

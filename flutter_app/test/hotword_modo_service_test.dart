import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/hotword_por_modo.dart';
import 'package:jarvis_nova/core/persona.dart';
import 'package:jarvis_nova/services/conjuntos_empacotados.dart';
import 'package:jarvis_nova/services/hotword_modo_service.dart';
import 'package:jarvis_nova/services/kws_bridge.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Ponte falsa: registra o pedido de rearme e pode falhar de propósito.
class KwsFalso implements KwsGateway {
  int rearmes = 0;
  bool falha = false;

  @override
  Stream<String> get wakeEvents => const Stream<String>.empty();

  @override
  Stream<KwsCommandEvent> get commandEvents =>
      const Stream<KwsCommandEvent>.empty();

  @override
  Future<KwsStatus> status() async => _parado;

  @override
  Future<KwsStatus> start() async => _parado;

  @override
  Future<KwsStatus> stop() async => _parado;

  @override
  Future<KwsStatus> startTest({int seconds = 20}) async => _parado;

  @override
  Future<KwsStatus> definirSensibilidade(int valor) async => _parado;

  @override
  Future<KwsStatus> aplicarHotword() async {
    rearmes++;
    if (falha) throw StateError('ponte caiu');
    return _parado;
  }

  static const _parado = KwsStatus(
      available: true, listening: false, engine: 'falso', detail: 'parado');
}

void main() {
  setUp(() async {
    PersonaAtiva.reiniciarParaTeste();
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(PersonaAtiva.reiniciarParaTeste);

  test('gravar usa as linhas do arquivo empacotado', () async {
    final servico = HotwordModoService(
      gateway: KwsFalso(),
      conjuntos: ConjuntosEmpacotados(
          ler: (caminho) async => caminho.contains('ultron')
              ? '# do APK\n▁ UL T RO N\n▁ AL T RO N\n'
              : '▁JA R VI S\n'),
    );

    expect(await servico.gravar(Persona.ultron), isTrue);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(HotwordDoModo.chaveLinhasUltron),
        '▁ UL T RO N\n▁ AL T RO N');
  });

  test('sem arquivo empacotado, gravar cai para o conjunto do núcleo',
      () async {
    final servico = HotwordModoService(
      gateway: KwsFalso(),
      conjuntos: ConjuntosEmpacotados(
          ler: (_) async => throw StateError('asset faltando')),
    );

    expect(await servico.gravar(Persona.ultron), isTrue);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(HotwordDoModo.chaveLinhasUltron),
        HotwordDoModo.conjunto(Persona.ultron).linhas.join('\n'));
  });

  test('o conjunto do ULTRON conta como gravado quando vem do APK',
      () async {
    final servico = HotwordModoService(
      gateway: KwsFalso(),
      conjuntos: ConjuntosEmpacotados(ler: (_) async => '▁ UL T RO N\n'),
    );

    expect(await servico.conjuntoUltronGravado(), isTrue);
  });

  test('sem preferência e sem arquivo, o ULTRON não conta como gravado',
      () async {
    final servico = HotwordModoService(
      gateway: KwsFalso(),
      conjuntos: ConjuntosEmpacotados(
          ler: (_) async => throw StateError('asset faltando')),
    );

    expect(await servico.conjuntoUltronGravado(), isFalse);
  });

  test('gravar o ULTRON escreve o conjunto dele e a persona', () async {
    final servico = HotwordModoService(gateway: KwsFalso());

    expect(await servico.gravar(Persona.ultron), isTrue);

    final prefs = await SharedPreferences.getInstance();
    final linhas = prefs.getString(HotwordDoModo.chaveLinhasUltron) ?? '';
    expect(linhas.split('\n').length, 3);
    expect(linhas, contains('▁ UL T RO N'));
    expect(prefs.getString(HotwordDoModo.chaveDaPersona), 'ultron');
    expect(prefs.getString(HotwordDoModo.chaveLinhasJarvis), isNull,
        reason: 'o conjunto do JARVIS não pode ser sobrescrito');
  });

  test('gravar o JARVIS escreve o conjunto dele, sem tocar no ULTRON', () async {
    final servico = HotwordModoService(gateway: KwsFalso());
    await servico.gravar(Persona.ultron);

    expect(await servico.gravar(Persona.jarvis), isTrue);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(HotwordDoModo.chaveLinhasJarvis), isNotEmpty);
    expect(prefs.getString(HotwordDoModo.chaveLinhasUltron), isNotEmpty,
        reason: 'a volta ao JARVIS não precisa apagar o conjunto do ULTRON');
    expect(prefs.getString(HotwordDoModo.chaveDaPersona), 'jarvis');
  });

  test('aplicar grava e pede um rearme ao detector', () async {
    final ponte = KwsFalso();
    final servico = HotwordModoService(gateway: ponte);
    PersonaAtiva.definir(Persona.ultron);

    final resultado = await servico.aplicar();

    expect(resultado.gravou, isTrue);
    expect(resultado.rearmou, isTrue);
    expect(ponte.rearmes, 1);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(HotwordDoModo.chaveDaPersona), 'ultron');
  });

  test('ponte caída não vira promessa de escuta', () async {
    final ponte = KwsFalso()..falha = true;
    final servico = HotwordModoService(gateway: ponte);

    final resultado = await servico.aplicar(persona: Persona.ultron);

    expect(resultado.gravou, isTrue, reason: 'as linhas ficaram gravadas');
    expect(resultado.rearmou, isFalse, reason: 'o detector não religou');
    expect(ponte.rearmes, 1);
  });

  test('falha ao gravar nem tenta rearmar', () async {
    final ponte = KwsFalso();
    final servico = HotwordModoService(
      gateway: ponte,
      prefs: () => Future<SharedPreferences>.error(StateError('sem prefs')),
    );

    final resultado = await servico.aplicar(persona: Persona.ultron);

    expect(resultado.gravou, isFalse);
    expect(resultado.rearmou, isFalse);
    expect(ponte.rearmes, 0);
  });

  test('o conjunto atual segue a persona em vigor', () async {
    final servico = HotwordModoService(gateway: KwsFalso());
    expect(servico.conjuntoAtual().persona, Persona.jarvis);

    PersonaAtiva.definir(Persona.ultron);
    expect(servico.conjuntoAtual().persona, Persona.ultron);
    expect(servico.conjuntoAtual().linhas.first, '▁ UL T RO N');
  });
}

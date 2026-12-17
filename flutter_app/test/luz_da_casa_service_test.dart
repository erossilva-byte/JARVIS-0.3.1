import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:jarvis_nova/core/luz_da_casa.dart';
import 'package:jarvis_nova/services/comandos_android_service.dart';
import 'package:jarvis_nova/services/luz_da_casa_service.dart';
import 'package:jarvis_nova/services/luz_da_casa_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Aparelho falso: registra a lanterna sem canal Android.
ExecutorComandosAndroid comandosFalsos(List<bool> lanternas) =>
    ExecutorComandosAndroid(chamada: (metodo, argumentos) async {
      expect(metodo, 'lanterna');
      lanternas.add(argumentos['ligar'] == true);
      return {'ligar': true, 'mensagem': 'Lanterna ligada.'};
    });

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('primeira vez pergunta e não acende nada', () async {
    final lanternas = <bool>[];
    var pediuRede = false;
    final luz = LuzDaCasaService(
      comandos: comandosFalsos(lanternas),
      buscar: (url) async {
        pediuRede = true;
        return http.Response('{"ison":true}', 200);
      },
    );

    final resultado = await luz.executarTexto('liga a luz');

    expect(resultado!.perguntou, isTrue);
    expect(resultado.ok, isFalse);
    expect(resultado.mensagem, contains('lanterna'));
    expect(luz.aguardandoResposta, isTrue);
    expect(lanternas, isEmpty, reason: 'nada pode acender sem escolha');
    expect(pediuRede, isFalse);
  });

  test('resposta “lanterna” memoriza e executa o pedido pendente', () async {
    final lanternas = <bool>[];
    final luz = LuzDaCasaService(
      comandos: comandosFalsos(lanternas),
      buscar: (url) async => http.Response('{"ison":true}', 200),
    );
    await luz.executarTexto('liga a luz');

    final resposta = await luz.executarTexto('lanterna');

    expect(resposta!.ok, isTrue);
    expect(resposta.mensagem, contains('Memorizei'));
    expect(lanternas, [true]);
    expect(await LuzDaCasaStore().carregarEscolha(), EscolhaDeLuz.lanterna);
    expect(luz.aguardandoResposta, isFalse);
  });

  test('pedido explícito de lanterna ignora a escolha de lâmpada', () async {
    SharedPreferences.setMockInitialValues(
        {LuzDaCasaStore.chaveEscolha: 'lampada'});
    final lanternas = <bool>[];
    final luz = LuzDaCasaService(comandos: comandosFalsos(lanternas));

    final resultado = await luz.executarTexto('desliga a lanterna');

    expect(resultado!.ok, isTrue);
    expect(lanternas, [false]);
  });

  test('lâmpada sem endereço diz que não está configurada', () async {
    SharedPreferences.setMockInitialValues(
        {LuzDaCasaStore.chaveEscolha: 'lampada'});
    final luz = LuzDaCasaService(
      comandos: comandosFalsos([]),
      buscar: (url) async => http.Response('{"ison":true}', 200),
    );

    final resultado = await luz.executarTexto('liga a luz');

    expect(resultado!.ok, isFalse);
    expect(resultado.mensagem, contains('não está configurada'));
  });

  test('lâmpada configurada acende e confirma pela Shelly', () async {
    SharedPreferences.setMockInitialValues({
      LuzDaCasaStore.chaveEscolha: 'lampada',
      LuzDaCasaStore.chaveHost: '192.168.0.50',
    });
    final pedidas = <Uri>[];
    final luz = LuzDaCasaService(
      comandos: comandosFalsos([]),
      buscar: (url) async {
        pedidas.add(url);
        return http.Response('{"ison":true}', 200);
      },
    );

    final resultado = await luz.executarTexto('acende a luz da sala');

    expect(resultado!.ok, isTrue);
    expect(resultado.mensagem, contains('confirmada'));
    expect(pedidas.single.toString(),
        'http://192.168.0.50/relay/0?turn=on');
  });

  test('lâmpada que não confirmou o estado não vira sucesso', () async {
    SharedPreferences.setMockInitialValues({
      LuzDaCasaStore.chaveEscolha: 'lampada',
      LuzDaCasaStore.chaveHost: '192.168.0.50',
    });
    final luz = LuzDaCasaService(
      comandos: comandosFalsos([]),
      buscar: (url) async => http.Response('{"ison":false}', 200),
    );

    final resultado = await luz.executarTexto('liga a luz');

    expect(resultado!.ok, isFalse);
    expect(resultado.mensagem, contains('não foi cumprido'));
  });

  test('Shelly fora do ar não é dada como acesa', () async {
    SharedPreferences.setMockInitialValues({
      LuzDaCasaStore.chaveEscolha: 'lampada',
      LuzDaCasaStore.chaveHost: '192.168.0.50',
    });
    final luz = LuzDaCasaService(
      comandos: comandosFalsos([]),
      buscar: (url) async => throw Exception('sem rede'),
    );

    final resultado = await luz.executarTexto('liga a luz');

    expect(resultado!.ok, isFalse);
    expect(resultado.mensagem, contains('Nada foi confirmado'));
  });

  test('frase que não é luz devolve null e não pergunta', () async {
    final luz = LuzDaCasaService(comandos: comandosFalsos([]));

    expect(await luz.executarTexto('qual é a capital da França?'), isNull);
    expect(await luz.executarTexto('liga para a Bia'), isNull);
    expect(luz.aguardandoResposta, isFalse);
  });
}

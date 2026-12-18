import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/modo_tatico.dart';
import 'package:jarvis_nova/services/comandos_android_service.dart';

void main() {
  test('abrir app percorre preparar → alvo → abrir → efeito → relatar',
      () async {
    final chamadas = <String>[];
    final executor = ExecutorComandosAndroid(chamada: (metodo, argumentos) async {
      chamadas.add(metodo);
      expect((argumentos['nome'] as String).toLowerCase(), contains('whatsapp'));
      return {
        'ambiguo': false,
        'app': 'WhatsApp',
        'pacote': 'com.whatsapp',
        'mensagem': 'Abertura de WhatsApp enviada ao Android.',
      };
    });

    final resultado = await executor.executar('abre o whatsapp');

    expect(resultado!.ok, isTrue);
    expect(chamadas, ['abrirApp']);
    expect(
      resultado.caminho,
      'preparar → achar o alvo → abrir → verificar o efeito → relatar',
    );
  });

  test('mais de um app com o mesmo nome para em achar o alvo', () async {
    final executor = ExecutorComandosAndroid(chamada: (metodo, argumentos) async {
      return {
        'ambiguo': true,
        'opcoes': ['WhatsApp', 'WhatsApp Business'],
        'mensagem': 'Encontrei mais de um app: WhatsApp, WhatsApp Business.',
      };
    });

    final resultado = await executor.executar('abre o whatsapp');

    expect(resultado!.ok, isFalse);
    expect(resultado.ambiguo, isTrue);
    expect(resultado.caminho, 'preparar → achar o alvo (parou)');
  });

  test('app não instalado para no alvo, com o motivo do Android', () async {
    final executor = ExecutorComandosAndroid(chamada: (metodo, argumentos) async {
      throw PlatformException(
        code: 'app_nao_encontrado',
        message: 'Nenhum app instalado corresponde a "whatsapp".',
      );
    });

    final resultado = await executor.executar('abre o whatsapp');

    expect(resultado!.ok, isFalse);
    expect(resultado.caminho, 'preparar → achar o alvo (parou)');
    expect(resultado.mensagem, contains('Nenhum app instalado'));
  });

  test('falha ao abrir o app encontrado para em abrir', () async {
    final executor = ExecutorComandosAndroid(chamada: (metodo, argumentos) async {
      throw PlatformException(
        code: 'app_falhou',
        message: 'O Android recusou abrir "WhatsApp": permissão negada',
      );
    });

    final resultado = await executor.executar('abre o whatsapp');

    expect(resultado!.ok, isFalse);
    // O Android não confirmou qual app foi achado; o caminho não inventa a
    // etapa e mostra só que parou em abrir.
    expect(resultado.caminho, 'preparar → abrir (parou)');
  });

  test('sem a ponte Android a abertura para no alvo', () async {
    final executor = ExecutorComandosAndroid(
      chamada: (metodo, argumentos) async =>
          throw MissingPluginException('sem canal'),
    );

    final resultado = await executor.executar('abre o whatsapp');

    expect(resultado!.ok, isFalse);
    // Sem ponte nada foi procurado: o caminho não pode dizer que o app foi
    // achado nem que a abertura foi tentada.
    expect(resultado.caminho, 'preparar → achar o alvo (parou)');
  });

  test('comando que não é abertura de app não ganha caminho inventado',
      () async {
    final executor = ExecutorComandosAndroid(
      chamada: (metodo, argumentos) async => {'ligar': true},
    );

    final resultado = await executor.executar('liga a lanterna');

    expect(resultado!.ok, isTrue);
    expect(resultado.caminho, isEmpty);
  });

  test('modo Estudos recusa a lanterna antes da ponte Android', () async {
    ModoTaticoAtivo.definir(ModoTatico.estudos);
    addTearDown(ModoTaticoAtivo.reiniciarParaTeste);
    var chamou = false;
    final executor = ExecutorComandosAndroid(chamada: (metodo, argumentos) async {
      chamou = true;
      return {'ligar': true};
    });

    final resultado = await executor.executar('liga a lanterna');

    expect(resultado!.ok, isFalse);
    expect(resultado.mensagem, contains('modo Estudos'));
    expect(resultado.acao, 'ligar a lanterna');
    expect(chamou, isFalse, reason: 'o Android nem deve receber o pedido');
  });

  test('modo Engenharia libera a lanterna (grupo aparelho)', () async {
    ModoTaticoAtivo.definir(ModoTatico.engenharia);
    addTearDown(ModoTaticoAtivo.reiniciarParaTeste);
    final executor = ExecutorComandosAndroid(
      chamada: (metodo, argumentos) async => {'ligar': true},
    );

    final resultado = await executor.executar('liga a lanterna');

    expect(resultado!.ok, isTrue);
  });
}

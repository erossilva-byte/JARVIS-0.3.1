import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_nova/core/controle_pc.dart';
import 'package:jarvis_nova/services/controle_pc_service.dart';

const _token = '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
const _impressao = '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
const _credencial = CredencialDeControle(
    porta: 47601, token: _token, certificado: _impressao);

/// Transporte falso: responde a fila na ordem e guarda o que foi enviado.
class _EnvioFalso {
  _EnvioFalso(this.respostas);

  final List<({int status, Object? corpo})> respostas;
  final List<({String metodo, Uri endereco, String? corpo, Map<String, String> cabecalhos})> pedidos = [];
  Object? erro;

  Future<({int status, Object? corpo})> chamar(
    Uri endereco, {
    String metodo = 'GET',
    Map<String, String> cabecalhos = const {},
    String? corpo,
  }) async {
    pedidos.add((metodo: metodo, endereco: endereco, corpo: corpo, cabecalhos: cabecalhos));
    final falha = erro;
    if (falha != null) throw falha;
    if (respostas.isEmpty) {
      throw StateError('o teste pediu mais respostas do que a fila tinha');
    }
    return respostas.removeAt(0);
  }
}

ControlePcService _servico(_EnvioFalso envio, {int consultas = 3}) =>
    ControlePcService(
      host: '192.168.0.10',
      credencial: _credencial,
      envio: envio.chamar,
      espera: Duration.zero,
      consultasMaximas: consultas,
    );

void main() {
  final volume = acaoDoPc('volume')!;
  final desligar = acaoDoPc('desligar')!;

  test('envia para /jarvis/controle com Bearer e envelope válido', () async {
    final envio = _EnvioFalso([
      (status: 200, corpo: {'ok': true, 'resultado': 'volume: aumentar no PC'}),
    ]);
    final resultado = await _servico(envio).executar(volume, argumento: 'aumentar');

    expect(resultado.ok, isTrue);
    expect(resultado.mensagem, 'volume: aumentar no PC');
    final pedido = envio.pedidos.single;
    expect(pedido.metodo, 'POST');
    expect(pedido.endereco.toString(), 'https://192.168.0.10:47601/jarvis/controle');
    expect(pedido.cabecalhos['Authorization'], 'Bearer $_token');
    final corpo = jsonDecode(pedido.corpo!) as Map<String, Object?>;
    expect(corpo['protocolo'], protocoloDoControle);
    expect(corpo['acao'], 'volume');
    expect(corpo['argumentos'], {'argumento': 'aumentar'});
    expect((corpo['id'] as String).length, 32);
  });

  test('ação perigosa pendente é consultada até ser aceita', () async {
    final envio = _EnvioFalso([
      (status: 202, corpo: {'pendente': true, 'id': 'x'}),
      (status: 200, corpo: {'estado': 'aguardando', 'id': 'x'}),
      (status: 200, corpo: {'estado': 'aceito', 'id': 'x', 'resultado': 'PC desligando'}),
    ]);
    var avisou = 0;
    final resultado = await _servico(envio)
        .executar(desligar, aoAguardar: () => avisou += 1);

    expect(avisou, 1);
    expect(resultado.estado, EstadoDoControle.executado);
    expect(resultado.mensagem, 'PC desligando');
    expect(envio.pedidos.length, 3);
    expect(envio.pedidos[1].metodo, 'GET');
    expect(envio.pedidos[1].endereco.path, startsWith('/jarvis/controle/'));
  });

  test('recusa no PC volta explicada e não vira sucesso', () async {
    final envio = _EnvioFalso([
      (status: 202, corpo: {'pendente': true, 'id': 'x'}),
      (status: 200,
          corpo: {'estado': 'recusado', 'erro': 'A pessoa recusou na tela do computador.'}),
    ]);
    final resultado = await _servico(envio).executar(desligar);
    expect(resultado.ok, isFalse);
    expect(resultado.mensagem, contains('recusou'));
  });

  test('sem confirmação dentro do prazo termina em expirado', () async {
    final envio = _EnvioFalso([
      (status: 202, corpo: {'pendente': true, 'id': 'x'}),
      (status: 200, corpo: {'estado': 'aguardando'}),
      (status: 200, corpo: {'estado': 'aguardando'}),
    ]);
    final resultado = await _servico(envio, consultas: 2).executar(desligar);
    expect(resultado.estado, EstadoDoControle.expirado);
    expect(resultado.mensagem, contains('Ninguém confirmou'));
  });

  test('token revogado (401) explica o que fazer', () async {
    final envio = _EnvioFalso([
      (status: 401, corpo: {'erro': 'token inválido'}),
    ]);
    final resultado = await _servico(envio).executar(volume, argumento: 'mudo');
    expect(resultado.estado, EstadoDoControle.recusado);
    expect(resultado.mensagem, contains('pareie de novo'));
  });

  test('falha de rede vira mensagem em português, não exceção', () async {
    final envio = _EnvioFalso([])..erro = Exception('sem rota');
    final resultado = await _servico(envio).executar(volume, argumento: 'mudo');
    expect(resultado.estado, EstadoDoControle.falhou);
    expect(resultado.mensagem, contains('PC'));
  });

  test('pedido torto não chega à rede', () async {
    final envio = _EnvioFalso([]);
    final resultado = await _servico(envio).executar(volume, argumento: 'no_talo');
    expect(resultado.estado, EstadoDoControle.falhou);
    expect(resultado.mensagem, contains('aceita'));
    expect(envio.pedidos, isEmpty);
  });
}

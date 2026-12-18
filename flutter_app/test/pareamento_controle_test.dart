import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'dart:io';

import 'package:jarvis_nova/core/controle_pc.dart';
import 'package:jarvis_nova/core/pareamento.dart';
import 'package:jarvis_nova/services/pareamento_service.dart';
import 'package:jarvis_nova/services/pareamento_store.dart';

const _token = '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';

/// Serviço real, em porta livre, sem armazenamento (nada toca o disco).
Future<PareamentoService> _servico() async {
  final servico = PareamentoService(porta: 0, versao: 'teste');
  await servico.iniciar();
  await servico.abrirOferta();
  return servico;
}

/// Cliente de teste do canal: aceita o certificado autoassinado do celular
/// (quem prende impressão é o PC de verdade, no teste em Node).
Future<({int status, String corpo})> _parear(PareamentoService servico,
    {String? controle}) async {
  final corpo = <String, Object?>{
    'dispositivo': 'PC de teste',
    'prova': provaDePareamento(servico.oferta!.codigo, servico.oferta!.desafio),
    if (controle != null) 'controle': jsonDecode(controle),
  };
  final cliente = HttpClient()
    ..badCertificateCallback = (cert, host, porta) => true;
  try {
    final pedido = await cliente.postUrl(
        Uri.parse('https://127.0.0.1:${servico.portaAtual}/jarvis/parear'));
    pedido.headers.contentType = ContentType.json;
    pedido.write(jsonEncode(corpo));
    final resposta = await pedido.close();
    return (status: resposta.statusCode, corpo: await resposta.transform(utf8.decoder).join());
  } finally {
    cliente.close(force: true);
  }
}

/// Armazenamento em memória: prova o [PareamentoStore] sem tocar no aparelho.
class _Memoria implements ArmazenamentoDePareamento {
  final valores = <String, String>{};

  @override
  String? ler(String chave) => valores[chave];

  @override
  Future<bool> gravar(String chave, String valor) async {
    valores[chave] = valor;
    return true;
  }

  @override
  Future<bool> apagar(String chave) async {
    valores.remove(chave);
    return true;
  }
}

void main() {
  test('limite de força bruta bloqueia o IP após 10 erros e libera depois', () {
    final controle = ControleDeForcaBruta();
    final t0 = DateTime.utc(2026, 12, 18, 12);
    for (var i = 0; i < limiteFalhasPareamento; i++) {
      expect(controle.bloqueado('192.168.0.50', t0), isFalse);
      controle.registrarFalha('192.168.0.50', t0);
    }
    expect(controle.bloqueado('192.168.0.50', t0), isTrue);
    expect(controle.segundosBloqueado('192.168.0.50', t0),
        bloqueioPareamento.inSeconds);
    // Outro IP não é afetado.
    expect(controle.bloqueado('192.168.0.51', t0), isFalse);
    // Depois do bloqueio, volta a tentar.
    final depois = t0.add(bloqueioPareamento);
    expect(controle.bloqueado('192.168.0.50', depois), isFalse);
  });

  test('sucesso zera falhas recentes do IP', () {
    final controle = ControleDeForcaBruta();
    final t0 = DateTime.utc(2026, 12, 18, 12);
    for (var i = 0; i < 9; i++) {
      controle.registrarFalha('192.168.0.50', t0);
    }
    controle.registrarSucesso('192.168.0.50');
    controle.registrarFalha('192.168.0.50', t0);
    expect(controle.bloqueado('192.168.0.50', t0), isFalse);
  });

  test('pareamento registra auditoria local sem expor token', () async {
    final servico = await _servico();
    addTearDown(servico.fechar);
    await _parear(servico);
    expect(servico.auditoria.any((e) => e.contains('parear:ok')), isTrue);
    for (final evento in servico.auditoria) {
      expect(evento, isNot(contains(servico.registro!.token)));
    }
  }, skip: false);

  test('pareamento com credencial de controle guarda porta e token', () async {
    final servico = await _servico();
    final resposta = await _parear(servico,
        controle:
            '{"porta": 47601, "token": "$_token", "certificado": "$_token"}');
    addTearDown(servico.fechar);

    expect(resposta.status, 200);
    expect(servico.registro, isNotNull);
    final credencial = servico.registro!.controle;
    expect(credencial, isNotNull);
    expect(credencial!.porta, 47601);
    expect(credencial.token, _token);
    expect(servico.registro!.podeControlarPc, isTrue);
  });

  test('credencial torta não derruba o pareamento de leitura', () async {
    final servico = await _servico();
    final resposta = await _parear(servico,
        controle:
            '{"porta": 80, "token": "curto", "certificado": "curto"}');
    addTearDown(servico.fechar);

    expect(resposta.status, 200);
    expect(servico.registro!.controle, isNull);
    expect(servico.registro!.podeControlarPc, isFalse);
  });

  test('pareamento antigo (sem bloco controle) continua só de leitura',
      () async {
    final servico = await _servico();
    final resposta = await _parear(servico);
    addTearDown(servico.fechar);

    expect(resposta.status, 200);
    expect(servico.registro!.controle, isNull);
  });

  test('o armazenamento guarda, lê e esquece o pareamento', () async {
    final guardado = _Memoria();
    final store = PareamentoStore(guardado);
    expect(store.carregar(), isNull);

    final registro = RegistroPareamento(
      dispositivo: 'PC da sala',
      ip: '192.168.0.10',
      porta: 47600,
      token: _token,
      criadoEm: DateTime.utc(2026, 11, 29, 10),
      controle: const CredencialDeControle(
          porta: 47601, token: _token, certificado: _token),
    );
    expect(await store.salvar(registro), isTrue);
    final lido = store.carregar();
    expect(lido, isNotNull);
    expect(lido!.ip, '192.168.0.10');
    expect(lido.controle!.porta, 47601);

    expect(await store.esquecer(), isTrue);
    expect(store.carregar(), isNull);

    // Texto torto no armazenamento não derruba a tela: volta vazio.
    guardado.valores[PareamentoStore.chave] = 'não é json';
    expect(store.carregar(), isNull);
  });

  test('registro viaja para o armazenamento e volta com a credencial',
      () {
    final original = RegistroPareamento(
      dispositivo: 'PC da sala',
      ip: '192.168.0.10',
      porta: 47600,
      token: _token,
      criadoEm: DateTime.utc(2026, 11, 29, 10),
      controle: const CredencialDeControle(
          porta: 47601, token: _token, certificado: _token),
    );
    final relido = RegistroPareamento.deMapa(original.paraMapa())!;
    expect(relido.dispositivo, 'PC da sala');
    expect(relido.controle!.porta, 47601);
    expect(relido.controle!.token, _token);
    expect(relido.podeControlarPc, isTrue);

    final antigo = RegistroPareamento.deMapa({
      'dispositivo': 'PC antigo',
      'ip': '10.0.0.2',
      'porta': 47600,
      'token': _token,
      'criadoEm': '2026-11-20T10:00:00.000Z',
    })!;
    expect(antigo.controle, isNull);
    expect(antigo.podeControlarPc, isFalse);
  });
}

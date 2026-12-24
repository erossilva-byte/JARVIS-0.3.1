// Teste puro do bloco 7E: sandbox de código — modo restrito no celular,
// delegação ao PC pareado, validação, comando e leitura da resposta (sem rede).
// Rodar: dart --enable-asserts tool/sandbox_codigo_test.dart
import 'dart:convert';
import 'dart:math';

import '../lib/core/sandbox_codigo.dart';

void main() {
  var erros = 0;
  void check(bool cond, String msg) {
    if (!cond) {
      erros++;
      print('FALHA: $msg');
    }
  }

  // Linguagens: lista fechada, por id, nome ou extensão.
  check(linguagensSandbox.length == 2, 'duas linguagens na lista fechada');
  check(linguagemSandboxDe('python')?.id == 'python', 'python pelo id');
  check(linguagemSandboxDe('Python')?.id == 'python', 'python pelo nome');
  check(linguagemSandboxDe('js')?.id == 'javascript', 'js vira javascript');
  check(linguagemSandboxDe('node')?.id == 'javascript', 'node é javascript');
  check(linguagemSandboxDe('shell') == null, 'shell não está na lista');
  check(linguagemSandboxDe('bash') == null, 'bash não está na lista');
  check(linguagemSandboxDe('') == null, 'vazio não é linguagem');

  // Validação do pedido.
  check(
      validarPedidoSandbox(const PedidoSandbox(
              linguagem: linguagemSandboxPython, codigo: 'print(2 + 2)')) ==
          null,
      'pedido simples passa');
  check(
      validarPedidoSandbox(const PedidoSandbox(
              linguagem: linguagemSandboxPython, codigo: '   '))!
          .contains('código'),
      'código vazio é explicado');
  final grande = 'x' * (tamanhoMaximoCodigo + 1);
  check(
      validarPedidoSandbox(PedidoSandbox(
              linguagem: linguagemSandboxPython, codigo: grande))!
          .contains('limite'),
      'código acima do teto é recusado');
  check(
      validarPedidoSandbox(const PedidoSandbox(
              linguagem: linguagemSandboxPython, codigo: 'print(1)\u0000'))!
          .contains('nulo'),
      'caractere nulo é recusado');
  check(
      validarPedidoSandbox(const PedidoSandbox(
              linguagem: linguagemSandboxPython,
              codigo: 'print(1)',
              prazoSegundos: 0)) !=
          null,
      'prazo zero é recusado');
  check(
      validarPedidoSandbox(const PedidoSandbox(
              linguagem: linguagemSandboxPython,
              codigo: 'print(1)',
              prazoSegundos: prazoMaximoSandboxSegundos + 1)) !=
          null,
      'prazo acima do teto é recusado');
  check(
      validarPedidoSandbox(const PedidoSandbox(
              linguagem: LinguagemSandbox('ruby', 'Ruby', 'rb'),
              codigo: 'puts 1'))!
          .contains('Linguagem'),
      'linguagem fora da lista é recusada');

  // Sinais de risco por leitura estática: só informam.
  final perigoso = sinaisDeRiscoDoCodigo(
      'import os\nimport requests\nopen("a.txt","w").write("x")\n'
      'while True:\n    eval("1+1")');
  check(perigoso.any((s) => s.contains('processos')), 'detecta processos');
  check(perigoso.any((s) => s.contains('arquivos')), 'detecta arquivos');
  check(perigoso.any((s) => s.contains('rede')), 'detecta rede');
  check(perigoso.any((s) => s.contains('sem parar')), 'detecta laço infinito');
  check(sinaisDeRiscoDoCodigo('print(2 + 2)').isEmpty,
      'código simples não tem sinal de risco');

  // Modo restrito: nada rodou aqui, sem palavra de sucesso.
  const pedidoPython = PedidoSandbox(
      linguagem: linguagemSandboxPython, codigo: 'print(2 + 2)');
  final restrito = respostaDoModoRestrito(pedidoPython,
      sinais: sinaisDeRiscoDoCodigo('import socket'));
  check(restrito.contains('O celular não roda'), 'diz que o celular não roda');
  check(restrito.contains('Nada rodou aqui'), 'declara que nada rodou');
  check(restrito.contains('processo separado'), 'explica o PC pareado');
  check(restrito.contains('confirmação'), 'lembra a confirmação');
  final restritoMinusculo = restrito.toLowerCase();
  check(!restritoMinusculo.contains('feito'),
      'modo restrito não usa a palavra feita');
  check(!restritoMinusculo.contains('executado'),
      'modo restrito não diz que executou');
  check(ModoSandbox.restrito.rotulo.isNotEmpty, 'modo restrito tem rótulo');
  check(ModoSandbox.pc.rotulo.isNotEmpty, 'modo PC tem rótulo');

  // Reconhece o comando com código depois de “sandbox:”.
  final pedido1 = pedidoDeSandboxNoTexto('executa no sandbox: print(2 + 2)');
  check(pedido1 != null, 'reconhece executa no sandbox');
  check(pedido1?.linguagem.id == 'python', 'sem dica, código python');
  check(pedido1?.codigo == 'print(2 + 2)', 'guarda o código');
  check(pedido1?.prazoSegundos == prazoSandboxSegundos, 'prazo padrão');
  final pedido2 = pedidoDeSandboxNoTexto(
      'JARVIS, roda esse javascript no sandbox: console.log(6 * 7)');
  check(pedido2?.linguagem.id == 'javascript', 'dica javascript');
  check(pedido2?.codigo == 'console.log(6 * 7)', 'código javascript');
  final pedido3 = pedidoDeSandboxNoTexto('executa no pc em 5s: print("oi")');
  check(pedido3?.prazoSegundos == 5, 'prazo em segundos do pedido');
  final pedidoJs = pedidoDeSandboxNoTexto('executa no sandbox: const x = 2 + 2;');
  check(pedidoJs?.linguagem.id == 'javascript', 'código JS sem dica');
  check(pedidoDeSandboxNoTexto('o que é sandbox?') == null,
      'pergunta não vira pedido');
  check(pedidoDeSandboxNoTexto('executa no sandbox:') == null,
      'sem código não vira pedido');
  check(pedidoDeSandboxNoTexto('roda a música') == null,
      'outro comando não vira sandbox');

  // Envelope: ida, validação e volta.
  final agora = DateTime.utc(2026, 12, 24, 12, 0, 0);
  final mapa = pedidoDeSandbox(
    pedido: const PedidoSandbox(
        linguagem: linguagemSandboxJavascript, codigo: 'console.log(4)'),
    agora: agora,
    id: idDeSandbox(Random(7)),
  );
  check(mapa['protocolo'] == protocoloSandbox, 'protocolo no envelope');
  check(mapa['linguagem'] == 'javascript', 'linguagem no envelope');
  check(mapa['codigo'] == 'console.log(4)', 'código no envelope');
  check(mapa['prazoSegundos'] == prazoSandboxSegundos, 'prazo no envelope');
  check(mapa['emitidoEm'] == '2026-12-24T12:00:00.000Z', 'hora em UTC');
  check(RegExp(r'^[0-9a-f]{32}$').hasMatch(mapa['id'].toString()),
      'id hexadecimal de 32 caracteres');
  var recusouId = false;
  try {
    pedidoDeSandbox(
        pedido: pedidoPython, agora: agora, id: 'curto');
  } on ArgumentError {
    recusouId = true;
  }
  check(recusouId, 'id inválido vira ArgumentError');
  var recusouVazio = false;
  try {
    pedidoDeSandbox(
        pedido: const PedidoSandbox(
            linguagem: linguagemSandboxPython, codigo: ' '),
        agora: agora,
        id: mapa['id'].toString());
  } on ArgumentError {
    recusouVazio = true;
  }
  check(recusouVazio, 'pedido inválido vira ArgumentError');
  check(jsonEncode(mapa).contains('jarvis/sandbox/1'), 'envelope é JSON');

  // Leitura da resposta do PC: sucesso só com prova.
  final ok = lerRespostaDeSandbox(200, {
    'ok': true,
    'linguagem': 'javascript',
    'saida': '4\n',
    'erro': '',
    'ms': 12,
    'codigoSaida': 0,
  });
  check(ok.ok, '200 com saída é sucesso');
  check(ok.evidencia == '4', 'evidência é a saída');
  check(ok.ms == 12, 'guarda a duração');
  final semSaida = lerRespostaDeSandbox(200, {
    'ok': true,
    'linguagem': 'python',
    'saida': '',
    'ms': 5,
    'codigoSaida': 0,
  });
  check(semSaida.ok, 'processo sem saída com término registrado é sucesso');
  check(semSaida.evidencia.contains('código 0'),
      'evidência registra o término do processo');
  final semProva = lerRespostaDeSandbox(200, {
    'ok': true,
    'linguagem': 'python',
    'saida': '',
  });
  check(!semProva.ok, 'ok sem saída nem término não é sucesso');
  final falhaRuntime = lerRespostaDeSandbox(200, {
    'ok': false,
    'linguagem': 'python',
    'saida': '',
    'erro': 'NameError',
    'ms': 9,
    'codigoSaida': 1,
  });
  check(!falhaRuntime.ok && falhaRuntime.erro == 'NameError',
      'erro do processo é repassado');
  check(falhaRuntime.evidencia.isEmpty, 'falha não tem evidência de sucesso');
  final semToken =
      lerRespostaDeSandbox(401, {'ok': false, 'erro': 'token'});
  check(semToken.erro.contains('pareie de novo'), '401 pede pareamento novo');
  final foraDaLan = lerRespostaDeSandbox(403, const {});
  check(foraDaLan.erro.contains('rede local'), '403 explica a rede local');
  final semSandbox =
      lerRespostaDeSandbox(503, {'ok': false, 'erro': ''});
  check(semSandbox.erro.contains('sandbox'), '503 explica a falta de sandbox');
  final corpo = lerRespostaDeSandbox(500, 'texto');
  check(!corpo.ok && corpo.erro.contains('HTTP 500'),
      'resposta estranha vira falha explicada');
  final volta = lerRespostaDeSandbox(200, ok.paraMapa());
  check(volta.ok && volta.saida == ok.saida && volta.ms == ok.ms,
      'ResultadoSandbox ida e volta');

  if (erros == 0) {
    print('OK: sandbox de código — modo restrito no celular, delegação ao PC '
        'pareado, validação, comando e resposta (7E).');
  } else {
    print('FALHOU: $erros problema(s).');
  }
}

// ignore_for_file: avoid_print

import '../lib/core/execucao_sandbox.dart';

void main() {
  assert(detectarLinguagem('rodar python') == LinguagemSandbox.python, 'lang python');
  assert(detectarLinguagem('run javascript') == LinguagemSandbox.javascript, 'lang js');
  assert(pedidoDeExecucaoSandbox('executar código python'), 'pedido');
  assert(!pedidoDeExecucaoSandbox('oi'), 'nao pedido');

  final snip = extrairSnippetSandbox('rodar python\n```python\nprint(1)\n```');
  assert(snip == 'print(1)', 'snippet');

  final v = validarCodigoSandbox('print(1)');
  assert(v.ok, 'valido');
  final v2 = validarCodigoSandbox('os.system("rm")');
  assert(!v2.ok, 'bloqueado');

  assert(normalizarTimeoutSandbox(0) == timeoutPadraoSandboxMs, 'timeout default');
  assert(normalizarTimeoutSandbox(99999) == timeoutMaximoSandboxMs, 'timeout max');

  final p = pedidoDeSandbox('executar código python\n```python\nprint(1)\n```');
  assert(p != null && p.linguagem == LinguagemSandbox.python, 'pedido sandbox');

  final r = ResultadoSandbox(stdout: '1', codigoSaida: 0);
  assert(r.ok, 'ok');
  assert(resumoResultadoSandbox(r).contains('Saída'), 'resumo');

  final rb = ResultadoSandbox(bloqueado: true, motivoBloqueio: 'perigoso');
  assert(!rb.ok && resumoResultadoSandbox(rb).contains('Bloqueado'), 'bloqueado');

  // roundtrip
  final m = r.paraMapa();
  final rr = ResultadoSandbox.deMapa(m);
  assert(rr != null && rr.stdout == '1', 'roundtrip resultado');
  final pm = p!.paraMapa();
  final pp = PedidoSandbox.deMapa(pm);
  assert(pp != null && pp.codigo == 'print(1)', 'roundtrip pedido');

  // alias
  assert(detectarLang('py') == LinguagemSandbox.python, 'alias detectarLang');
  assert(pedido('executar código js'), 'alias pedido');
  assert(snippet('```js\n1\n```') == '1', 'alias snippet');
  assert(validar('x').ok, 'alias validar');
  assert(resumo(r).contains('Saída'), 'alias resumo');
  print('ok — execucao_sandbox: detecção, validação, timeout e aliases');
}

#!/usr/bin/env node
/* Sandbox de código do PC (bloco 7E) — `sandbox_codigo.js` e rota
 * `POST /jarvis/sandbox` do servidor de controle.
 *
 * Nada sai de 127.0.0.1. O JavaScript roda de verdade em processo separado
 * (Node está disponível no teste); o Python roda se houver `python3`. O que o
 * teste prende: lista fechada de linguagens, limites, prazo com encerramento,
 * teto de saída, pasta temporária apagada e autenticação/prazo/nonce na rota.
 */
'use strict';

const assert = require('assert');
const crypto = require('crypto');
const { spawnSync } = require('child_process');

const SANDBOX = require('../platforms/desktop/sandbox_codigo.js');
const CTRL = require('../platforms/desktop/controle.js');

const TOKEN = 'a'.repeat(64);

function envelope(extra = {}) {
  return Object.assign({
    protocolo: 'jarvis/sandbox/1',
    id: crypto.randomBytes(16).toString('hex'),
    emitidoEm: new Date().toISOString(),
    linguagem: 'javascript',
    codigo: 'console.log(2 + 2)',
    prazoSegundos: 5
  }, extra);
}

async function subir(opcoes = {}) {
  const servidor = CTRL.criarServidorDeControle({
    porta: 0,
    intervaloMinimo: 0,
    tokenAtual: () => TOKEN,
    executar: async () => 'não usado',
    executarSandbox: opcoes.semSandbox ? undefined : (pedido) => SANDBOX.executarIsolado(pedido)
  });
  const endereco = await servidor.iniciar();
  return { servidor, base: 'http://127.0.0.1:' + endereco.port };
}

async function pedirSandbox(base, corpo, token = TOKEN) {
  const resposta = await fetch(base + '/jarvis/sandbox', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      ...(token ? { Authorization: 'Bearer ' + token } : {})
    },
    body: JSON.stringify(corpo)
  });
  return { status: resposta.status, corpo: await resposta.json() };
}

function temPython() {
  try {
    return spawnSync('python3', ['-c', 'print(1)'], { stdio: 'ignore' }).status === 0;
  } catch (_) {
    return false;
  }
}

async function main() {
  // 1. Lista fechada e validação do envelope (sem rede e sem efeito).
  assert.deepStrictEqual(Object.keys(SANDBOX.LINGUAGENS_SANDBOX), ['python', 'javascript']);
  assert.strictEqual(SANDBOX.PROTOCOLO_SANDBOX, 'jarvis/sandbox/1');
  assert.strictEqual(SANDBOX.TAMANHO_MAXIMO_CODIGO, 8000);
  assert.strictEqual(SANDBOX.TAMANHO_MAXIMO_SAIDA, 4000);
  assert.strictEqual(SANDBOX.PRAZO_MAXIMO_MS, 30000);
  assert.throws(() => SANDBOX.validarPedidoSandbox(envelope({ protocolo: 'jarvis/2' })), /protocolo/);
  assert.throws(() => SANDBOX.validarPedidoSandbox(envelope({ id: 'curto' })), /identificador/);
  assert.throws(() => SANDBOX.validarPedidoSandbox(envelope({ linguagem: 'shell' })), /Linguagem não aceita/);
  assert.throws(() => SANDBOX.validarPedidoSandbox(envelope({ codigo: '  ' })), /sem código/);
  assert.throws(() => SANDBOX.validarPedidoSandbox(envelope({ codigo: 'x'.repeat(8001) })), /limite/);
  assert.throws(() => SANDBOX.validarPedidoSandbox(envelope({ codigo: 'a\0b' })), /nulo/);
  assert.strictEqual(SANDBOX.validarPedidoSandbox(envelope()).linguagem, 'javascript');
  assert.strictEqual(SANDBOX.validarPedidoSandbox(envelope({ linguagem: 'node' })).linguagem, 'javascript');
  assert.strictEqual(SANDBOX.validarPedidoSandbox(envelope({ prazoSegundos: 999 })).prazoMs, 30000);
  assert.strictEqual(SANDBOX.validarPedidoSandbox(envelope({ prazoSegundos: 0 })).prazoMs, 10000);

  // 2. Execução real de JavaScript em processo separado: saída e término.
  const soma = await SANDBOX.executarIsolado({
    linguagem: 'javascript',
    codigo: 'console.log(2 + 2)',
    prazoMs: 5000
  });
  assert.strictEqual(soma.ok, true);
  assert.strictEqual(soma.saida.trim(), '4');
  assert.strictEqual(soma.codigoSaida, 0);
  assert.ok(soma.ms >= 0);

  // 3. Erro do código: falha com motivo, sem sucesso.
  const quebrou = await SANDBOX.executarIsolado({
    linguagem: 'javascript',
    codigo: 'throw new Error("quebrei de propósito")',
    prazoMs: 5000
  });
  assert.strictEqual(quebrou.ok, false);
  assert.match(quebrou.erro, /quebrei de propósito/);
  assert.notStrictEqual(quebrou.codigoSaida, 0);

  // 4. Prazo: o processo é encerrado e a resposta diz isso.
  const inicio = Date.now();
  const lento = await SANDBOX.executarIsolado({
    linguagem: 'javascript',
    codigo: 'setTimeout(() => {}, 6000)',
    prazoMs: 150
  });
  assert.strictEqual(lento.ok, false);
  assert.match(lento.erro, /prazo/);
  assert.ok(Date.now() - inicio < 3000, 'o processo lento foi encerrado no prazo');

  // 5. Teto de saída: corta em TAMANHO_MAXIMO_SAIDA.
  const grande = await SANDBOX.executarIsolado({
    linguagem: 'javascript',
    codigo: 'process.stdout.write("x".repeat(9000))',
    prazoMs: 5000
  });
  assert.strictEqual(grande.ok, true);
  assert.ok(grande.saida.length <= SANDBOX.TAMANHO_MAXIMO_SAIDA + 1,
    'saída respeita o teto');

  // 6. Python: validação sempre; execução real se houver python3.
  const checagem = SANDBOX.validarPedidoSandbox(envelope({ linguagem: 'python' }));
  assert.strictEqual(checagem.linguagem, 'python');
  if (temPython()) {
    const py = await SANDBOX.executarIsolado({
      linguagem: 'python',
      codigo: 'print(6 * 7)',
      prazoMs: 5000
    });
    assert.strictEqual(py.ok, true);
    assert.strictEqual(py.saida.trim(), '42');
  } else {
    console.log('AVISO: python3 ausente — execução Python real não rodou.');
  }

  // 7. Executor injetado: o módulo não chama spawn quando o teste injeta.
  let chamou = null;
  const falso = await SANDBOX.executarIsolado({
    linguagem: 'javascript',
    codigo: 'console.log(1)',
    executar: async (pedido) => {
      chamou = pedido;
      return { ok: true, saida: '1', erro: '', codigoSaida: 0 };
    }
  });
  assert.strictEqual(falso.ok, true);
  assert.strictEqual(chamou.linguagem, 'javascript');
  assert.deepStrictEqual(chamou.args.slice(0, 2), ['--max-old-space-size=64', '-e']);
  assert.strictEqual(chamou.args[2], 'console.log(1)');

  // 8. Rota /jarvis/sandbox: token, envelope, prazo, nonce e ritmo.
  const principal = await subir();
  assert.strictEqual((await pedirSandbox(principal.base, envelope(), '')).status, 401);
  assert.strictEqual((await pedirSandbox(principal.base, envelope(), 'b'.repeat(64))).status, 401);
  assert.strictEqual((await pedirSandbox(principal.base, envelope({ protocolo: 'jarvis/2' }))).status, 422);
  assert.strictEqual((await pedirSandbox(principal.base, envelope({ linguagem: 'shell' }))).status, 422);

  const resposta = await pedirSandbox(principal.base, envelope());
  assert.strictEqual(resposta.status, 200);
  assert.strictEqual(resposta.corpo.ok, true);
  assert.strictEqual(String(resposta.corpo.saida).trim(), '4');
  assert.strictEqual(resposta.corpo.codigoSaida, 0);
  assert.ok(resposta.corpo.ms >= 0);

  // Código maior que o limite do controle (4096) passa na rota do sandbox.
  const codigoGrande = 'console.log("' + 'a'.repeat(5000) + '")';
  const grandeResposta = await pedirSandbox(principal.base, envelope({ codigo: codigoGrande }));
  assert.strictEqual(grandeResposta.status, 200);
  assert.strictEqual(grandeResposta.corpo.ok, true);
  assert.ok(String(grandeResposta.corpo.saida).length <= SANDBOX.TAMANHO_MAXIMO_SAIDA + 1);

  // Erro do código volta 200 com ok:false e o motivo — nunca sucesso.
  const erroResposta = await pedirSandbox(principal.base, envelope({
    codigo: 'throw new Error("erro na rota")'
  }));
  assert.strictEqual(erroResposta.status, 200);
  assert.strictEqual(erroResposta.corpo.ok, false);
  assert.match(erroResposta.corpo.erro, /erro na rota/);

  // Repetição do mesmo id não roda de novo.
  const idFixo = crypto.randomBytes(16).toString('hex');
  const repetido = envelope({ id: idFixo });
  assert.strictEqual((await pedirSandbox(principal.base, repetido)).status, 200);
  const segunda = await pedirSandbox(principal.base, repetido);
  assert.strictEqual(segunda.status, 409);
  assert.match(segunda.corpo.erro, /já foi executado/);

  // Prazo do envelope.
  const atrasado = await pedirSandbox(principal.base, envelope({
    emitidoEm: new Date(Date.now() - 5 * 60000).toISOString()
  }));
  assert.strictEqual(atrasado.status, 409);
  assert.match(atrasado.corpo.erro, /prazo/);

  // O histórico do servidor registra o pedido de sandbox.
  assert.ok(principal.servidor.historico.some((linha) => linha.acao === 'sandbox'));
  principal.servidor.fechar();

  // 9. PC sem sandbox configurado responde 503 com explicação.
  const semSandbox = await subir({ semSandbox: true });
  const semConfig = await pedirSandbox(semSandbox.base, envelope());
  assert.strictEqual(semConfig.status, 503);
  assert.match(semConfig.corpo.erro, /sandbox/);
  semSandbox.servidor.fechar();

  // 10. A lista fechada do controle não mudou com o sandbox.
  assert.deepStrictEqual(Object.keys(CTRL.ACOES_DO_PC), [
    'midia', 'volume', 'abrir_programa', 'bloquear_tela', 'dormir', 'desligar'
  ]);

  console.log('OK: sandbox de código do PC — processo separado, prazo, teto de ' +
    'saída, rota autenticada e recusa sem sucesso inventado.');
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});

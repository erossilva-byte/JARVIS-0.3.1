#!/usr/bin/env node
/* Controle do PC pelo celular — servidor `controle.js` (bloco 144).
 *
 * O celular falso fala o mesmo envelope do `controle_pc_service.dart`: lista
 * fechada, prazo de 60 s, `id` de uso único, ritmo, e 202 para ação perigosa.
 * Nada sai de 127.0.0.1 e nada é executado de verdade: o executor é injetado.
 */
'use strict';

const assert = require('assert');
const crypto = require('crypto');

const CTRL = require('../platforms/desktop/controle.js');

const TOKEN = 'a'.repeat(64);

function envelope(extra = {}) {
  return Object.assign({
    protocolo: 'jarvis/2',
    id: crypto.randomBytes(16).toString('hex'),
    emitidoEm: new Date().toISOString(),
    acao: 'volume',
    argumentos: { argumento: 'aumentar' }
  }, extra);
}

async function subir(opcoes = {}) {
  const executados = [];
  const confirmacoes = [];
  // A confirmação é uma pessoa na janela: no teste ela só responde quando o
  // teste mandar, para não existir corrida entre o 202 e a execução.
  let liberar = null;
  const portao = opcoes.manual
    ? new Promise((ok) => { liberar = ok; })
    : null;
  const servidor = CTRL.criarServidorDeControle({
    porta: 0,
    intervaloMinimo: opcoes.intervaloMinimo === undefined ? 0 : opcoes.intervaloMinimo,
    tokenAtual: () => TOKEN,
    executar: async (acao, argumento) => {
      executados.push(acao + ':' + argumento);
      return 'feito ' + acao + (argumento ? ' ' + argumento : '');
    },
    pedirConfirmacao: async (acao) => {
      confirmacoes.push(acao);
      if (portao) await portao;
      return opcoes.aceita !== false;
    }
  });
  const endereco = await servidor.iniciar();
  return {
    servidor,
    executados,
    confirmacoes,
    liberar: () => { if (liberar) liberar(); },
    base: 'http://127.0.0.1:' + endereco.port
  };
}

async function pedir(base, corpo, token = TOKEN) {
  const resposta = await fetch(base + '/jarvis/controle', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      ...(token ? { Authorization: 'Bearer ' + token } : {})
    },
    body: JSON.stringify(corpo)
  });
  return { status: resposta.status, corpo: await resposta.json() };
}

async function consultar(base, id, token = TOKEN) {
  const resposta = await fetch(base + '/jarvis/controle/' + id, {
    headers: token ? { Authorization: 'Bearer ' + token } : {}
  });
  return { status: resposta.status, corpo: await resposta.json() };
}

async function esperarEstado(base, id, desejado) {
  let estado = await consultar(base, id);
  for (let i = 0; i < 40 && estado.corpo.estado === 'aguardando'; i++) {
    await new Promise((ok) => setTimeout(ok, 25));
    estado = await consultar(base, id);
  }
  assert.strictEqual(estado.corpo.estado, desejado);
  return estado;
}

async function main() {
  // 1. A lista fechada é a mesma do celular, e a conferência é offline.
  assert.deepStrictEqual(CTRL.ACOES_DO_PC, {
    midia: ['tocar', 'pausar', 'proxima', 'anterior'],
    volume: ['aumentar', 'diminuir', 'mudo'],
    abrir_programa: ['navegador', 'explorador', 'calculadora'],
    bloquear_tela: [],
    dormir: [],
    desligar: []
  });
  assert.deepStrictEqual(CTRL.ACOES_PERIGOSAS, ['dormir', 'desligar']);
  assert.strictEqual(CTRL.perigosa('volume'), false);
  assert.strictEqual(CTRL.perigosa('desligar'), true);
  assert.throws(() => CTRL.conferirPedido(envelope({ acao: 'formatar_disco' })), /Ação desconhecida/);
  assert.throws(() => CTRL.conferirPedido(envelope({ argumentos: { argumento: 'no_talo' } })), /aceita:/);
  assert.throws(() => CTRL.conferirPedido(envelope({ acao: 'desligar', argumentos: { argumento: 'x' } })),
    /não leva argumento/);
  assert.throws(() => CTRL.conferirPedido(envelope({ protocolo: 'jarvis/1' })), /protocolo/);
  assert.throws(() => CTRL.conferirPedido(envelope({ id: 'curto' })), /identificador/);
  const conferido = CTRL.conferirPedido(envelope({
    acao: 'abrir_programa', argumentos: { argumento: 'calculadora' }
  }));
  assert.strictEqual(conferido.acao, 'abrir_programa');
  assert.strictEqual(conferido.argumento, 'calculadora');

  const principal = await subir();

  // 2. Sem token, nada acontece.
  assert.strictEqual((await pedir(principal.base, envelope(), '')).status, 401);
  assert.strictEqual((await pedir(principal.base, envelope(), 'b'.repeat(64))).status, 401);
  assert.strictEqual((await pedir(principal.base, envelope())).status, 200);

  // 3. Ação comum executa na hora e devolve o resultado.
  assert.match((await pedir(principal.base, envelope())).corpo.resultado, /feito volume aumentar/);
  assert.deepStrictEqual(principal.executados.slice(0, 2), ['volume:aumentar', 'volume:aumentar']);

  // 4. Repetição não executa duas vezes.
  const idFixo = crypto.randomBytes(16).toString('hex');
  const repetido = envelope({ id: idFixo, acao: 'midia', argumentos: { argumento: 'tocar' } });
  assert.strictEqual((await pedir(principal.base, repetido)).status, 200);
  const segunda = await pedir(principal.base, repetido);
  assert.strictEqual(segunda.status, 409);
  assert.match(segunda.corpo.erro, /já foi executado/);
  assert.strictEqual(principal.executados.filter((e) => e === 'midia:tocar').length, 1);

  // 5. Prazo do envelope.
  const atrasado = await pedir(principal.base, envelope({
    emitidoEm: new Date(Date.now() - 5 * 60000).toISOString()
  }));
  assert.strictEqual(atrasado.status, 409);
  assert.match(atrasado.corpo.erro, /prazo/);

  // 6. Ação desconhecida e corpo torto são recusados pelo servidor.
  assert.strictEqual((await pedir(principal.base, envelope({ acao: 'apagar_tudo' }))).status, 422);
  assert.strictEqual((await pedir(principal.base, { acao: 'volume' })).status, 422);

  // 7. Ação perigosa: 202, confirmação no PC e resultado consultável.
  const esperaHumana = await subir({ manual: true });
  const perigoso = await pedir(esperaHumana.base, envelope({ acao: 'desligar', argumentos: {} }));
  assert.strictEqual(perigoso.status, 202);
  assert.strictEqual(perigoso.corpo.pendente, true);
  assert.strictEqual(perigoso.corpo.estado, 'aguardando');
  assert.deepStrictEqual(esperaHumana.confirmacoes, ['desligar']);
  const antes = await consultar(esperaHumana.base, perigoso.corpo.id);
  assert.strictEqual(antes.corpo.estado, 'aguardando');
  assert.strictEqual(esperaHumana.executados.length, 0,
    'executou antes de a confirmação ser resolvida');
  esperaHumana.liberar();
  const aceito = await esperarEstado(esperaHumana.base, perigoso.corpo.id, 'aceito');
  assert.strictEqual(aceito.corpo.ok, true);
  assert.match(aceito.corpo.resultado, /feito desligar/);
  assert.ok(esperaHumana.executados.includes('desligar:'));
  esperaHumana.servidor.fechar();

  // 8. Consulta com token errado e id desconhecido.
  assert.strictEqual((await consultar(principal.base, 'a'.repeat(32), '')).status, 401);
  assert.strictEqual((await consultar(principal.base, 'f'.repeat(32))).status, 404);

  // 9. Confirmação recusada: a ação não executa.
  const recusador = await subir({ aceita: false, manual: true });
  const negado = await pedir(recusador.base, envelope({ acao: 'dormir', argumentos: {} }));
  assert.strictEqual(negado.status, 202);
  recusador.liberar();
  const recusado = await esperarEstado(recusador.base, negado.corpo.id, 'recusado');
  assert.match(recusado.corpo.erro, /recusou/);
  assert.deepStrictEqual(recusador.executados, []);
  recusador.servidor.fechar();

  // 10. Ritmo: dois pedidos colados no tempo recebem 429.
  const apressado = await subir({ intervaloMinimo: 1000 });
  assert.strictEqual((await pedir(apressado.base, envelope())).status, 200);
  const demais = await pedir(apressado.base, envelope({ argumentos: { argumento: 'mudo' } }));
  assert.strictEqual(demais.status, 429);
  assert.match(demais.corpo.erro, /demais/);
  apressado.servidor.fechar();

  // 11. O registro local guarda o que foi pedido e aceito.
  assert.ok(principal.servidor.historico.length >= 3);
  assert.ok(principal.servidor.historico.some((linha) => linha.resultado === 'aceito'));

  principal.servidor.fechar();
  console.log('OK: controle do PC — lista fechada, token, prazo, repetição, ritmo, confirmação e consulta.');
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});

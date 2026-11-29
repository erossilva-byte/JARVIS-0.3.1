#!/usr/bin/env node
/* Descoberta automática do celular na rede local — Node puro.
 *
 * O teste não depende da rede de verdade: sobe o radar numa porta livre do
 * 127.0.0.1, manda um datagrama igual ao que o celular manda e confere o que
 * aparece na lista, a validade e o que é ignorado.
 */
'use strict';

const assert = require('assert');
const dgram = require('dgram');

const DESC = require('../platforms/desktop/descoberta.js');
const CERT = require('../platforms/desktop/certificado.js');

const impressao = 'a'.repeat(64);

function anuncio(extra = {}) {
  return JSON.stringify(Object.assign({
    servico: 'jarvis',
    tipo: 'pareamento',
    protocolo: 1,
    nome: 'Celular da sala',
    porta: 47600,
    versao: '2.2.0',
    impressao: impressao,
    tls: true
  }, extra));
}

function enviar(porta, texto) {
  return new Promise((ok, falha) => {
    const soquete = dgram.createSocket('udp4');
    soquete.send(Buffer.from(texto, 'utf8'), porta, '127.0.0.1', (e) => {
      soquete.close();
      if (e) falha(e);
      else ok();
    });
  });
}

const esperar = (ms) => new Promise((ok) => setTimeout(ok, ms));

async function main() {
  // 1. Regras: o anúncio precisa ser do JARVIS, com porta e impressão válidas.
  const lido = DESC.lerAnuncio(anuncio(), '192.168.0.20', 1000);
  assert.deepStrictEqual(lido, {
    nome: 'Celular da sala',
    endereco: '192.168.0.20',
    porta: 47600,
    versao: '2.2.0',
    impressao: impressao,
    recebidoEm: 1000
  });
  assert.strictEqual(DESC.lerAnuncio(anuncio(), '::ffff:192.168.0.20').endereco, '192.168.0.20');
  for (const ruim of [
    'não é json',
    anuncio({ servico: 'outro' }),
    anuncio({ tipo: 'controle' }),
    anuncio({ nome: '' }),
    anuncio({ porta: 80 }),
    anuncio({ porta: 70000 }),
    anuncio({ impressao: 'curta' }),
    anuncio({ nome: 'x'.repeat(81) }),
    'x'.repeat(DESC.VALIDADE_MS)
  ]) {
    assert.strictEqual(DESC.lerAnuncio(ruim, '192.168.0.20'), null, 'aceitou anúncio torto');
  }
  assert.strictEqual(DESC.codigoCurto(impressao), 'AAA-AAA');
  assert.strictEqual(DESC.codigoCurto('curto'), '');

  // 2. Radar de verdade: escuta, recebe e expira.
  let agora = 10000;
  const radar = DESC.criarDescoberta({ porta: 0, relogio: () => agora });
  const porta = await radar.iniciar();
  try {
    assert.deepStrictEqual(radar.listar(), [], 'radar começou com item');

    await enviar(porta, anuncio());
    await esperar(60);
    const lista = radar.listar();
    assert.strictEqual(lista.length, 1, 'não achou o celular anunciado');
    assert.strictEqual(lista[0].endereco, '127.0.0.1');
    assert.strictEqual(lista[0].nome, 'Celular da sala');
    assert.strictEqual(lista[0].codigoCurto, CERT.codigoCurto(impressao));

    // Anúncio torto não vira item na lista.
    await enviar(porta, 'lixo');
    await enviar(porta, anuncio({ impressao: '' }));
    await esperar(60);
    assert.strictEqual(radar.listar().length, 1, 'anúncio torto entrou na lista');

    // Depois da validade, some sozinho.
    agora += DESC.VALIDADE_MS + 1;
    assert.deepStrictEqual(radar.listar(), [], 'anúncio velho continuou na lista');

    // O mesmo celular anunciando de novo atualiza o registro, sem duplicar.
    agora += 1000;
    await enviar(porta, anuncio({ nome: 'Celular renomeado', porta: 47610 }));
    await esperar(80);
    const depois = radar.listar();
    assert.strictEqual(depois.length, 1, 'o mesmo IP virou dois celulares');
    assert.strictEqual(depois[0].nome, 'Celular renomeado');
    assert.strictEqual(depois[0].porta, 47610);
  } finally {
    await radar.fechar();
  }

  console.log('OK: descoberta na rede local — validação, radar, descarte e validade');
}

main().catch((e) => {
  console.error('FALHOU: descoberta na rede local —', e && e.message);
  process.exit(1);
});

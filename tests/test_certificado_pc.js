#!/usr/bin/env node
/* Certificado do canal do PC — Node puro, sem Electron.
 *
 * Prova que o DER montado à mão é um X.509 de verdade: o próprio Node lê o
 * certificado, o servidor TLS sobe com ele, o cliente vê a mesma impressão e a
 * conexão sem confiança é recusada (é autoassinado). Também prende a
 * persistência: o mesmo arquivo devolve o mesmo certificado, arquivo torto é
 * substituído em vez de derrubar o app.
 */
'use strict';

const assert = require('assert');
const crypto = require('crypto');
const fs = require('fs');
const https = require('https');
const os = require('os');
const path = require('path');

const CERT = require('../platforms/desktop/certificado.js');

function abrirCliente(porta, { confiar = false } = {}) {
  return new Promise((ok, falha) => {
    let impressao = '';
    const pedido = https.request(
      { host: '127.0.0.1', port: porta, path: '/jarvis/info', rejectUnauthorized: confiar },
      (resposta) => {
        let corpo = '';
        resposta.on('data', (parte) => { corpo += parte; });
        resposta.on('end', () => ok({ status: resposta.statusCode, corpo: corpo, impressao: impressao }));
      }
    );
    pedido.on('socket', (socket) => {
      socket.on('secureConnect', () => {
        impressao = crypto
          .createHash('sha256')
          .update(socket.getPeerCertificate().raw)
          .digest('hex');
      });
    });
    pedido.on('error', falha);
    pedido.end();
  });
}

async function main() {
  const agora = new Date('2026-11-29T12:00:00Z');
  const cert = CERT.gerarCertificado({
    nome: 'JARVIS no PC',
    ips: ['127.0.0.1', '192.168.0.10'],
    agora: agora
  });

  // 1. O Node lê o DER: sujeito, CA falso, validade e nomes alternativos.
  const lido = new crypto.X509Certificate(cert.certificadoPem);
  assert.ok(lido.subject.includes('CN=JARVIS no PC'), 'sujeito sem CN');
  assert.strictEqual(lido.ca, false, 'certificado do canal não pode ser CA');
  assert.ok(lido.subjectAltName.includes('DNS:jarvis-pc.local'), 'sem DNS alternativo');
  assert.ok(lido.subjectAltName.includes('IP Address:192.168.0.10'), 'sem IP alternativo');
  assert.strictEqual(
    lido.fingerprint256.replace(/:/g, '').toLowerCase(),
    cert.impressao,
    'impressão não bate com o DER'
  );
  assert.ok(
    new Date(lido.validTo) > new Date('2036-01-01T00:00:00Z'),
    'validade curta demais'
  );

  // 2. Código curto, formatado para ler em voz alta.
  assert.strictEqual(
    CERT.codigoCurto(cert.impressao),
    cert.impressao.slice(0, 3).toUpperCase() + '-' + cert.impressao.slice(3, 6).toUpperCase()
  );
  assert.strictEqual(CERT.codigoCurto('curto'), '');
  assert.strictEqual(CERT.codigoCurto(''), '');

  // 3. Validade: vale hoje, não vale depois do prazo, arquivo torto não vale.
  assert.strictEqual(CERT.certificadoVale(cert.certificadoPem, new Date('2026-12-01T00:00:00Z')), true);
  assert.strictEqual(CERT.certificadoVale(cert.certificadoPem, new Date('2040-01-01T00:00:00Z')), false);
  assert.strictEqual(CERT.certificadoVale('não é certificado'), false);

  // 4. Servidor TLS real: o cliente vê a mesma impressão e recebe resposta.
  const servidor = https.createServer(
    { key: cert.chavePem, cert: cert.certificadoPem },
    (_pedido, resposta) => {
      resposta.writeHead(200, { 'Content-Type': 'application/json' });
      resposta.end('{"ok":true}');
    }
  );
  await new Promise((ok) => servidor.listen(0, '127.0.0.1', ok));
  const porta = servidor.address().port;

  const aberto = await abrirCliente(porta);
  assert.strictEqual(aberto.status, 200);
  assert.strictEqual(aberto.corpo, '{"ok":true}');
  assert.strictEqual(aberto.impressao, cert.impressao, 'impressão vista difere');

  // 5. Sem confiança explícita, conexão autoassinada é recusada.
  await new Promise((ok, falha) => {
    const pedido = https.request(
      { host: '127.0.0.1', port: porta, path: '/', rejectUnauthorized: true },
      () => falha(new Error('deveria recusar o certificado autoassinado'))
    );
    pedido.on('error', (e) => ok(assert.ok(e.message.length > 0)));
    pedido.end();
  });
  await new Promise((ok) => servidor.close(ok));

  // 6. Persistência: mesmo arquivo, mesmo certificado; arquivo torto, novo.
  const pasta = fs.mkdtempSync(path.join(os.tmpdir(), 'jarvis-cert-'));
  const arquivo = path.join(pasta, 'dados', 'canal.json');
  const primeiro = CERT.carregarOuCriar(arquivo, { nome: 'JARVIS no PC' });
  assert.strictEqual(primeiro.novo, true);
  assert.ok(fs.existsSync(arquivo));
  const segundo = CERT.carregarOuCriar(arquivo);
  assert.strictEqual(segundo.novo, false);
  assert.strictEqual(segundo.impressao, primeiro.impressao);
  assert.strictEqual(segundo.chavePem, primeiro.chavePem);
  fs.writeFileSync(arquivo, '{torto');
  const terceiro = CERT.carregarOuCriar(arquivo);
  assert.strictEqual(terceiro.novo, true);
  assert.notStrictEqual(terceiro.impressao, primeiro.impressao);
  fs.rmSync(pasta, { recursive: true, force: true });

  console.log('OK: certificado do PC — DER legível, SAN, impressão, TLS real, recusa sem confiança e persistência');
}

main().catch((e) => {
  console.error('FALHOU: certificado do PC —', e && e.message);
  process.exit(1);
});

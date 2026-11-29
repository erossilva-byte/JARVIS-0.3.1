/* Certificado do canal local do PC — Node puro, sem Electron e sem dependência.
 *
 * Node sabe *ler* certificado(`crypto.X509Certificate`) mas não sabe criar. Em
 * vez de arrastar um pacote para dentro do app (e quebrar a instalação offline
 * do PC), este arquivo monta o DER de um X.509 v3 autoassinado à mão — cerca de
 * 120 linhas — e assina com RSA-2048 pela própria `crypto`.
 *
 * O certificado vivência (10 anos) é gravado em JSON no disco do usuário: se o
 * PC trocasse de certificado a cada abertura, o celular recusaria o canal toda
 * vez. A identidade que vale é a **impressão** (SHA-256 do DER), presa no
 * pareamento.
 */
'use strict';

const crypto = require('crypto');
const fs = require('fs');
const path = require('path');

const OID_SHA256_RSA = '1.2.840.113549.1.1.11';
const OID_CN = '2.5.4.3';
const OID_SAN = '2.5.29.17';
const OID_KEY_USAGE = '2.5.29.15';
const OID_EXT_KEY_USAGE = '2.5.29.37';
const OID_BASIC_CONSTRAINTS = '2.5.29.19';
const OID_SERVER_AUTH = '1.3.6.1.5.5.7.3.1';
const OID_CLIENT_AUTH = '1.3.6.1.5.5.7.3.2';

const DIAS_PADRAO = 3650;

/* ---------------------------------------------------------------- DER ---- */

function tamanho(n) {
  if (n < 0x80) return Buffer.from([n]);
  const bytes = [];
  let valor = n;
  while (valor > 0) {
    bytes.unshift(valor & 0xff);
    valor = Math.floor(valor / 256);
  }
  return Buffer.from([0x80 | bytes.length].concat(bytes));
}

function tlv(tag, conteudo) {
  return Buffer.concat([Buffer.from([tag]), tamanho(conteudo.length), conteudo]);
}

function seq(...itens) {
  return tlv(0x30, Buffer.concat(itens));
}

function conjunto(...itens) {
  return tlv(0x31, Buffer.concat(itens));
}

function inteiroPositivo(bytes) {
  let valor = Buffer.from(bytes);
  while (valor.length > 1 && valor[0] === 0) valor = valor.slice(1);
  if (valor[0] & 0x80) valor = Buffer.concat([Buffer.from([0]), valor]);
  return tlv(0x02, valor);
}

function inteiroPequeno(n) {
  const bytes = [];
  let valor = n;
  do {
    bytes.unshift(valor & 0xff);
    valor = Math.floor(valor / 256);
  } while (valor > 0);
  return inteiroPositivo(Buffer.from(bytes));
}

function oid(texto) {
  const partes = texto.split('.').map(Number);
  const bytes = [40 * partes[0] + partes[1]];
  for (const parte of partes.slice(2)) {
    if (parte < 128) {
      bytes.push(parte);
      continue;
    }
    const grupo = [];
    let valor = parte;
    while (valor > 0) {
      grupo.unshift(valor & 0x7f);
      valor = Math.floor(valor / 128);
    }
    for (let i = 0; i < grupo.length - 1; i += 1) grupo[i] |= 0x80;
    bytes.push(...grupo);
  }
  return tlv(0x06, Buffer.from(bytes));
}

function textoUtf8(valor) {
  return tlv(0x0c, Buffer.from(valor, 'utf8'));
}

function textoAscii(valor) {
  return tlv(0x13, Buffer.from(valor, 'ascii'));
}

function horario(data) {
  const iso = data.toISOString().replace(/[-:T]/g, '');
  return tlv(0x17, Buffer.from(iso.slice(2, 14) + 'Z', 'ascii'));
}

function booleano(valor) {
  return tlv(0x01, Buffer.from([valor ? 0xff : 0x00]));
}

function bitString(bytes) {
  return tlv(0x03, Buffer.concat([Buffer.from([0]), bytes]));
}

function octetString(bytes) {
  return tlv(0x04, bytes);
}

function contexto(numero, conteudo, construido = false) {
  return tlv((construido ? 0xa0 : 0x80) + numero, conteudo);
}

function nomeX509(cn) {
  return seq(conjunto(seq(oid(OID_CN), textoUtf8(cn))));
}

function extensao(id, critica, valor) {
  const partes = [oid(id)];
  if (critica) partes.push(booleano(true));
  partes.push(octetString(valor));
  return seq(...partes);
}

function bytesDoIp(endereco) {
  const partes = String(endereco).split('.').map(Number);
  if (partes.length !== 4 || partes.some((p) => !Number.isInteger(p) || p < 0 || p > 255)) {
    return null;
  }
  return Buffer.from(partes);
}

/* ------------------------------------------------------ certificado ----- */

/// Monta um certificado autoassinado e devolve PEM de certificado e de chave.
function gerarCertificado(opcoes = {}) {
  const nome = String(opcoes.nome || 'JARVIS no PC').slice(0, 64);
  const dias = Number(opcoes.dias) > 0 ? Number(opcoes.dias) : DIAS_PADRAO;
  const dns = Array.isArray(opcoes.dns) ? opcoes.dns : ['jarvis-pc.local'];
  const ips = (Array.isArray(opcoes.ips) ? opcoes.ips : [])
    .map(bytesDoIp)
    .filter(Boolean);

  const { publicKey, privateKey } = crypto.generateKeyPairSync('rsa', {
    modulusLength: 2048,
    publicExponent: 0x10001
  });
  const spki = publicKey.export({ type: 'spki', format: 'der' });

  const serial = crypto.randomBytes(8);
  serial[0] &= 0x7f;
  if (serial[0] === 0) serial[0] = 1;

  const algoritmo = seq(oid(OID_SHA256_RSA), tlv(0x05, Buffer.alloc(0)));
  const agora = opcoes.agora instanceof Date ? opcoes.agora : new Date();
  const validade = seq(
    horario(agora),
    horario(new Date(agora.getTime() + dias * 24 * 3600 * 1000))
  );

  const sanItens = [
    ...dns.map((valor) => contexto(2, Buffer.from(String(valor), 'ascii'))),
    ...ips.map((valor) => contexto(7, valor))
  ];
  const extensoes = seq(
    // CA:FALSE — este certificado serve para o canal, não para assinar outro.
    extensao(OID_BASIC_CONSTRAINTS, true, seq()),
    // digitalSignature apenas — o mínimo para assinar o handshake TLS.
    extensao(OID_KEY_USAGE, true, tlv(0x03, Buffer.from([0x07, 0x80]))),
    extensao(
      OID_EXT_KEY_USAGE,
      false,
      seq(oid(OID_SERVER_AUTH), oid(OID_CLIENT_AUTH))
    ),
    extensao(OID_SAN, false, seq(...sanItens))
  );

  const emitente = nomeX509(nome);
  const corpo = seq(
    contexto(0, inteiroPequeno(2), true),
    inteiroPositivo(serial),
    algoritmo,
    emitente,
    validade,
    emitente,
    spki,
    contexto(3, extensoes, true)
  );
  const assinatura = crypto.sign('sha256', corpo, privateKey);
  const der = seq(corpo, algoritmo, bitString(assinatura));

  const certificadoPem = paraPem(der, 'CERTIFICATE');
  const chavePem = privateKey.export({ type: 'pkcs8', format: 'pem' });
  return {
    certificadoPem,
    chavePem,
    impressao: impressaoDoPem(certificadoPem),
    criadoEm: agora.toISOString()
  };
}

function paraPem(der, rotulo) {
  const corpo = der.toString('base64').replace(/(.{64})/g, '$1\n');
  return '-----BEGIN ' + rotulo + '-----\n' + corpo.trim() + '\n-----END ' + rotulo + '-----\n';
}

/// SHA-256 do DER do certificado, em hexadecimal minúsculo.
function impressaoDoPem(pem) {
  const corpo = String(pem || '').replace(/-----[^-]+-----/g, '').replace(/\s+/g, '');
  if (!corpo) return '';
  let der;
  try {
    der = Buffer.from(corpo, 'base64');
  } catch (_) {
    return '';
  }
  if (!der.length) return '';
  return crypto.createHash('sha256').update(der).digest('hex');
}

/// Seis caracteres para conferir nas duas telas: `A1B2-C3`.
function codigoCurto(impressao) {
  const limpa = String(impressao || '').replace(/[^0-9a-fA-F]/g, '').toUpperCase();
  if (limpa.length < 6) return '';
  return limpa.slice(0, 3) + '-' + limpa.slice(3, 6);
}

/// O certificado ainda vale? Arquivo ilegível conta como vencido.
function certificadoVale(certificadoPem, agora = new Date()) {
  try {
    const lido = new crypto.X509Certificate(certificadoPem);
    return new Date(lido.validFrom) <= agora && agora < new Date(lido.validTo);
  } catch (_) {
    return false;
  }
}

/// Lê o certificado do disco; gera e grava quando não existe ou não vale.
///
/// Arquivo torto é substituído em vez de derrubar o app — e a troca aparece no
/// retorno (`novo: true`), para a tela poder avisar que o código curto mudou.
function carregarOuCriar(arquivo, opcoes = {}) {
  const caminho = String(arquivo || '').trim();
  if (!caminho) throw new Error('carregarOuCriar precisa de um arquivo');
  let atual = null;
  try {
    const bruto = JSON.parse(fs.readFileSync(caminho, 'utf8'));
    if (bruto && bruto.certificado && bruto.chave &&
        impressaoDoPem(bruto.certificado) === String(bruto.impressao || '').toLowerCase() &&
        certificadoVale(bruto.certificado)) {
      atual = {
        certificadoPem: bruto.certificado,
        chavePem: bruto.chave,
        impressao: bruto.impressao,
        criadoEm: String(bruto.criadoEm || '')
      };
    }
  } catch (_) {
    atual = null;
  }
  if (atual) return Object.assign({ novo: false }, atual);

  const novo = gerarCertificado(opcoes);
  fs.mkdirSync(path.dirname(caminho), { recursive: true });
  const temporario = caminho + '.' + process.pid + '.tmp';
  fs.writeFileSync(temporario, JSON.stringify({
    certificado: novo.certificadoPem,
    chave: novo.chavePem,
    impressao: novo.impressao,
    criadoEm: novo.criadoEm
  }, null, 2), 'utf8');
  fs.renameSync(temporario, caminho);
  return Object.assign({ novo: true }, novo);
}

module.exports = {
  DIAS_PADRAO,
  gerarCertificado,
  impressaoDoPem,
  codigoCurto,
  certificadoVale,
  carregarOuCriar
};

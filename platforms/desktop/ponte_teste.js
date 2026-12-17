/* Teste da ponte de túnel do PC — bloco 171.
 *
 * Roda com `node platforms/desktop/ponte_teste.js`. Sem Electron, sem rede: o
 * transporte é injetado. Prova que o PC fala `jarvis/3`, que a assinatura é a
 * mesma do celular (vetor fixo) e que a LAN continua no protocolo 2.
 */
'use strict';

const assert = require('assert');
const fs = require('fs');
const os = require('os');
const path = require('path');

const P = require(path.join(__dirname, 'pareamento.js'));

let verificacoes = 0;
function exigir(condicao, mensagem) {
  verificacoes++;
  assert.ok(condicao, mensagem);
}
function iguais(esperado, obtido, mensagem) {
  verificacoes++;
  assert.strictEqual(obtido, esperado, mensagem);
}

// ------------------------------------------------------------- endereços
exigir(P.enderecoDeTunel('100.64.0.1'), 'início do CGNAT é túnel');
exigir(P.enderecoDeTunel('100.127.255.254'), 'fim do CGNAT é túnel');
exigir(!P.enderecoDeTunel('100.63.0.1'), 'antes do CGNAT não é túnel');
exigir(!P.enderecoDeTunel('100.128.0.1'), 'depois do CGNAT não é túnel');
exigir(P.enderecoDeTunel('celular.tail1a2b.ts.net'), 'MagicDNS é túnel');
exigir(!P.enderecoDeTunel('celular.ts.net.evil.com'), 'domínio parecido não é');
exigir(P.enderecoAceitoNaPonte('192.168.0.9', false), 'LAN vale desligado');
exigir(!P.enderecoAceitoNaPonte('100.64.0.1', false), 'túnel não vale desligado');
exigir(P.enderecoAceitoNaPonte('100.64.0.1', true), 'túnel vale ligado');
exigir(!P.enderecoAceitoNaPonte('8.8.8.8', true), 'IP público nunca vale');
iguais(null, P.enderecoDoCelular('100.64.0.1:47600', P.PORTA_PADRAO, false),
  'endereço do túnel é recusado com a ponte desligada');
exigir(P.enderecoDoCelular('100.64.0.1:47600', P.PORTA_PADRAO, true),
  'endereço do túnel é aceito com a ponte ligada');
iguais(47600, P.enderecoDoCelular('100.64.0.1', P.PORTA_PADRAO, true).porta,
  'porta padrão vale no túnel');

// --------------------------------------------------------- negociação
iguais('jarvis/3', P.lerNegociacao({ protocolo: 'jarvis/3', recursos: ['status', 'comando', 'ponte'] }).protocolo,
  'o PC lê jarvis/3');
exigir(P.aceitaComando({ protocolo: 'jarvis/3', recursos: ['status', 'comando'] }),
  'jarvis/3 com comando é aceito');
exigir(P.aceitaPonte({ protocolo: 'jarvis/3', recursos: ['status', 'ponte'] }),
  'recurso ponte é reconhecido');
exigir(!P.aceitaPonte({ protocolo: 'jarvis/2', recursos: ['status', 'ponte'] }),
  'jarvis/2 não é ponte');

// ------------------------------------------------------- vetor fixo
// Valores calculados fora do app (Python), os mesmos do teste Dart.
const TOKEN = 'token-de-teste-123';
iguais('98ea3e3e6beced6b726910cb2d9bdbebb5e849f4ddad08b3723cbbcacc589330',
  P.chaveDaPonte(TOKEN), 'chave derivada bate com o vetor');
const PEDIDO = {
  protocolo: P.PROTOCOLO_PONTE,
  id: 'a'.repeat(32),
  emitidoEm: '2026-12-11T10:00:00.000Z',
  acao: 'abrir_conversa',
  argumentos: {}
};
iguais('jarvis/3\n' + 'a'.repeat(32) + '\n2026-12-11T10:00:00.000Z\nabrir_conversa\n',
  P.mensagemAssinada(PEDIDO), 'mensagem canônica bate com o celular');
iguais('b11dbb072157dd6234fb2f5be6e99b6b23f57e18076c9027a4c2e7049ed9a4b8',
  P.assinarComando(TOKEN, PEDIDO), 'assinatura bate com o vetor');
const COM_TELA = {
  id: 'b'.repeat(32),
  emitidoEm: '2026-12-11T10:01:00.000Z',
  acao: 'abrir_tela',
  argumentos: { tela: 'memoria' }
};
iguais('e3f04c0a491b5e52fcf5b4e45c4f13f2b245241dd98f9436847b2fea4191e509',
  P.assinarComando(TOKEN, COM_TELA), 'assinatura com tela bate com o vetor');

// -------------------------------------------------- comando assinado
function registroDeTeste(ip) {
  return {
    registro: {
      dispositivo: 'PC de teste',
      ip: ip,
      porta: P.PORTA_PADRAO,
      token: TOKEN,
      criadoEm: '2026-12-11T09:00:00.000Z',
      impressao: 'c'.repeat(64),
      protocolo: 'jarvis/3',
      recursos: ['status', 'comando', 'ponte']
    }
  };
}

function transporteQueCaptura(capturado, resposta) {
  return async (url, opcoes) => {
    capturado.url = url;
    capturado.opcoes = opcoes;
    capturado.corpo = JSON.parse(opcoes.body || '{}');
    return {
      status: 200,
      ok: true,
      impressao: 'c'.repeat(64),
      texto: '',
      json: async () => resposta || { ok: true, id: capturado.corpo.id }
    };
  };
}

async function principal() {
  const pasta = fs.mkdtempSync(path.join(os.tmpdir(), 'jarvis-ponte-'));
  const arquivo = path.join(pasta, 'pareamento.json');
  fs.writeFileSync(arquivo, JSON.stringify(registroDeTeste('100.101.20.7')));

  // Túnel: protocolo 3, com assinatura que confere.
  const capturado = {};
  const pc = P.criarPareamento({
    arquivo: arquivo,
    buscar: transporteQueCaptura(capturado),
    permitirTunel: true
  });
  const resultado = await pc.enviarComando({ acao: 'abrir_conversa' });
  exigir(resultado.ok, 'o comando pelo túnel foi enviado');
  iguais('jarvis/3', capturado.corpo.protocolo, 'pelo túnel o protocolo é 3');
  iguais(P.assinarComando(TOKEN, capturado.corpo), capturado.corpo.assinatura,
    'o PC assina o mesmo corpo que envia');
  exigir(/^[0-9a-f]{32}$/.test(capturado.corpo.id), 'o id é hexadecimal de 16 bytes');
  exigir(!Number.isNaN(Date.parse(capturado.corpo.emitidoEm)), 'a hora é ISO');

  // LAN: protocolo 2, sem assinatura.
  fs.writeFileSync(arquivo, JSON.stringify(registroDeTeste('192.168.0.9')));
  const capturadoLan = {};
  const pcLan = P.criarPareamento({
    arquivo: arquivo,
    buscar: transporteQueCaptura(capturadoLan),
    permitirTunel: true
  });
  await pcLan.enviarComando({ acao: 'abrir_conversa' });
  iguais('jarvis/2', capturadoLan.corpo.protocolo, 'na LAN o protocolo continua 2');
  iguais(undefined, capturadoLan.corpo.assinatura, 'na LAN não há assinatura');

  // Ponte desligada: endereço do túnel é recusado antes da rede.
  fs.writeFileSync(arquivo, JSON.stringify(registroDeTeste('100.101.20.7')));
  let chamou = false;
  const pcFechado = P.criarPareamento({
    arquivo: arquivo,
    buscar: async () => { chamou = true; throw new Error('não devia falar'); }
  });
  let recusa = null;
  try { await pcFechado.enviarComando({ acao: 'abrir_conversa' }); } catch (e) { recusa = e; }
  exigir(recusa && recusa.codigo === 'endereco',
    'sem a ponte, o túnel falha com erro de endereço');
  exigir(!chamou, 'sem a ponte, nada sai para a rede');

  fs.rmSync(pasta, { recursive: true, force: true });
  console.log('OK: ponte do PC — ' + verificacoes +
    ' verificações (endereços, negociação, vetor fixo, comando assinado e recusa).');
}

principal().catch((e) => {
  console.error('FALHA: ' + e.message);
  process.exit(1);
});

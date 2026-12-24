/* Servidor de controle do PC — Node puro, sem Electron.
 *
 * O pareamento (bloco 127) deu ao PC um token para ler o status do celular.
 * Este bloco entrega a direção contrária: o PC abre um servidor só na rede
 * local, o celular recebe a credencial no pareamento e pede ações da lista
 * fechada em `POST /jarvis/controle`.
 *
 * Regras que este arquivo prende:
 *
 * - **lista fechada**: ação ou argumento fora de `ACOES_DO_PC` é recusado;
 * - **ação perigosa pede confirmação na tela do PC** (`dormir`, `desligar`);
 *   nesse caso a resposta é 202 com o pedido pendente, e o estado é
 *   acompanhado em `GET /jarvis/controle/<id>`;
 * - **um pedido, uma execução**: `id` de uso único por 5 min, prazo de 60 s e
 *   teto de 20 comandos por minuto;
 * - **fora da LAN não responde**: o endereço de origem é conferido antes de
 *   qualquer rota.
 *
 * O que este arquivo não faz: TLS, descoberta automática e ação que não esteja
 * na lista. Quem executa de verdade é a função `executar` injetada — este
 * módulo não chama `spawn`, o que mantém o teste possível sem abrir programa.
 */
'use strict';

const http = require('http');
const https = require('https');
const crypto = require('crypto');
const fs = require('fs');
const path = require('path');
// Sandbox de código (bloco 7E): validação e execução em processo separado.
const SANDBOX = require(path.join(__dirname, 'sandbox_codigo.js'));

const PORTA_CONTROLE = 47601;
const PROTOCOLO = 'jarvis/2';
const JANELA_MS = 60000;
const NONCE_MS = 300000;
const INTERVALO_MINIMO_MS = 1000;
const MAX_POR_MINUTO = 20;
const CONFIRMACAO_MS = 30000;
const TAMANHO_MAXIMO = 4096;
const TAMANHO_MAXIMO_SANDBOX = SANDBOX.TAMANHO_MAXIMO_CODIGO + 2048;

/// Lista fechada. A lista de valores é o que a ação aceita em
/// `argumentos.argumento`; lista vazia quer dizer “sem argumento”.
const ACOES_DO_PC = {
  midia: ['tocar', 'pausar', 'proxima', 'anterior'],
  volume: ['aumentar', 'diminuir', 'mudo'],
  abrir_programa: ['navegador', 'explorador', 'calculadora'],
  bloquear_tela: [],
  dormir: [],
  desligar: []
};

/// Ações que só acontecem depois de alguém aceitar na janela do PC.
const ACOES_PERIGOSAS = ['dormir', 'desligar'];

function erro(mensagem) {
  const e = new Error(mensagem);
  return e;
}

/// Token de 32 bytes em hexadecimal, entregue no pareamento.
function novoToken() {
  return crypto.randomBytes(32).toString('hex');
}

/// O endereço é da própria máquina ou da rede local?
function enderecoLocal(host) {
  const h = String(host || '').trim().toLowerCase().replace(/\[|\]/g, '');
  if (!h) return false;
  if (h === 'localhost' || h === '::1') return true;
  if (h.startsWith('::ffff:')) return enderecoLocal(h.slice(7));
  const ipv4 = /^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$/.exec(h);
  if (ipv4) {
    const p = [1, 2, 3, 4].map((i) => Number(ipv4[i]));
    if (p.some((n) => n > 255)) return false;
    if (p[0] === 127 || p[0] === 10) return true;
    if (p[0] === 192 && p[1] === 168) return true;
    if (p[0] === 172 && p[1] >= 16 && p[1] <= 31) return true;
    if (p[0] === 169 && p[1] === 254) return true;
    return false;
  }
  if (h.includes(':')) return /^(fe8|fe9|fea|feb|fc|fd)/.test(h);
  return false;
}

/// Confere formato, ação e argumento — sem rede e sem efeito.
function conferirPedido(pedido) {
  const dados = pedido && typeof pedido === 'object' ? pedido : {};
  if (String(dados.protocolo || '') !== PROTOCOLO) {
    throw erro('O celular falou um protocolo que este PC não conhece.');
  }
  const id = String(dados.id || '').trim().toLowerCase();
  if (!/^[0-9a-f]{32,64}$/.test(id)) {
    throw erro('O pedido veio sem identificador válido.');
  }
  const emitidoEm = Date.parse(String(dados.emitidoEm || ''));
  if (!Number.isFinite(emitidoEm)) {
    throw erro('O pedido veio sem hora de emissão.');
  }
  const acao = String(dados.acao || '').trim();
  const permitidos = ACOES_DO_PC[acao];
  if (!permitidos) {
    throw erro('Ação desconhecida: “' + acao + '”. Este PC só aceita: ' +
      Object.keys(ACOES_DO_PC).join(', ') + '.');
  }
  const argumentos = dados.argumentos && typeof dados.argumentos === 'object' ? dados.argumentos : {};
  let argumento = '';
  if (permitidos.length === 0) {
    if (Object.keys(argumentos).length > 0) {
      throw erro('A ação “' + acao + '” não leva argumento.');
    }
  } else {
    argumento = String(argumentos.argumento || '').trim();
    if (!permitidos.includes(argumento)) {
      throw erro('Para “' + acao + '” este PC aceita: ' + permitidos.join(', ') + '.');
    }
  }
  return { id: id, emitidoEm: emitidoEm, acao: acao, argumento: argumento };
}

function perigosa(acao) {
  return ACOES_PERIGOSAS.includes(acao);
}

/// Servidor HTTPS do controle. Só abre quando `tokenAtual()` devolve token.
///
/// `opcoes.tls = {certificadoPem, chavePem}` liga o TLS. Sem isso o módulo cai
/// em HTTP — usado só por teste antigo; o app sempre passa o certificado do PC.
function criarServidorDeControle(opcoes = {}) {
  // `porta: 0` pede porta livre ao sistema (usado nos testes).
  const porta = opcoes.porta === 0 ? 0 : (Number(opcoes.porta) || PORTA_CONTROLE);
  const host = opcoes.host || '0.0.0.0';
  const tokenAtual = opcoes.tokenAtual || (() => null);
  const executar = opcoes.executar || (async () => { throw erro('Este PC não tem executor de ações configurado.'); });
  const executarSandbox = opcoes.executarSandbox || null;
  const pedirConfirmacao = opcoes.pedirConfirmacao || (async () => false);
  const relogio = opcoes.relogio || (() => Date.now());
  // Ritmo configurável: o padrão é 1 s entre pedidos, e o teste do ritmo usa
  // esse valor explicitamente em vez de depender do relógio da máquina.
  const intervaloMinimo = opcoes.intervaloMinimo === undefined
    ? INTERVALO_MINIMO_MS
    : Number(opcoes.intervaloMinimo);
  const arquivoAuditoria = opcoes.arquivoAuditoria || '';
  const tls = opcoes.tls && opcoes.tls.certificadoPem && opcoes.tls.chavePem
    ? opcoes.tls
    : null;

  const historico = [];
  const nonces = new Map();
  const recentes = [];
  const pendentes = new Map();

  let servidor = null;

  function anotar(entrada) {
    const linha = Object.assign({ quando: new Date(relogio()).toISOString() }, entrada);
    historico.push(linha);
    if (historico.length > 200) historico.shift();
    if (!arquivoAuditoria) return;
    try {
      fs.mkdirSync(path.dirname(arquivoAuditoria), { recursive: true });
      fs.appendFileSync(arquivoAuditoria, JSON.stringify(linha) + '\n', 'utf8');
    } catch (_) { /* registro é melhor esforço, nunca derruba a ação */ }
  }

  function limpar(agora) {
    for (const [id, quando] of nonces) {
      if (agora - quando > NONCE_MS) nonces.delete(id);
    }
    while (recentes.length && agora - recentes[0] >= 60000) recentes.shift();
  }

  function autorizado(pedido) {
    const esperado = String(tokenAtual() || '').trim();
    if (!esperado) return false;
    const cabecalho = String(pedido.headers.authorization || '');
    if (!cabecalho.toLowerCase().startsWith('bearer ')) return false;
    const recebido = cabecalho.slice(7).trim();
    if (recebido.length !== esperado.length) return false;
    try {
      return crypto.timingSafeEqual(Buffer.from(recebido), Buffer.from(esperado));
    } catch (_) {
      return false;
    }
  }

  function responder(resposta, codigo, corpo) {
    resposta.writeHead(codigo, { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' });
    resposta.end(JSON.stringify(corpo));
  }

  function corpo(pedido, limite = TAMANHO_MAXIMO) {
    return new Promise((ok, falha) => {
      let texto = '';
      let tamanho = 0;
      pedido.on('data', (parte) => {
        tamanho += parte.length;
        if (tamanho > limite) {
          falha(erro('Corpo grande demais.'));
          pedido.destroy();
          return;
        }
        texto += parte;
      });
      pedido.on('end', () => {
        if (!texto) return ok({});
        try { ok(JSON.parse(texto)); } catch (e) { falha(erro('Corpo não é JSON.')); }
      });
      pedido.on('error', falha);
    });
  }

  function estadoDe(id) {
    const pendente = pendentes.get(id);
    if (!pendente) return null;
    return {
      ok: pendente.estado === 'aceito',
      id: id,
      acao: pendente.acao,
      estado: pendente.estado,
      resultado: pendente.resultado || '',
      erro: pendente.erro || ''
    };
  }

  async function confirmar(id) {
    const pendente = pendentes.get(id);
    if (!pendente) return;
    try {
      const aceito = await pedirConfirmacao(pendente.acao, Math.round(CONFIRMACAO_MS / 1000));
      if (!aceito) {
        pendente.estado = 'recusado';
        pendente.erro = 'A pessoa recusou na tela do computador.';
        anotar({ id: id, acao: pendente.acao, resultado: 'recusado' });
        return;
      }
      const feito = await executar(pendente.acao, pendente.argumento);
      pendente.estado = 'aceito';
      pendente.resultado = String(feito || 'O PC executou a ação.');
      anotar({ id: id, acao: pendente.acao, resultado: 'aceito' });
    } catch (e) {
      pendente.estado = 'recusado';
      pendente.erro = 'O PC aceitou, mas não conseguiu executar: ' + ((e && e.message) || e);
      anotar({ id: id, acao: pendente.acao, resultado: 'falhou', motivo: pendente.erro });
    }
  }

  async function receber(pedido, resposta) {
    let conferido;
    try {
      conferido = conferirPedido(await corpo(pedido));
    } catch (e) {
      return responder(resposta, 422, { ok: false, erro: e.message });
    }
    const agora = relogio();
    limpar(agora);
    if (Math.abs(agora - conferido.emitidoEm) > JANELA_MS) {
      return responder(resposta, 409, {
        ok: false, id: conferido.id,
        erro: 'O pedido chegou fora do prazo de ' + Math.round(JANELA_MS / 1000) + ' s. Confira a hora dos dois aparelhos.'
      });
    }
    if (nonces.has(conferido.id) || pendentes.has(conferido.id)) {
      return responder(resposta, 409, { ok: false, id: conferido.id, erro: 'Este pedido já foi executado uma vez.' });
    }
    if (recentes.length >= MAX_POR_MINUTO ||
        (recentes.length && agora - recentes[recentes.length - 1] < intervaloMinimo)) {
      return responder(resposta, 429, { ok: false, id: conferido.id, erro: 'Ações demais em pouco tempo. Espere alguns segundos.' });
    }
    recentes.push(agora);
    nonces.set(conferido.id, agora);

    if (perigosa(conferido.acao)) {
      pendentes.set(conferido.id, {
        acao: conferido.acao, argumento: conferido.argumento,
        estado: 'aguardando', resultado: '', erro: '',
        criadoEm: agora
      });
      anotar({ id: conferido.id, acao: conferido.acao, resultado: 'aguardando confirmação' });
      setTimeout(() => {
        const pendente = pendentes.get(conferido.id);
        if (pendente && pendente.estado === 'aguardando') {
          pendente.estado = 'expirado';
          pendente.erro = 'Ninguém confirmou no computador em ' + Math.round(CONFIRMACAO_MS / 1000) + ' s.';
          anotar({ id: conferido.id, acao: conferido.acao, resultado: 'expirado' });
        }
      }, CONFIRMACAO_MS).unref?.();
      confirmar(conferido.id);
      return responder(resposta, 202, {
        ok: false, pendente: true, id: conferido.id, acao: conferido.acao,
        estado: 'aguardando',
        erro: 'Confirme na tela do computador.'
      });
    }

    try {
      const feito = await executar(conferido.acao, conferido.argumento);
      anotar({ id: conferido.id, acao: conferido.acao, resultado: 'aceito' });
      return responder(resposta, 200, {
        ok: true, id: conferido.id, acao: conferido.acao,
        resultado: String(feito || 'O PC executou a ação.')
      });
    } catch (e) {
      anotar({ id: conferido.id, acao: conferido.acao, resultado: 'falhou', motivo: String((e && e.message) || e) });
      return responder(resposta, 500, {
        ok: false, id: conferido.id,
        erro: 'O PC recebeu o pedido mas não conseguiu executar: ' + ((e && e.message) || e)
      });
    }
  }

  /* Sandbox de código (bloco 7E): mesma autenticação, mesmo prazo, mesmo
   * nonce e mesmo ritmo do controle. O corpo é maior porque leva código. */
  async function receberSandbox(pedido, resposta) {
    let conferido;
    try {
      conferido = SANDBOX.validarPedidoSandbox(await corpo(pedido, TAMANHO_MAXIMO_SANDBOX));
    } catch (e) {
      return responder(resposta, 422, { ok: false, erro: e.message });
    }
    const agora = relogio();
    limpar(agora);
    if (Math.abs(agora - conferido.emitidoEm) > JANELA_MS) {
      return responder(resposta, 409, {
        ok: false, id: conferido.id,
        erro: 'O pedido chegou fora do prazo de ' + Math.round(JANELA_MS / 1000) + ' s. Confira a hora dos dois aparelhos.'
      });
    }
    if (nonces.has(conferido.id) || pendentes.has(conferido.id)) {
      return responder(resposta, 409, { ok: false, id: conferido.id, erro: 'Este pedido já foi executado uma vez.' });
    }
    if (recentes.length >= MAX_POR_MINUTO ||
        (recentes.length && agora - recentes[recentes.length - 1] < intervaloMinimo)) {
      return responder(resposta, 429, { ok: false, id: conferido.id, erro: 'Ações demais em pouco tempo. Espere alguns segundos.' });
    }
    recentes.push(agora);
    nonces.set(conferido.id, agora);
    if (!executarSandbox) {
      return responder(resposta, 503, {
        ok: false, id: conferido.id, linguagem: conferido.linguagem,
        erro: 'Este PC não tem o sandbox de código configurado.'
      });
    }
    try {
      const resultado = await executarSandbox({ ...conferido });
      const saida = String((resultado && resultado.saida) || '');
      const motivo = String((resultado && resultado.erro) || '');
      anotar({
        id: conferido.id, acao: 'sandbox', linguagem: conferido.linguagem,
        resultado: resultado && resultado.ok ? 'aceito' : 'falhou',
        motivo: resultado && resultado.ok ? undefined : motivo
      });
      return responder(resposta, 200, {
        ok: Boolean(resultado && resultado.ok),
        id: conferido.id,
        linguagem: conferido.linguagem,
        saida: saida,
        erro: motivo,
        ms: Number(resultado && resultado.ms) || 0,
        codigoSaida: resultado && Number.isFinite(Number(resultado.codigoSaida))
          ? Number(resultado.codigoSaida) : -1
      });
    } catch (e) {
      anotar({ id: conferido.id, acao: 'sandbox', linguagem: conferido.linguagem, resultado: 'falhou', motivo: String((e && e.message) || e) });
      return responder(resposta, 500, {
        ok: false, id: conferido.id,
        erro: 'O PC recebeu o código mas não conseguiu rodar: ' + ((e && e.message) || e)
      });
    }
  }

  function atender(pedido, resposta) {
    const remoto = String((pedido.socket && pedido.socket.remoteAddress) || '');
    if (!enderecoLocal(remoto)) {
      return responder(resposta, 403, { ok: false, erro: 'fora da rede local' });
    }
    const url = new URL(pedido.url, 'http://127.0.0.1');
    const caminho = url.pathname.replace(/\/+$/, '');
    if (caminho === '/jarvis/controle' && pedido.method === 'POST') {
      if (!autorizado(pedido)) {
        return responder(resposta, 401, { ok: false, erro: 'token de controle inválido ou ausente' });
      }
      return receber(pedido, resposta);
    }
    if (caminho === '/jarvis/sandbox' && pedido.method === 'POST') {
      if (!autorizado(pedido)) {
        return responder(resposta, 401, { ok: false, erro: 'token de controle inválido ou ausente' });
      }
      return receberSandbox(pedido, resposta);
    }
    const consulta = /^\/jarvis\/controle\/([0-9a-f]{32,64})$/.exec(caminho);
    if (consulta && pedido.method === 'GET') {
      if (!autorizado(pedido)) {
        return responder(resposta, 401, { ok: false, erro: 'token de controle inválido ou ausente' });
      }
      const estado = estadoDe(consulta[1]);
      if (!estado) {
        return responder(resposta, 404, { ok: false, erro: 'Pedido desconhecido. Ele pode ter vencido; peça de novo.' });
      }
      return responder(resposta, 200, estado);
    }
    return responder(resposta, 404, { ok: false, erro: 'rota desconhecida' });
  }

  function iniciar() {
    if (servidor) return Promise.resolve(servidor.address());
    return new Promise((ok, falha) => {
      const atenderSemQuebrar = (pedido, resposta) => {
        try {
          atender(pedido, resposta);
        } catch (e) {
          responder(resposta, 500, { ok: false, erro: 'falha ao atender o pedido' });
        }
      };
      const s = tls
        ? https.createServer({ key: tls.chavePem, cert: tls.certificadoPem }, atenderSemQuebrar)
        : http.createServer(atenderSemQuebrar);
      s.once('error', falha);
      s.listen(porta, host, () => {
        s.removeListener('error', falha);
        servidor = s;
        ok(s.address());
      });
    });
  }

  function fechar() {
    if (!servidor) return Promise.resolve();
    const s = servidor;
    servidor = null;
    return new Promise((ok) => s.close(() => ok()));
  }

  return {
    iniciar,
    fechar,
    historico,
    porta,
    pendentes,
    seguro: Boolean(tls),
    impressao: tls ? require(path.join(__dirname, 'certificado.js')).impressaoDoPem(tls.certificadoPem) : ''
  };
}

module.exports = {
  PORTA_CONTROLE,
  PROTOCOLO,
  JANELA_MS,
  NONCE_MS,
  MAX_POR_MINUTO,
  CONFIRMACAO_MS,
  ACOES_DO_PC,
  ACOES_PERIGOSAS,
  novoToken,
  enderecoLocal,
  conferirPedido,
  perigosa,
  criarServidorDeControle
};

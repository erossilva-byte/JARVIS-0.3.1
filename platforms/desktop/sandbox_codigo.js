/* Sandbox de código do PC (bloco 7E da Fase 7).
 *
 * O celular não roda código. Para executar, ele delega ao PC pareado por
 * `POST /jarvis/sandbox` (servidor de `controle.js`), com o mesmo token, a
 * mesma rede local e o mesmo TLS com impressão presa do bloco 145.
 *
 * O que este módulo faz de verdade: roda o código em um **processo separado**
 * (`spawn` com `shell: false`), em pasta temporária criada e apagada a cada
 * pedido, com ambiente mínimo, prazo máximo, teto de saída e encerramento do
 * processo quando o prazo vence. Linguagens: lista fechada
 * `LINGUAGENS_SANDBOX` (Python e JavaScript/Node).
 *
 * O que este módulo NÃO promete: não é contêiner, VM nem sandbox de sistema
 * operacional. O processo tem os mesmos direitos do usuário do JARVIS no PC;
 * por isso o celular pede confirmação antes de delegar e o envio só passa pelo
 * canal pareado. Código de terceiro desconhecido não é seguro.
 */
'use strict';

const { spawn } = require('child_process');
const fs = require('fs');
const os = require('os');
const path = require('path');

const PROTOCOLO_SANDBOX = 'jarvis/sandbox/1';
const JANELA_MS = 60000;
const NONCE_MS = 300000;
const TAMANHO_MAXIMO_CODIGO = 8000;
const TAMANHO_MAXIMO_SAIDA = 4000;
const PRAZO_PADRAO_MS = 10000;
const PRAZO_MAXIMO_MS = 30000;

/* Lista fechada de linguagens. `comando` + `args` recebem o código como último
 * argumento, sem shell no meio — nada de interpolação de texto em linha de
 * comando. */
const LINGUAGENS_SANDBOX = {
  python: {
    comando: process.env.JARVIS_PYTHON || 'python3',
    args: ['-I', '-S', '-c']
  },
  javascript: {
    comando: process.execPath,
    args: ['--max-old-space-size=64', '-e']
  }
};

function erro(mensagem) {
  const e = new Error(mensagem);
  return e;
}

function linguagemDoSandbox(nome) {
  const chave = String(nome || '').trim().toLowerCase();
  if (!chave) return null;
  if (LINGUAGENS_SANDBOX[chave]) return chave;
  if (chave === 'node' || chave === 'nodejs' || chave === 'js') return 'javascript';
  if (chave === 'python3' || chave === 'py') return 'python';
  return null;
}

/// Confere o envelope inteiro — sem rede e sem efeito.
function validarPedidoSandbox(dados) {
  const pedido = dados && typeof dados === 'object' ? dados : {};
  if (String(pedido.protocolo || '') !== PROTOCOLO_SANDBOX) {
    throw erro('O celular falou um protocolo de sandbox que este PC não conhece.');
  }
  const id = String(pedido.id || '').trim().toLowerCase();
  if (!/^[0-9a-f]{32,64}$/.test(id)) {
    throw erro('O pedido de sandbox veio sem identificador válido.');
  }
  const emitidoEm = Date.parse(String(pedido.emitidoEm || ''));
  if (!Number.isFinite(emitidoEm)) {
    throw erro('O pedido de sandbox veio sem hora de emissão.');
  }
  const linguagem = linguagemDoSandbox(pedido.linguagem);
  if (!linguagem) {
    throw erro('Linguagem não aceita: “' + String(pedido.linguagem || '') +
      '”. Este PC aceita só: ' + Object.keys(LINGUAGENS_SANDBOX).join(', ') + '.');
  }
  const codigo = typeof pedido.codigo === 'string' ? pedido.codigo : '';
  if (!codigo.trim()) {
    throw erro('O pedido de sandbox veio sem código.');
  }
  if (codigo.length > TAMANHO_MAXIMO_CODIGO) {
    throw erro('O código passa do limite de ' + TAMANHO_MAXIMO_CODIGO + ' caracteres.');
  }
  if (codigo.includes('\0')) {
    throw erro('O código tem caractere nulo e foi recusado.');
  }
  let prazoMs = Number(pedido.prazoSegundos) > 0
    ? Number(pedido.prazoSegundos) * 1000
    : PRAZO_PADRAO_MS;
  if (!Number.isFinite(prazoMs) || prazoMs <= 0) prazoMs = PRAZO_PADRAO_MS;
  if (prazoMs > PRAZO_MAXIMO_MS) prazoMs = PRAZO_MAXIMO_MS;
  return { id: id, emitidoEm: emitidoEm, linguagem: linguagem, codigo: codigo, prazoMs: prazoMs };
}

function cortarSaida(texto) {
  const limpo = String(texto || '');
  if (limpo.length <= TAMANHO_MAXIMO_SAIDA) return limpo;
  return limpo.slice(0, TAMANHO_MAXIMO_SAIDA) + '…';
}

function normalizarResultado(bruto, ms) {
  const dados = bruto && typeof bruto === 'object' ? bruto : {};
  const codigo = Number.isFinite(Number(dados.codigoSaida)) ? Number(dados.codigoSaida) : -1;
  return {
    ok: dados.ok === true,
    saida: cortarSaida(dados.saida),
    erro: cortarSaida(dados.erro),
    ms: Number.isFinite(Number(dados.ms)) ? Number(dados.ms) : ms,
    codigoSaida: codigo
  };
}

function rodarProcesso(config, codigo, prazoMs, pasta, inicio) {
  return new Promise((ok) => {
    let saida = '';
    let erroTexto = '';
    let terminou = false;
    let estourouPrazo = false;
    // Ambiente mínimo: sem herdar tokens, chaves ou variáveis do PC.
    const ambiente = {
      PATH: process.env.PATH || '',
      LANG: 'C.UTF-8',
      LC_ALL: 'C.UTF-8',
      HOME: pasta,
      TMPDIR: pasta,
      TEMP: pasta,
      TMP: pasta
    };
    let processo;
    try {
      processo = spawn(config.comando, [...config.args, codigo], {
        cwd: pasta,
        env: ambiente,
        shell: false,
        stdio: ['ignore', 'pipe', 'pipe'],
        windowsHide: true
      });
    } catch (e) {
      return ok({
        ok: false, saida: '', codigoSaida: -1, ms: Date.now() - inicio,
        erro: 'Não consegui iniciar o processo do sandbox: ' + ((e && e.message) || e)
      });
    }
    const relogio = setTimeout(() => {
      if (terminou) return;
      estourouPrazo = true;
      try { processo.kill('SIGKILL'); } catch (_) { /* processo já saiu */ }
    }, prazoMs);
    processo.stdout.on('data', (parte) => {
      if (saida.length <= TAMANHO_MAXIMO_SAIDA) saida += parte.toString('utf8');
    });
    processo.stderr.on('data', (parte) => {
      if (erroTexto.length <= TAMANHO_MAXIMO_SAIDA) erroTexto += parte.toString('utf8');
    });
    processo.on('error', (e) => {
      if (terminou) return;
      terminou = true;
      clearTimeout(relogio);
      ok({
        ok: false, saida: '', codigoSaida: -1, ms: Date.now() - inicio,
        erro: 'Não consegui iniciar o interpretador: ' + ((e && e.message) || e)
      });
    });
    processo.on('close', (codigo, sinal) => {
      if (terminou) return;
      terminou = true;
      clearTimeout(relogio);
      const ms = Date.now() - inicio;
      const texto = cortarSaida(saida);
      if (estourouPrazo) {
        return ok({
          ok: false, saida: texto, codigoSaida: -1, ms: ms,
          erro: 'O código passou do prazo de ' + prazoMs + ' ms e foi encerrado.'
        });
      }
      if (codigo !== 0) {
        const motivo = cortarSaida(erroTexto) ||
          ('O processo saiu com código ' + codigo + (sinal ? ' (' + sinal + ')' : '') + '.');
        return ok({
          ok: false, saida: texto, erro: motivo, ms: ms,
          codigoSaida: typeof codigo === 'number' ? codigo : -1
        });
      }
      ok({
        ok: true, saida: texto, erro: cortarSaida(erroTexto), ms: ms, codigoSaida: 0
      });
    });
  });
}

/// Roda o código em processo separado. `dados.executar` injeta um executor
/// falso para teste — o caminho padrão usa `spawn` de verdade.
async function executarIsolado(dados = {}) {
  const linguagem = linguagemDoSandbox(dados.linguagem);
  const config = linguagem ? LINGUAGENS_SANDBOX[linguagem] : null;
  const inicio = Date.now();
  if (!config) {
    return { ok: false, saida: '', erro: 'Linguagem não aceita.', ms: 0, codigoSaida: -1 };
  }
  const pedido = {
    linguagem: linguagem,
    codigo: typeof dados.codigo === 'string' ? dados.codigo : '',
    prazoMs: Number(dados.prazoMs) > 0
      ? Math.min(Number(dados.prazoMs), PRAZO_MAXIMO_MS)
      : PRAZO_PADRAO_MS
  };
  if (typeof dados.executar === 'function') {
    try {
      const bruto = await dados.executar({
        ...pedido,
        comando: config.comando,
        args: [...config.args, pedido.codigo]
      });
      return normalizarResultado(bruto, Date.now() - inicio);
    } catch (e) {
      return {
        ok: false, saida: '', codigoSaida: -1, ms: Date.now() - inicio,
        erro: String((e && e.message) || e)
      };
    }
  }
  let pasta = '';
  try {
    pasta = fs.mkdtempSync(path.join(os.tmpdir(), 'jarvis-sandbox-'));
  } catch (e) {
    return {
      ok: false, saida: '', codigoSaida: -1, ms: Date.now() - inicio,
      erro: 'Não consegui criar a pasta temporária do sandbox.'
    };
  }
  try {
    return await rodarProcesso(config, pedido.codigo, pedido.prazoMs, pasta, inicio);
  } finally {
    try { fs.rmSync(pasta, { recursive: true, force: true }); } catch (_) { /* melhor esforço */ }
  }
}

module.exports = {
  PROTOCOLO_SANDBOX,
  JANELA_MS,
  NONCE_MS,
  TAMANHO_MAXIMO_CODIGO,
  TAMANHO_MAXIMO_SAIDA,
  PRAZO_PADRAO_MS,
  PRAZO_MAXIMO_MS,
  LINGUAGENS_SANDBOX,
  linguagemDoSandbox,
  validarPedidoSandbox,
  executarIsolado,
  cortarSaida
};

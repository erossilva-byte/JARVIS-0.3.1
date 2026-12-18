const { contextBridge, ipcRenderer } = require('electron');

// Ponte mínima para o renderer (ADENDO C): só a ação `run`, com nome e
// argumentos validados. Nenhum módulo Node nem API ampla é exposto.
const NOMES_VALIDOS = /^[a-z_][a-z0-9_]{0,39}$/;

function validarNome(nome) {
  if (typeof nome !== 'string' || !NOMES_VALIDOS.test(nome)) {
    throw new Error('Ação inválida.');
  }
  return nome;
}

function validarArgs(args) {
  if (args === undefined || args === null) return {};
  if (typeof args !== 'object' || Array.isArray(args)) {
    throw new Error('Argumentos inválidos.');
  }
  return args;
}

contextBridge.exposeInMainWorld('jarvisNative', Object.freeze({
  platform: process.platform,
  run: async (nome, args) => {
    const acao = validarNome(nome);
    return ipcRenderer.invoke('jarvis:run', acao, validarArgs(args));
  }
}));

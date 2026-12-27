'use strict';
/* Contrato estático: confirmação pela interface é humana; o modelo não confirma sozinho. */
const assert = require('assert');
const fs = require('fs');
const path = require('path');

const raiz = path.join(__dirname, '..');
const app = fs.readFileSync(path.join(raiz, 'app.js'), 'utf8');
const sistema = fs.readFileSync(path.join(raiz, 'sistema.js'), 'utf8');
const plano = fs.readFileSync(path.join(raiz, 'plano.js'), 'utf8');
const controle = fs.readFileSync(path.join(raiz, 'platforms', 'desktop', 'controle.js'), 'utf8');
const main = fs.readFileSync(path.join(raiz, 'platforms', 'desktop', 'main.js'), 'utf8');

function tem(texto) { return texto.indexOf(texto) >= 0; }
function contem(re) { return re.test(app) || re.test(sistema) || re.test(plano) || re.test(controle) || re.test(main); }

// 1. A confirmação existe como modal humano, com PIN para risco 3.
assert.ok(app.includes('function confirmar(desc, exigePin) {'), 'função confirmar(desc, exigePin) ausente');
assert.ok(app.includes("$('#m-pin').hidden = !exigePin;"), 'PIN não é exibido conforme o risco');
assert.ok(app.includes("$('#m-voz').hidden = exigePin;"), 'confirmação por voz não é desligada no PIN');
assert.ok(app.includes("setTimeout(() => fim(false), 60000);"), 'modal não expira em falso por padrão');
assert.ok(app.includes("if ((await hashPin($('#m-pin').value)) !== store.get('pin_hash')) {"), 'PIN não é conferido contra o hash cadastrado');

// 2. Risco >= 2 sempre passa por confirmar; risco >= 3 exige PIN.
assert.ok(app.includes('if (def.risco >= 2) {'), 'bloco de risco alto ausente');
assert.ok(app.includes('const ok = await confirmar(desc, def.risco >= 3);'), 'confirmar não é chamado com exigePin para risco 3');
assert.ok(app.includes("if (!ok) { registrar('cancelado', desc); await falar('Cancelado.'); return fim(null, 'cancelado pelo usuário'); }"), 'recusa/cancelamento não interrompe a ação');
assert.ok(app.includes("if (def.risco >= 3 && !store.get('pin_hash')) return fim({ info: 'Defina um PIN nos Ajustes antes de usar ações desse nível.', bloqueado: true });"), 'risco 3 não exige PIN cadastrado');

// 3. O modelo/IA não resolve a confirmação sozinho: só o modal a resolve, e fora dele só existe false.
const resolucoes = (app.match(/confirmacao\.resolve\(/g) || []).length;
assert.equal(resolucoes, 1, 'confirmacao.resolve deve aparecer só uma vez');
assert.ok(app.includes('if (confirmacao) confirmacao.resolve(false);'), 'escape/cancelamento não resolve em falso');
assert.ok(!/confirmacao\.resolve\(true\)/.test(app), 'existe resolução automática verdadeira da confirmação');

// 4. Ações de plano passam pela segurança real; a etapa interna só evita duplicar a mesma confirmação.
assert.ok(app.includes('executarSeguro({ nome: p.acao, args: p.args }, { leituraOk: PLANO_LEITURA.has(p.acao) })'), 'etapa de plano não passa por executarSeguro');
assert.ok(sistema.includes('def.semConfirmacaoPropria !== true'), 'sistema.js não considera semConfirmacaoPropria');
assert.ok(app.includes("id: 'plano_etapa', nome: 'Etapa de plano', dominio: 'planejamento', nivel: 'execucao', risco: 3, semConfirmacaoPropria: true"), 'etapa interna não está marcada como risco 3 sem confirmação própria');

// 5. O plano não autoconfirma: incerteza exige decisão humana.
assert.ok(plano.includes('confirmarIncerteza'), 'plano.js não expõe confirmarIncerteza');
assert.ok(app.includes('confirmarIncerteza: async (p, r, item) => {'), 'app.js não liga a decisão humana ao plano');

// 6. Computador: confirmação no PC também é humana e não automática.
assert.ok(controle.includes("const pedirConfirmacao = opcoes.pedirConfirmacao || (async () => false);"), 'controle do PC aceita confirmação automática por padrão');
assert.ok(controle.includes('const aceito = await pedirConfirmacao(pendente.acao, Math.round(CONFIRMACAO_MS / 1000));'), 'PC não pede confirmação antes de executar');
assert.ok(controle.includes('if (!aceito) {'), 'PC não recusa quando a pessoa não aceita');
assert.ok(main.includes('defaultId: 1, cancelId: 1,'), 'diálogo do PC não tem recusa como padrão');
assert.ok(main.includes('return escolha.response === 0;'), 'PC não exige clique explícito em Aceitar');

console.log('test_confirmacao_interface: 16 verificações aprovadas');

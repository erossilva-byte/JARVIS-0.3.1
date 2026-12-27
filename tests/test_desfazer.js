'use strict';
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const D = require('../desfazer.js');
let ok = 0;
const t = (nome, fn) => { try { fn(); ok++; console.log('OK: ' + nome); } catch (e) { console.error('FALHOU: ' + nome + ' — ' + e.message); process.exitCode = 1; } };
const a = (nome, fn) => Promise.resolve().then(fn).then(() => { ok++; console.log('OK: ' + nome); }).catch((e) => { console.error('FALHOU: ' + nome + ' — ' + e.message); process.exitCode = 1; });
const mem = {};
const arm = { getItem: (k) => (k in mem ? mem[k] : null), setItem: (k, v) => { mem[k] = String(v); } };

t('registrar exige reversor e argumentos válidos', () => {
  const d = D.criarDesfazer({ armazenamento: arm });
  assert.strictEqual(d.registrar({ acao: 'tarefa_adicionar', args: { id: '1' } }).ok, false, 'sem reversor não entra');
  d.definirReversor('tarefa_adicionar', () => ({ ok: true }));
  assert.strictEqual(d.registrar({}).ok, false);
  assert.strictEqual(d.registrar({ acao: 'tarefa_adicionar', args: { id: '1' } }).ok, true);
});

a('desfazer reverte na ordem inversa (LIFO)', async () => {
  const d = D.criarDesfazer({ armazenamento: mem });
  const pilha = [];
  d.definirReversor('pausar', (args) => { pilha.push('pausar:' + args.id); return { ok: true, info: 'retomado' }; });
  d.definirReversor('ligar', (args) => { pilha.push('ligar:' + args.id); return { ok: true, info: 'desligado' }; });
  d.limpar();
  d.registrar({ acao: 'ligar', args: { id: 'l1' }, descricao: 'ligar luz' });
  d.registrar({ acao: 'pausar', args: { id: 'p1' }, descricao: 'pausar música' });
  const r1 = await d.desfazer();
  assert.strictEqual(r1.ok, true);
  assert.strictEqual(r1.info, 'retomado');
  assert.deepStrictEqual(pilha, ['pausar:p1']);
  const r2 = await d.desfazer();
  assert.strictEqual(r2.ok, true);
  assert.deepStrictEqual(pilha, ['pausar:p1', 'ligar:l1']);
  const r3 = await d.desfazer();
  assert.strictEqual(r3.ok, false);
  assert.strictEqual(r3.motivo, 'vazia');
});

a('desfazer mantém a entrada se o reversor falhar ou não existir', async () => {
  const d = D.criarDesfazer({ armazenamento: {} });
  let tentativas = 0;
  d.definirReversor('agendamento', () => { tentativas++; return tentativas === 1 ? { ok: false, erro: 'Android recusou' } : { ok: true, info: 'cancelado' }; });
  d.registrar({ acao: 'agendamento', args: { id: 9 }, descricao: 'lembrete' });
  const falhou = await d.desfazer();
  assert.strictEqual(falhou.ok, false);
  assert.strictEqual(falhou.motivo, 'falhou');
  assert.strictEqual(falhou.erro, 'Android recusou');
  assert.strictEqual(d.tamanho(), 1, 'entrada não pode sumir quando o desfazer falha');
  const ok = await d.desfazer();
  assert.strictEqual(ok.ok, true);
  assert.strictEqual(d.tamanho(), 0);
});

a('reversor que lança exceção não corrompe a pilha', async () => {
  const d = D.criarDesfazer({ armazenamento: {} });
  d.definirReversor('x', () => { throw new Error('sem resposta'); });
  d.registrar({ acao: 'x', args: {} });
  const r = await d.desfazer();
  assert.strictEqual(r.ok, false);
  assert.strictEqual(r.motivo, 'erro');
  assert.match(r.erro, /sem resposta/);
  assert.strictEqual(d.tamanho(), 1);
});

t('pilha persiste entre instâncias e respeita o limite', () => {
  const dados = {};
  const m = { getItem: (k) => (k in dados ? dados[k] : null), setItem: (k, v) => { dados[k] = String(v); } };
  const d1 = D.criarDesfazer({ armazenamento: m, maximo: 2 });
  d1.definirReversor('a', () => ({ ok: true }));
  d1.registrar({ acao: 'a', args: { n: 1 }, descricao: 'um' });
  d1.registrar({ acao: 'a', args: { n: 2 }, descricao: 'dois' });
  d1.registrar({ acao: 'a', args: { n: 3 }, descricao: 'três' });
  assert.strictEqual(d1.tamanho(), 2);
  const d2 = D.criarDesfazer({ armazenamento: m, maximo: 2 });
  assert.strictEqual(d2.tamanho(), 2);
  assert.strictEqual(d2.podeDesfazer().descricao, 'três');
  assert.strictEqual(d2.listar()[0].descricao, 'dois');
});

t('dado sensível e argumento grande são recusados', () => {
  const d = D.criarDesfazer({ armazenamento: {} });
  d.definirReversor('x', () => ({ ok: true }));
  assert.strictEqual(d.registrar({ acao: 'x', args: { senha: '123' } }).ok, false);
  assert.strictEqual(d.registrar({ acao: 'x', args: { texto: 'a'.repeat(3000) } }).ok, false);
  assert.strictEqual(d.tamanho(), 0);
});

t('app carrega o módulo, registra reversores e trata o comando de voz', () => {
  const raiz = path.join(__dirname, '..');
  const app = fs.readFileSync(path.join(raiz, 'app.js'), 'utf8');
  const html = fs.readFileSync(path.join(raiz, 'index.html'), 'utf8');
  assert.ok(html.includes('<script src="desfazer.js"></script>'), 'index.html carrega desfazer.js');
  assert.ok(html.indexOf('<script src="desfazer.js">') < html.indexOf('<script src="app.js">'), 'desfazer.js vem antes de app.js');
  assert.ok(app.includes('JarvisDesfazer.criarDesfazer'), 'app.js instancia o módulo');
  assert.ok(app.includes("definirReversor('tarefa_adicionar'"), 'reversor de tarefa registrado');
  assert.ok(app.includes("definirReversor('agendamento'"), 'reversor de agendamento registrado');
  assert.ok(app.includes("definirReversor('midia'"), 'reversor de mídia registrado');
  assert.ok(app.includes('DESFAZER.desfazer()'), 'comando de voz usa a pilha');
  assert.ok(app.includes("registrarDesfazer('tarefa_adicionar'"), 'tarefa adicionada entra na pilha');
  assert.ok(app.includes("registrarDesfazer('agendamento'"), 'agendamento entra na pilha');
});

setTimeout(() => {
  console.log('\ntest_desfazer: ' + ok + ' verificações aprovadas');
  if (process.exitCode) process.exit(process.exitCode);
}, 100);

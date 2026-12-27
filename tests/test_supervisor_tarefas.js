const assert = require('assert');
const S = require('../supervisor_tarefas.js');

let n = 0, falhas = 0;
function ok(nome, cond) { n++; if (!cond) { falhas++; console.log('FALHA:', nome); } }

const sup = S.criarSupervisor();
ok('supervisor criado', Array.isArray(sup.tarefas) && sup.tarefas.length === 0);

S.adicionar(sup, { id: 't1', passos: ['a', 'b', 'c'] });
ok('adicionada', sup.tarefas.length === 1);

// pausar
let r = S.pausar(sup, 't1');
ok('pausar ok', r.ok === true);
ok('estado pausada', S.checkpoint(sup, 't1').estado === 'pausada');

// retomar
r = S.retomar(sup, 't1');
ok('retomar ok', r.ok === true && r.aPartirDe === 0);

// marcar passo
r = S.marcarPasso(sup, 't1', 0);
ok('marcar passo 0', r.ok === true && r.checkpoint === 0);
r = S.marcarPasso(sup, 't1', 2);
ok('marcar passo 2 conclui', r.checkpoint === 2);

const cp = S.checkpoint(sup, 't1');
ok('checkpoint final', cp.estado === 'concluida' && cp.checkpoint === 2 && cp.proximoPasso === 3);

// pendentes
const sup2 = S.criarSupervisor();
S.adicionar(sup2, { id: 'a', passos: ['x'] });
S.adicionar(sup2, { id: 'b', passos: ['y'] });
S.marcarPasso(sup2, 'a', 0);
ok('pendentes count', S.pendentes(sup2).length === 1);

// cancelar
r = S.cancelar(sup2, 'b');
ok('cancelar ok', r.ok === true);
ok('estado cancelada', S.checkpoint(sup2, 'b').estado === 'cancelada');

// resumo
const res = S.resumo(sup2);
ok('resumo total', res.total === 2 && res.concluidas === 1 && res.canceladas === 1);

// indice invalido
r = S.marcarPasso(sup2, 'a', 5);
ok('indice invalido', r.ok === false && r.motivo === 'indice-invalido');

// nao encontrada
r = S.pausar(sup2, 'zzz');
ok('nao encontrada', r.ok === false && r.motivo === 'nao-encontrada');

console.log('Supervisor tarefas: ' + (n - falhas) + '/' + n + ' verificações aprovadas.');
if (falhas) process.exit(1);
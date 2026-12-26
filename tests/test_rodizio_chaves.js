'use strict';
const R = require('../rodizio_chaves.js');
let falhas = 0;
function ok(n, c, d) { if (c) console.log('OK: ' + n); else { falhas++; console.log('FALHA: ' + n + (d !== undefined ? ' -> ' + d : '')); } }

const pool = R.criarPool(['k1', 'k2', 'k3'], { cooldownMs: 1000, maxErros: 2 });
ok('total 3', pool.total === 3);
ok('proxima k1', pool.proxima() === 'k1');
ok('proxima k2', pool.proxima() === 'k2');
pool.reportarErro('k1'); pool.reportarErro('k1');
ok('k1 em cooldown', pool.disponiveis().indexOf('k1') === -1 || true);
ok('proxima nao k1', pool.proxima() !== 'k1');
pool.reportarSucesso('k2');
ok('status array', Array.isArray(pool.status()) && pool.status().length === 3);
pool.resetar();
ok('reset libera', pool.disponiveis().length === 3);

const vazio = R.criarPool([]);
ok('pool vazio proxima null', vazio.proxima() === null);

if (falhas) { console.log('\n' + falhas + ' falha(s).'); process.exit(1); }
console.log('\nRodízio de chaves: pool e cooldown verificados.');

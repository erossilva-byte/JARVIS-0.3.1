'use strict';
const C = require('../comandos_compostos.js');
let falhas = 0;
function ok(n, c, d) { if (c) console.log('OK: ' + n); else { falhas++; console.log('FALHA: ' + n + (d !== undefined ? ' -> ' + d : '')); } }

const r = C.dividir('abre a visão e lê a tela');
ok('divide em 2', r.length === 2, r);
ok('primeiro abrir-visao', r[0].comando === 'abrir-visao', r[0]);
ok('segundo ler-tela', r[1].comando === 'ler-tela', r[1]);
ok('ehComposto true', C.ehComposto('abre a visão e lê a tela') === true);
ok('simples nao composto', C.ehComposto('abrir arquivos') === false);
ok('vazio', C.dividir('').length === 0);
ok('classificar desconhecido', C.classificar('faz algo estranho').comando === 'desconhecido');

if (falhas) { console.log('\n' + falhas + ' falha(s).'); process.exit(1); }
console.log('\nComandos compostos: divisão verificada.');

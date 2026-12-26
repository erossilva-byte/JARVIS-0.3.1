'use strict';
const M = require('../estado_microfone.js');
let falhas = 0;
function ok(n, c, d) { if (c) console.log('OK: ' + n); else { falhas++; console.log('FALHA: ' + n + (d !== undefined ? ' -> ' + d : '')); } }

const m = M.criarMaquina();
ok('estado inicial ocioso', m.estado() === 'ocioso');
ok('pode iniciar', m.podeTransitar('iniciar'));
var r = m.transitar('iniciar');
ok('transicao ok', r.ok && r.estado === 'ouvindo', r);
ok('nao pode iniciar de novo', !m.podeTransitar('iniciar'));
ok('transicao invalida retorna ok false', m.transitar('iniciar').ok === false);
m.transitar('fala_detectada');
ok('processando', m.estado() === 'processando');
m.transitar('resposta_pronta');
ok('falando', m.estado() === 'falando');
m.transitar('fala_terminou');
ok('volta a ouvir', m.estado() === 'ouvindo');
ok('historico registrado', m.historico().length >= 4);

const m2 = M.criarMaquina();
m2.transitar('iniciar'); m2.transitar('erro');
ok('erro estado', m2.estado() === 'erro');
ok('reset do erro', (m2.transitar('resetar').ok && m2.estado() === 'ocioso'));

ok('estadoValido', M.estadoValido('falando') && !M.estadoValido('foo'));
ok('eventoValido', M.eventoValido('resetar') && !M.eventoValido('foo'));

if (falhas) { console.log('\n' + falhas + ' falha(s).'); process.exit(1); }
console.log('\nMáquina de estado do microfone: transições verificadas.');

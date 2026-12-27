'use strict';
const R = require('../retomada_escuta.js');
let falhas = 0;
function ok(n, c, d) { if (c) console.log('OK: ' + n); else { falhas++; console.log('FALHA: ' + n + (d !== undefined ? ' -> ' + d : '')); } }

ok('deveRetomar true quando livre e ligado', R.deveRetomar({ ocupado: false, wakeAtivo: false, wakeLigado: true, paradaAtiva: false }));
ok('deveRetomar false quando ocupado', !R.deveRetomar({ ocupado: true, wakeAtivo: false, wakeLigado: true, paradaAtiva: false }));
ok('deveRetomar false quando wake ativo', !R.deveRetomar({ ocupado: false, wakeAtivo: true, wakeLigado: true, paradaAtiva: false }));
ok('deveRetomar false quando wake desligado', !R.deveRetomar({ ocupado: false, wakeAtivo: false, wakeLigado: false, paradaAtiva: false }));
ok('deveRetomar false quando parada ativa', !R.deveRetomar({ ocupado: false, wakeAtivo: false, wakeLigado: true, paradaAtiva: true }));

ok('proximoAtraso tentativa 0', R.proximaTentativa(0) === 2000);
ok('proximoAtraso tentativa 1', R.proximaTentativa(1) === 5000);
ok('proximoAtraso tentativa alta teto', R.proximaTentativa(10) === 30000);
ok('proximoAtraso negativo tratado', R.proximaTentativa(-1) === 2000);

ok('podeTentarMais inicial', R.podeTentarMais(0));
ok('podeTentarMais limite', !R.podeTentarMais(5));
ok('motivoValido', R.motivoValido('mic ocupado') && !R.motivoValido(''));

if (falhas) { console.log('\n' + falhas + ' falha(s).'); process.exit(1); }
console.log('\nRetomada de escuta: verificações aprovadas.');
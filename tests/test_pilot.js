'use strict';
const P = require('../pilot.js');
let falhas = 0;
function ok(n, c, d) { if (c) console.log('OK: ' + n); else { falhas++; console.log('FALHA: ' + n + (d !== undefined ? ' -> ' + d : '')); } }

const exec = function (a) { return 'ok:' + a.tipo; };
const pilot = P.criarPilot({ executor: exec });
ok('ocioso', pilot.estado() === 'ocioso');
pilot.enfileirar({ tipo: 'clicar', alvo: 'botao' });
pilot.enfileirar({ tipo: 'apagar', alvo: 'arquivo' });
ok('fila 2', pilot.filaRestante() === 2);
var r1 = pilot.executarProxima();
ok('executa clicar', r1.resultado === 'ok:clicar', r1);
var r2 = pilot.executarProxima();
ok('aguarda confirmacao', r2.aguardando === true, r2);
ok('estado aguardando', pilot.estado() === 'aguardando-confirmacao');
ok('confirmar', pilot.confirmar().ok === true);
ok('historico 2', pilot.historico().length === 2);
// cancelar
pilot.enfileirar({ tipo: 'enviar', alvo: 'form' });
pilot.executarProxima();
ok('cancelar ok', pilot.cancelar().ok === true);
ok('ehSensivel', P.ehSensivel({ tipo: 'apagar' }) === true && P.ehSensivel({ tipo: 'clicar' }) === false);
pilot.resetar();
ok('reset', pilot.estado() === 'ocioso' && pilot.filaRestante() === 0);

if (falhas) { console.log('\n' + falhas + ' falha(s).'); process.exit(1); }
console.log('\nModo Pilot: fila e confirmação verificados.');

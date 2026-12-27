const assert = require('assert');
const R = require('../resultado_provado.js');

let n = 0, falhas = 0;
function ok(nome, cond) { n++; if (!cond) { falhas++; console.log('FALHA:', nome); } }

// normalizar
ok('normalizar remove acento', R.normalizar('Café') === 'cafe');
ok('normalizar trim+lower', R.normalizar('  ABC  ') === 'abc');

// extrairTexto
ok('extrairTexto string', R.extrairTexto('oi') === 'oi');
ok('extrairTexto objeto texto', R.extrairTexto({ texto: 'X' }) === 'X');
ok('extrairTexto objeto estado', R.extrairTexto({ estado: 'ok' }) === 'ok');
ok('extrairTexto nulo', R.extrairTexto(null) === '');

// modo contem
let r = R.verificar('senha', 'a senha é 123');
ok('contem true', r.provado === true && r.motivo === 'contem');
r = R.verificar('senha', 'nada aqui');
ok('contem false', r.provado === false && r.motivo === 'nao-contem');
r = R.verificar('x', '');
ok('contem sem observacao', r.provado === false && r.motivo === 'sem-observacao');

// modo igual
r = R.verificar('abc', 'ABC', { modo: 'igual' });
ok('igual true', r.provado === true && r.motivo === 'igual');
r = R.verificar('abc', 'abd', { modo: 'igual' });
ok('igual false', r.provado === false && r.motivo === 'diferente');

// modo nao-vazio
r = R.verificar(null, 'qualquer', { modo: 'nao-vazio' });
ok('nao-vazio true', r.provado === true);

// modo estado
r = R.verificar({ estado: 'ok' }, { estado: 'ok' }, { modo: 'estado' });
ok('estado true', r.provado === true);
r = R.verificar({ estado: 'ok' }, { estado: 'falhou' }, { modo: 'estado' });
ok('estado false', r.provado === false);

// acento
r = R.verificar('café', 'O CAFE foi servido');
ok('acento contem', r.provado === true);

console.log('Resultado provado: ' + (n - falhas) + '/' + n + ' verificações aprovadas.');
if (falhas) process.exit(1);
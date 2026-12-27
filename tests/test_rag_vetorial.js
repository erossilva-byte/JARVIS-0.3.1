'use strict';
const assert = require('assert');
const R = require('../rag_vetorial.js');

assert.strictEqual(R.cosseno([1,0],[1,0]), 1);
assert.strictEqual(R.cosseno([1,0],[0,1]), 0);

const idx = R.indexar([{id:'a', texto:'resistor', vetor:[1,0]}, {id:'b', texto:'capacitor', vetor:[0,1]}]);
const r = R.buscar(idx, [1,0], 1);
assert.strictEqual(r.ok, true);
assert.strictEqual(r.resultados[0].id, 'a');

const t = R.buscarTexto([{id:'a', texto:'resistor em serie'}, {id:'b', texto:'capacitor em paralelo'}], 'resistor', 1);
assert.strictEqual(t.ok, true);
assert.strictEqual(t.resultados[0].id, 'a');

const miss = R.buscar({documentos:[]}, [1,0], 1);
assert.strictEqual(miss.ok, true);

console.log('test_rag_vetorial: OK');

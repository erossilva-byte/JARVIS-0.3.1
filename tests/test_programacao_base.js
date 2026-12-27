'use strict';
const assert = require('assert');
const P = require('../programacao_base.js');

const r = P.buscar('variavel');
assert.strictEqual(r.ok, true);
assert.ok(r.total >= 1);

const e = P.explicar('funcao');
assert.strictEqual(e.ok, true);
assert.ok(e.promptSugerido.includes('funcao') || e.promptSugerido.includes('função'));

const l = P.listar();
assert.ok(l.length >= 10);

const t = P.porTag('qualidade');
assert.ok(t.length >= 1);

const miss = P.buscar('xyzabc');
assert.strictEqual(miss.ok, false);

console.log('test_programacao_base: OK');

'use strict';
const assert = require('assert');
const P = require('../pecas_3d.js');

const m0 = P.novoModelo();
assert.strictEqual(m0.vertices.length, 0);

const c = P.caixa(2, 1, 1);
assert.strictEqual(c.vertices.length, 8);
assert.strictEqual(c.faces.length, 6);

const proj = P.projetarModelo(c, { escala: 100, cx: 0, cy: 0 });
assert.ok(Array.isArray(proj.vertices) && proj.vertices.length === 8);
assert.ok(Array.isArray(proj.faces) && proj.faces.length === 6);

const r = P.rotacionar(c, 10, 20, 0);
assert.ok(r.rotacao.x === 10 && r.rotacao.y === 20);

const z = P.aplicarZoom(c, 2);
assert.ok(z.zoom === 2);
const zabs = P.zoomAbsoluto(c, 10);
assert.strictEqual(zabs.zoom, 6);

const parte = P.adicionarParte(c, { nome: 'parafuso', vertices: [0,1] });
assert.strictEqual(parte.ok, true);
const dest = P.destacarParte(c, 0);
assert.strictEqual(dest.ok, true);
assert.strictEqual(c.parteAtiva, 0);
const dest2 = P.destacarParte(c, 99);
assert.strictEqual(dest2.ok, false);

const res = P.resumo(c);
assert.ok(res.vertices === 8 && res.faces === 6);

console.log('test_pecas_3d: OK');

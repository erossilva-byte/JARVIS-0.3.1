'use strict';
const assert = require('assert');
const I = require('../imagem_zoom.js');

const e0 = I.novoEstado();
assert.strictEqual(e0.aberto, false);
assert.strictEqual(e0.zoom, 1);
assert.deepStrictEqual(e0.regioes, []);

const e1 = I.abrir(null, { imagem: 'foto.png', titulo: 'Peça', explicacao: 'Explique a peça.', regioes: [{ x: 0.3, y: 0.4, raio: 0.1, rotulo: 'parafuso' }] });
assert.strictEqual(e1.aberto, true);
assert.strictEqual(e1.imagem, 'foto.png');
assert.strictEqual(e1.titulo, 'Peça');
assert.strictEqual(e1.regioes.length, 1);
assert.strictEqual(e1.regiaoAtiva, 0);

const z = I.zoom(e1, 2);
assert.strictEqual(z.zoom, 2);
const z2 = I.zoom(z, 0.5);
assert.strictEqual(z2.zoom, 1);
const zmax = I.zoomAbsoluto(null, 100);
assert.strictEqual(zmax.zoom, 8);
const zmin = I.zoomAbsoluto(null, 0.1);
assert.strictEqual(zmin.zoom, 1);

const p = I.pan(e1, 10, 10);
assert.ok(p.panX <= 0.5 && p.panX >= -0.5);

const t = I.transformacao(e1);
assert.ok(typeof t.css === 'string' && t.css.includes('scale'));

const d = I.destacar(e1, 0);
assert.strictEqual(d.ok, true);
assert.strictEqual(e1.regiaoAtiva, 0);
const d2 = I.destacar(e1, 5);
assert.strictEqual(d2.ok, false);

const a = I.adicionarRegiao(e1, { x: 0.8, y: 0.2, raio: 0.05, rotulo: 'furo' });
assert.strictEqual(a.ok, true);
assert.strictEqual(e1.regioes.length, 2);
const rem = I.removerRegiao(e1, 1);
assert.strictEqual(rem.ok, true);
assert.strictEqual(e1.regioes.length, 1);

const nr = I.normalizarRegiao({ x: 2, y: -1, raio: 10, tipo: 'retangulo', w: 0.2, h: 0.3 });
assert.strictEqual(nr.x, 1);
assert.strictEqual(nr.y, 0);
assert.strictEqual(nr.tipo, 'retangulo');

const f = I.fechar(e1);
assert.strictEqual(f.aberto, false);
assert.strictEqual(f.imagem, null);
assert.deepStrictEqual(f.regioes, []);

const res = I.resumo(I.abrir(null, { imagem: 'x.png', regioes: [{ x: 0.1, y: 0.1 }] }));
assert.strictEqual(res.aberto, true);
assert.strictEqual(res.temImagem, true);
assert.strictEqual(res.regioes, 1);

console.log('test_imagem_zoom: OK');

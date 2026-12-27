'use strict';
const assert = require('assert');
const E = require('../estudo.js');

// --- classificação ---
assert.strictEqual(E.classificarPedidoEstudo('me explica o que é um contator').tipo, 'explicar');
assert.strictEqual(E.classificarPedidoEstudo('resuma este texto para mim').tipo, 'resumir');
assert.strictEqual(E.classificarPedidoEstudo('cria flashcards sobre física').tipo, 'flashcards');
assert.strictEqual(E.classificarPedidoEstudo('faz um quiz de matemática').tipo, 'quiz');
assert.strictEqual(E.classificarPedidoEstudo('monta um plano de estudo de 7 dias').tipo, 'plano');
assert.strictEqual(E.classificarPedidoEstudo('qual meu progresso').tipo, 'progresso');
assert.ok(E.classificarPedidoEstudo('').confianca >= 0);

// --- resumo ---
const texto = 'O contator é um dispositivo eletromecânico. Ele liga e desliga cargas elétricas. É usado em comandos industriais. A bobina cria o campo magnético.';
const r = E.resumir(texto, { maxSentencas: 2 });
assert.strictEqual(r.ok, true);
assert.ok(r.resumo.length > 0);
assert.ok(r.pontos.length <= 2);
assert.strictEqual(r.totalSentencas, 4);

// --- flashcards ---
const f = E.gerarFlashcards(texto, { max: 3 });
assert.strictEqual(f.ok, true);
assert.ok(f.cartoes.length >= 1);
assert.ok(f.cartoes[0].frente && f.cartoes[0].verso);

// --- quiz ---
const q = E.gerarQuiz(texto, { max: 2 });
assert.strictEqual(q.ok, true);
assert.ok(q.perguntas.length >= 1);
assert.ok(Array.isArray(q.perguntas[0].opcoes));
assert.ok(q.perguntas[0].opcoes.indexOf(q.perguntas[0].resposta) >= 0);

// --- explicar ---
const ex = E.explicar('contator', { nivel: 'basico' });
assert.strictEqual(ex.ok, true);
assert.ok(ex.passos.length >= 4);
assert.ok(ex.promptSugerido.includes('contator'));

// --- plano ---
const pl = E.gerarPlano('eletrônica', { dias: 5, minutosPorDia: 30 });
assert.strictEqual(pl.ok, true);
assert.strictEqual(pl.dias, 5);
assert.strictEqual(pl.plano.length, 5);
assert.ok(pl.totalMinutos === 150);

// --- progresso ---
const mem = new Map();
const store = { getItem: (k) => (mem.has(k) ? mem.get(k) : ''), setItem: (k, v) => mem.set(k, v) };
const prog = E.criarProgresso(store);
assert.strictEqual(prog.registrar('contator', { acertos: 3 }).ok, true);
assert.strictEqual(prog.listar().length, 1);
const res = prog.resumo();
assert.strictEqual(res.total, 1);
assert.strictEqual(res.topicos, 1);
assert.strictEqual(prog.limpar().ok, true);
assert.strictEqual(prog.listar().length, 0);

// --- nota de estudo ---
const nota = E.notaDeEstudo('contator', 'dispositivo eletromecânico');
assert.strictEqual(nota.tema, 'estudos');
assert.ok(nota.titulo.includes('contator'));

// --- estilo ---
assert.strictEqual(E.estiloAprendizado('prefiro respostas curtas'), 'curto');
assert.strictEqual(E.estiloAprendizado('quero detalhado e completo'), 'detalhado');

console.log('test_estudo: OK');

'use strict';
const assert = require('assert');
require('../cultura.js');
const A = require('../academia.js');

// --- focos e exercícios ---
assert.strictEqual(A.focos().length, 7);
const ids = new Set();
A.EXERCICIOS.forEach((e) => {
  assert.ok(e.id && e.nome && e.series && e.dica && e.imagem, 'exercício incompleto: ' + e.id);
  assert.ok(e.comoFazer.length >= 3, 'passos insuficientes: ' + e.id);
  assert.ok(!ids.has(e.id), 'id repetido: ' + e.id);
  ids.add(e.id);
});
A.focos().forEach((f) => {
  assert.ok(A.exerciciosDoFoco(f.id).length >= 3, 'foco com menos de 3 exercícios: ' + f.id);
});
assert.strictEqual(A.focoDoTexto('quero treinar peito'), 'peito');
assert.strictEqual(A.focoDoTexto('ombros e braços'), 'ombros e bracos');
assert.strictEqual(A.focoDoTexto('core'), 'abdomen');
assert.strictEqual(A.focoDoTexto('alongamento'), 'mobilidade');
assert.strictEqual(A.focoDoTexto('nada disso'), '');
assert.strictEqual(A.focoNome('pernas'), 'Pernas');

// --- sessão por foco ---
const s = A.criarSessao({ foco: 'peito' });
assert.strictEqual(s.ok, true);
assert.strictEqual(s.foco, 'peito');
assert.strictEqual(s.origem, 'foco');
assert.strictEqual(s.indice, 0);
assert.ok(s.exercicios.length >= 3);
assert.ok(s.exercicios.some((e) => e.id === 'flexao'));
assert.strictEqual(s.exercicios[0].id, 'flexao');
assert.strictEqual(A.exercicioAtual(s).nome, 'Flexão de braço');
assert.ok(A.fraseSessao(s).includes('Treino de Peito'));
assert.ok(A.fraseSessao(s).includes('Exercício 1 de ' + s.exercicios.length));
const desc = A.descreverExercicio(A.exercicioAtual(s));
assert.ok(desc.includes('Flexão de braço.') && desc.includes('3 séries') && desc.includes('1. ') && desc.includes('Dica:'));
assert.strictEqual(A.consultaImagem(A.exercicioAtual(s)), 'Push-up exercise');
assert.strictEqual(A.consultaImagem(null), '');

// --- avançar e concluir ---
const r1 = A.proximoExercicio(s);
assert.strictEqual(r1.ok, true);
assert.strictEqual(r1.acabou, false);
assert.strictEqual(r1.sessao.indice, 1);
assert.ok(r1.mensagem.startsWith('Exercício 2 de '));
let atual = s;
let passos = 0;
let ultimo = null;
for (let i = 0; i < 50; i++) {
  ultimo = A.proximoExercicio(atual);
  if (ultimo.acabou) break;
  atual = ultimo.sessao;
  passos++;
}
assert.strictEqual(ultimo.acabou, true);
assert.strictEqual(passos, s.exercicios.length - 1);
assert.ok(ultimo.mensagem.includes('Treino concluído'));
const semTreino = A.proximoExercicio(null);
assert.strictEqual(semTreino.ok, false);
assert.strictEqual(semTreino.acabou, false);
assert.strictEqual(A.exercicioAtual(null), null);

// --- treinos prontos do acervo local (cultura.js) ---
const cultura = A.treinosDeCultura('');
assert.strictEqual(cultura.length, 5);
assert.ok(cultura.every((t) => t.origem === 'cultura' && t.nome && t.exercicios.length >= 3));
const sc = A.criarSessao({ treino: 'Core curto' });
assert.strictEqual(sc.ok, true);
assert.strictEqual(sc.origem, 'cultura');
assert.strictEqual(sc.treino, 'Core curto');
assert.ok(sc.exercicios.length >= 4);
assert.ok(sc.exercicios[0].id.startsWith('cultura-'));
assert.ok(A.fraseSessao(sc).includes('Treino do acervo local: Core curto.'));
assert.ok(A.consultaImagem(sc.exercicios[0]).length > 0);
assert.strictEqual(A.criarSessao({ treino: 'treino que não existe' }).ok, false);
const sf = A.criarSessao({ foco: 'inexistente' });
assert.strictEqual(sf.ok, true);
assert.strictEqual(sf.foco, 'corpo todo');

// --- intenção de voz ---
assert.deepStrictEqual(A.intencaoAcademia('modo academia'), { acao: 'abrir', foco: '' });
assert.deepStrictEqual(A.intencaoAcademia('abre o modo academia'), { acao: 'abrir', foco: '' });
assert.deepStrictEqual(A.intencaoAcademia('JARVIS, abre a academia'), { acao: 'abrir', foco: '' });
assert.deepStrictEqual(A.intencaoAcademia('treino de peito'), { acao: 'treino', foco: 'peito' });
assert.deepStrictEqual(A.intencaoAcademia('quero treinar pernas'), { acao: 'treino', foco: 'pernas' });
assert.deepStrictEqual(A.intencaoAcademia('monta um treino de costas'), { acao: 'treino', foco: 'costas' });
assert.deepStrictEqual(A.intencaoAcademia('treino de hoje'), { acao: 'treino', foco: 'corpo todo' });
assert.deepStrictEqual(A.intencaoAcademia('treinar'), { acao: 'treino', foco: 'corpo todo' });
assert.deepStrictEqual(A.intencaoAcademia('próximo exercício'), { acao: 'proximo', foco: '' });
assert.deepStrictEqual(A.intencaoAcademia('avançar exercício'), { acao: 'proximo', foco: '' });
assert.deepStrictEqual(A.intencaoAcademia('qual o exercício atual'), { acao: 'atual', foco: '' });
assert.deepStrictEqual(A.intencaoAcademia('repetir exercício'), { acao: 'atual', foco: '' });
assert.deepStrictEqual(A.intencaoAcademia('parar treino'), { acao: 'parar', foco: '' });
assert.strictEqual(A.intencaoAcademia('bom dia'), null);
assert.strictEqual(A.intencaoAcademia(''), null);

// --- guardar e restaurar a sessão no aparelho ---
const mapa = A.sessaoParaMapa(r1.sessao);
assert.strictEqual(mapa.indice, 1);
const voltou = A.sessaoDeMapa(JSON.parse(JSON.stringify(mapa)));
assert.strictEqual(voltou.ok, true);
assert.strictEqual(voltou.indice, 1);
assert.strictEqual(voltou.exercicios.length, s.exercicios.length);
assert.strictEqual(A.exercicioAtual(voltou).id, A.exercicioAtual(r1.sessao).id);
assert.strictEqual(A.sessaoParaMapa(null), null);
assert.strictEqual(A.sessaoDeMapa(null), null);
assert.strictEqual(A.sessaoDeMapa({ exercicios: [] }), null);
assert.strictEqual(A.sessaoDeMapa({ exercicios: [{ nome: '' }] }), null);
const mapaFora = A.sessaoDeMapa({ foco: 'peito', origem: 'foco', indice: 99, exercicios: mapa.exercicios });
assert.strictEqual(mapaFora.indice, mapaFora.exercicios.length - 1);
const mapaNeg = A.sessaoDeMapa({ foco: 'peito', origem: 'foco', indice: -5, exercicios: mapa.exercicios });
assert.strictEqual(mapaNeg.indice, 0);

// --- persistência simulada (mesmo formato que o app grava em localStorage) ---
const mem = new Map();
const sessaoSalva = A.criarSessao({ foco: 'abdomen' });
mem.set('academia_sessao', JSON.stringify(A.sessaoParaMapa(sessaoSalva)));
const lida = A.sessaoDeMapa(JSON.parse(mem.get('academia_sessao')));
assert.strictEqual(lida.foco, 'abdomen');
assert.strictEqual(lida.exercicios.length, sessaoSalva.exercicios.length);

console.log('ok academia');

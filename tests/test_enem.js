'use strict';
const assert = require('assert');
const E = require('../enem.js');

// --- catálogo de matérias ---
const materias = E.listarMaterias();
assert.strictEqual(materias.length, 12);
assert.deepStrictEqual(materias.map((m) => m.id), [
  'matematica', 'portugues', 'biologia', 'historia', 'geografia', 'artes',
  'filosofia', 'sociologia', 'ingles', 'fisica', 'quimica', 'redacao',
]);
const nomesEsperados = [
  'Matemática', 'Português', 'Biologia', 'História', 'Geografia', 'Artes',
  'Filosofia', 'Sociologia', 'Inglês', 'Física', 'Química', 'Redação',
];
assert.deepStrictEqual(materias.map((m) => m.nome), nomesEsperados);
materias.forEach((m) => {
  assert.ok(m.temas.length >= 5, 'matéria sem temas suficientes: ' + m.id);
  assert.ok(m.perguntas.length >= 3, 'matéria sem perguntas suficientes: ' + m.id);
  assert.ok(m.temas.every((t) => typeof t === 'string' && t.length > 3));
  assert.ok(m.perguntas.every((q) => typeof q === 'string' && q.includes('?')),
    'pergunta sem interrogação em ' + m.id);
});
// Cópia não pode vazar do catálogo.
const copia = E.listarMaterias();
copia[0].temas.push('x');
assert.ok(!E.temasMateria('matematica').includes('x'));
// Temas e perguntas por id e por nome.
assert.ok(E.temasMateria('matematica').includes('Porcentagem e juros simples'));
assert.ok(E.temasMateria('Matemática').includes('Regra de três'));
assert.ok(E.temasMateria('Química').includes('Estequiometria'));
assert.ok(E.perguntasMateria('ingles').some((q) => q.includes('inglês')));
assert.deepStrictEqual(E.temasMateria('nao-existe'), []);
assert.deepStrictEqual(E.perguntasMateria(''), []);

// --- reconhecer a matéria pelo texto (com acento, caixa e apelidos) ---
assert.strictEqual(E.acharMateria('o que mais cai em Matemática?'), 'matematica');
assert.strictEqual(E.acharMateria('MATEMATICA'), 'matematica');
assert.strictEqual(E.acharMateria('temas de biologia do enem'), 'biologia');
assert.strictEqual(E.acharMateria('me dá uma pergunta de química'), 'quimica');
assert.strictEqual(E.acharMateria('Língua Portuguesa'), 'portugues');
assert.strictEqual(E.acharMateria('língua inglesa'), 'ingles');
assert.strictEqual(E.acharMateria('filosofia e sociologia'), 'filosofia');
assert.strictEqual(E.acharMateria('redação do enem'), 'redacao');
assert.strictEqual(E.acharMateria('bom dia'), '');
assert.strictEqual(E.acharMateria(''), '');

// --- contas passo a passo ---
let c = E.resolverContaEnem('como resolver 25% de 80?');
assert.strictEqual(c.ok, true);
assert.strictEqual(c.resultado, 20);
assert.deepStrictEqual(c.passos, [
  'Conta: 25% de 80.',
  '25% = 25/100 = 0,25.',
  '0,25 × 80 = 20.',
  'Resultado: 20.',
]);
assert.strictEqual(c.mensagem, 'Conta: 25% de 80. 25% = 25/100 = 0,25. 0,25 × 80 = 20. Resultado: 20.');

c = E.resolverContaEnem('quanto é 12 + 7 * 3');
assert.strictEqual(c.ok, true);
assert.strictEqual(c.resultado, 33);
assert.deepStrictEqual(c.passos, [
  'Conta: 12 + 7 × 3.',
  '7 × 3 = 21.',
  '12 + 21 = 33.',
  'Resultado: 33.',
]);

c = E.resolverContaEnem('passo a passo (12 + 8) × 2');
assert.strictEqual(c.ok, true);
assert.strictEqual(c.resultado, 40);
assert.deepStrictEqual(c.passos, [
  'Conta: (12 + 8) × 2.',
  '12 + 8 = 20.',
  '20 × 2 = 40.',
  'Resultado: 40.',
]);

c = E.resolverContaEnem('desconto de 10% em 90');
assert.strictEqual(c.ok, true);
assert.strictEqual(c.resultado, 81);
assert.ok(c.mensagem.includes('90 − 9 = 81.'));
assert.ok(c.mensagem.includes('Resultado: 81.'));

c = E.resolverContaEnem('aumento de 20% em 150');
assert.strictEqual(c.ok, true);
assert.strictEqual(c.resultado, 180);
assert.ok(c.mensagem.includes('150 + 30 = 180.'));
assert.ok(c.mensagem.includes('Resultado: 180.'));

c = E.resolverContaEnem('quanto é 25 por cento de 80');
assert.strictEqual(c.ok, true);
assert.strictEqual(c.resultado, 20);

c = E.resolverContaEnem('calcula 48 dividido por 6');
assert.strictEqual(c.ok, true);
assert.strictEqual(c.resultado, 8);
assert.deepStrictEqual(c.passos, [
  'Conta: 48 ÷ 6.',
  '48 ÷ 6 = 8.',
  'Resultado: 8.',
]);

c = E.resolverContaEnem('quanto é 2,5 + 1,5');
assert.strictEqual(c.ok, true);
assert.strictEqual(c.resultado, 4);
assert.ok(c.mensagem.includes('Resultado: 4.'));

// Casos inválidos e divisão por zero.
c = E.resolverContaEnem('10 / 0');
assert.strictEqual(c.ok, false);
assert.strictEqual(c.mensagem, 'Não dá para dividir por zero.');
assert.strictEqual(c.erro, 'Não dá para dividir por zero.');
c = E.resolverContaEnem('passo a passo 12 +');
assert.strictEqual(c.ok, false);
assert.strictEqual(c.mensagem, '');
c = E.resolverContaEnem('bom dia');
assert.strictEqual(c.ok, false);
c = E.resolverContaEnem('');
assert.strictEqual(c.ok, false);

// --- intenções e respostas (frases compartilhadas com o Dart) ---
const FRASES_ENEM = [
  'matérias do ENEM',
  'quais matérias caem no enem',
  'o que cai no enem',
  'o que mais cai em matemática?',
  'temas de biologia do enem',
  'o que mais cai em química?',
  'me dá uma pergunta de química',
  'sugere questões do enem',
  'sugere uma pergunta de português',
  'como resolver 25% de 80?',
  'conta 25% de 80',
  'quanto é 12 + 7 * 3',
  'passo a passo (12 + 8) × 2',
  'calcula 48 dividido por 6',
];
FRASES_ENEM.forEach((frase) => {
  assert.ok(E.intencaoEnem(frase, 'enem'), 'frase do ENEM não reconhecida: ' + frase);
});
assert.strictEqual(E.intencaoEnem('matérias do ENEM', '').acao, 'materias');
assert.strictEqual(E.intencaoEnem('o que cai no enem', '').acao, 'materias');
assert.strictEqual(E.intencaoEnem('o que mais cai em matemática?', '').acao, 'temas');
assert.strictEqual(E.intencaoEnem('o que mais cai em matemática?', '').materia, 'matematica');
assert.strictEqual(E.intencaoEnem('temas de biologia do enem', '').acao, 'temas');
assert.strictEqual(E.intencaoEnem('temas de biologia do enem', '').materia, 'biologia');
assert.strictEqual(E.intencaoEnem('me dá uma pergunta de química', '').acao, 'perguntas');
assert.strictEqual(E.intencaoEnem('me dá uma pergunta de química', '').materia, 'quimica');
assert.strictEqual(E.intencaoEnem('sugere questões do enem', '').acao, 'perguntas');
assert.strictEqual(E.intencaoEnem('sugere questões do enem', '').materia, '');
assert.strictEqual(E.intencaoEnem('como resolver 25% de 80?', '').acao, 'conta');
assert.strictEqual(E.intencaoEnem('conta 25% de 80', '').acao, 'conta');
assert.strictEqual(E.intencaoEnem('quanto é 12 + 7 * 3', 'enem').acao, 'conta');
// Fora do modo ENEM e sem pista, não intercepta a calculadora comum.
assert.strictEqual(E.intencaoEnem('quanto é 25% de 80', ''), null);
assert.strictEqual(E.responderEnem('quanto é 25% de 80', ''), '');
// Sem matéria e sem pista, não reconhece.
assert.strictEqual(E.intencaoEnem('bom dia', ''), null);
assert.strictEqual(E.intencaoEnem('bom dia', 'enem'), null);
assert.strictEqual(E.intencaoEnem('', ''), null);
assert.strictEqual(E.intencaoEnem(null, 'enem'), null);
// "como cai porcentagem no ENEM?" continua caindo na resposta local do modo.
assert.strictEqual(E.responderEnem('como cai porcentagem no ENEM?', 'enem'), '');
assert.strictEqual(E.responderEnem('corrija minha redação', 'enem'), '');
assert.strictEqual(E.responderEnem('monte um simulado', 'enem'), '');

// --- textos das respostas ---
const rMaterias = E.responderEnem('matérias do ENEM', '');
assert.ok(rMaterias.includes('Matérias do ENEM: Matemática, Português, Biologia, História, Geografia, Artes, Filosofia, Sociologia, Inglês, Física, Química e Redação.'));
assert.ok(rMaterias.includes('conta passo a passo'));

const rTemas = E.responderEnem('o que mais cai em matemática?', '');
assert.ok(rTemas.startsWith('Principais temas de Matemática no ENEM: '));
assert.ok(rTemas.includes('Porcentagem e juros simples'));
assert.ok(rTemas.includes('Geometria plana: áreas e perímetros'));
assert.ok(rTemas.endsWith('. Peça uma pergunta dessa matéria para praticar.'));

const rQuimica = E.responderEnem('me dá uma pergunta de química', '');
assert.ok(rQuimica.startsWith('Perguntas de Química no ENEM: '));
assert.ok(rQuimica.includes('“Como resolver cálculo estequiométrico?”'));
assert.ok(rQuimica.includes('quanto é 25% de 80.'));

const rGerais = E.responderEnem('sugere questões do enem', '');
assert.ok(rGerais.startsWith('Sugestões de perguntas do ENEM: Matemática: '));
assert.ok(rGerais.includes('Português: '));
assert.ok(rGerais.includes('Biologia: '));
assert.ok(rGerais.includes('História: '));

const rConta = E.responderEnem('como resolver 25% de 80?', '');
assert.ok(rConta.includes('25% = 25/100 = 0,25.'));
assert.ok(rConta.includes('Resultado: 20.'));
const rContaEnem = E.responderEnem('quanto é 12 + 7 * 3', 'enem');
assert.ok(rContaEnem.includes('7 × 3 = 21.'));
assert.ok(rContaEnem.includes('Resultado: 33.'));
assert.strictEqual(E.responderEnem('passo a passo 10 / 0', ''), 'Não dá para dividir por zero.');

console.log('ok enem: matérias, temas, perguntas, contas passo a passo e frases');

'use strict';
/* Junção de fala entre pausas (escuta_voz.js): CONTINUES/holdFor e acumulador.
 * Também confere o contrato com o app (ciclo usa a escuta com junção). */
const fs = require('node:fs');
const assert = require('node:assert/strict');
const E = require('../escuta_voz.js');

let ok = 0;
function ver(nome, fn) { fn(); ok++; }

const FIM = ['abre o spotify e', 'quero saber do clima de', 'liga a luz,', 'manda mensagem para o',
  'toca', 'e', 'então', 'até', 'porém', 'ele disse que', 'um', 'minha', 'no', 'tipo', 'abre o'];
for (const t of FIM) {
  ver('frase incompleta: ' + t, () => {
    assert.equal(E.precisaContinuar(t), true);
    assert.ok(E.holdFor(t) > 0, 'deve esperar');
  });
}

const COMPLETAS = ['que horas são?', 'abre o spotify.', 'desliga a lanterna!', 'hora', 'parar', 'obrigado',
  'que horas são', 'aumenta o volume', 'tudo bem', 'pode parar'];
for (const t of COMPLETAS) {
  ver('frase completa: ' + t, () => {
    assert.equal(E.precisaContinuar(t), false);
    assert.equal(E.holdFor(t), 0);
  });
}

ver('texto vazio não segura o turno', () => {
  assert.equal(E.precisaContinuar(''), false);
  assert.equal(E.precisaContinuar('   '), false);
  assert.equal(E.holdFor(''), 0);
});

ver('pontuação final explícita encerra mesmo com ligação antes', () => {
  assert.equal(E.precisaContinuar('abre o spotify e.'), false);
  assert.equal(E.precisaContinuar('quero saber de?'), false);
});

ver('holdFor aceita espera configurável', () => {
  assert.equal(E.holdFor('abre o spotify e', { continueMs: 2500 }), 2500);
  assert.equal(E.holdFor('abre o spotify e', { continueMs: 0 }), E.PADRAO_JUNCAO.continueMs);
});

ver('juntarFala limpa espaços e ignora trechos vazios', () => {
  assert.equal(E.juntarFala(['  abre o   spotify e ', '', '  toca   minha playlist ']), 'abre o spotify e toca minha playlist');
  assert.equal(E.juntarFala('  sozinha  '), 'sozinha');
  assert.equal(E.juntarFala([]), '');
  assert.equal(E.juntarFala([null, undefined]), '');
});

ver('acumulador devolve frase completa na primeira parte', () => {
  const j = E.criarJuncaoFala();
  const r = j.adicionar('que horas são?', 1000);
  assert.equal(r.texto, 'que horas são?');
  assert.equal(r.pendente, false);
  assert.equal(r.holdFor, 0);
  assert.equal(r.partes, 1);
  assert.equal(r.motivo, 'completa');
  assert.equal(j.pendente(), false);
});

ver('acumulador junta duas partes depois da pausa', () => {
  const j = E.criarJuncaoFala();
  const r1 = j.adicionar('abre o spotify e', 1000);
  assert.equal(r1.pendente, true);
  assert.ok(r1.holdFor > 0);
  assert.equal(r1.motivo, 'continua');
  assert.equal(j.pendente(), true);
  const r2 = j.adicionar('toca minha playlist', 2000);
  assert.equal(r2.texto, 'abre o spotify e toca minha playlist');
  assert.equal(r2.pendente, false);
  assert.equal(r2.holdFor, 0);
  assert.equal(r2.partes, 2);
  assert.equal(r2.motivo, 'completa');
  assert.equal(j.texto(), 'abre o spotify e toca minha playlist');
});

ver('acumulador ganha ponto final e encerra', () => {
  const j = E.criarJuncaoFala();
  j.adicionar('abre o', 0);
  const r = j.adicionar('spotify.', 1200);
  assert.equal(r.texto, 'abre o spotify.');
  assert.equal(r.pendente, false);
});

ver('acumulador para no limite de partes', () => {
  const j = E.criarJuncaoFala({ maxPartes: 3 });
  assert.equal(j.adicionar('quero e', 0).pendente, true);
  assert.equal(j.adicionar('abre e', 500).pendente, true);
  const r = j.adicionar('toca e', 1000);
  assert.equal(r.partes, 3);
  assert.equal(r.pendente, false);
  assert.equal(r.motivo, 'limite');
});

ver('acumulador para no limite de tempo total', () => {
  const j = E.criarJuncaoFala({ maxHoldMs: 6000 });
  assert.equal(j.adicionar('abre e', 1000).pendente, true);
  const r = j.adicionar('toca o', 7001);
  assert.equal(r.pendente, false);
  assert.equal(r.motivo, 'limite');
});

ver('acumulador para no limite de caracteres', () => {
  const j = E.criarJuncaoFala({ maxCaracteres: 25, maxPartes: 9 });
  const r = j.adicionar('quero saber do clima de hoje', 0);
  assert.equal(r.pendente, false);
  assert.equal(r.motivo, 'limite');
});

ver('acumulador ignora trecho vazio e limpa estado', () => {
  const j = E.criarJuncaoFala();
  const vazio = j.adicionar('   ', 0);
  assert.equal(vazio.texto, '');
  assert.equal(vazio.pendente, false);
  assert.equal(vazio.motivo, 'vazio');
  j.adicionar('abre o', 0);
  j.limpar();
  assert.equal(j.texto(), '');
  assert.equal(j.pendente(), false);
  assert.equal(j.partes().length, 0);
  assert.deepEqual(j.partes(), []);
});

ver('o app usa a escuta com junção no ciclo', () => {
  const app = fs.readFileSync('app.js', 'utf8');
  assert.match(app, /async function ouvirComJuncao\(/);
  assert.match(app, /EscutaVoz\.criarJuncaoFala|J\.criarJuncaoFala/);
  const ciclo = app.slice(app.indexOf('function ciclo() {'), app.indexOf('function enviarComando'));
  assert.ok(ciclo.includes('await ouvirComJuncao()'), 'ciclo deve chamar ouvirComJuncao');
  assert.ok(!ciclo.includes('await ouvirUmaVez()'), 'ciclo não deve chamar ouvirUmaVez direto');
});

ver('o módulo entra na suíte', () => {
  const pkg = JSON.parse(fs.readFileSync('package.json', 'utf8'));
  assert.match(pkg.scripts['test:all'], /node tests\/test_juncao_fala\.js/);
});

console.log('Junção de fala entre pausas: ' + ok + ' verificações aprovadas.');

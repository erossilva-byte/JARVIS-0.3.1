'use strict';
const D = require('../digest_memoria.js');

let falhas = 0, total = 0;
function ok(nome, cond, det) {
  total++;
  if (cond) console.log('OK: ' + nome);
  else { falhas++; console.log('FALHA: ' + nome + (det !== undefined ? ' -> ' + JSON.stringify(det) : '')); }
}

const DIA = Date.parse('2026-12-27T23:30:00.000Z');
const MANHA = Date.parse('2026-12-27T03:00:00.000Z');
const TARDE = Date.parse('2026-12-27T15:00:00.000Z');

/* 1. Constantes. */
ok('hora início padrão 22', D.HORA_INICIO_DIGEST === 22);
ok('hora fim padrão 6', D.HORA_FIM_DIGEST === 6);

/* 2. naJanelaDigest. */
ok('23:30 está na janela noturna', D.naJanelaDigest(DIA) === true);
ok('03:00 está na janela noturna', D.naJanelaDigest(MANHA) === true);
ok('15:00 não está na janela', D.naJanelaDigest(TARDE) === false);
ok('janela customizada funciona', D.naJanelaDigest(TARDE, 14, 16) === true);

/* 3. deveRodarDigest. */
// primeira execução na janela
let r = D.deveRodarDigest(DIA, null);
ok('primeira execução na janela roda', r.ok === true && r.rodar === true && r.motivo === 'primeira-execucao', r);
// fora da janela
r = D.deveRodarDigest(TARDE, null);
ok('fora da janela não roda', r.rodar === false && r.motivo === 'fora-da-janela', r);
// já rodou hoje
const hoje = DIA;
r = D.deveRodarDigest(DIA, hoje - 1000);
ok('já rodou hoje não roda de novo', r.rodar === false && r.motivo === 'ja-rodou-hoje', r);
// novo dia
const ontem = Date.parse('2026-12-26T23:30:00.000Z');
r = D.deveRodarDigest(DIA, ontem);
ok('novo dia na janela roda', r.rodar === true && r.motivo === 'janela-e-novo-dia', r);
ok('mesmoDia false para dias diferentes', r.mesmoDia === false);
ok('mesmoDia true para mesmo dia', D.deveRodarDigest(DIA, DIA - 1000).mesmoDia === true);

/* 4. Erros. */
ok('agora inválido devolve erro', D.deveRodarDigest('ontem', null).ok === false);
ok('ultimaExecucao inválida devolve erro', D.deveRodarDigest(DIA, 'ontem').ok === false);

/* 5. Aceita Date/ISO. */
r = D.deveRodarDigest(new Date(DIA), new Date(ontem));
ok('Date é aceito', r.rodar === true, r);

/* 6. naJanelaDigest com hora inválida usa padrão. */
ok('hora inválida usa padrão', D.naJanelaDigest(DIA, 99, 6) === D.naJanelaDigest(DIA));

if (falhas) { console.log('\n' + falhas + ' falha(s).'); process.exit(1); }
console.log('\nAgendamento do digest: ' + total + ' verificações aprovadas.');

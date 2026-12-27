'use strict';
const R = require('../reciclagem_kws.js');

let falhas = 0, total = 0;
function ok(nome, cond, det) {
  total++;
  if (cond) console.log('OK: ' + nome);
  else { falhas++; console.log('FALHA: ' + nome + (det !== undefined ? ' -> ' + JSON.stringify(det) : '')); }
}

const AGORA = Date.parse('2026-12-27T12:00:00.000Z');
const OITO = R.INTERVALO_PADRAO_MS;

/* 1. Constantes. */
ok('intervalo padrão é 8 min', R.INTERVALO_PADRAO_MS === 8 * 60 * 1000);
ok('intervalo min/max sensatos', R.INTERVALO_MIN_MS === 60000 && R.INTERVALO_MAX_MS === 3600000);

/* 2. Desabilitado. */
let r = R.decidirReciclagem(AGORA, AGORA - 10 * 60 * 1000, { habilitado: false });
ok('desabilitado não recicla', r.ok === true && r.reciclar === false && r.motivo === 'desabilitado', r);
ok('desabilitado informa próximaEm', r.proximaEm === (AGORA - 10 * 60 * 1000) + OITO);

/* 3. Primeira execução. */
r = R.decidirReciclagem(AGORA, null);
ok('primeira execução não recicla', r.ok === true && r.reciclar === false && r.motivo === 'primeira-execucao', r);
ok('primeira execução agenda 8 min', r.proximaEm === AGORA + OITO && r.restanteMs === OITO);

/* 4. Relógio anômalo. */
r = R.decidirReciclagem(AGORA, AGORA + 1000);
ok('relógio anômalo não recicla', r.motivo === 'relogio-anomalo' && r.reciclar === false, r);
ok('relógio anômalo reagenda a partir de agora', r.proximaEm === AGORA + OITO);

/* 5. Intervalo vencido. */
r = R.decidirReciclagem(AGORA, AGORA - OITO);
ok('intervalo exatamente vencido recicla', r.reciclar === true && r.motivo === 'intervalo-vencido' && r.restanteMs === 0, r);
r = R.decidirReciclagem(AGORA, AGORA - OITO - 1000);
ok('intervalo vencido com folga recicla', r.reciclar === true, r);

/* 6. Aguardando. */
r = R.decidirReciclagem(AGORA, AGORA - 3 * 60 * 1000);
ok('dentro do intervalo não recicla', r.reciclar === false && r.motivo === 'aguardando', r);
ok('aguardando informa restante', r.restanteMs === OITO - 3 * 60 * 1000 && r.proximaEm === (AGORA - 3 * 60 * 1000) + OITO, r);

/* 7. Intervalo customizado e clamp. */
r = R.decidirReciclagem(AGORA, AGORA - 2 * 60 * 1000, { intervaloMs: 5 * 60 * 1000 });
ok('intervalo customizado respeitado', r.intervaloMs === 5 * 60 * 1000, r);
r = R.decidirReciclagem(AGORA, null, { intervaloMs: 1000 });
ok('intervalo abaixo do mínimo é clamped', r.intervaloMs === R.INTERVALO_MIN_MS, r);
r = R.decidirReciclagem(AGORA, null, { intervaloMs: 10 * 60 * 60 * 1000 });
ok('intervalo acima do máximo é clamped', r.intervaloMs === R.INTERVALO_MAX_MS, r);
r = R.decidirReciclagem(AGORA, null, { intervaloMs: 'abc' });
ok('intervalo inválido usa padrão', r.intervaloMs === OITO, r);

/* 8. Erros. */
ok('agora inválido devolve erro', R.decidirReciclagem('ontem', null).ok === false);
ok('ultimaReciclagem inválida devolve erro', R.decidirReciclagem(AGORA, 'ontem').ok === false);

/* 9. Aceita Date/ISO. */
r = R.decidirReciclagem(new Date(AGORA), new Date(AGORA - OITO));
ok('Date é aceito', r.reciclar === true, r);
r = R.decidirReciclagem('2026-12-27T12:00:00.000Z', '2026-12-27T11:52:00.000Z');
ok('ISO é aceito', r.reciclar === true, r);

/* 10. tempoAteReciclagem. */
ok('tempoAteReciclagem dentro do intervalo', R.tempoAteReciclagem(AGORA, AGORA - 3 * 60 * 1000) === OITO - 3 * 60 * 1000);
ok('tempoAteReciclagem vencido é 0', R.tempoAteReciclagem(AGORA, AGORA - OITO) === 0);
ok('tempoAteReciclagem com agora inválido é null', R.tempoAteReciclagem('ontem', null) === null);

/* 11. Não modifica entrada. */
const obj = { intervaloMs: 5 * 60 * 1000 };
R.decidirReciclagem(AGORA, AGORA - 1000, obj);
ok('opcoes não é modificado', obj.intervaloMs === 5 * 60 * 1000);

if (falhas) { console.log('\n' + falhas + ' falha(s).'); process.exit(1); }
console.log('\nReciclagem KWS: ' + total + ' verificações aprovadas.');

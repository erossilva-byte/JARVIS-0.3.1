'use strict';
/* Regras por chegada em Wi-Fi: validação, transição, aviso e janela de repetição. */
const R = require('../regras_wifi.js');

let falhas = 0, total = 0;
function ok(nome, cond, det) {
  total++;
  if (cond) console.log('OK: ' + nome);
  else { falhas++; console.log('FALHA: ' + nome + (det !== undefined ? ' -> ' + JSON.stringify(det) : '')); }
}

const AGORA = Date.parse('2026-12-27T12:00:00.000Z');
function regra(extra) {
  return Object.assign({
    id: 'casa', tipo: 'wifi', ssid: 'Casa', rotinaId: 12, texto: '',
    ativa: true, ultimaEm: null
  }, extra || {});
}

/* 1. Validação. */
let v = R.validarRegras([regra()]);
ok('regra válida é aceita', v.ok === true && v.regras.length === 1 && v.regras[0].ssid === 'Casa' && v.regras[0].rotinaId === 12, v);
ok('lista dentro de objeto { regras } é aceita', R.validarRegras({ regras: [regra()] }).ok === true);
ok('tipo e ativa ganham padrão', R.validarRegras([{ id: 'x', ssid: 'Casa', texto: 'beber água' }]).regras[0].tipo === 'wifi' && R.validarRegras([{ id: 'x', ssid: 'Casa', texto: 'beber água' }]).regras[0].ativa === true);
ok('ultimaEm em ms e criadaEm em ISO são aceitos', R.validarRegras([regra({ ultimaEm: AGORA, criadaEm: '2026-12-27T10:00:00.000Z' })]).regras[0].ultimaEm === AGORA);
ok('SSID tem espaços nas pontas removidos', R.validarRegras([regra({ ssid: '  Casa  ' })]).regras[0].ssid === 'Casa');

ok('lista nula é recusada', R.validarRegras(null).ok === false);
ok('regra que não é objeto é recusada', R.validarRegras([1]).ok === false);
ok('campo desconhecido é recusado', R.validarRegras([regra({ foo: 1 })]).ok === false);
ok('id repetido é recusado com código repetida', R.validarRegras([regra(), regra()]).codigo === 'repetida');
ok('id inválido é recusado', R.validarRegras([regra({ id: 'a b' })]).ok === false);
ok('tipo diferente é recusado', R.validarRegras([regra({ tipo: 'bluetooth' })]).codigo === 'tipo');
ok('SSID vazio é recusado', R.validarRegras([regra({ ssid: '   ' })]).ok === false);
ok('SSID acima de 64 é recusado', R.validarRegras([regra({ ssid: 'x'.repeat(65) })]).codigo === 'limite');
ok('SSID com caractere de controle é recusado', R.validarRegras([regra({ ssid: 'Ca\u0000sa' })]).ok === false);
ok('regra sem rotinaId e sem texto é recusada', R.validarRegras([regra({ rotinaId: null, texto: '' })]).ok === false);
ok('rotinaId zero é recusado', R.validarRegras([regra({ rotinaId: 0 })]).ok === false);
ok('rotinaId fracionário é recusado', R.validarRegras([regra({ rotinaId: 1.5 })]).ok === false);
ok('texto acima de 300 é recusado', R.validarRegras([regra({ rotinaId: null, texto: 'x'.repeat(301) })]).codigo === 'limite');
ok('ativa não booleana é recusada', R.validarRegras([regra({ ativa: 'sim' })]).ok === false);
ok('ultimaEm inválido é recusado', R.validarRegras([regra({ ultimaEm: 'ontem' })]).ok === false);
ok('mais de 100 regras é recusado', R.validarRegras(Array.from({ length: 101 }, (_, i) => regra({ id: 'r' + i }))).codigo === 'limite');

/* 2. SSID igual. */
ok('SSID ignora caixa e pontas', R.ssidIgual(' Casa ', 'casa') === true && R.ssidIgual('Casa', 'Casa') === true);
ok('SSID diferente não é igual', R.ssidIgual('Casa', 'Casa Visitantes') === false);

/* 3. Transição. */
const regras = [
  regra({ id: 'casa', ssid: 'Casa', rotinaId: 12 }),
  regra({ id: 'trabalho', ssid: 'Escritorio', rotinaId: null, texto: 'Bater o ponto' }),
  regra({ id: 'inativa', ssid: 'Casa', ativa: false, texto: 'não deve aparecer' }),
  regra({ id: 'outra', ssid: 'Outra', texto: 'não deve aparecer' })
];
let r = R.avaliarChegada(regras, { ssidAnterior: 'Escritorio', ssidAtual: 'casa', agora: AGORA });
ok('chegada dispara só a regra ativa do SSID atual', r.ok === true && r.motivo === 'chegada' && r.eventos.length === 1 && r.eventos[0].regraId === 'casa', r);
ok('evento carrega rotinaId, aviso e nunca executa sozinho', r.eventos[0].rotinaId === 12 && r.eventos[0].aviso === 'Toque para executar' && r.eventos[0].executarAutomaticamente === false, r.eventos[0]);
r = R.avaliarChegada(regras, { ssidAnterior: '', ssidAtual: 'Escritorio', agora: AGORA });
ok('chegar de "sem rede" conta como chegada', r.motivo === 'chegada' && r.eventos.length === 1 && r.eventos[0].regraId === 'trabalho', r);
r = R.avaliarChegada(regras, { ssidAnterior: null, ssidAtual: 'Casa', agora: AGORA });
ok('primeira leitura não dispara', r.ok === true && r.motivo === 'primeira-leitura' && r.eventos.length === 0, r);
r = R.avaliarChegada(regras, { ssidAnterior: 'casa', ssidAtual: 'Casa', agora: AGORA });
ok('mesma rede não dispara', r.motivo === 'mesma-rede' && r.eventos.length === 0, r);
r = R.avaliarChegada(regras, { ssidAnterior: 'Casa', ssidAtual: '', agora: AGORA });
ok('sem Wi-Fi não dispara', r.motivo === 'sem-rede' && r.eventos.length === 0, r);
r = R.avaliarChegada(regras, { ssidAnterior: 'Casa', ssidAtual: 'Desconhecido', agora: AGORA });
ok('rede sem regra não dispara', r.motivo === 'chegada' && r.eventos.length === 0, r);

const duas = [regra({ id: 'a', ssid: 'Casa' }), regra({ id: 'b', ssid: 'casa' }), regra({ id: 'c', ssid: 'Casa' })];
r = R.avaliarChegada(duas, { ssidAnterior: 'X', ssidAtual: 'Casa', agora: AGORA });
ok('todas as regras ativas do mesmo SSID disparam em ordem', r.eventos.map((e) => e.regraId).join(',') === 'a,b,c', r.eventos.map((e) => e.regraId));

/* 4. Janela de repetição. */
const recente = [regra({ id: 'casa', ultimaEm: AGORA - 30000 })];
r = R.avaliarChegada(recente, { ssidAnterior: 'X', ssidAtual: 'Casa', agora: AGORA });
ok('regra executada há 30 s não repete o aviso', r.eventos.length === 0, r);
r = R.avaliarChegada(recente, { ssidAnterior: 'X', ssidAtual: 'Casa', agora: AGORA, }, { janelaMs: 0 });
ok('com janela zero o aviso dispara', r.eventos.length === 1, r);
const antiga = [regra({ id: 'casa', ultimaEm: AGORA - 61000 })];
r = R.avaliarChegada(antiga, { ssidAnterior: 'X', ssidAtual: 'Casa', agora: AGORA });
ok('regra executada há 61 s repete o aviso', r.eventos.length === 1, r);
r = R.avaliarChegada(recente, { ssidAnterior: 'X', ssidAtual: 'Casa' });
ok('agora ausente usa a hora atual e não quebra', r.ok === true && r.motivo === 'chegada');

/* 5. Erros de estado. */
ok('regras nulas devolvem erro sem lançar', R.avaliarChegada(null, { ssidAnterior: 'X', ssidAtual: 'Casa' }).ok === false);
ok('estado sem ssidAtual devolve erro', R.avaliarChegada(regras, { ssidAnterior: 'X' }).ok === false);
ok('estado sem ssidAnterior devolve erro', R.avaliarChegada(regras, { ssidAtual: 'Casa' }).ok === false);
ok('agora inválido devolve erro', R.avaliarChegada(regras, { ssidAnterior: 'X', ssidAtual: 'Casa', agora: 'ontem' }).ok === false);
ok('janela negativa devolve erro', R.avaliarChegada(regras, { ssidAnterior: 'X', ssidAtual: 'Casa', agora: AGORA }, { janelaMs: -1 }).codigo === 'opcoes');

/* 6. Marcar execução sem modificar a original. */
const original = Object.freeze([regra({ id: 'casa', ssid: 'Casa' }), regra({ id: 'trabalho', ssid: 'Escritorio', rotinaId: 9 })]);
const antes = JSON.stringify(original);
const depois = R.marcarExecutada(original, 'casa', AGORA);
ok('marca ultimaEm só na regra indicada', depois[0].ultimaEm === AGORA && depois[1].ultimaEm === null, depois);
ok('lista original não é modificada', JSON.stringify(original) === antes && depois !== original);
ok('lista nova serve para o aviso não repetir', R.avaliarChegada(depois, { ssidAnterior: 'X', ssidAtual: 'Casa', agora: AGORA + 1000 }).eventos.length === 0);
const semAlvo = R.marcarExecutada(original, 'nao-existe', AGORA);
ok('marcar id inexistente não altera nenhuma regra', semAlvo.length === original.length && semAlvo.every((r, i) => r.id === original[i].id && r.ultimaEm === original[i].ultimaEm && r.ssid === original[i].ssid), semAlvo);
ok('marcar aceita data ISO', R.marcarExecutada(original, 'casa', '2026-12-27T12:00:00.000Z')[0].ultimaEm === AGORA);
ok('marcar sem data usa a hora atual', typeof R.marcarExecutada(original, 'casa')[0].ultimaEm === 'number');
ok('marcar tolera lista inválida', Array.isArray(R.marcarExecutada(null, 'casa', AGORA)) && R.marcarExecutada(null, 'casa', AGORA).length === 0);

/* 7. Texto do aviso. */
const evRotina = { ssid: 'Casa', rotinaId: 12, texto: '' };
const evTexto = { ssid: 'Escritorio', rotinaId: null, texto: 'Bater o ponto' };
ok('aviso de rotina cita SSID e rotina', /Casa/.test(R.textoDoAviso(evRotina)) && /rotina 12/.test(R.textoDoAviso(evRotina)) && /toque para executar/i.test(R.textoDoAviso(evRotina)), R.textoDoAviso(evRotina));
ok('aviso de lembrete cita o texto', /Escritorio/.test(R.textoDoAviso(evTexto)) && /Bater o ponto/.test(R.textoDoAviso(evTexto)), R.textoDoAviso(evTexto));
ok('aviso tolera nulo', R.textoDoAviso(null) === '');

if (falhas) { console.log('\n' + falhas + ' falha(s).'); process.exit(1); }
console.log('\nRegras por Wi-Fi: ' + total + ' verificações aprovadas.');

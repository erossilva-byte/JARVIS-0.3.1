'use strict';
const L = require('../lembretes_condicionais.js');

let falhas = 0, total = 0;
function ok(nome, cond, det) {
  total++;
  if (cond) console.log('OK: ' + nome);
  else { falhas++; console.log('FALHA: ' + nome + (det !== undefined ? ' -> ' + JSON.stringify(det) : '')); }
}

const AGORA = Date.parse('2026-12-27T12:00:00.000Z'); // sábado
function lembrete(extra) {
  return Object.assign({
    id: 'agua', texto: 'Beber água', condicao: { tipo: 'sempre' },
    ativa: true, ultimaEm: null, janelaMs: 3600000, aviso: 'Toque para ver'
  }, extra || {});
}

/* 1. Validação. */
let v = L.validarLembretes([lembrete()]);
ok('lembrete válido é aceito', v.ok === true && v.lembretes.length === 1, v);
ok('lista dentro de { lembretes } aceita', L.validarLembretes({ lembretes: [lembrete()] }).ok === true);
ok('condição sempre é aceita', v.lembretes[0].condicao.tipo === 'sempre');

ok('lista nula é recusada', L.validarLembretes(null).ok === false);
ok('lembrete não objeto é recusado', L.validarLembretes([1]).ok === false);
ok('id inválido é recusado', L.validarLembretes([lembrete({ id: 'a b' })]).ok === false);
ok('id repetido é recusado', L.validarLembretes([lembrete(), lembrete()]).codigo === 'repetido');
ok('texto vazio é recusado', L.validarLembretes([lembrete({ texto: '   ' })]).ok === false);
ok('texto longo é recusado', L.validarLembretes([lembrete({ texto: 'x'.repeat(301) })]).ok === false);
ok('ativa não booleana é recusada', L.validarLembretes([lembrete({ ativa: 'sim' })]).ok === false);
ok('ultimaEm inválido é recusado', L.validarLembretes([lembrete({ ultimaEm: 'ontem' })]).ok === false);
ok('janelaMs negativa é recusada', L.validarLembretes([lembrete({ janelaMs: -1 })]).ok === false);
ok('mais de 100 lembretes é recusado', L.validarLembretes(Array.from({ length: 101 }, (_, i) => lembrete({ id: 'l' + i }))).codigo === 'limite');

/* 2. Condições. */
ok('condicao ausente é recusada', L.validarLembretes([lembrete({ condicao: null })]).ok === false);
ok('tipo inválido é recusado', L.validarLembretes([lembrete({ condicao: { tipo: 'foo' } })]).ok === false);

// hora
let lh = lembrete({ id: 'h', condicao: { tipo: 'hora', de: '09:00', ate: '17:00' } });
ok('hora válida é aceita', L.validarLembretes([lh]).ok === true);
ok('hora inválida é recusada', L.validarLembretes([lembrete({ condicao: { tipo: 'hora', de: '25:00', ate: '17:00' } })]).ok === false);
ok('minutos inválidos são recusados', L.validarLembretes([lembrete({ condicao: { tipo: 'hora', de: '09:60', ate: '17:00' } })]).ok === false);

// dia
ok('dia válido é aceito', L.validarLembretes([lembrete({ condicao: { tipo: 'dia', dias: [1, 7] } })]).ok === true);
ok('dia fora de 1-7 é recusado', L.validarLembretes([lembrete({ condicao: { tipo: 'dia', dias: [0] } })]).ok === false);
ok('dias vazio é recusado', L.validarLembretes([lembrete({ condicao: { tipo: 'dia', dias: [] } })]).ok === false);

// bateria
ok('bateria válida é aceita', L.validarLembretes([lembrete({ condicao: { tipo: 'bateria', abaixoDe: 20 } })]).ok === true);
ok('bateria fora de 0-100 é recusada', L.validarLembretes([lembrete({ condicao: { tipo: 'bateria', abaixoDe: 101 } })]).ok === false);

// rede
ok('rede válida é aceita', L.validarLembretes([lembrete({ condicao: { tipo: 'rede', ssid: 'Casa' } })]).ok === true);
ok('rede SSID vazio é recusado', L.validarLembretes([lembrete({ condicao: { tipo: 'rede', ssid: '   ' } })]).ok === false);

/* 3. condicaoCumprida. */
const ctx = { agora: AGORA, bateria: 15, ssid: 'Casa' };
ok('sempre é cumprida', L.condicaoCumprida({ condicao: { tipo: 'sempre' } }, ctx) === true);
ok('hora dentro da janela é cumprida', L.condicaoCumprida({ condicao: { tipo: 'hora', de: 0, ate: 1439 } }, ctx) === true);
// AGORA é 12:00 UTC -> minutos 720. janela 11:00-13:00 = 660-780
ok('hora dentro da janela (minutos) é cumprida', L.condicaoCumprida({ condicao: { tipo: 'hora', de: 660, ate: 780 } }, ctx) === true);
ok('hora fora da janela não é cumprida', L.condicaoCumprida({ condicao: { tipo: 'hora', de: 1300, ate: 1400 } }, ctx) === false);
ok('hora com contexto sem agora não é cumprida', L.condicaoCumprida({ condicao: { tipo: 'hora', de: 0, ate: 1439 } }, {}) === false);
// dia: AGORA = sábado = 6
ok('dia atual é cumprido', L.condicaoCumprida({ condicao: { tipo: 'dia', dias: [7] } }, ctx) === true);
ok('dia diferente não é cumprido', L.condicaoCumprida({ condicao: { tipo: 'dia', dias: [1] } }, ctx) === false);
ok('bateria abaixo do limite é cumprida', L.condicaoCumprida({ condicao: { tipo: 'bateria', abaixoDe: 20 } }, ctx) === true);
ok('bateria acima do limite não é cumprida', L.condicaoCumprida({ condicao: { tipo: 'bateria', abaixoDe: 10 } }, ctx) === false);
ok('bateria sem contexto não é cumprida', L.condicaoCumprida({ condicao: { tipo: 'bateria', abaixoDe: 20 } }, {}) === false);
ok('rede igual é cumprida', L.condicaoCumprida({ condicao: { tipo: 'rede', ssid: 'Casa' } }, ctx) === true);
ok('rede diferente não é cumprida', L.condicaoCumprida({ condicao: { tipo: 'rede', ssid: 'Outra' } }, ctx) === false);
ok('rede sem SSID não é cumprida', L.condicaoCumprida({ condicao: { tipo: 'rede', ssid: 'Casa' } }, { agora: AGORA }) === false);

/* 4. avaliarLembretes. */
const lembretes = [
  lembrete({ id: 'a', condicao: { tipo: 'sempre' } }),
  lembrete({ id: 'b', condicao: { tipo: 'bateria', abaixoDe: 20 }, texto: 'Bateria baixa' }),
  lembrete({ id: 'c', condicao: { tipo: 'rede', ssid: 'Casa' }, texto: 'Em casa' }),
  lembrete({ id: 'd', condicao: { tipo: 'sempre' }, ativa: false }),
  lembrete({ id: 'e', condicao: { tipo: 'bateria', abaixoDe: 5 }, texto: 'Não deve disparar' })
];
let r = L.avaliarLembretes(lembretes, { agora: AGORA, bateria: 15, ssid: 'Casa' });
ok('avaliação dispara só os que cumprem condição e estão ativos', r.ok === true && r.eventos.length === 3, r);
ok('eventos em ordem e com id correto', r.eventos.map((e) => e.lembreteId).join(',') === 'a,b,c', r.eventos.map((e) => e.lembreteId));
ok('evento nunca executa sozinho', r.eventos.every((e) => e.executarAutomaticamente === false));
ok('evento carrega texto e aviso', r.eventos[0].texto === 'Beber água' && r.eventos[0].aviso === 'Toque para ver');

/* 5. Janela de repetição. */
const recente = [lembrete({ id: 'a', condicao: { tipo: 'sempre' }, ultimaEm: AGORA - 30 * 60 * 1000, janelaMs: 60 * 60 * 1000 })];
r = L.avaliarLembretes(recente, { agora: AGORA });
ok('lembrete disparado há 30 min não repete', r.eventos.length === 0, r);
const antigo = [lembrete({ id: 'a', condicao: { tipo: 'sempre' }, ultimaEm: AGORA - 61 * 60 * 1000, janelaMs: 60 * 60 * 1000 })];
r = L.avaliarLembretes(antigo, { agora: AGORA });
ok('lembrete disparado há 61 min repete', r.eventos.length === 1, r);
const semUltima = [lembrete({ id: 'a', condicao: { tipo: 'sempre' }, ultimaEm: null })];
r = L.avaliarLembretes(semUltima, { agora: AGORA });
ok('lembrete sem ultimaEm pode disparar', r.eventos.length === 1, r);
const janelaZero = [lembrete({ id: 'a', condicao: { tipo: 'sempre' }, ultimaEm: AGORA - 1000, janelaMs: 0 })];
r = L.avaliarLembretes(janelaZero, { agora: AGORA });
ok('janela zero permite repetir', r.eventos.length === 1, r);

/* 6. Erros. */
ok('lembretes nulos devolvem erro', L.avaliarLembretes(null, { agora: AGORA }).ok === false);
ok('contexto sem agora usa a hora atual e não quebra', L.avaliarLembretes(lembretes, {}).ok === true);
ok('agora inválido devolve erro', L.avaliarLembretes(lembretes, { agora: 'ontem' }).ok === false);

/* 7. marcarDisparado. */
const original = Object.freeze([lembrete({ id: 'a' }), lembrete({ id: 'b' })]);
const antes = JSON.stringify(original);
const depois = L.marcarDisparado(original, 'a', AGORA);
ok('marca ultimaEm só no alvo', depois[0].ultimaEm === AGORA && depois[1].ultimaEm === null, depois);
ok('lista original não é modificada', JSON.stringify(original) === antes && depois !== original);
ok('marcar tolera lista inválida', Array.isArray(L.marcarDisparado(null, 'a', AGORA)));
ok('marcar id inexistente não altera', L.marcarDisparado(original, 'x', AGORA).every((l, i) => l.ultimaEm === original[i].ultimaEm));
ok('marcar sem quando usa hora atual', typeof L.marcarDisparado(original, 'a')[0].ultimaEm === 'number');
ok('marcar aceita ISO', L.marcarDisparado(original, 'a', '2026-12-27T12:00:00.000Z')[0].ultimaEm === AGORA);

/* 8. textoDoAviso. */
ok('textoDoAviso inclui texto e aviso', /Beber água/.test(L.textoDoAviso({ texto: 'Beber água', aviso: 'Toque para ver' })));
ok('textoDoAviso tolera nulo', L.textoDoAviso(null) === '');

/* 9. Janela de hora que cruza meia-noite. */
const noite = L.validarLembretes([lembrete({ id: 'noite', condicao: { tipo: 'hora', de: '22:00', ate: '06:00' } })]).lembretes[0];
// 23:00 = 1380
ok('janela noturna cumprida à noite', L.condicaoCumprida(noite, { agora: Date.parse('2026-12-27T23:00:00.000Z') }) === true);
// 12:00 = 720
ok('janela noturna não cumprida de dia', L.condicaoCumprida(noite, { agora: AGORA }) === false);

/* 10. Tipos exportados. */
ok('TIPOS_CONDICAO exportado', Array.isArray(L.TIPOS_CONDICAO) && L.TIPOS_CONDICAO.indexOf('rede') >= 0);

if (falhas) { console.log('\n' + falhas + ' falha(s).'); process.exit(1); }
console.log('\nLembretes condicionais: ' + total + ' verificações aprovadas.');

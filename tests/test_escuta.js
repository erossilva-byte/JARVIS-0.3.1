// Testes do VAD de captura (escuta.js): pré-roll, confirmação, fim por silêncio,
// limite máximo, ausência de fala e ruído de fundo. Sinais sintéticos, sem microfone.
const assert = require('assert');
const E = require('../escuta.js');

function sinal(opts) {
  const o = Object.assign({ sr: 16000, ruido: 0.002, inicio: 0.5, dur: 1.0, total: 4, amp: 0.08, blip: 0 }, opts);
  const n = Math.round(o.sr * o.total);
  const x = new Float32Array(n);
  for (let i = 0; i < n; i++) x[i] = (Math.random() * 2 - 1) * o.ruido;
  const ini = Math.round(o.sr * o.inicio), dur = Math.round(o.sr * (o.blip || o.dur));
  for (let i = ini; i < Math.min(n, ini + dur); i++) {
    const t = (i - ini) / o.sr;
    x[i] += Math.sin(2 * Math.PI * 180 * t) * o.amp;
  }
  return { x, sr: o.sr };
}
function alimentar(escuta, x, sr, bloco) {
  let r = null;
  for (let i = 0; i < x.length; i += bloco) {
    r = escuta.processar(x.subarray(i, Math.min(x.length, i + bloco)), sr);
    if (r.estado === 'fim') break;
  }
  return r;
}
function nivelNoTrecho(amostras, sr, de, ate) {
  const a = Math.max(0, Math.round(de * sr)), b = Math.min(amostras.length, Math.round(ate * sr));
  let soma = 0;
  for (let i = a; i < b; i++) soma += amostras[i] * amostras[i];
  return Math.sqrt(soma / Math.max(1, b - a));
}

let e = E.criar({ maxMs: 6000, semFalaMs: 6000 });
let s = sinal({ total: 5 });
let r = alimentar(e, s.x, s.sr, 320);
assert.strictEqual(r.estado, 'fim', 'captura termina');
assert.strictEqual(r.motivo, 'silencio', 'termina por silêncio: ' + r.motivo);
assert.ok(r.falaMs >= 1200, 'fala contabilizada: ' + r.falaMs);
assert.ok(r.amostras.length > 0);
assert.ok(r.totalMs <= 5000, 'não grava além do necessário');
const antes = nivelNoTrecho(r.amostras, s.sr, 0.05, 0.35);
const durante = nivelNoTrecho(r.amostras, s.sr, 0.7, 1.2);
assert.ok(antes < durante / 3, 'pré-roll começa no silêncio, não corta a primeira sílaba');
console.log('OK: pré-roll + fim por silêncio (motivo ' + r.motivo + ', fala ' + r.falaMs + ' ms, total ' + r.totalMs + ' ms)');

e = E.criar({ maxMs: 6000, semFalaMs: 3000 });
s = sinal({ inicio: 0, dur: 0, total: 4 });
r = alimentar(e, s.x, s.sr, 320);
assert.strictEqual(r.estado, 'fim');
assert.strictEqual(r.motivo, 'sem-fala');
assert.strictEqual(r.amostras.length, 0, 'sem fala não devolve áudio');
console.log('OK: silêncio não vira gravação');

e = E.criar({ maxMs: 2000, semFalaMs: 2000 });
s = sinal({ inicio: 0.1, dur: 5, total: 5, amp: 0.1 });
r = alimentar(e, s.x, s.sr, 320);
assert.strictEqual(r.estado, 'fim');
assert.strictEqual(r.motivo, 'maximo');
assert.ok(r.totalMs <= 2100 && r.totalMs >= 1900, 'teto rígido: ' + r.totalMs);
console.log('OK: teto de duração respeitado');

e = E.criar({ maxMs: 4000, semFalaMs: 2500 });
s = sinal({ inicio: 0.4, blip: 0.1, dur: 0.1, total: 3 });
r = alimentar(e, s.x, s.sr, 320);
assert.strictEqual(r.motivo, 'sem-fala', 'blip curto não confirma fala');
console.log('OK: blip curto não vira comando');

e = E.criar({ maxMs: 6000, semFalaMs: 6000 });
s = sinal({ inicio: 0.5, dur: 1.2, total: 3 });
alimentar(e, s.x, s.sr, 320);
e.reiniciar();
s = sinal({ inicio: 0.2, dur: 1.0, total: 3 });
r = alimentar(e, s.x, s.sr, 320);
assert.strictEqual(r.estado, 'fim');
assert.ok(r.falaMs >= 1200, 'reiniciar limpa o estado');
console.log('OK: reinício limpa o estado');

const ruido = Float32Array.from({ length: 1600 }, () => 0.005);
assert.ok(Math.abs(E.rms(ruido) - 0.005) < 0.001, 'RMS confere');
/* Detector de fluxo por RMS (usado pelo MediaRecorder): piso adaptativo,
   confirmação, blip, sem-fala, teto, sensibilidade e reinício. */
function passosD(det, valor, vezes, t, passo) {
  let r = det.status ? det.status() : null;
  for (let i = 0; i < vezes; i++) { r = det.processar(valor, t); t += passo || 50; }
  return { r, t };
}
let d = E.criarDetectorRms({ calibracaoMs: 300, minRms: 0.01, ratio: 2, sensibilidade: 1,
  confirmacaoMs: 180, minFalaMs: 200, silencioMs: 500, semFalaMs: 3000, maxMs: 10000 });
let t = 0, q;
({ r: q, t } = passosD(d, 0.003, 6, t));
({ r: q, t } = passosD(d, 0.08, 10, t));
({ r: q, t } = passosD(d, 0.003, 22, t));
assert.strictEqual(q.fim, true, 'detector de fluxo termina');
assert.strictEqual(q.motivo, 'silencio', 'detector termina por silêncio: ' + q.motivo);
assert.strictEqual(q.ouviu, true, 'detector confirma fala');
assert.ok(q.falaMs >= 200, 'detector contabiliza fala: ' + q.falaMs);
console.log('OK: detector de fluxo adaptativo confirma e encerra por silêncio');

let dn = E.criarDetectorRms({ calibracaoMs: 200, minRms: 0.01, semFalaMs: 3000, maxMs: 10000 });
t = 0; ({ r: q, t } = passosD(dn, 0.002, 70, t));
assert.strictEqual(q.motivo, 'sem-fala', 'silêncio não vira fala');
assert.strictEqual(q.ouviu, false);
console.log('OK: detector de fluxo não grava silêncio');

let db = E.criarDetectorRms({ calibracaoMs: 200, minRms: 0.01, confirmacaoMs: 180, semFalaMs: 3000 });
t = 0; ({ r: q, t } = passosD(db, 0.002, 6, t)); ({ r: q, t } = passosD(db, 0.08, 2, t)); ({ r: q, t } = passosD(db, 0.002, 60, t));
assert.strictEqual(q.ouviu, false, 'blip curto não confirma fala');
assert.strictEqual(q.motivo, 'sem-fala');
console.log('OK: detector de fluxo ignora blip curto');

const baixa = E.criarDetectorRms({ calibracaoMs: 200, minRms: 0.01, sensibilidade: 0.7 });
const alta = E.criarDetectorRms({ calibracaoMs: 200, minRms: 0.01, sensibilidade: 1.6 });
let rb, ra; t = 0;
for (let i = 0; i < 6; i++) { rb = baixa.processar(0.003, t); ra = alta.processar(0.003, t); t += 50; }
assert.ok(alta.status().limiar < baixa.status().limiar, 'mais sensibilidade reduz o limiar');
console.log('OK: sensibilidade altera o limiar do detector');

let dm = E.criarDetectorRms({ calibracaoMs: 200, minRms: 0.01, maxMs: 1200, semFalaMs: 3000 });
t = 0; ({ r: q, t } = passosD(dm, 0.002, 6, t)); ({ r: q, t } = passosD(dm, 0.08, 20, t));
assert.strictEqual(q.motivo, 'maximo', 'teto do detector: ' + q.motivo);
dm.reiniciar();
assert.strictEqual(dm.status().fim, false);
console.log('OK: detector de fluxo respeita teto e reinício');

/* Pausa de junção: estende o silêncio final para a continuação entrar no mesmo áudio. */
function fatia(ms, amp) {
  const n = Math.round(16000 * ms / 1000);
  const a = new Float32Array(n);
  for (let i = 0; i < n; i++) a[i] = amp ? Math.sin(2 * Math.PI * 180 * i / 16000) * amp : 0.0005;
  return a;
}
function juntarAmostras(lista) {
  const n = lista.reduce((s, x) => s + x.length, 0), out = new Float32Array(n);
  let off = 0; lista.forEach((x) => { out.set(x, off); off += x.length; });
  return out;
}
function alimentarAteFim(escuta, x, sr, bloco) {
  let r = null, parouEm = -1;
  for (let i = 0; i < x.length; i += bloco) {
    r = escuta.processar(x.subarray(i, Math.min(x.length, i + bloco)), sr);
    if (r.estado === 'fim') { parouEm = i + bloco; break; }
  }
  return { r, parouEm };
}
// 0,3 s silêncio + 0,6 s fala + 0,9 s pausa + 0,4 s fala + 1,8 s silêncio.
const comPausa = juntarAmostras([fatia(300, 0), fatia(600, 0.08), fatia(900, 0), fatia(400, 0.08), fatia(1800, 0)]);
let ec = E.criar({ minFalaMs: 300, silencioMs: 400, pausaJuncaoMs: 1500, semFalaMs: 3000, maxMs: 8000 });
let rc = alimentarAteFim(ec, comPausa, 16000, 320);
assert.strictEqual(rc.r.estado, 'fim');
assert.strictEqual(rc.r.motivo, 'silencio');
assert.ok(rc.r.falaMs >= 800, 'as duas falas entram no mesmo trecho: ' + rc.r.falaMs);
assert.ok(rc.r.totalMs >= 3000, 'não cortou na pausa do meio: ' + rc.r.totalMs);
console.log('OK: pausa de junção mantém a continuação no mesmo áudio (fala ' + rc.r.falaMs + ' ms, total ' + rc.r.totalMs + ' ms)');

let es = E.criar({ minFalaMs: 300, silencioMs: 400, semFalaMs: 3000, maxMs: 8000 });
let rs = alimentarAteFim(es, comPausa, 16000, 320);
assert.strictEqual(rs.r.motivo, 'silencio');
assert.ok(rs.parouEm < comPausa.length / 2, 'sem pausa de junção, termina antes da segunda fala');
console.log('OK: sem pausa de junção o comportamento antigo continua');

let dh = E.criarDetectorRms({ calibracaoMs: 200, minRms: 0.01, confirmacaoMs: 100, minFalaMs: 100, silencioMs: 400, pausaJuncaoMs: 1500, semFalaMs: 3000, maxMs: 8000 });
t = 0;
({ r: q, t } = passosD(dh, 0.002, 6, t));
({ r: q, t } = passosD(dh, 0.08, 6, t));
({ r: q, t } = passosD(dh, 0.002, 18, t));
assert.strictEqual(q.fim, false, '900 ms de pausa ficam dentro da janela de junção');
({ r: q, t } = passosD(dh, 0.08, 4, t));
({ r: q, t } = passosD(dh, 0.002, 35, t));
assert.strictEqual(q.fim, true);
assert.strictEqual(q.motivo, 'silencio');
console.log('OK: detector de fluxo respeita pausa de junção configurável');

console.log('\ntest_escuta: todos os grupos passaram');

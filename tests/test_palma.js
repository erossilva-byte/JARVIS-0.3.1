/* Testes do detector de palma (Fase 6.3). Sinais sintéticos, sem microfone. */
'use strict';
const assert = require('assert');
const E = require('../escuta_voz.js');
let ok = 0;
const t = (nome, fn) => { try { fn(); ok++; console.log('OK: ' + nome); } catch (e) { console.error('FALHOU: ' + nome + ' — ' + e.message); process.exitCode = 1; } };

const TAXA = 16000;
function bloco(ms, valor) {
  const n = Math.round(TAXA * ms / 1000);
  const a = new Array(n);
  for (let i = 0; i < n; i++) a[i] = typeof valor === 'function' ? valor(i, n) : valor;
  return a;
}
function juntar(...partes) { return [].concat(...partes); }
function ruido(ms) { return bloco(ms, (i) => (Math.sin(i * 12.9898) * 43758.5453 % 1) * 0.002); }
function palma(ms) { // transiente forte que decai rápido
  return bloco(ms, (i, n) => Math.max(0.02, 0.9 * (1 - i / n) * (i % 2 ? 1 : -1)));
}

t('detecta palma entre silêncio antes e depois', () => {
  const sinal = juntar(ruido(120), palma(30), ruido(200));
  const r = E.detectarPalma(sinal, { sampleRate: TAXA });
  assert.strictEqual(r.palma, true);
  assert.ok(r.pico >= 0.35, 'pico forte: ' + r.pico);
  assert.ok(r.posicaoMs >= 100 && r.posicaoMs <= 220, 'posição do transiente: ' + r.posicaoMs);
});

t('não confunde tom contínuo (voz/música) com palma', () => {
  const tom = bloco(400, (i) => 0.5 * Math.sin(2 * Math.PI * 440 * i / TAXA));
  const sinal = juntar(ruido(120), tom, ruido(200));
  assert.strictEqual(E.detectarPalma(sinal, { sampleRate: TAXA }).palma, false);
});

t('não dispara com som fraco nem com silêncio', () => {
  assert.strictEqual(E.detectarPalma(juntar(ruido(120), bloco(30, 0.1), ruido(200)), { sampleRate: TAXA }).palma, false);
  assert.strictEqual(E.detectarPalma(ruido(500), { sampleRate: TAXA }).palma, false);
});

t('não dispara sem silêncio antes (sobre fala alta)', () => {
  const fala = bloco(200, (i) => 0.4 * Math.sin(2 * Math.PI * 300 * i / TAXA));
  const sinal = juntar(fala, palma(30), ruido(200));
  assert.strictEqual(E.detectarPalma(sinal, { sampleRate: TAXA }).palma, false);
});

t('tempo refratário: duas palmas seguidas não disparam duas vezes', () => {
  const det = E.criarDetectorPalma();
  const sinal = juntar(ruido(120), palma(30), ruido(60), palma(30), ruido(200));
  let eventos = 0;
  for (let i = 0; i + 320 <= sinal.length; i += 320) {
    const r = det.processar(sinal.slice(i, i + 320), TAXA);
    if (r.palma) eventos++;
  }
  assert.strictEqual(eventos, 1, 'eventos: ' + eventos);
  assert.strictEqual(E.criarDetectorPalma().estado().estado, 'repouso');
});

t('módulo de escuta expõe o detector e app.js está carregado antes', () => {
  assert.strictEqual(typeof E.criarDetectorPalma, 'function');
  assert.strictEqual(typeof E.detectarPalma, 'function');
  const fs = require('fs');
  const path = require('path');
  const app = fs.readFileSync(path.join(__dirname, '..', 'app.js'), 'utf8');
  assert.ok(app.includes('EscutaVoz'), 'app.js usa o módulo de escuta');
});

t('palma está ligada ao laço real de escuta, desligada por padrão e solta o microfone', () => {
  const fs = require('fs');
  const path = require('path');
  const app = fs.readFileSync(path.join(__dirname, '..', 'app.js'), 'utf8');
  const html = fs.readFileSync(path.join(__dirname, '..', 'index.html'), 'utf8');
  assert.ok(html.includes('id="c-palma"'), 'configuração da palma ausente na tela');
  assert.ok(app.includes("store.get('palma_ativar', '0') === '1'"), 'palma precisa vir desligada por padrão');
  assert.ok(app.includes('window.EscutaVoz.criarDetectorPalma()'), 'app.js não usa o detector de palma');
  assert.ok(app.includes('function armarPalma()') && app.includes('function fecharPalma('), 'sem armar/fechar palma');
  const passo = app.slice(app.indexOf('const passo = () => {'), app.indexOf('function atualizarPalma()'));
  assert.ok(passo.includes('if (r.palma)') && passo.includes('fecharPalma(est)') && passo.includes('ciclo()'),
    'palma detectada precisa fechar o microfone e iniciar a escuta');
  assert.ok(app.includes('fecharPalma(null)') && app.includes('if (wakeLigado() || escutaGroqLigada()) return;'),
    'palma precisa soltar o microfone e evitar disputa com outros motores');
  assert.ok(app.includes("store.set('palma_ativar'") && app.includes("if ($('#c-palma')) $('#c-palma').checked = palmaLigada()"),
    'interface precisa carregar e salvar a opção de palma');
  assert.ok(app.includes('else if (palmaLigada()) armarPalma()'), 'palma não é retomada depois do turno');
});;

console.log('\ntest_palma: ' + ok + ' verificações aprovadas');
if (process.exitCode) process.exit(process.exitCode);

'use strict';
/* Sondagem de capacidades (capacidades.js): ambiente completo, vazio, parcial,
 * getters que lançam erro, promessas honestas e contrato com app/index. */
const fs = require('node:fs');
const assert = require('node:assert/strict');
const C = require('../capacidades.js');

let ok = 0;
function ver(nome, fn) { fn(); ok++; }

function ambienteCompleto() {
  const win = {
    AudioContext: function () {},
    MediaRecorder: function () {},
    SpeechSynthesisUtterance: function () {},
    speechSynthesis: {},
    SpeechRecognition: function () {},
    Notification: function () {},
    localStorage: { setItem() {}, getItem() {} }
  };
  const nav = {
    mediaDevices: { getUserMedia() {}, getDisplayMedia() {} },
    share() {},
    clipboard: { writeText() {} },
    storage: { estimate() {} },
    onLine: true,
    vibrate() {},
    wakeLock: { request() {} },
    geolocation: { getCurrentPosition() {} }
  };
  return { window: win, navigator: nav };
}

ver('ambiente completo libera todas as capacidades', () => {
  const s = C.sondar(ambienteCompleto());
  assert.deepEqual(s.faltando, []);
  assert.equal(s.disponiveis.length, C.DEFS.length);
  assert.equal(s.online, true);
  for (const d of C.DEFS) assert.equal(C.pode(s, d.id), true, d.id);
  assert.equal(C.exigir(s, ['microfone', 'audioContext']).ok, true);
  assert.equal(C.mensagem(s, ['microfone', 'audioContext'], 'Pronto para ouvir.'), 'Pronto para ouvir.');
  assert.match(C.textoResumo(s), /Recursos disponíveis: .*Microfone/);
  assert.match(C.textoResumo(s), /Indisponíveis: nenhum/);
});

ver('ambiente vazio não promete nada', () => {
  const s = C.sondar({ window: {}, navigator: {} });
  for (const d of C.DEFS) assert.equal(C.pode(s, d.id), false, d.id);
  assert.equal(s.online, false);
  assert.equal(s.faltando.length, C.DEFS.length);
  const r = C.exigir(s, ['microfone', 'audioContext']);
  assert.equal(r.ok, false);
  assert.deepEqual(r.faltando, ['microfone', 'audioContext']);
  const msg = C.mensagem(s, ['microfone', 'audioContext'], 'Vou ouvir você.');
  assert.ok(!msg.includes('Vou ouvir você.'), 'não pode prometer o que falta');
  assert.match(msg, /Indisponível neste aparelho: falta Microfone/);
  assert.match(C.textoResumo(s), /Recursos disponíveis: nenhum/);
  assert.equal(C.listar(s).length, C.DEFS.length);
});

ver('ambiente parcial distingue webkitAudioContext, fala e armazenamento bloqueado', () => {
  const win = {
    webkitAudioContext: function () {},
    speechSynthesis: {},
    get localStorage() { throw new Error('SecurityError'); }
  };
  const nav = {
    mediaDevices: { getUserMedia() {} },
    onLine: false
  };
  const s = C.sondar({ window: win, navigator: nav });
  assert.equal(C.pode(s, 'microfone'), true);
  assert.equal(C.pode(s, 'camera'), true);
  assert.equal(C.pode(s, 'audioContext'), true, 'webkitAudioContext conta');
  assert.equal(C.pode(s, 'fala'), false, 'sem SpeechSynthesisUtterance não há fala');
  assert.match(C.motivo(s, 'fala'), /speechSynthesis/);
  assert.equal(C.pode(s, 'armazenamento'), false, 'getter que lança conta como ausente');
  assert.match(C.motivo(s, 'armazenamento'), /localStorage/);
  assert.equal(C.pode(s, 'rede'), true, 'API onLine existe');
  assert.equal(s.online, false, 'valor online é separado da capacidade');
  assert.equal(C.pode(s, 'reconhecimento'), false);
  assert.equal(C.pode(s, 'clipboard'), false);
  assert.equal(C.exigir(s, ['microfone', 'gravador']).ok, false);
  assert.deepEqual(C.exigir(s, ['microfone', 'gravador']).faltando, ['gravador']);
  assert.match(C.mensagem(s, ['microfone', 'gravador'], 'Gravo sua voz.'), /Gravador de áudio/);
});

ver('getter que lança em mediaDevices não estoura a sondagem', () => {
  const nav = { get mediaDevices() { throw new Error('boom'); } };
  const s = C.sondar({ window: {}, navigator: nav });
  assert.equal(C.pode(s, 'microfone'), false);
  assert.match(C.motivo(s, 'microfone'), /getUserMedia/);
  assert.equal(C.pode(s, 'tela'), false);
});

ver('sondar sem argumento devolve estrutura sem lançar', () => {
  const s = C.sondar();
  assert.ok(Array.isArray(s.itens));
  assert.equal(s.itens.length, C.DEFS.length);
  assert.equal(typeof s.online, 'boolean');
  assert.equal(typeof C.textoResumo(s), 'string');
});

ver('capacidade desconhecida e entradas inválidas não quebram', () => {
  const s = C.sondar(ambienteCompleto());
  assert.equal(C.pode(s, 'nao-existe'), false);
  assert.equal(C.pode(null, 'microfone'), false);
  assert.match(C.motivo(s, 'nao-existe'), /desconhecida/);
  assert.equal(C.exigir(s, 'microfone').ok, true);
  assert.equal(C.exigir(s, []).ok, true);
  assert.equal(C.exigir(s, ['microfone', 'nao-existe']).ok, false);
  assert.equal(C.mensagem(s, ['nao-existe'], 'ok'), 'Indisponível neste aparelho: falta nao-existe (capacidade desconhecida).');
  assert.equal(C.mensagem(s, [], 'ok'), 'ok');
  assert.deepEqual(C.listar(null), []);
});

ver('listar devolve cópia dos itens', () => {
  const s = C.sondar(ambienteCompleto());
  const l = C.listar(s);
  l[0].ok = false;
  assert.equal(s.itens[0].ok, true, 'não pode alterar a sondagem');
});

ver('o app carrega o módulo e usa antes de prometer', () => {
  const html = fs.readFileSync('index.html', 'utf8');
  assert.ok(html.includes('<script src="capacidades.js"></script>'), 'index carrega capacidades.js');
  assert.ok(html.indexOf('<script src="capacidades.js"></script>') < html.indexOf('<script src="app.js"></script>'), 'vem antes de app.js');
  assert.match(html, /id="c-capacidades"/);
  const app = fs.readFileSync('app.js', 'utf8');
  assert.match(app, /function sondarCapacidades\(/);
  assert.match(app, /function atualizarCapacidadesUI\(/);
  assert.match(app, /window\.CapacidadesJarvis/);
  assert.match(app, /Capacidades do ambiente/);
  assert.match(app, /atualizarCapacidadesUI\(\);/);
  assert.ok(app.indexOf('atualizarCapacidadesUI();') > app.indexOf('function atualizarCapacidadesUI('), 'a chamada fica depois da definição');
  assert.match(app, /\$\('#btn-mic'\)\.onclick = ciclo;/);
});

ver('o módulo entra no pacote, na suíte e no build', () => {
  const pkg = JSON.parse(fs.readFileSync('package.json', 'utf8'));
  assert.ok(pkg.build.files.includes('capacidades.js'));
  assert.match(pkg.scripts['test:all'], /node --check capacidades\.js/);
  assert.match(pkg.scripts['test:all'], /node tests\/test_capacidades\.js/);
});

console.log('Sondagem de capacidades: ' + ok + ' verificações aprovadas.');

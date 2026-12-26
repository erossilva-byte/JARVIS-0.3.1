'use strict';
const R = require('../reconhecimento_musica.js');
let falhas = 0;
function ok(n, c, d) { if (c) console.log('OK: ' + n); else { falhas++; console.log('FALHA: ' + n + (d !== undefined ? ' -> ' + d : '')); } }

const rec = R.criarReconhecedor({ fetcher: function (a) { return Promise.resolve({ titulo: 'Imagine', artista: 'John Lennon' }); } });
var amostra = [0.1, 0.2, 0.3];

rec.identificar(amostra).then(function (r) {
  ok('identifica', r && r.titulo === 'Imagine', r);
  ok('estado identificado', rec.estado() === 'identificado');
  ok('cache', rec.temCache(amostra));
  return rec.identificar(amostra);
}).then(function (r2) {
  ok('cache retorna mesmo', r2 && r2.titulo === 'Imagine');
  const rec2 = R.criarReconhecedor({});
  return rec2.identificar(amostra).then(function (r3) {
    ok('sem provedor null', r3 === null);
    ok('estado sem-provedor', rec2.estado() === 'sem-provedor');
    if (falhas) { console.log('\n' + falhas + ' falha(s).'); process.exit(1); }
    console.log('\nReconhecimento de música: cliente verificado.');
  });
}).catch(function (e) { console.error(e); process.exit(1); });

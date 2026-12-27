'use strict';
/* Aplicação e conciliação do payload jarvis-sync/1: fusão sem apagar nada,
 * escolha pela data mais recente, conflito preservando o local e idempotência. */
const A = require('../sync_aplicar.js');
const S = require('../sync_pacote.js');

let falhas = 0, total = 0;
function ok(nome, cond, det) {
  total++;
  if (cond) console.log('OK: ' + nome);
  else { falhas++; console.log('FALHA: ' + nome + (det !== undefined ? ' -> ' + JSON.stringify(det) : '')); }
}

const AGORA = Date.parse('2026-12-27T12:00:00.000Z');
const SEGREDO = 'segredo-de-teste-do-sync-0123456789abcdef';

function notaRemota(id, extra) {
  return Object.assign({
    id: id, titulo: 'Nota ' + id, texto: 'Texto ' + id, tema: 'projetos',
    tags: ['ia'], importancia: 1, criadaEm: AGORA - 100000,
    atualizadaEm: AGORA - 60000, usos: 0, caminho: 'Notas/' + id + '.md',
    hashSincronizado: '', extras: {}
  }, extra || {});
}
function notaLoja(id, extra) {
  return Object.assign({
    id: id, titulo: 'Nota ' + id, texto: 'Texto ' + id, tema: 'projetos',
    tags: ['ia'], importancia: 1, criado: AGORA - 100000,
    atualizado: AGORA - 60000, usos: 0
  }, extra || {});
}
function rotinaRemota(id, extra) {
  return Object.assign({
    id: id, nome: 'Rotina ' + id, hora: 22, minuto: 0, dias: [1, 5],
    passos: [{ tipo: 'falar', texto: 'Boa noite' }], ativa: true, ultimaEm: null
  }, extra || {});
}
function payload(extra) {
  return Object.assign({
    protocolo: 'jarvis-sync/1', versao: 1, id: 'sync-teste',
    emitidoEm: new Date(AGORA).toISOString(), origem: 'celular', destino: 'pc',
    memoria: [], rotinas: []
  }, extra || {});
}
function clone(x) { return JSON.parse(JSON.stringify(x)); }

/* 1. Constantes e validações. */
ok('protocolo e versão iguais ao sync_pacote', A.PROTOCOLO === S.PROTOCOLO && A.VERSAO === S.VERSAO);
let r = A.aplicarPayload({ memoria: [], rotinas: [] }, payload());
ok('payload vazio é aceito e não altera nada', r.ok === true && r.memoria.length === 0 && r.rotinas.length === 0 && r.alterou === false, r);
ok('resumo começa zerado', r.resumo.memoria.adicionadas === 0 && r.resumo.rotinas.adicionadas === 0 && r.resumo.conflitos === 0, r.resumo);

r = A.aplicarPayload({ memoria: [], rotinas: [] }, payload({ protocolo: 'jarvis-sync/9' }));
ok('protocolo errado é recusado com código protocolo', r.ok === false && r.codigo === 'protocolo', r);
r = A.aplicarPayload({ memoria: [], rotinas: [] }, payload({ versao: 2 }));
ok('versão errada é recusada com código versao', r.ok === false && r.codigo === 'versao', r);
r = A.aplicarPayload(null, payload());
ok('estado local nulo vira vazio e aplica', r.ok === true);
r = A.aplicarPayload({ memoria: 'x', rotinas: [] }, payload());
ok('estado local inválido é recusado sem lançar', r.ok === false && r.codigo === 'payload', r);
r = A.aplicarPayload({ memoria: [], rotinas: [] }, payload({ memoria: [{ titulo: 'sem id' }] }));
ok('nota remota sem id é recusada', r.ok === false && r.codigo === 'payload', r);
r = A.aplicarPayload({ memoria: [], rotinas: [] }, payload({ rotinas: [{ id: 'x' }] }));
ok('rotina remota com id inválido é recusada', r.ok === false && r.codigo === 'payload', r);
r = A.aplicarPayload({ memoria: [], rotinas: [] }, payload({ memoria: [notaRemota('a'), notaRemota('a')] }));
ok('nota remota repetida é recusada', r.ok === false && r.codigo === 'payload', r);
r = A.aplicarPayload({ memoria: [], rotinas: [] }, payload({ rotinas: [rotinaRemota(1), rotinaRemota(1)] }));
ok('rotina remota repetida é recusada', r.ok === false && r.codigo === 'payload', r);

/* 2. Notas: adiciona, mantém, atualiza e não apaga. */
const local1 = { memoria: [notaLoja('a'), notaLoja('so-local')], rotinas: [rotinaRemota(9)] };
const remoto1 = payload({ memoria: [notaRemota('a'), notaRemota('nova')], rotinas: [rotinaRemota(1)] });
const antes1 = clone(local1);
r = A.aplicarPayload(local1, remoto1);
ok('nota remota nova entra', r.memoria.some((n) => n.id === 'nova') && r.resumo.memoria.adicionadas === 1, r.resumo);
ok('nota só local é preservada', r.memoria.some((n) => n.id === 'so-local'), r.memoria.map((n) => n.id));
ok('nota igual nos dois lados fica como está', r.memoria.find((n) => n.id === 'a').titulo === 'Nota a' && r.resumo.memoria.iguais === 1, r.resumo);
ok('entrada local não é modificada', JSON.stringify(local1) === JSON.stringify(antes1));
ok('quantidade final = locais + novas', r.memoria.length === 3, r.memoria.length);
ok('alterou é verdadeiro quando há nota nova', r.alterou === true);

/* 3. Notas: conflito de data escolhe o mais novo. */
const localAntigo = { memoria: [notaLoja('n', { texto: 'antigo', atualizado: AGORA - 200000 })], rotinas: [] };
const remotoNovo = payload({ memoria: [notaRemota('n', { texto: 'novo', atualizadaEm: AGORA - 1000 })] });
r = A.aplicarPayload(localAntigo, remotoNovo);
ok('versão remota mais recente vence', r.memoria[0].texto === 'novo' && r.memoria[0].atualizadaEm === AGORA - 1000 && r.resumo.memoria.atualizadas === 1, r);

const localNovo = { memoria: [notaLoja('n', { texto: 'novo local', atualizado: AGORA - 1000 })], rotinas: [] };
const remotoAntigo = payload({ memoria: [notaRemota('n', { texto: 'velho remoto', atualizadaEm: AGORA - 200000 })] });
r = A.aplicarPayload(localNovo, remotoAntigo);
ok('versão local mais recente fica', r.memoria[0].texto === 'novo local' && r.resumo.memoria.mantidas === 1 && r.alterou === false, r);

/* Conteúdo igual apesar da diferença de campos/formato das datas. */
const localIgual = { memoria: [notaLoja('n', { atualizado: AGORA - 1000 })], rotinas: [] };
const remotoIgual = payload({ memoria: [notaRemota('n', { atualizadaEm: AGORA - 999999 })] });
r = A.aplicarPayload(localIgual, remotoIgual);
ok('mesmo conteúdo não é tratado como mudança mesmo com data diferente', r.resumo.memoria.iguais === 1 && r.alterou === false, r.resumo);

/* Empate com conteúdo diferente: conflito, local preservado. */
const localEmpate = { memoria: [notaLoja('n', { texto: 'local', atualizado: AGORA - 5000 })], rotinas: [] };
const remotoEmpate = payload({ memoria: [notaRemota('n', { texto: 'remoto', atualizadaEm: AGORA - 5000 })] });
r = A.aplicarPayload(localEmpate, remotoEmpate);
ok('empate com conteúdo diferente vira conflito', r.ok === true && r.resumo.conflitos === 1 && r.conflitos[0].tipo === 'nota' && r.conflitos[0].id === 'n', r.conflitos);
ok('no conflito o local é preservado', r.memoria[0].texto === 'local', r.memoria[0]);
r = A.aplicarPayload(localEmpate, remotoEmpate, { preferirRemotoEmEmpate: true });
ok('com preferirRemotoEmEmpate o remoto vence no empate', r.memoria[0].texto === 'remoto' && r.resumo.conflitos === 0, r);

/* 4. Rotinas: adiciona, preserva, escolhe por ultimaEm e não perde local. */
const localRot = { memoria: [], rotinas: [rotinaRemota(1, { ultimaEm: null }), rotinaRemota(9)] };
const remotoRot = payload({ rotinas: [rotinaRemota(1, { ultimaEm: AGORA - 1000 }), rotinaRemota(2, { nome: 'Nova', ultimaEm: null })] });
r = A.aplicarPayload(localRot, remotoRot);
ok('rotina remota nova entra', r.rotinas.some((x) => x.id === 2) && r.resumo.rotinas.adicionadas === 1, r.resumo);
ok('rotina só local é preservada', r.rotinas.some((x) => x.id === 9));
ok('rotina igual adota a maior ultimaEm', r.rotinas.find((x) => x.id === 1).ultimaEm === AGORA - 1000 && r.resumo.rotinas.atualizadas >= 1, r.resumo);

const localRotMudada = { memoria: [], rotinas: [rotinaRemota(1, { nome: 'Local', ultimaEm: AGORA - 1000 })] };
const remotoRotNova = payload({ rotinas: [rotinaRemota(1, { nome: 'Remota', ultimaEm: AGORA - 500 })] });
r = A.aplicarPayload(localRotMudada, remotoRotNova);
ok('rotina remota com ultimaEm mais recente vence', r.rotinas[0].nome === 'Remota', r.rotinas[0]);

const localRotMaisNova = { memoria: [], rotinas: [rotinaRemota(1, { nome: 'Local', ultimaEm: AGORA - 100 })] };
r = A.aplicarPayload(localRotMaisNova, remotoRotNova);
ok('rotina local com ultimaEm mais recente fica', r.rotinas[0].nome === 'Local' && r.alterou === false, r);

const localRotEmpate = { memoria: [], rotinas: [rotinaRemota(1, { nome: 'Local', ultimaEm: AGORA - 100 })] };
const remotoRotEmpate = payload({ rotinas: [rotinaRemota(1, { nome: 'Remota', ultimaEm: AGORA - 100 })] });
r = A.aplicarPayload(localRotEmpate, remotoRotEmpate);
ok('rotina com mesma ultimaEm e conteúdo diferente vira conflito', r.resumo.conflitos === 1 && r.conflitos[0].tipo === 'rotina' && r.rotinas[0].nome === 'Local', r);

/* 5. Idempotência: aplicar de novo o mesmo payload não muda o resultado. */
const localIdem = { memoria: [notaLoja('a', { atualizado: AGORA - 9999 })], rotinas: [rotinaRemota(1)] };
const remotoIdem = payload({ memoria: [notaRemota('a', { texto: 'atualizado', atualizadaEm: AGORA - 10 }), notaRemota('b')], rotinas: [rotinaRemota(1, { ultimaEm: AGORA - 10 }), rotinaRemota(3)] });
const primeira = A.aplicarPayload(localIdem, remotoIdem);
const segunda = A.aplicarPayload({ memoria: primeira.memoria, rotinas: primeira.rotinas }, remotoIdem);
ok('primeira aplicação altera', primeira.alterou === true, primeira.resumo);
ok('segunda aplicação é idempotente', segunda.alterou === false && JSON.stringify(segunda.memoria) === JSON.stringify(primeira.memoria) && JSON.stringify(segunda.rotinas) === JSON.stringify(primeira.rotinas), segunda.resumo);
ok('segunda aplicação não cria conflito', segunda.resumo.conflitos === 0, segunda.conflitos);

/* 6. Integração com envelope assinado do sync_pacote. */
const pacote = S.criarPacote({
  origem: 'celular', destino: 'pc', id: 'sync-1',
  emitidoEm: new Date(AGORA - 1000).toISOString(),
  memoria: [{ id: 'm1', titulo: 'Motor', texto: 'Corpo' }],
  rotinas: [{ id: 4, nome: 'Acordar', hora: 7, minuto: 0, dias: [1], passos: [{ tipo: 'falar', texto: 'Bom dia' }] }]
}, SEGREDO);
r = A.aplicarEnvelope(pacote, SEGREDO, { memoria: [], rotinas: [] }, { agora: AGORA, origem: 'celular', destino: 'pc' });
ok('envelope válido é verificado e aplicado', r.ok === true && r.memoria[0].id === 'm1' && r.rotinas[0].id === 4 && r.payload.id === 'sync-1', r);
const pacoteAdulterado = clone(pacote);
pacoteAdulterado.payload.memoria[0].texto = 'trocado';
r = A.aplicarEnvelope(pacoteAdulterado, SEGREDO, { memoria: [], rotinas: [] }, { agora: AGORA });
ok('envelope adulterado é recusado antes de aplicar', r.ok === false && r.codigo === 'assinatura' && r.memoria.length === 0, r);
r = A.aplicarEnvelope(pacote, 'outro-segredo-123456', { memoria: [], rotinas: [] }, { agora: AGORA });
ok('envelope com segredo errado é recusado', r.ok === false && r.codigo === 'assinatura', r);
r = A.aplicarEnvelope(pacote, SEGREDO, { memoria: [], rotinas: [] }, { agora: AGORA + 10 * 60 * 1000 });
ok('envelope expirado é recusado', r.ok === false && r.codigo === 'expirado', r);

/* 7. Paridade JS ↔ Dart: mesmos nomes de campos no payload do pacote. */
const payloadNormalizado = S.criarPayload({
  origem: 'pc', destino: 'celular',
  memoria: [{ id: 'x', titulo: 'T', texto: 'Oi' }], rotinas: []
});
r = A.aplicarPayload({ memoria: [], rotinas: [] }, payloadNormalizado);
ok('payload criado pelo sync_pacote é aceito direto', r.ok === true && r.memoria[0].atualizadaEm === 0 && r.resumo.memoria.adicionadas === 1, r);

if (falhas) { console.log('\n' + falhas + ' falha(s).'); process.exit(1); }
console.log('\nAplicação do sync (jarvis-sync/1): ' + total + ' verificações aprovadas.');

'use strict';
/* Lições na sincronização: pacote opcional/retrocompatível e conciliação. */
const S = require('../sync_pacote.js');
const A = require('../sync_aplicar.js');
const L = require('../licoes_app.js');

let falhas = 0, total = 0;
function ok(nome, cond, det) {
  total++;
  if (cond) console.log('OK: ' + nome);
  else { falhas++; console.log('FALHA: ' + nome + (det !== undefined ? ' -> ' + JSON.stringify(det) : '')); }
}

const AGORA = Date.parse('2026-12-27T12:00:00.000Z');
const SEGREDO = 'segredo-de-teste-licoes-sync-0123456789abcdef';
const PADROES = [
  { tipo: 'clicar', alvo: 'Chat', confirmacao: 'Mensagens' },
  { tipo: 'tocar', alvo: 'Campo de mensagem', confirmacao: 'Digite uma mensagem' }
];
function licao(extra) {
  return Object.assign({
    pacote: 'com.whatsapp', objetivo: 'Enviar mensagem para mãe',
    passos: PADROES, vezes: 1, criadaEm: AGORA - 10000, ultimaEm: AGORA
  }, extra || {});
}
function payload(extra) {
  return Object.assign({
    protocolo: 'jarvis-sync/1', versao: 1, id: 'sync-licoes',
    emitidoEm: new Date(AGORA).toISOString(), origem: 'celular', destino: 'pc',
    memoria: [], rotinas: []
  }, extra || {});
}
function dadosPacote(extra) {
  return Object.assign({
    id: 'sync-licoes', emitidoEm: new Date(AGORA).toISOString(),
    origem: 'celular', destino: 'pc', memoria: [], rotinas: []
  }, extra || {});
}
function local(licoes) {
  return { memoria: [], rotinas: [], licoes: licoes || [] };
}
function zeros() {
  return { adicionadas: 0, atualizadas: 0, mantidas: 0, iguais: 0, conflitos: 0 };
}

/* 1. Pacote: campo licoes é opcional e retrocompatível. */
let p = S.validarPayload(payload());
ok('payload sem licoes continua válido e sem o campo',
  p.ok === true && !Object.prototype.hasOwnProperty.call(p.payload, 'licoes'), p);
const envelopeAntigo = {
  protocolo: S.PROTOCOLO, payload: p.payload,
  assinatura: S.assinarPayload(p.payload, SEGREDO)
};
let v = S.verificarPacote(envelopeAntigo, SEGREDO, { agora: AGORA });
ok('assinatura antiga (sem licoes) continua conferindo',
  v.ok === true && v.resumo.licoes === 0 &&
  !Object.prototype.hasOwnProperty.call(v.payload, 'licoes'), v);

p = S.validarPayload(payload({ licoes: [licao()] }));
ok('payload com licoes normaliza a lição e mantém o campo',
  p.ok === true && Array.isArray(p.payload.licoes) && p.payload.licoes.length === 1 &&
  p.payload.licoes[0].pacote === 'com.whatsapp' &&
  p.payload.licoes[0].vezes === 1 && p.payload.licoes[0].ultimaEm === AGORA &&
  /^licao-[0-9a-f]{8}$/.test(p.payload.licoes[0].id), p.payload.licoes);
ok('licoes entram na assinatura (muda o HMAC)',
  S.assinarPayload(p.payload, SEGREDO) !== S.assinarPayload(envelopeAntigo.payload, SEGREDO));

const pacoteNovo = S.criarPacote(dadosPacote({ licoes: [licao()] }), SEGREDO);
v = S.verificarPacote(pacoteNovo, SEGREDO, { agora: AGORA });
ok('criarPacote + verificarPacote com licoes dá resumo 1',
  v.ok === true && v.payload.licoes.length === 1 && v.resumo.licoes === 1, v.resumo);

const adulterado = JSON.parse(JSON.stringify(pacoteNovo));
adulterado.payload.licoes[0].objetivo = 'Outro objetivo qualquer';
v = S.verificarPacote(adulterado, SEGREDO, { agora: AGORA });
ok('lição adulterada no envelope quebra a assinatura',
  v.ok === false && v.codigo === 'assinatura', v.codigo);

const semLicoes = S.criarPacote(dadosPacote(), SEGREDO);
ok('criarPacote sem licoes não adiciona o campo',
  !Object.prototype.hasOwnProperty.call(semLicoes.payload, 'licoes'));

ok('payload sem licoes e payload com licoes têm HMAC diferente',
  semLicoes.assinatura !== pacoteNovo.assinatura);

/* 2. Validações de licoes no pacote. */
let r = S.validarPayload(payload({ licoes: 'x' }));
ok('licoes que não é lista é recusado', r.ok === false && r.codigo === 'payload', r);
r = S.validarPayload(payload({ licoes: [licao({ pacote: 'com.nu.production' })] }));
ok('lição de app bloqueado é recusada no pacote', r.ok === false && r.codigo === 'payload', r);
r = S.validarPayload(payload({ licoes: [licao({ passos: [{ tipo: 'clicar', alvo: 'Campo de senha', confirmacao: 'ok' }] })] }));
ok('lição com segredo é recusada no pacote', r.ok === false && r.codigo === 'payload', r);
r = S.validarPayload(payload({ licoes: [licao(), licao()] }));
ok('lição repetida é recusada no pacote', r.ok === false && r.codigo === 'payload' && /repetida/i.test(r.erro), r);
r = S.validarPayload(payload({ licoes: [licao({ passos: [] })] }));
ok('lição sem passos é recusada no pacote', r.ok === false && r.codigo === 'payload', r);
const muitas = [];
for (let i = 0; i < S.MAX_LICOES + 1; i++) muitas.push(licao({ objetivo: 'Objetivo número ' + i }));
r = S.validarPayload(payload({ licoes: muitas }));
ok('pacote com mais de 200 lições é recusado por limite', r.ok === false && r.codigo === 'limite', { codigo: r.codigo, erro: r.erro });

/* 3. Conciliação: adicionar, manter, igual, atualizar e mesclar contagens. */
r = A.aplicarPayload(local([]), payload({ licoes: [licao()] }));
ok('lição remota nova entra na lista e altera',
  r.ok === true && r.licoes.length === 1 &&
  r.licoes[0].objetivo === 'Enviar mensagem para mãe' &&
  r.resumo.licoes.adicionadas === 1 && r.resumo.licoes.atualizadas === 0 &&
  r.alterou === true, r.resumo);

r = A.aplicarPayload(local([licao({ objetivo: 'Lição só local' })]), payload({ licoes: [] }));
ok('lição só local é mantida e não altera',
  r.ok === true && r.licoes.length === 1 && r.licoes[0].objetivo === 'Lição só local' &&
  r.resumo.licoes.mantidas === 1 && r.resumo.licoes.adicionadas === 0 &&
  r.resumo.licoes.atualizadas === 0 && r.alterou === false, r.resumo);

r = A.aplicarPayload(local([licao()]), payload({ licoes: [licao()] }));
ok('lição igual nos dois lados fica como está e não altera',
  r.ok === true && r.licoes.length === 1 &&
  r.resumo.licoes.iguais === 1 && r.resumo.licoes.atualizadas === 0 &&
  r.alterou === false, r.resumo);

const passosNovos = [{ tipo: 'clicar', alvo: 'Conversa', confirmacao: 'Aberta' }];
r = A.aplicarPayload(
  local([licao({ ultimaEm: AGORA - 5000 })]),
  payload({ licoes: [licao({ passos: passosNovos, ultimaEm: AGORA })] })
);
ok('lição remota mais recente atualiza os passos',
  r.ok === true && r.licoes[0].passos[0].alvo === 'Conversa' &&
  r.resumo.licoes.atualizadas === 1 && r.resumo.licoes.iguais === 0 &&
  r.alterou === true, r.resumo);

r = A.aplicarPayload(
  local([licao({ passos: passosNovos, ultimaEm: AGORA })]),
  payload({ licoes: [licao({ ultimaEm: AGORA - 5000 })] })
);
ok('lição local mais recente fica com os passos locais',
  r.ok === true && r.licoes[0].passos[0].alvo === 'Conversa' &&
  r.resumo.licoes.iguais === 1 && r.alterou === false, r.resumo);

r = A.aplicarPayload(
  local([licao({ vezes: 1, criadaEm: AGORA - 5000, ultimaEm: AGORA - 1000 })]),
  payload({ licoes: [licao({ vezes: 3, criadaEm: AGORA - 4000, ultimaEm: AGORA })] })
);
ok('mescla fica com maior vezes, menor criadaEm e passos da mais recente',
  r.ok === true && r.licoes.length === 1 && r.licoes[0].vezes === 3 &&
  r.licoes[0].criadaEm === AGORA - 5000 && r.licoes[0].ultimaEm === AGORA &&
  r.resumo.licoes.atualizadas === 1 && r.alterou === true, r.licoes[0]);

/* 4. Empate com passos diferentes: conflito preserva local; opção remota vence. */
const passosLocais = [{ tipo: 'clicar', alvo: 'Chat local', confirmacao: 'ok' }];
const passosRemotos = [{ tipo: 'clicar', alvo: 'Chat remoto', confirmacao: 'ok' }];
const localEmpate = licao({ passos: passosLocais, ultimaEm: AGORA });
const remotoEmpate = licao({ passos: passosRemotos, ultimaEm: AGORA });
r = A.aplicarPayload(local([localEmpate]), payload({ licoes: [remotoEmpate] }));
ok('empate com passos diferentes vira conflito e preserva o local',
  r.ok === true && r.licoes[0].passos[0].alvo === 'Chat local' &&
  r.resumo.licoes.conflitos === 1 && r.resumo.licoes.atualizadas === 0 &&
  r.resumo.conflitos === 1 && r.conflitos.length === 1 &&
  r.conflitos[0].tipo === 'licao' &&
  /mesma última vez/.test(r.conflitos[0].motivo), r.conflitos);
r = A.aplicarPayload(local([localEmpate]), payload({ licoes: [remotoEmpate] }), { preferirRemotoEmEmpate: true });
ok('com preferirRemotoEmEmpate o remoto vence no empate de lição',
  r.ok === true && r.licoes[0].passos[0].alvo === 'Chat remoto' &&
  r.resumo.licoes.conflitos === 0 && r.resumo.licoes.atualizadas === 1 &&
  r.resumo.conflitos === 0 && r.alterou === true, r.resumo);

/* 5. Recusas na aplicação e idempotência. */
r = A.aplicarPayload(local([licao()]), payload({ licoes: [licao(), licao()] }));
ok('lição remota repetida é recusada na aplicação', r.ok === false && r.codigo === 'payload', r);
r = A.aplicarPayload(local([licao()]), payload({ licoes: [licao({ pacote: 'com.nu.production' })] }));
ok('lição remota de app bloqueado é recusada na aplicação', r.ok === false && r.codigo === 'payload', r);
r = A.aplicarPayload(local([licao()]), payload({ licoes: [licao({ passos: [{ tipo: 'clicar', alvo: 'Campo de senha', confirmacao: 'ok' }] })] }));
ok('lição remota com segredo é recusada na aplicação', r.ok === false && r.codigo === 'payload', r);
r = A.aplicarPayload(local([licao({ pacote: 'com.nu.production' })]), payload({ licoes: [] }));
ok('estado local com lição bloqueada é recusado', r.ok === false && r.codigo === 'payload', r);
r = A.aplicarPayload(local([]), payload({ licoes: 'x' }));
ok('licoes remota não-lista é recusada na aplicação', r.ok === false && r.codigo === 'payload', r);
r = A.aplicarPayload(local([]), payload({ licoes: muitas }));
ok('mais de 200 lições remotas é recusado por limite na aplicação', r.ok === false && r.codigo === 'limite', r.codigo);

const primeira = A.aplicarPayload(local([]), payload({ licoes: [licao()] }));
const segunda = A.aplicarPayload(
  { memoria: primeira.memoria, rotinas: primeira.rotinas, licoes: primeira.licoes },
  payload({ licoes: [licao()] })
);
ok('segunda aplicação das mesmas lições é idempotente',
  primeira.ok === true && segunda.ok === true && segunda.alterou === false &&
  segunda.resumo.licoes.iguais === 1 && segunda.resumo.licoes.adicionadas === 0 &&
  JSON.stringify(segunda.licoes) === JSON.stringify(primeira.licoes), segunda.resumo);

let rv = A.aplicarPayload(local([]), payload());
ok('payload antigo sem licoes zera contagens e devolve lista vazia',
  rv.ok === true && Array.isArray(rv.licoes) && rv.licoes.length === 0 &&
  JSON.stringify(rv.resumo.licoes) === JSON.stringify(zeros()) && rv.alterou === false, rv.resumo);

/* 6. Integração real: criarPacote -> aplicarEnvelope. */
const env = S.criarPacote(dadosPacote({ licoes: [licao({ objetivo: 'Abrir conversa nova' })] }), SEGREDO);
r = A.aplicarEnvelope(env, SEGREDO, local([]), { agora: AGORA });
ok('aplicarEnvelope aceita pacote com licoes e aplica',
  r.ok === true && r.licoes.length === 1 &&
  r.licoes[0].objetivo === 'Abrir conversa nova' &&
  r.resumo.licoes.adicionadas === 1 && r.payload.licoes.length === 1, r.resumo);

r = A.aplicarEnvelope(envelopeAntigo, SEGREDO, local([]), { agora: AGORA });
ok('aplicarEnvelope aceita envelope antigo sem licoes',
  r.ok === true && r.licoes.length === 0 &&
  r.resumo.licoes.adicionadas === 0 && r.alterou === false, r.resumo);

// A saída do JS deixa claro o formato de lição usado pelo app.
ok('lição normalizada do sync preserva os campos do app',
  ['id', 'pacote', 'objetivo', 'chave', 'passos', 'vezes', 'criadaEm', 'ultimaEm']
    .every(function (k) { return Object.prototype.hasOwnProperty.call(primeira.licoes[0], k); }), primeira.licoes[0]);

if (falhas) { console.log('\n' + falhas + ' falha(s).'); process.exit(1); }
console.log('\nLições na sincronização: ' + total + ' verificações aprovadas.');

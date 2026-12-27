'use strict';
const S = require('../sync_pc.js');
const SYNC = require('../sync_pacote.js');
let falhas = 0, total = 0;
function ok(n, c, d) { total++; if (c) console.log('OK: ' + n); else { falhas++; console.log('FALHA: ' + n + (d !== undefined ? ' -> ' + JSON.stringify(d) : '')); } }

const SEGREDO = 'token-de-pareamento-teste';
const registro = { token: SEGREDO, ip: '192.168.0.10', porta: 47600, impressao: '' };

ok('módulo exporta as funções esperadas', typeof S.sincronizarComCelular === 'function' && typeof S.montarPacoteLocal === 'function' && typeof S.segredoDePareamento === 'function');
ok('segredo derivado do token', S.segredoDePareamento(registro) === SEGREDO);
ok('segredo vazio quando não há token', S.segredoDePareamento({}) === '');

const pacote = S.montarPacoteLocal({ memoria: [{ id: 'n1', titulo: 'Nota', texto: 'oi' }], rotinas: [] }, SEGREDO);
ok('pacote local tem protocolo e assinatura', pacote.protocolo === 'jarvis-sync/1' && /^[0-9a-f]{64}$/.test(pacote.assinatura));
ok('pacote local marca origem pc', pacote.payload.origem === 'pc' && pacote.payload.destino === 'celular');

// Verificação round-trip com sync_pacote.
const verificado = SYNC.verificarPacote(pacote, SEGREDO, { validarTempo: false });
ok('pacote local verifica com o mesmo segredo', verificado.ok === true);

// Conciliação com estado local (sync_aplicar.js) e exportação.
ok('módulo exporta conciliarPayloadLocal', typeof S.conciliarPayloadLocal === 'function');
const local = { memoria: [{ id: 'n1', titulo: 'Nota', texto: 'oi' }], rotinas: [] };
const conciliado = S.conciliarPayloadLocal(local, pacote.payload);
ok('payload do PC concilia com nota local igual', conciliado.ok === true && conciliado.resumo.memoria.iguais === 1 && conciliado.alterou === false, conciliado.resumo);
const localNovo = S.conciliarPayloadLocal({ memoria: [], rotinas: [] }, pacote.payload);
ok('payload do PC entra em estado local vazio', localNovo.ok === true && localNovo.memoria.length === 1 && localNovo.alterou === true, localNovo.resumo);
ok('conciliação recusa payload com protocolo errado', S.conciliarPayloadLocal(local, { protocolo: 'x', versao: 1, memoria: [], rotinas: [] }).ok === false);

if (falhas) { console.log('\\n' + falhas + ' falha(s).'); process.exit(1); }
console.log('\\nSync PC: ' + total + ' verificações aprovadas.');

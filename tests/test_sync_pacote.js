'use strict';
/* Sincronização memória/rotinas: payload, assinatura HMAC-SHA256, prazo e repetição.
 * Sem rede e sem Flutter; a assinatura é conferida contra o crypto do Node. */
const crypto = require('crypto');
const S = require('../sync_pacote.js');
let falhas = 0, total = 0;
function ok(n, c, d) { total++; if (c) console.log('OK: ' + n); else { falhas++; console.log('FALHA: ' + n + (d !== undefined ? ' -> ' + JSON.stringify(d) : '')); } }
function erroDe(fn) { try { fn(); return null; } catch (e) { return e; } }
function clone(x) { return JSON.parse(JSON.stringify(x)); }

const SEGREDO = 'chave-de-teste-do-pareamento-0123456789abcdef';
const AGORA = Date.parse('2026-12-26T12:00:00.000Z');

function nota(extra) {
  return Object.assign({
    id: 'md-1', titulo: 'Motor', texto: 'Corpo da nota', tema: 'projetos',
    tags: ['ia', ' motor ', 'ia'], importancia: 2,
    criadaEm: AGORA - 10000, atualizadaEm: AGORA - 5000, usos: 3,
    caminho: 'Notas/Motor.md', hashSincronizado: '0123456789abcdef',
    extras: { fonte: 'teste' }
  }, extra || {});
}
function rotina(extra) {
  return Object.assign({
    id: 1, nome: 'Boa noite', hora: 22, minuto: 30, dias: [5, 1, 5], ativa: true,
    ultimaEm: null, passos: [{ tipo: 'falar', texto: 'Boa noite' }, { tipo: 'musica', texto: 'pausar música' }]
  }, extra || {});
}
function dados(extra) {
  return Object.assign({
    id: 'sync-1', emitidoEm: new Date(AGORA - 60000).toISOString(),
    origem: 'celular', destino: 'pc', memoria: [nota()], rotinas: [rotina()]
  }, extra || {});
}
function envelopeCru(payload) {
  return { protocolo: S.PROTOCOLO, payload: payload, assinatura: S.assinarPayload(payload, SEGREDO) };
}

/* 1. JSON canônico e HMAC-SHA256. */
ok('canonizar ordena chaves e preserva ordem de listas',
  S.canonizar({ b: 1, a: { d: 2, c: [{ z: 1, y: 2 }] } }) === '{"a":{"c":[{"y":2,"z":1}],"d":2},"b":1}');
ok('canonizar ignora ordem de entrada', S.canonizar({ a: 1, b: 2 }) === S.canonizar({ b: 2, a: 1 }));
ok('canonizar recusa número inválido', erroDe(() => S.canonizar({ a: NaN })) !== null);
ok('HMAC-SHA256 confere com vetor conhecido',
  S.hmacSha256Hex('key', 'The quick brown fox jumps over the lazy dog') ===
  'f7bc83f430538424b13298e6aa6fb143ef4d59a14946175997479dbc2d1a3cd8');
ok('HMAC-SHA256 com acento e emoji confere com o Node',
  S.hmacSha256Hex('chave ção 🔑', 'mensagem ção 🌙 — fim') ===
  crypto.createHmac('sha256', Buffer.from('chave ção 🔑', 'utf8')).update('mensagem ção 🌙 — fim', 'utf8').digest('hex'));
ok('HMAC-SHA256 com chave longa (mais de 64 bytes) confere com o Node',
  S.hmacSha256Hex('x'.repeat(100), 'texto') ===
  crypto.createHmac('sha256', Buffer.from('x'.repeat(100), 'utf8')).update('texto', 'utf8').digest('hex'));
ok('segredo vazio é recusado no HMAC', (erroDe(() => S.hmacSha256Hex('', 'x')) || {}).codigo === 'segredo');

/* 2. Payload de memória e rotinas. */
const payload = S.criarPayload(dados());
ok('payload tem protocolo e versão', payload.protocolo === 'jarvis-sync/1' && payload.versao === 1);
ok('payload guarda id, origem, destino e emissão', payload.id === 'sync-1' && payload.origem === 'celular' && payload.destino === 'pc' && payload.emitidoEm === new Date(AGORA - 60000).toISOString());
ok('nota é normalizada', payload.memoria[0].id === 'md-1' && payload.memoria[0].titulo === 'Motor' && payload.memoria[0].texto === 'Corpo da nota' && payload.memoria[0].tema === 'projetos');
ok('tags são limpas, sem repetição', JSON.stringify(payload.memoria[0].tags) === JSON.stringify(['ia', 'motor']), payload.memoria[0].tags);
ok('importância, usos e extras preservados', payload.memoria[0].importancia === 2 && payload.memoria[0].usos === 3 && payload.memoria[0].extras.fonte === 'teste');
ok('caminho relativo preservado', payload.memoria[0].caminho === 'Notas/Motor.md');
ok('rotina normalizada com dias ordenados e sem repetição', JSON.stringify(payload.rotinas[0].dias) === JSON.stringify([1, 5]), payload.rotinas[0].dias);
ok('passos da rotina preservados em ordem', payload.rotinas[0].passos.length === 2 && payload.rotinas[0].passos[0].tipo === 'falar' && payload.rotinas[0].passos[1].texto === 'pausar música');
ok('rotina mantém ativa e ultimaEm', payload.rotinas[0].ativa === true && payload.rotinas[0].ultimaEm === null);

const minimo = S.criarPayload({ origem: 'pc', memoria: [{ id: 'n1', titulo: 'Nota', texto: 'oi' }], rotinas: [] });
ok('nota mínima recebe padrões', minimo.memoria[0].tema === 'contextos' && minimo.memoria[0].importancia === 1 && minimo.memoria[0].usos === 0 && minimo.memoria[0].caminho === '' && minimo.memoria[0].hashSincronizado === '' && Array.isArray(minimo.memoria[0].tags));
ok('destino ausente vira vazio', minimo.destino === '');
ok('id e emissão são gerados quando faltam', /^sync-[a-z0-9-]+$/.test(minimo.id) && !isNaN(Date.parse(minimo.emitidoEm)), minimo.id);
ok('listas vazias são aceitas', S.criarPayload({ origem: 'pc', memoria: [], rotinas: [] }).memoria.length === 0);
const rotinaMin = S.criarPayload({ origem: 'pc', rotinas: [{ id: 2, nome: 'Acordar', hora: 7, minuto: 0, passos: [{ tipo: 'abrir_app', texto: 'agenda' }] }] });
ok('rotina mínima recebe padrões', JSON.stringify(rotinaMin.rotinas[0].dias) === '[]' && rotinaMin.rotinas[0].ativa === true && rotinaMin.rotinas[0].ultimaEm === null);
ok('rotina aceita ultimaEm em ISO', S.criarPayload({ origem: 'pc', rotinas: [rotina({ ultimaEm: new Date(AGORA).toISOString() })] }).rotinas[0].ultimaEm === AGORA);
ok('payload com unicode sobrevive à ida e volta', S.criarPayload({ origem: 'pc', memoria: [nota({ titulo: 'Reunião ção 🌙', texto: 'Ação — ok ✅' })], rotinas: [] }).memoria[0].titulo === 'Reunião ção 🌙');

const recusas = [
  ['origem vazia', () => S.criarPayload({ origem: '  ', memoria: [], rotinas: [] }), 'payload'],
  ['nota sem id', () => S.criarPayload({ origem: 'pc', memoria: [nota({ id: '' })] }), 'payload'],
  ['nota com id inválido', () => S.criarPayload({ origem: 'pc', memoria: [nota({ id: 'id com espaço' })] }), 'payload'],
  ['nota sem título', () => S.criarPayload({ origem: 'pc', memoria: [nota({ titulo: '' })] }), 'payload'],
  ['nota com texto não textual', () => S.criarPayload({ origem: 'pc', memoria: [nota({ texto: 123 })] }), 'payload'],
  ['nota com campo desconhecido', () => S.criarPayload({ origem: 'pc', memoria: [nota({ extraProibido: 1 })] }), 'payload'],
  ['importância fora de 0..3', () => S.criarPayload({ origem: 'pc', memoria: [nota({ importancia: 4 })] }), 'payload'],
  ['tags não é lista', () => S.criarPayload({ origem: 'pc', memoria: [nota({ tags: 'ia' })] }), 'payload'],
  ['caminho com ..', () => S.criarPayload({ origem: 'pc', memoria: [nota({ caminho: 'Notas/../fora.md' })] }), 'payload'],
  ['caminho absoluto POSIX', () => S.criarPayload({ origem: 'pc', memoria: [nota({ caminho: '/etc/x.md' })] }), 'payload'],
  ['caminho absoluto Windows', () => S.criarPayload({ origem: 'pc', memoria: [nota({ caminho: 'C:\\x.md' })] }), 'payload'],
  ['caminho sem .md', () => S.criarPayload({ origem: 'pc', memoria: [nota({ caminho: 'Notas/Motor.txt' })] }), 'payload'],
  ['hash de sincronização inválido', () => S.criarPayload({ origem: 'pc', memoria: [nota({ hashSincronizado: 'não-é-hex!' })] }), 'payload'],
  ['notas com id repetido', () => S.criarPayload({ origem: 'pc', memoria: [nota(), nota()] }), 'payload'],
  ['rotina com hora 24', () => S.criarPayload({ origem: 'pc', rotinas: [rotina({ hora: 24 })] }), 'payload'],
  ['rotina com minuto 60', () => S.criarPayload({ origem: 'pc', rotinas: [rotina({ minuto: 60 })] }), 'payload'],
  ['rotina com dia 0', () => S.criarPayload({ origem: 'pc', rotinas: [rotina({ dias: [0] })] }), 'payload'],
  ['rotina com dia 8', () => S.criarPayload({ origem: 'pc', rotinas: [rotina({ dias: [8] })] }), 'payload'],
  ['rotina com passo de tipo desconhecido', () => S.criarPayload({ origem: 'pc', rotinas: [rotina({ passos: [{ tipo: 'voar', texto: 'x' }] })] }), 'payload'],
  ['rotina com passo sem texto', () => S.criarPayload({ origem: 'pc', rotinas: [rotina({ passos: [{ tipo: 'falar', texto: '  ' }] })] }), 'payload'],
  ['rotina com campo desconhecido', () => S.criarPayload({ origem: 'pc', rotinas: [rotina({ gatilho: 'wifi' })] }), 'payload'],
  ['rotinas com id repetido', () => S.criarPayload({ origem: 'pc', rotinas: [rotina(), rotina({ nome: 'Outra' })] }), 'payload'],
  ['dados com campo desconhecido', () => S.criarPayload({ origem: 'pc', memoria: [], rotinas: [], extra: 1 }), 'payload'],
  ['nota com texto acima de 200 KB', () => S.criarPayload({ origem: 'pc', memoria: [nota({ texto: 'a'.repeat(S.LIMITE_TEXTO_NOTA + 1) })], rotinas: [] }), 'limite'],
  ['mais de 500 notas', () => S.criarPayload({ origem: 'pc', memoria: Array.from({ length: S.MAX_MEMORIA + 1 }, (_, i) => ({ id: 'n' + i, titulo: 'N' + i, texto: 'x' })), rotinas: [] }), 'limite'],
  ['mais de 200 rotinas', () => S.criarPayload({ origem: 'pc', rotinas: Array.from({ length: S.MAX_ROTINAS + 1 }, (_, i) => ({ id: i + 1, nome: 'R' + i, hora: 1, minuto: 0, passos: [] })) }), 'limite'],
  ['pacote total acima de 512 KB', () => S.criarPayload({ origem: 'pc', memoria: [nota({ id: 'a', texto: 'a'.repeat(190 * 1024) }), nota({ id: 'b', texto: 'b'.repeat(190 * 1024) }), nota({ id: 'c', texto: 'c'.repeat(190 * 1024) })], rotinas: [] }), 'limite']
];
recusas.forEach(([nome, fn, esperado]) => {
  const e = erroDe(fn);
  ok('recusa ' + nome + ' (' + esperado + ')', e && e.codigo === esperado, e && { codigo: e.codigo, mensagem: e.message });
});

ok('validarPayload aceita payload correto', S.validarPayload(payload).ok === true);
const invalido = clone(payload); invalido.memoria[0].id = 'id com espaço';
const vInvalido = S.validarPayload(invalido);
ok('validarPayload devolve erro sem lançar', vInvalido.ok === false && vInvalido.codigo === 'payload' && /id da nota inválido/.test(vInvalido.erro), vInvalido);

/* 3. Assinatura e envelope. */
const pacote = S.criarPacote(dados(), SEGREDO);
ok('envelope tem protocolo, payload e assinatura', pacote.protocolo === 'jarvis-sync/1' && pacote.payload.id === 'sync-1' && /^[0-9a-f]{64}$/.test(pacote.assinatura));
const canonico = S.canonizar(pacote.payload);
const assinaturaNode = crypto.createHmac('sha256', Buffer.from(SEGREDO, 'utf8')).update(S.PROTOCOLO + '\n' + canonico, 'utf8').digest('hex');
ok('assinatura do módulo é igual à do Node para o payload', pacote.assinatura === assinaturaNode, { modulo: pacote.assinatura, node: assinaturaNode });
ok('ordem das chaves não muda a assinatura', S.assinarPayload(JSON.parse(JSON.stringify(pacote.payload)), SEGREDO) === pacote.assinatura);
const v = S.verificarPacote(pacote, SEGREDO, { agora: AGORA, origem: 'celular', destino: 'pc' });
ok('pacote válido é aceito', v.ok === true && v.payload.id === 'sync-1' && v.payload.memoria.length === 1 && v.payload.rotinas.length === 1, v);
ok('resumo informa as contagens', v.ok && v.resumo.memoria === 1 && v.resumo.rotinas === 1, v.resumo);
ok('verificação aceita JSON ida e volta', S.verificarPacote(JSON.parse(JSON.stringify(pacote)), SEGREDO, { agora: AGORA }).ok === true);

const adulteradoTexto = clone(pacote); adulteradoTexto.payload.memoria[0].texto = 'texto trocado';
ok('texto adulterado derruba a assinatura', S.verificarPacote(adulteradoTexto, SEGREDO, { agora: AGORA }).codigo === 'assinatura');
const adulteradoNota = clone(pacote); adulteradoNota.payload.memoria.push(nota({ id: 'md-2' }));
ok('nota acrescentada derruba a assinatura', S.verificarPacote(adulteradoNota, SEGREDO, { agora: AGORA }).codigo === 'assinatura');
const adulteradoProtocolo = clone(pacote); adulteradoProtocolo.payload.protocolo = 'jarvis-sync/9';
ok('protocolo alterado sem reassinar derruba a assinatura', S.verificarPacote(adulteradoProtocolo, SEGREDO, { agora: AGORA }).codigo === 'assinatura');
const payloadProtocolo = clone(pacote.payload); payloadProtocolo.protocolo = 'jarvis-sync/9';
ok('payload assinado com protocolo errado é recusado na validação', S.verificarPacote(envelopeCru(payloadProtocolo), SEGREDO, { agora: AGORA }).codigo === 'protocolo');
const envelopeProtocolo = clone(pacote); envelopeProtocolo.protocolo = 'jarvis-sync/9';
ok('protocolo do envelope errado é recusado', S.verificarPacote(envelopeProtocolo, SEGREDO, { agora: AGORA }).codigo === 'protocolo');
ok('segredo errado derruba a assinatura', S.verificarPacote(pacote, 'outro-segredo-qualquer-123456', { agora: AGORA }).codigo === 'assinatura');
const assinaturaMaiuscula = clone(pacote); assinaturaMaiuscula.assinatura = assinaturaMaiuscula.assinatura.toUpperCase();
ok('assinatura em maiúsculas é aceita', S.verificarPacote(assinaturaMaiuscula, SEGREDO, { agora: AGORA }).ok === true);
const assinaturaCurta = clone(pacote); assinaturaCurta.assinatura = 'abc';
ok('assinatura malformada é recusada', S.verificarPacote(assinaturaCurta, SEGREDO, { agora: AGORA }).codigo === 'assinatura');
const semAssinatura = clone(pacote); delete semAssinatura.assinatura;
ok('envelope sem assinatura é recusado', S.verificarPacote(semAssinatura, SEGREDO, { agora: AGORA }).codigo === 'assinatura');
const envelopeExtra = clone(pacote); envelopeExtra.extra = 1;
ok('envelope com campo desconhecido é recusado', S.verificarPacote(envelopeExtra, SEGREDO, { agora: AGORA }).codigo === 'payload');
ok('segredo vazio é recusado ao assinar', (erroDe(() => S.assinarPayload(payload, '')) || {}).codigo === 'segredo');
ok('segredo vazio é recusado ao verificar', S.verificarPacote(pacote, '', { agora: AGORA }).codigo === 'segredo');
ok('envelope nulo é recusado sem lançar', S.verificarPacote(null, SEGREDO).ok === false);
ok('payload nulo é recusado', S.verificarPacote({ protocolo: S.PROTOCOLO, payload: null, assinatura: 'a'.repeat(64) }, SEGREDO).codigo === 'payload');

/* Assinatura válida não basta: o conteúdo ainda precisa passar na validação. */
const payloadCru = clone(pacote.payload); payloadCru.campoExtra = true;
const vExtra = S.verificarPacote(envelopeCru(payloadCru), SEGREDO, { agora: AGORA });
ok('payload assinado com campo extra é recusado na validação', vExtra.codigo === 'payload' && /Campo desconhecido/.test(vExtra.erro), vExtra);
const payloadVersao = clone(pacote.payload); payloadVersao.versao = 2;
ok('payload assinado com versão 2 é recusado', S.verificarPacote(envelopeCru(payloadVersao), SEGREDO, { agora: AGORA }).codigo === 'versao');
const payloadRotina = clone(pacote.payload); payloadRotina.rotinas[0].hora = 99;
const vRotina = S.verificarPacote(envelopeCru(payloadRotina), SEGREDO, { agora: AGORA });
ok('payload assinado com rotina inválida é recusado', vRotina.codigo === 'payload' && /hora/.test(vRotina.erro), vRotina);
const payloadNotaDup = clone(pacote.payload); payloadNotaDup.memoria.push(clone(payloadNotaDup.memoria[0]));
ok('payload assinado com nota repetida é recusado', S.verificarPacote(envelopeCru(payloadNotaDup), SEGREDO, { agora: AGORA }).codigo === 'payload');

/* 4. Prazo, origem/destino e repetição. */
const velho = S.criarPacote(dados({ emitidoEm: new Date(AGORA - 10 * 60 * 1000).toISOString() }), SEGREDO);
ok('pacote de 10 min atrás expira no padrão de 5 min', S.verificarPacote(velho, SEGREDO, { agora: AGORA }).codigo === 'expirado');
ok('validade maior aceita pacote de 10 min', S.verificarPacote(velho, SEGREDO, { agora: AGORA, validadeMs: 15 * 60 * 1000 }).ok === true);
ok('validarTempo:false aceita pacote antigo', S.verificarPacote(velho, SEGREDO, { agora: AGORA, validarTempo: false }).ok === true);
const futuro = S.criarPacote(dados({ emitidoEm: new Date(AGORA + 5 * 60 * 1000).toISOString() }), SEGREDO);
ok('pacote 5 min no futuro é recusado', S.verificarPacote(futuro, SEGREDO, { agora: AGORA }).codigo === 'futuro');
ok('tolerância de futuro maior aceita o pacote', S.verificarPacote(futuro, SEGREDO, { agora: AGORA, toleranciaFuturoMs: 10 * 60 * 1000 }).ok === true);
const recente = S.criarPacote(dados({ emitidoEm: new Date(AGORA - 60 * 1000).toISOString() }), SEGREDO);
ok('pacote de 1 min atrás é aceito', S.verificarPacote(recente, SEGREDO, { agora: AGORA }).ok === true);

ok('origem esperada igual é aceita', S.verificarPacote(pacote, SEGREDO, { agora: AGORA, origem: 'celular' }).ok === true);
ok('origem diferente é recusada', S.verificarPacote(pacote, SEGREDO, { agora: AGORA, origem: 'tablet' }).codigo === 'origem');
ok('destino esperado igual é aceito', S.verificarPacote(pacote, SEGREDO, { agora: AGORA, destino: 'pc' }).ok === true);
ok('destino diferente é recusado', S.verificarPacote(pacote, SEGREDO, { agora: AGORA, destino: 'outro-pc' }).codigo === 'destino');
const semDestino = S.criarPacote(dados({ destino: '' }), SEGREDO);
ok('destino vazio não passa quando se espera um aparelho', S.verificarPacote(semDestino, SEGREDO, { agora: AGORA, destino: 'pc' }).codigo === 'destino');

const vistos = new Set();
const opcoesReplay = { agora: AGORA, idUsado: (id) => vistos.has(id) };
const v1 = S.verificarPacote(pacote, SEGREDO, opcoesReplay);
if (v1.ok) vistos.add(v1.payload.id);
const v2 = S.verificarPacote(pacote, SEGREDO, opcoesReplay);
ok('primeiro pacote passa e é marcado como visto', v1.ok === true && vistos.has('sync-1'));
ok('segundo pacote com mesmo id é recusado como repetido', v2.ok === false && v2.codigo === 'repetido', v2);
const vistosRuins = new Set();
const vRuim = S.verificarPacote(adulteradoTexto, SEGREDO, { agora: AGORA, idUsado: (id) => vistosRuins.has(id) });
ok('id não é marcado quando a assinatura falha', vRuim.codigo === 'assinatura' && vistosRuins.size === 0);
const vistosExpirados = new Set();
const vExp = S.verificarPacote(velho, SEGREDO, { agora: AGORA, idUsado: (id) => vistosExpirados.has(id) });
ok('id não é consultado quando o pacote expirou', vExp.codigo === 'expirado' && vistosExpirados.size === 0);

if (falhas) { console.log('\n' + falhas + ' falha(s).'); process.exit(1); }
console.log('\nSincronização (payload/assinatura): ' + total + ' verificações aprovadas.');

'use strict';
/* Catálogo de skills: validação, busca, revisão e conferência de SHA-256. */
const crypto = require('crypto');
const C = require('../skills_catalogo.js');
const S = require('../sync_pacote.js');

let falhas = 0, total = 0;
function ok(nome, cond, det) {
  total++;
  if (cond) console.log('OK: ' + nome);
  else { falhas++; console.log('FALHA: ' + nome + (det !== undefined ? ' -> ' + JSON.stringify(det) : '')); }
}

const CONTEUDO = '---\nnome: Revisar texto\ndescricao: Corrige textos.\ngatilhos: revisar texto, corrigir\n---\n\n1. Leia o texto inteiro.\n2. Corrija ortografia e concordância.\n';
const HASH = crypto.createHash('sha256').update(CONTEUDO, 'utf8').digest('hex');
const TAM = Buffer.byteLength(CONTEUDO, 'utf8');
const HASH_EMOJI = crypto.createHash('sha256').update('olá 😀', 'utf8').digest('hex');

function entrada(extra) {
  return Object.assign({
    id: 'revisar-texto', nome: 'Revisar texto',
    descricao: 'Corrige e encurta textos sem mudar o sentido.',
    url: 'https://skills.exemplo.local/skills/revisar-texto/SKILL.md',
    hash: HASH, tamanho: TAM, tags: ['texto', 'revisão']
  }, extra || {});
}
function catalogo(skills) {
  return { protocolo: 'jarvis-skills/1', skills: skills || [entrada()] };
}

/* 1. SHA-256 e tamanho em UTF-8 iguais ao Node. */
ok('sha256Hex de texto simples confere com o crypto', S.sha256Hex('abc') === 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad', S.sha256Hex('abc'));
ok('sha256Hex com acento e emoji confere com o crypto', S.sha256Hex('olá 😀') === HASH_EMOJI, S.sha256Hex('olá 😀'));
ok('bytesUtf8 conta bytes e não caracteres', S.bytesUtf8('olá 😀').length === Buffer.byteLength('olá 😀', 'utf8'), S.bytesUtf8('olá 😀').length);

/* 2. Validação do catálogo. */
let c = C.validarCatalogo(catalogo());
ok('catálogo válido é aceito', c.ok === true && c.entradas.length === 1 && c.entradas[0].id === 'revisar-texto', c);
ok('hash em maiúsculas é normalizado', C.validarCatalogo(catalogo([entrada({ hash: HASH.toUpperCase() })])).entradas[0].hash === HASH);
ok('tags repetidas são removidas', C.validarCatalogo(catalogo([entrada({ tags: ['texto', 'texto', ' '] })])).entradas[0].tags.length === 1);
ok('protocolo ausente é aceito', C.validarCatalogo({ skills: [entrada()] }).ok === true);
ok('raras: campo desconhecido é ignorado', C.validarCatalogo(catalogo([entrada({ extra: 1 })])).ok === true);

ok('catálogo nulo é recusado', C.validarCatalogo(null).ok === false);
ok('protocolo errado é recusado', C.validarCatalogo({ protocolo: 'x', skills: [] }).codigo === 'protocolo', C.validarCatalogo({ protocolo: 'x', skills: [] }));
ok('catálogo sem skills é recusado', C.validarCatalogo({}).ok === false);
ok('catálogo acima de 200 entradas é recusado', C.validarCatalogo({ skills: Array.from({ length: 201 }) }).codigo === 'limite');
ok('id repetido é recusado', C.validarCatalogo(catalogo([entrada(), entrada()])).codigo === 'repetida');
ok('id com caractere inválido é recusado', C.validarCatalogo(catalogo([entrada({ id: 'a b' })])).ok === false);
ok('nome vazio é recusado', C.validarCatalogo(catalogo([entrada({ nome: '  ' })])).ok === false);
ok('nome com caractere de controle é recusado', C.validarCatalogo(catalogo([entrada({ nome: 'Oi\u0000' })])).ok === false);
ok('descrição não texto é recusada', C.validarCatalogo(catalogo([entrada({ descricao: 3 })])).ok === false);
ok('url http é aceita', C.validarCatalogo(catalogo([entrada({ url: 'http://exemplo.local/skill.md' })])).ok === true);
ok('url ftp é recusada', C.validarCatalogo(catalogo([entrada({ url: 'ftp://exemplo.local/skill.md' })])).ok === false);
ok('url com usuário e senha é recusada', C.validarCatalogo(catalogo([entrada({ url: 'https://eu:segredo@exemplo.local/s.md' })])).ok === false);
ok('url com espaço é recusada', C.validarCatalogo(catalogo([entrada({ url: 'https://exemplo.local/a b.md' })])).ok === false);
ok('hash ausente é recusado com código hash', C.validarCatalogo(catalogo([entrada({ hash: '' })])).codigo === 'hash');
ok('hash curto é recusado', C.validarCatalogo(catalogo([entrada({ hash: 'abc' })])).codigo === 'hash');
ok('tamanho zero é recusado com código tamanho', C.validarCatalogo(catalogo([entrada({ tamanho: 0 })])).codigo === 'tamanho');
ok('tamanho fracionário é recusado', C.validarCatalogo(catalogo([entrada({ tamanho: 1.5 })])).codigo === 'tamanho');
ok('tamanho acima do limite é recusado', C.validarCatalogo(catalogo([entrada({ tamanho: C.LIMITE_CONTEUDO_BYTES + 1 })])).codigo === 'limite');
ok('tags não lista são recusadas', C.validarCatalogo(catalogo([entrada({ tags: 'texto' })])).ok === false);
ok('tags acima de 10 são recusadas', C.validarCatalogo(catalogo([entrada({ tags: Array.from({ length: 11 }, (_, i) => 't' + i) })])).codigo === 'limite');
ok('tag acima de 30 caracteres é recusada', C.validarCatalogo(catalogo([entrada({ tags: ['x'.repeat(31)] })])).codigo === 'limite');

/* 3. Busca. */
const varias = [
  entrada({ id: 'revisar-texto', nome: 'Revisar texto', descricao: 'Corrige textos.', tags: ['revisão', 'texto'] }),
  entrada({ id: 'fechar-mes', nome: 'Fechar mês', descricao: 'Conferir contas do mês.', tags: ['financas'], hash: HASH, tamanho: TAM }),
  entrada({ id: 'resumo-reuniao', nome: 'Resumo de reunião', descricao: 'Gera ata curta.', tags: ['trabalho'], hash: HASH, tamanho: TAM })
];
const cats = C.validarCatalogo({ skills: varias }).entradas;
let b = C.buscarNoCatalogo(cats, 'revisao');
ok('busca ignora acento e acha pela tag', b.length >= 1 && b[0].id === 'revisar-texto', b.map((x) => x.id));
b = C.buscarNoCatalogo(cats, 'REUNIAO');
ok('busca ignora caixa e acha pelo nome', b.length === 1 && b[0].id === 'resumo-reuniao', b.map((x) => x.id));
b = C.buscarNoCatalogo(cats, 'contas');
ok('busca acha pela descrição', b.length === 1 && b[0].id === 'fechar-mes', b.map((x) => x.id));
b = C.buscarNoCatalogo(cats, 'texto');
ok('id/nome vem antes de descrição', b.length >= 1 && b[0].id === 'revisar-texto', b.map((x) => x.id));
b = C.buscarNoCatalogo(cats, 'nao-existe');
ok('busca sem resultado devolve vazio', Array.isArray(b) && b.length === 0);
b = C.buscarNoCatalogo(cats, '');
ok('busca vazia devolve as primeiras entradas', b.length === 3);
ok('busca respeita o limite', C.buscarNoCatalogo(cats, '', { limite: 2 }).length === 2);
ok('busca com limite zero cai no padrão', C.buscarNoCatalogo(cats, '', { limite: 0 }).length === 3);
ok('busca tolera lista inválida', C.buscarNoCatalogo(null, 'x').length === 0);

/* 4. Conferência de integridade. */
const alvo = cats[0];
let v = C.verificarConteudoSkill(alvo, CONTEUDO);
ok('conteúdo original é verificado', v.ok === true && v.verificado === true && v.hash === HASH && v.tamanho === TAM, v);
ok('conteúdo adulterado com mesmo tamanho falha no hash', C.verificarConteudoSkill(alvo, CONTEUDO.replace('Leia', 'Liia')).codigo === 'hash');
ok('conteúdo adulterado com outro tamanho falha no tamanho', C.verificarConteudoSkill(alvo, CONTEUDO + 'x').codigo === 'tamanho');
ok('tamanho em bytes (emoji) é comparado em bytes', C.verificarConteudoSkill({ hash: HASH_EMOJI, tamanho: Buffer.byteLength('olá 😀', 'utf8') }, 'olá 😀').ok === true);
v = C.verificarConteudoSkill({ nome: 'Sem hash' }, CONTEUDO);
ok('entrada sem hash falha com sem-hash e não é verificada', v.ok === false && v.codigo === 'sem-hash' && v.verificado === false, v);
ok('entrada sem tamanho falha com sem-tamanho', C.verificarConteudoSkill({ hash: HASH }, CONTEUDO).codigo === 'sem-tamanho');
ok('conteúdo não texto é recusado', C.verificarConteudoSkill(alvo, null).codigo === 'conteudo');
ok('conteúdo com byte NUL é recusado', C.verificarConteudoSkill(alvo, 'abc\u0000').codigo === 'conteudo');
ok('conteúdo acima de 64 KB é recusado', C.verificarConteudoSkill({ hash: HASH, tamanho: TAM }, 'a'.repeat(65537)).codigo === 'limite');
ok('entrada inválida é recusada', C.verificarConteudoSkill(null, CONTEUDO).codigo === 'entrada');

/* 5. Revisão e instalação. */
let r = C.revisarHabilidade(alvo, CONTEUDO);
ok('revisão devolve resumo verificado', r.ok === true && r.verificado === true && r.nome === 'Revisar texto' && r.gatilhos.includes('revisão') && r.origem === 'Skills/revisar-texto.md', r);
ok('revisão preserva o conteúdo conferido', r.conteudo === CONTEUDO);
ok('revisão de conteúdo adulterado recusa instalar', C.revisarHabilidade(alvo, CONTEUDO + 'x').ok === false);
ok('revisão de entrada sem hash recusa', C.revisarHabilidade({ id: 'x', nome: 'X', url: 'https://a.local/x.md' }, CONTEUDO).codigo === 'sem-hash');
ok('revisão de Markdown vazio recusa', C.revisarHabilidade(Object.assign({}, alvo, { hash: crypto.createHash('sha256').update('   ').digest('hex'), tamanho: 3 }), '   ').codigo === 'conteudo');

r = C.instalarDoCatalogo(catalogo(), 'revisar-texto', CONTEUDO);
ok('instalar pelo catálogo devolve revisão verificada', r.ok === true && r.verificado === true && r.id === 'revisar-texto', r);
ok('instalar aceita catálogo já validado', C.instalarDoCatalogo(c, 'revisar-texto', CONTEUDO).ok === true);
ok('instalar skill inexistente devolve nao-encontrada', C.instalarDoCatalogo(catalogo(), 'nao-existe', CONTEUDO).codigo === 'nao-encontrada');
ok('instalar com id vazio recusa', C.instalarDoCatalogo(catalogo(), ' ', CONTEUDO).codigo === 'id');
ok('instalar com catálogo inválido recusa', C.instalarDoCatalogo({ skills: 'x' }, 'revisar-texto', CONTEUDO).ok === false);
ok('instalar conteúdo adulterado recusa com hash', C.instalarDoCatalogo(catalogo(), 'revisar-texto', CONTEUDO + 'x').codigo === 'tamanho');
ok('instalar conteúdo adulterado do mesmo tamanho recusa com hash', C.instalarDoCatalogo(catalogo(), 'revisar-texto', CONTEUDO.replace('Leia', 'Liia')).codigo === 'hash');

ok('resumo de revisão cita SHA-256 e destino', /SHA-256 confere/.test(C.textoResumoRevisao(r)) && /Skills\/revisar-texto\.md/.test(C.textoResumoRevisao(r)), C.textoResumoRevisao(r));
const rFalha = C.instalarDoCatalogo(catalogo(), 'revisar-texto', 'conteudo errado');
ok('resumo de falha diz que não foi instalada', /^Não instalada:/.test(C.textoResumoRevisao(rFalha)), C.textoResumoRevisao(rFalha));
ok('resumo tolera valor nulo', C.textoResumoRevisao(null) === 'Nada para revisar.');

if (falhas) { console.log('\n' + falhas + ' falha(s).'); process.exit(1); }
console.log('\nCatálogo de skills: ' + total + ' verificações aprovadas.');

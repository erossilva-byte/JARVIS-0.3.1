const assert = require('assert');
const C = require('../catalogo_vozes_neurais.js');

let n = 0, falhas = 0;
function ok(nome, cond) { n++; if (!cond) { falhas++; console.log('FALHA:', nome); } }

// validarVoz
let r = C.validarVoz({ id: 'v1', nome: 'Voz A', provedor: 'openjarvis', regiao: 'pt-BR', sexo: 'feminino', qualidade: 4, instalada: true, verificado: true });
ok('voz válida', r.ok === true && r.voz.id === 'v1' && r.voz.qualidade === 4);
r = C.validarVoz({ id: '', nome: 'X', provedor: 'p' });
ok('id vazio', r.ok === false);
r = C.validarVoz({ id: 'x', nome: 'X', provedor: 'p', sexo: 'alien' });
ok('sexo inválido', r.ok === false);
r = C.validarVoz({ id: 'x', nome: 'X', provedor: 'p', qualidade: 9 });
ok('qualidade inválida', r.ok === false);
r = C.validarVoz({ id: 'x', nome: 'X', provedor: 'p', url: 'ftp://a.com' });
ok('protocolo inválido', r.ok === false);
r = C.validarVoz({ id: 'x', nome: 'X', provedor: 'p', hash: 'abc' });
ok('hash inválido', r.ok === false);
r = C.validarVoz({ id: 'x', nome: 'X', provedor: 'p', tamanho: -1 });
ok('tamanho negativo', r.ok === false);

// validarCatalogo
const cat = C.validarCatalogo([
  { id: 'a', nome: 'A', provedor: 'openjarvis', qualidade: 5 },
  { id: 'a', nome: 'B', provedor: 'openultron', qualidade: 3 },
  { id: 'b', nome: 'B', provedor: 'fish', qualidade: 2 }
]);
ok('catálogo com duplicado', cat.ok === false && cat.vozes.length === 2);
const cat2 = C.validarCatalogo([
  { id: 'a', nome: 'A', provedor: 'openjarvis', qualidade: 5 },
  { id: 'b', nome: 'B', provedor: 'fish', qualidade: 2 }
]);
ok('catálogo válido', cat2.ok === true && cat2.vozes.length === 2);

// buscar
const vozes = cat2.vozes;
ok('buscar por nome', C.buscar(vozes, 'A').length === 1);
ok('buscar vazio retorna todos', C.buscar(vozes, '').length === 2);
ok('buscar sem acento', C.buscar([{ id: 'x', nome: 'Café', provedor: 'p', qualidade: 1 }], 'cafe').length === 1);

// filtrar
ok('filtrar por provedor', C.filtrar(vozes, { provedor: 'fish' }).length === 1);
ok('filtrar por qualidade', C.filtrar(vozes, { qualidadeMinima: 3 }).length === 1);
ok('filtrar instaladas', C.filtrar([{ id: 'x', nome: 'X', provedor: 'p', instalada: true }, { id: 'y', nome: 'Y', provedor: 'p', instalada: false }], { instaladas: true }).length === 1);

// ordenar
const ord = C.ordenar(vozes, 'qualidade');
ok('ordenar qualidade desc', ord[0].qualidade >= ord[1].qualidade);

// mesclar
const m = C.mesclarCatalogos(
  [{ id: 'a', nome: 'A', provedor: 'openjarvis', qualidade: 3 }],
  [{ id: 'a', nome: 'A2', provedor: 'openjarvis', qualidade: 5 }, { id: 'c', nome: 'C', provedor: 'fish', qualidade: 1 }]
);
ok('mesclar dedup por id', m.length === 2);
ok('mesclar mantém maior qualidade', m.find(x => x.id === 'a').qualidade === 5);

// revisarVoz
const vozComHash = { id: 'h', nome: 'H', provedor: 'p', hash: 'a'.repeat(64) };
let rev = C.revisarVoz(vozComHash, { hashCalculado: 'a'.repeat(64) });
ok('revisar hash confere', rev.ok === true && rev.verificado === true);
rev = C.revisarVoz(vozComHash, { hashCalculado: 'b'.repeat(64) });
ok('revisar hash difere', rev.verificado === false);
const vozSemHash = { id: 's', nome: 'S', provedor: 'p' };
rev = C.revisarVoz(vozSemHash, {});
ok('revisar sem hash', rev.verificado === false);

// serializar / carregar
const ser = C.serializar(vozes);
ok('serializar string', typeof ser === 'string' && ser.indexOf('"vozes"') >= 0);
const car = C.carregar(ser);
ok('carregar roundtrip', Array.isArray(car) && car.length === vozes.length);

// provedores
ok('provedores', Array.isArray(C.provedores(vozes)) && C.provedores(vozes).length >= 1);

// vozesPorProvedor
ok('vozesPorProvedor', C.vozesPorProvedor(vozes, 'fish').length === 1);

// contar
const cont = C.contar(vozes);
ok('contar total', cont.total === 2 && typeof cont.porProvedor === 'object');

// constantes
ok('constantes', C.MAX_VOZES === 200 && Array.isArray(C.PROVEDORES_CONHECIDOS));

console.log('Catálogo vozes neurais: ' + (n - falhas) + '/' + n + ' verificações aprovadas.');
if (falhas) process.exit(1);
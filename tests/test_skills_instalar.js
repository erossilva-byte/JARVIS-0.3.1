'use strict';
/* Instalação pura de skills: caminho Skills/, habilidade, mescla e casamento. */
const crypto = require('crypto');
const I = require('../skills_instalar.js');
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

/* 1. Caminho seguro em Skills/. */
ok('caminho da skill fica em Skills/<id>.md', I.caminhoArquivoSkill('revisar-texto') === 'Skills/revisar-texto.md');
ok('caminho aceita espaços ao redor do id', I.caminhoArquivoSkill('  revisar-texto ') === 'Skills/revisar-texto.md');
ok('id com espaço, barra, ponto inicial ou vazio é recusado',
  I.caminhoArquivoSkill('a b') === null && I.caminhoArquivoSkill('../x') === null &&
  I.caminhoArquivoSkill('.oculto') === null && I.caminhoArquivoSkill('') === null &&
  I.caminhoArquivoSkill(null) === null);

/* 2. Leitura do Markdown de habilidade. */
let h = I.lerHabilidadeMarkdown(CONTEUDO, 'Skills/revisar-texto.md');
ok('lê frontmatter: nome, descrição, gatilhos e instruções',
  h !== null && h.nome === 'Revisar texto' && h.descricao === 'Corrige textos.' &&
  JSON.stringify(h.gatilhos) === JSON.stringify(['revisar texto', 'corrigir']) &&
  /1\. Leia o texto inteiro/.test(h.instrucoes) && h.origem === 'Skills/revisar-texto.md', h);
h = I.lerHabilidadeMarkdown('# Fazer café\n\n1. Ferva a água.\n2. Passe o café.', 'Skills/fazer-cafe.md');
ok('sem frontmatter usa o título do cabeçalho', h !== null && h.nome === 'Fazer café' && /Ferva a água/.test(h.instrucoes), h);
h = I.lerHabilidadeMarkdown('1. Apenas passos.', 'Skills/meu-procedimento.md');
ok('sem título usa o nome do arquivo', h !== null && h.nome === 'meu procedimento', h);
ok('conteúdo vazio ou só frontmatter não vira habilidade',
  I.lerHabilidadeMarkdown('', 'Skills/x.md') === null &&
  I.lerHabilidadeMarkdown('---\nnome: X\ngatilhos: x\n---\n   \n', 'Skills/x.md') === null &&
  I.lerHabilidadeMarkdown(null, 'Skills/x.md') === null);
h = I.lerHabilidadeMarkdown('---\nnome: Muitos gatilhos\ngatilhos: [um, dois, três, quatro, cinco, seis, sete, oito, nove, dez, onze, doze, treze]\n---\n\n1. Passo.', 'Skills/x.md');
ok('gatilhos são limitados a 12 itens', h.gatilhos.length === 12 && h.gatilhos[0] === 'um', h.gatilhos);
const longo = 'x'.repeat(3000);
h = I.lerHabilidadeMarkdown('---\nnome: Longa\n---\n\n' + longo, 'Skills/longa.md');
ok('instruções longas são cortadas com reticências', h.instrucoes.length === I.LIMITE_INSTRUCOES + 1 && h.instrucoes.endsWith('…'), h.instrucoes.length);

/* 3. Instalação pura reutilizando catálogo e sha256Hex. */
let r = I.instalarHabilidadeDoCatalogo(catalogo(), 'revisar-texto', CONTEUDO);
ok('instalação válida devolve revisão verificada, habilidade e arquivo',
  r.ok === true && r.revisao.verificado === true && r.habilidade.nome === 'Revisar texto' &&
  r.arquivo.caminho === 'Skills/revisar-texto.md' && r.arquivo.conteudo === CONTEUDO, r);
ok('registro traz hash do sha256Hex, tamanho e verificado',
  r.registro.hash === S.sha256Hex(CONTEUDO) && r.registro.hash === HASH &&
  r.registro.tamanho === TAM && r.registro.origem === 'Skills/revisar-texto.md' &&
  r.registro.verificado === true && r.registro.nome === 'Revisar texto', r.registro);
r = I.instalarHabilidadeDoCatalogo(catalogo(), 'revisar-texto', CONTEUDO + 'x');
ok('conteúdo adulterado é recusado e nada é devolvido', r.ok === false && (r.codigo === 'tamanho' || r.codigo === 'hash') && r.arquivo === null && r.registro === null && r.habilidade === null, r);
r = I.instalarHabilidadeDoCatalogo(catalogo(), 'nao-existe', CONTEUDO);
ok('id fora do catálogo é recusado', r.ok === false && r.codigo === 'nao-encontrada' && r.arquivo === null, r);
r = I.instalarHabilidadeDoCatalogo(catalogo([entrada({ hash: undefined })]), 'revisar-texto', CONTEUDO);
ok('catálogo sem hash é recusado', r.ok === false && r.codigo === 'hash' && r.registro === null, r);
const semPassos = '---\nnome: Vazia\n---\n\n   \n';
const hashSemPassos = crypto.createHash('sha256').update(semPassos, 'utf8').digest('hex');
r = I.instalarHabilidadeDoCatalogo(catalogo([entrada({ hash: hashSemPassos, tamanho: Buffer.byteLength(semPassos, 'utf8') })]), 'revisar-texto', semPassos);
ok('Markdown sem passo a passo não vira habilidade', r.ok === false && r.codigo === 'conteudo' && r.habilidade === null && r.arquivo === null, r);
const semFront = '# Fazer café\n\n1. Ferva a água.';
const hashSemFront = crypto.createHash('sha256').update(semFront, 'utf8').digest('hex');
r = I.instalarHabilidadeDoCatalogo(catalogo([entrada({ id: 'fazer-cafe', nome: 'Fazer café', hash: hashSemFront, tamanho: Buffer.byteLength(semFront, 'utf8') })]), 'fazer-cafe', semFront);
ok('skill sem frontmatter usa título e caminho do catálogo', r.ok === true && r.habilidade.nome === 'Fazer café' && r.arquivo.caminho === 'Skills/fazer-cafe.md', r);

/* 4. Mescla sem duplicar, nova na frente e teto de 24. */
const existente = { nome: 'Revisar texto', instrucoes: 'antigo', origem: 'Outra/revisar.md' };
const outra = { nome: 'Tocar música', instrucoes: 'abrir app', origem: 'Skills/tocar.md' };
const atuais = [outra, existente];
const antes = JSON.stringify(atuais);
const mesclada = I.mesclarHabilidade(atuais, I.lerHabilidadeMarkdown(CONTEUDO, 'Skills/revisar-texto.md'));
ok('mescla substitui pelo nome sem acento/caixa e põe a nova na frente',
  mesclada.length === 2 && mesclada[0].origem === 'Skills/revisar-texto.md' &&
  mesclada[0].instrucoes.indexOf('Leia o texto') >= 0 && mesclada[1].nome === 'Tocar música', mesclada);
ok('mescla não altera a lista recebida', JSON.stringify(atuais) === antes);
const mesmaOrigem = I.mesclarHabilidade([{ nome: 'Outro nome', instrucoes: 'velho', origem: 'skills/revisar-texto.md' }], mesclada[0]);
ok('mesma origem também é substituída (sem diferenciar caixa)', mesmaOrigem.length === 1 && mesmaOrigem[0].nome === 'Revisar texto');
const muitos = [];
for (let i = 0; i < 30; i++) muitos.push({ nome: 'Skill ' + i, instrucoes: 'x', origem: 'Skills/s' + i + '.md' });
const cheia = I.mesclarHabilidade(muitos, mesclada[0]);
ok('mescla respeita o teto de 24 habilidades e mantém a nova', cheia.length === I.LIMITE_HABILIDADES && cheia[0].nome === 'Revisar texto', cheia.length);
ok('mesclar habilidade inválida devolve cópia', I.mesclarHabilidade(atuais, null).length === 2 && I.mesclarHabilidade(atuais, { nome: ' ' }).length === 2);
r = I.instalarHabilidadeDoCatalogo(catalogo(), 'revisar-texto', CONTEUDO, { atuais: atuais });
ok('instalação com lista atual devolve registro com habilidades mescladas',
  r.ok === true && Array.isArray(r.registro.habilidades) && r.registro.habilidades.length === 2 &&
  r.registro.habilidades[0].origem === 'Skills/revisar-texto.md', r.registro && r.registro.habilidades);

/* 5. Entrada em habilidadesQueCasam. */
ok('habilidade instalada casa por gatilho sem acento e sem caixa',
  I.habilidadesQueCasam(mesclada, 'Jarvis, pode REVISAR TEXTO do contrato?').length === 1);
ok('casa por gatilho "corrigir"', I.habilidadesQueCasam(mesclada, 'preciso corrigir isso').some(function (x) { return x.nome === 'Revisar texto'; }));
ok('casa por palavra do nome', I.habilidadesQueCasam(mesclada, 'quero revisar').some(function (x) { return x.nome === 'Revisar texto'; }));
ok('pergunta sem relação ou vazia não casa', I.habilidadesQueCasam(mesclada, 'qual é a previsão do tempo').length === 0 && I.habilidadesQueCasam(mesclada, '   ').length === 0);
ok('casamento respeita o limite pedido', I.habilidadesQueCasam(mesclada, 'revisar texto e tocar música', 1).length === 1);
ok('gatilho com menos de 3 caracteres é ignorado', I.habilidadesQueCasam([{ nome: 'Curta', gatilhos: ['oi'], instrucoes: 'x', origem: 'x' }], 'oi').length === 0);

if (falhas) { console.log('\n' + falhas + ' falha(s).'); process.exit(1); }
console.log('\nInstalação pura de skills: ' + total + ' verificações aprovadas.');

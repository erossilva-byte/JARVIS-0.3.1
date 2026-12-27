'use strict';

var H = require('../habilidades.js');

var _revisar = '---\nnome: Revisar texto\ndescricao: Corrige sem mudar o sentido.\ngatilhos: revisar texto, corrigir texto\n---\n\n1. Leia tudo antes.\n2. Corrija ortografia.\n';
var _fecharMes = '# Fechar o mês\n\nConfira as contas fixas e o saldo.\n';

function assert(cond, msg) { if (!cond) throw new Error(msg || 'assert falhou'); }

// 1. caminho
assert(H.caminhoDeHabilidade('Skills/revisar-texto.md'), 'Skills deveria valer');
assert(H.caminhoDeHabilidade('Projetos/Skills/fechar-mes.md'), 'pasta em qualquer nível');
assert(H.caminhoDeHabilidade('habilidades/exemplo/x.md'), 'minúsculas');
assert(!H.caminhoDeHabilidade('Diario/2026-11-21.md'), 'nota comum não é habilidade');
assert(!H.caminhoDeHabilidade('Skills.md'), 'arquivo na raiz não é habilidade');

// 2. frontmatter
var revisarLido = H.lerHabilidade(_revisar, 'Skills/revisar-texto.md');
assert(revisarLido !== null, 'habilidade válida recusada');
assert(revisarLido.nome === 'Revisar texto', 'nome frontmatter');
assert(revisarLido.descricao.indexOf('sem mudar o sentido') >= 0, 'descrição');
assert(revisarLido.gatilhos.indexOf('revisar texto') >= 0, 'gatilho');
assert(revisarLido.instrucoes.indexOf('Leia tudo antes') >= 0, 'passos');
assert(revisarLido.instrucoes.indexOf('nome:') < 0, 'frontmatter vazou');

// 3. sem frontmatter
var fecharLido = H.lerHabilidade(_fecharMes, 'Skills/fechar-mes.md');
assert(fecharLido !== null, 'markdown sem frontmatter recusado');
assert(fecharLido.nome === 'Fechar o mês', 'título markdown');
assert(fecharLido.origem === 'Skills/fechar-mes.md', 'origem');

// 4. corpo vazio e fora da pasta
assert(H.lerHabilidade('---\nnome: Vazia\n---\n\n', 'Skills/v.md') === null, 'sem passos recusada');
var varias = H.habilidadesDosArquivos([
  { caminho: 'Skills/revisar-texto.md', conteudo: _revisar },
  { caminho: 'Diario/hoje.md', conteudo: _fecharMes },
  { caminho: 'Skills/fechar-mes.md', conteudo: _fecharMes },
  { caminho: 'Skills/revisar-copia.md', conteudo: _revisar }
]);
assert(varias.length === 2, 'fora da pasta ou repetidos entraram: ' + varias.length);
assert(varias[0].nome === 'Revisar texto', 'ordem');

// 5. casamento
var porGatilho = H.habilidadesQueCasam(varias, 'Jarvis, pode revisar texto do contrato?');
assert(porGatilho.length === 1, 'gatilho não isolou');
assert(porGatilho[0].nome === 'Revisar texto', 'habilidade errada');
var porNome = H.habilidadesQueCasam(varias, 'quero fechar mes hoje');
assert(porNome.length === 1 && porNome[0].nome === 'Fechar o mês', 'nome não ativou');
assert(H.habilidadesQueCasam(varias, 'que horas são').length === 0, 'sem relação ativou');
assert(H.habilidadesQueCasam(varias, '   ').length === 0, 'vazia ativou');

// 6. bloco
var bloco = H.blocoHabilidades(porGatilho);
assert(bloco.indexOf('## Revisar texto') >= 0, 'sem nome');
assert(bloco.indexOf('Passos:') >= 0, 'sem passos');
assert(bloco.indexOf('Leia tudo antes') >= 0, 'sem conteúdo');
assert(H.blocoHabilidades([]) === '', 'bloco vazio não vazio');

// 7. truncamento
var enorme = { nome: 'Enorme', instrucoes: Array(400).fill('passo').join(' '), origem: 'Skills/enorme.md' };
assert(H.blocoHabilidades([enorme]).length <= H.limiteBlocoHabilidades + 1, 'bloco passou do limite');
var lido = H.lerHabilidade('---\nnome: Grande\n---\n' + Array(600).fill('passo').join(' '), 'Skills/grande.md');
assert(lido !== null && lido.instrucoes.length <= H.limiteInstrucoes + 1, 'instruções passaram do limite');

console.log('OK: habilidades JS — caminho, frontmatter, casamento, bloco, limites');
console.log('TEST_HABILIDADES_JS_PASS');
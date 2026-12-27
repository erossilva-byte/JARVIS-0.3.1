'use strict';
/* Avaliação de qualidade (Fase 6.3): banco local de chamadas reais com acerto,
 * latência, primeira palavra, tokens e custo. Sem rede e sem IA reais. */
const fs = require('node:fs');
const path = require('node:path');
const A = require('../avaliacao.js');
let falhas = 0;
function ok(n, c, d) { if (c) console.log('OK: ' + n); else { falhas++; console.log('FALHA: ' + n + (d !== undefined ? ' -> ' + JSON.stringify(d) : '')); } }

function memoria() {
  const dados = {};
  return {
    dados,
    get: (k, d) => (Object.prototype.hasOwnProperty.call(dados, k) ? dados[k] : d),
    set: (k, v) => { dados[k] = String(v); }
  };
}

/* 1. Vazio e honesto antes de qualquer chamada. */
let arm = memoria();
let av = A.criarAvaliacao({ armazenamento: arm, agora: () => 1000 });
let r = av.resumo();
ok('resumo vazio não inventa taxa', r.total === 0 && r.taxaAcertoPct === null && r.latenciaMediaMs === null && r.primeiraPalavraMediaMs === null && r.tokensTotal === null);
ok('texto vazio é honesto', /nenhuma chamada medida ainda/i.test(av.textoResumo()), av.textoResumo());

/* 2. Registro válido, cálculo de taxa e médias. */
av.registrar({ comando: 'que horas são', provedor: 'groq', rota: 'rapida', sucesso: true, latenciaMs: 800, primeiraPalavraMs: 200, tokens: 100, custoUsd: 0.001 });
av.registrar({ comando: 'explique circuitos elétricos', provedor: 'groq', rota: 'raciocinio', sucesso: false, latenciaMs: 1200, tokens: 50 });
av.registrar({ comando: 'desfazer', provedor: 'local', sucesso: true, latenciaMs: 0, tokens: 0 });
r = av.resumo();
ok('conta total e acertos', r.total === 3 && r.acertos === 2 && r.erros === 1 && r.taxaAcertoPct === 66.7, r);
ok('média de latência usa só valores medidos', r.latenciaMediaMs === 667, r.latenciaMediaMs);
ok('primeira palavra média só onde foi medida', r.primeiraPalavraMediaMs === 200, r.primeiraPalavraMediaMs);
ok('tokens somam o informado', r.tokensTotal === 150, r.tokensTotal);
ok('custo soma o informado', r.custoTotalUsd === 0.001, r.custoTotalUsd);
ok('agrupa por provedor e rota', r.porProvedor.groq.total === 2 && r.porProvedor.groq.acertos === 1 && r.porProvedor.local.acertos === 1 && r.porRota.raciocinio.total === 1 && r.porRota.raciocinio.acertos === 0, { p: r.porProvedor, ro: r.porRota });
const txt = av.textoResumo();
ok('texto mostra taxa, latência, primeira palavra, tokens e custo', txt.includes('3 chamada(s)') && txt.includes('66,7%') && txt.includes('667 ms') && txt.includes('200 ms') && txt.includes('150') && txt.includes('US$ 0,001'), txt);

/* 3. Campos ausentes ficam null e o texto diz "não medido". */
arm = memoria();
av = A.criarAvaliacao({ armazenamento: arm });
av.registrar({ comando: 'teste sem metricas', provedor: 'cerebras', sucesso: true });
r = av.resumo();
ok('sem latência/tokens não inventa números', r.latenciaMediaMs === null && r.primeiraPalavraMediaMs === null && r.tokensTotal === null && r.custoTotalUsd === null, r);
const txt2 = av.textoResumo();
ok('texto explica o que não foi medido', /Latência média: não informada/.test(txt2) && /Primeira palavra: não medida/.test(txt2) && /Tokens: nenhum provedor informou/.test(txt2), txt2);

/* 4. Privacidade: chave mascarada, comando vazio recusado, texto grande cortado. */
const chave = 'gsk_ABCDEFGHIJKLMNOPQRSTUVWXYZ123456';
av.registrar({ comando: 'minha chave é ' + chave + ' e o bearer Bearer abcdefgh12345678', provedor: 'groq', sucesso: true });
let exp = av.exportar();
let ult = exp[exp.length - 1];
ok('chave de API mascarada', !ult.comando.includes(chave) && ult.comando.includes('••••'), ult.comando);
ok('Bearer mascarado', !ult.comando.includes('abcdefgh12345678'), ult.comando);
ok('comando vazio recusado', av.registrar({ comando: '   ' }).ok === false);
av.registrar({ comando: 'x'.repeat(500) });
exp = av.exportar();
ok('comando longo cortado em 160', exp[exp.length - 1].comando.length === 160);

/* 5. Limite de amostras, persistência e exportação/importação. */
arm = memoria();
av = A.criarAvaliacao({ armazenamento: arm, maxAmostras: 10 });
for (let i = 0; i < 15; i++) av.registrar({ comando: 'cmd ' + i, provedor: 'groq', sucesso: i % 2 === 0, latenciaMs: 100 + i });
exp = av.exportar();
ok('limite guarda as 10 últimas', exp.length === 10 && exp[0].comando === 'cmd 5' && exp[9].comando === 'cmd 14', exp.map((x) => x.comando));
const av2 = A.criarAvaliacao({ armazenamento: arm, maxAmostras: 10 });
ok('persiste no armazenamento e relê no novo objeto', av2.resumo().total === 10 && av2.exportar()[0].comando === 'cmd 5');

const arm3 = memoria();
const av3 = A.criarAvaliacao({ armazenamento: arm3 });
const imp = av3.importar(exp);
ok('importa banco exportado', imp.ok && imp.aceitos === 10 && imp.recusados === 0 && av3.resumo().total === 10, imp);
ok('importação inválida é recusada', av3.importar('nada').ok === false);
const lim = av3.limpar();
ok('limpar zera o banco', lim.ok && lim.removidos === 10 && av3.resumo().total === 0);
ok('armazenamento corrompido não derruba', (() => { arm3.set(A.CHAVE_PADRAO, '{quebrado'); return A.criarAvaliacao({ armazenamento: arm3 }).resumo().total === 0; })());

/* 6. Ligação no app: módulo carregado, registro em chamar, comando de voz e pacote. */
const raiz = path.join(__dirname, '..');
const app = fs.readFileSync(path.join(raiz, 'app.js'), 'utf8');
const html = fs.readFileSync(path.join(raiz, 'index.html'), 'utf8');
const pkg = JSON.parse(fs.readFileSync(path.join(raiz, 'package.json'), 'utf8'));
ok('index.html carrega avaliacao.js antes de app.js',
  html.indexOf('<script src="avaliacao.js"></script>') > 0
  && html.indexOf('<script src="avaliacao.js"></script>') < html.indexOf('<script src="app.js"></script>'));
ok('pacote do PC inclui avaliacao.js', (pkg.build.files || []).includes('avaliacao.js'));
ok('app cria o módulo de avaliação com o armazenamento local', app.includes('window.JarvisAvaliacao.criarAvaliacao({ armazenamento: store })'));
const chamar = app.slice(app.indexOf('async function chamar('), app.indexOf('function normalizarCore('));
ok('chamar mede latência total e primeira palavra do streaming', chamar.includes('const inicioMedicao = Date.now();')
  && chamar.includes('primeiraPalavra = Date.now() - inicioMedicao')
  && chamar.includes('medirIA({ comando: conteudo, provedor: p.id')
  && chamar.includes('tokens: usoMedicao && (usoMedicao.total_tokens || usoMedicao.totalTokens)'));
ok('chamar registra também falha e IA local', chamar.includes("provedor: 'local', sucesso: true") && chamar.includes("provedor: 'nenhum', rota: planoIA.motivo, sucesso: false"));
const cmd = app.slice(app.indexOf('// Avaliação de qualidade (Fase 6.3): relatório local'), app.indexOf('if (pedeMusica)') > -1 ? undefined : app.length);
const trechoCmd = app.slice(app.indexOf('// Avaliação de qualidade (Fase 6.3): relatório local'), app.indexOf('// Avaliação de qualidade (Fase 6.3): relatório local') + 420);
ok('comando de voz do relatório existe e fala o resumo', /relatorio\|resumo\|como esta/.test(trechoCmd) && trechoCmd.includes('AVALIACAO.textoResumo()') && trechoCmd.includes('await falar('));
ok('testes novos entram no test:all', ['test_desfazer.js', 'test_memoria_sugestoes.js', 'test_palma.js', 'test_reconhecimento_musica.js', 'test_avaliacao.js']
  .every((t) => String(pkg.scripts['test:all'] || '').includes(t)));

if (falhas) { console.log('\n' + falhas + ' falha(s).'); process.exit(1); }
console.log('\nAvaliação de qualidade: banco local, resumo, privacidade e ligação no app verificados.');

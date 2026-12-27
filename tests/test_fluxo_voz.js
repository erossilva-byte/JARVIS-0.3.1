const assert = require('assert');
const F = require('../fluxo_voz.js');

let n = 0, falhas = 0;
function ok(nome, cond) { n++; if (!cond) { falhas++; console.log('FALHA:', nome); } }

const fluxo = F.criarFluxo();
ok('criado ocioso', fluxo.estado === 'ocioso');

// iniciar
let r = F.iniciar(fluxo, { agora: 1000 });
ok('iniciar ok', r.ok === true && fluxo.estado === 'ouvindo');
ok('inicioMs setado', fluxo.inicioMs === 1000);

// detectarFala sem texto aguarda
let f2 = F.criarFluxo();
F.iniciar(f2, { agora: 1 });
r = F.detectarFala(f2, { agora: 2 });
ok('detectar sem texto aguarda', r.aguardando === true && f2.estado === 'ouvindo');

// detectarFala com texto
r = F.detectarFala(fluxo, { texto: 'oi', agora: 1001 });
ok('detectar com texto', r.ok === true && fluxo.estado === 'transcrevendo');

// transcrever sucesso
r = F.transcrever(fluxo, { texto: 'olá mundo', agora: 1002 });
ok('transcrever sucesso', r.ok === true && fluxo.estado === 'pensando' && fluxo.transcricao === 'olá mundo');

// transcrever falha
let f3 = F.criarFluxo();
F.iniciar(f3, { agora: 1 });
F.detectarFala(f3, { texto: 'oi', agora: 2 });
r = F.transcrever(f3, { ok: false, erro: 'sem rede', agora: 3 });
ok('transcrever falha', r.ok === true && f3.estado === 'erro');

// transcrever vazio
let f4 = F.criarFluxo();
F.iniciar(f4, { agora: 1 });
F.detectarFala(f4, { texto: 'oi', agora: 2 });
r = F.transcrever(f4, { texto: '', agora: 3 });
ok('transcrever vazio', f4.estado === 'erro');

// pensar sucesso
r = F.pensar(fluxo, { resposta: 'resposta aqui', agora: 1003 });
ok('pensar sucesso', r.ok === true && fluxo.estado === 'falando' && fluxo.resposta === 'resposta aqui');

// pensar sem resposta -> ocioso
let f5 = F.criarFluxo();
F.iniciar(f5, { agora: 1 });
F.detectarFala(f5, { texto: 'oi', agora: 2 });
F.transcrever(f5, { texto: 'oi', agora: 3 });
r = F.pensar(f5, { resposta: '', agora: 4 });
ok('pensar sem resposta', f5.estado === 'ocioso');

// falar sucesso
r = F.falar(fluxo, { ok: true, agora: 1004 });
ok('falar sucesso', r.ok === true && fluxo.estado === 'ocioso');

// falar interrompido
let f6 = F.criarFluxo();
F.iniciar(f6, { agora: 1 });
F.detectarFala(f6, { texto: 'oi', agora: 2 });
F.transcrever(f6, { texto: 'oi', agora: 3 });
F.pensar(f6, { resposta: 'r', agora: 4 });
r = F.falar(f6, { interrompido: true, motivo: 'usuário', agora: 5 });
ok('falar interrompido', f6.estado === 'cancelado' && f6.canceladoMotivo === 'usuário');

// cancelar
let f7 = F.criarFluxo();
F.iniciar(f7, { agora: 1 });
r = F.cancelar(f7, { motivo: 'stop', agora: 2 });
ok('cancelar', f7.estado === 'cancelado' && f7.canceladoMotivo === 'stop');

// cancelar em ocioso não muda
let f8 = F.criarFluxo();
r = F.cancelar(f8, { agora: 1 });
ok('cancelar ocioso', r.mudou === false && f8.estado === 'ocioso');

// recuperar
let f9 = F.criarFluxo();
F.iniciar(f9, { agora: 1 });
F.cancelar(f9, { agora: 2 });
r = F.recuperar(f9, { agora: 3 });
ok('recuperar', f9.estado === 'ocioso');

// podeFalar
ok('podeFalar texto vazio', F.podeFalar(fluxo, { texto: '' }).pode === false);
ok('podeFalar microfone aberto', F.podeFalar(fluxo, { texto: 'oi', microfoneAberto: true }).pode === false);
ok('podeFalar ok', F.podeFalar(fluxo, { texto: 'oi' }).pode === true);
ok('podeFalar sem voz', F.podeFalar(fluxo, { texto: 'oi', politicaVoz: { rota: 'nenhuma' } }).pode === false);

// retry
let fr = F.criarFluxo();
fr.tentativas = 0;
r = F.retry(fr, { maxTentativas: 3 });
ok('retry 1', r.podeRetentar === true && r.atrasoMs === 500 && r.tentativa === 1);
fr.tentativas = 2;
r = F.retry(fr, { maxTentativas: 3 });
ok('retry 3 (atraso 2000)', r.podeRetentar === true && r.atrasoMs === 2000);
fr.tentativas = 3;
r = F.retry(fr, { maxTentativas: 3 });
ok('retry limite', r.podeRetentar === false);

// timeout
let ft = F.criarFluxo();
F.iniciar(ft, { agora: 1000 });
r = F.timeout(ft, { limiteMs: 5000, agora: 3000 });
ok('timeout não expirado', r.expirado === false && r.restanteMs === 3000);
r = F.timeout(ft, { limiteMs: 5000, agora: 7000 });
ok('timeout expirado', r.expirado === true && r.restanteMs === 0);

// resumo
const res = F.resumo(fluxo);
ok('resumo estado', res.estado === 'ocioso' && typeof res.totalTransicoes === 'number');

// historico
ok('historico array', Array.isArray(F.historico(fluxo)));

// constantes
ok('constantes', F.BACKOFF_BASE === 500 && Array.isArray(F.ESTADOS) && F.ESTADOS.length === 7);

// transição inválida
let fi = F.criarFluxo();
r = F.transcrever(fi, { texto: 'x', agora: 1 });
ok('transição inválida', r.ok === false && r.motivo === 'estado-invalido');

console.log('Fluxo de voz: ' + (n - falhas) + '/' + n + ' verificações aprovadas.');
if (falhas) process.exit(1);
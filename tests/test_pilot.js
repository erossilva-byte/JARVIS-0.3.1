'use strict';
/* Modo Pilot (Fase 1.4): fila, confirmação, bloqueio de apps sensíveis,
 * resultado provado/não provado e STOP. Sem aparelho e sem executor real. */
const P = require('../pilot.js');
let falhas = 0, total = 0;
function ok(n, c, d) { total++; if (c) console.log('OK: ' + n); else { falhas++; console.log('FALHA: ' + n + (d !== undefined ? ' -> ' + JSON.stringify(d) : '')); } }

/* 1. Fila e confirmação (contrato antigo preservado). */
const exec = function (a) { return 'ok:' + a.tipo; };
const pilot = P.criarPilot({ executor: exec });
ok('ocioso', pilot.estado() === 'ocioso');
pilot.enfileirar({ tipo: 'clicar', alvo: 'botao' });
pilot.enfileirar({ tipo: 'apagar', alvo: 'arquivo' });
ok('fila 2', pilot.filaRestante() === 2);
var r1 = pilot.executarProxima();
ok('executa clicar', r1.resultado === 'ok:clicar', r1);
var r2 = pilot.executarProxima();
ok('aguarda confirmacao', r2.aguardando === true, r2);
ok('estado aguardando', pilot.estado() === 'aguardando-confirmacao');
ok('confirmar', pilot.confirmar().ok === true);
ok('historico 2', pilot.historico().length === 2);
pilot.enfileirar({ tipo: 'enviar', alvo: 'form' });
pilot.executarProxima();
ok('cancelar ok', pilot.cancelar().ok === true);
ok('ehSensivel', P.ehSensivel({ tipo: 'apagar' }) === true && P.ehSensivel({ tipo: 'clicar' }) === false);
pilot.resetar();
ok('reset', pilot.estado() === 'ocioso' && pilot.filaRestante() === 0);

/* 2. Bloqueio de apps de banco, pagamento e senha. */
ok('bloqueia pacote Nubank', P.appBloqueado({ tipo: 'abrir_app', pacote: 'com.nu.production' }) === true);
ok('bloqueia pacote Itaú pelo prefixo', P.appBloqueado({ tipo: 'abrir_app', pacote: 'com.itau.android' }) === true);
ok('bloqueia nome com acento (Itaú)', P.appBloqueado({ tipo: 'abrir_app', app: 'Itaú Empresas' }) === true);
ok('bloqueia Mercado Pago', P.appBloqueado({ tipo: 'abrir_app', app: 'Mercado Pago' }) === true);
ok('bloqueia gerenciador de senhas', P.appBloqueado({ tipo: 'abrir_app', pacote: 'com.x8bit.bitwarden' }) === true);
ok('bloqueia autenticador', P.appBloqueado({ tipo: 'abrir_app', app: 'Google Authenticator' }) === true);
ok('bloqueia campo senha ao digitar', P.appBloqueado({ tipo: 'digitar', campo: 'Senha do app', texto: 'x' }) === true);
ok('bloqueia CVV/cartão', P.appBloqueado({ tipo: 'digitar', campo: 'CVV do cartão de crédito' }) === true);
ok('não bloqueia app comum', P.appBloqueado({ tipo: 'abrir_app', pacote: 'com.spotify.music', app: 'Spotify' }) === false);
ok('não bloqueia campo comum', P.appBloqueado({ tipo: 'digitar', campo: 'Buscar', texto: 'banco' }) === false);
ok('motivo explica o bloqueio', /app-bloqueado.*banco, pagamento ou senha/.test(P.motivoBloqueio({ tipo: 'abrir_app', app: 'Nubank' })));

let chamouBloqueado = 0;
const pBloq = P.criarPilot({ executor: (a) => { chamouBloqueado++; return 'ok:' + a.tipo; } });
ok('enfileirar app de banco é recusado', pBloq.enfileirar({ tipo: 'abrir_app', pacote: 'com.nu.production' }) === false);
ok('recusa não entra na fila nem executa', pBloq.filaRestante() === 0 && pBloq.executarProxima().concluido === true && chamouBloqueado === 0);
const hBloq = pBloq.historico();
ok('recusa fica no histórico como bloqueada', hBloq.length === 1 && hBloq[0].bloqueado === true && hBloq[0].estado === 'bloqueado' && hBloq[0].provado === false, hBloq);
ok('enfileirar app comum passa', pBloq.enfileirar({ tipo: 'abrir_app', app: 'WhatsApp' }) === true);

/* Bloqueio também na hora de executar e de confirmar. */
const pDireto = P.criarPilot({ executor: () => 'ok' });
pDireto.enfileirar({ tipo: 'abrir_app', app: 'Câmera' });
ok('fila normal executa', pDireto.executarProxima().ok === true);
/* Confirmar ação sensível que virou bloqueada é recusado */
const pConf = P.criarPilot({ executor: () => 'ok' });
pConf.enfileirar({ tipo: 'enviar', app: 'Nubank', alvo: 'comprovante' });
ok('ação sensível em app de banco é recusada já ao enfileirar', pConf.filaRestante() === 0);

/* 3. Resultado provado / não provado / falhou. */
let pProv = P.criarPilot({ executor: () => 'ok:clicar' });
pProv.enfileirar({ tipo: 'clicar', alvo: 'botao' });
let r = pProv.executarProxima();
ok('sem prova o resultado fica não provado', r.ok === true && r.provado === false && r.estado === 'nao-provado' && /não foi comprovado/i.test(r.aviso), r);
let h = pProv.historico();
ok('histórico guarda estado não provado', h[0].estado === 'nao-provado' && h[0].provado === false, h);

pProv = P.criarPilot({ executor: () => 'ok:clicar', verificador: (acao, res) => res === 'ok:clicar' });
pProv.enfileirar({ tipo: 'clicar', alvo: 'botao' });
r = pProv.executarProxima();
ok('verificador que confere marca provado', r.ok === true && r.provado === true && r.estado === 'provado' && !r.aviso, r);

pProv = P.criarPilot({ executor: () => 'ok:clicar', verificador: () => false });
pProv.enfileirar({ tipo: 'clicar', alvo: 'botao' });
r = pProv.executarProxima();
ok('verificador que reprova marca não provado', r.ok === true && r.provado === false && r.estado === 'nao-provado', r);

pProv = P.criarPilot({ executor: () => ({ ok: true, provado: true }) });
pProv.enfileirar({ tipo: 'abrir_app', app: 'Spotify' });
r = pProv.executarProxima();
ok('resultado com provado:true dispensa verificador', r.provado === true && r.estado === 'provado', r);

pProv = P.criarPilot({ executor: () => ({ provado: false }) });
pProv.enfileirar({ tipo: 'clicar', alvo: 'botao' });
r = pProv.executarProxima();
ok('resultado com provado:false fica não provado', r.ok === true && r.provado === false && r.estado === 'nao-provado', r);

pProv = P.criarPilot({ executor: () => ({ ok: false, erro: 'elemento não encontrado' }) });
pProv.enfileirar({ tipo: 'clicar', alvo: 'botao' });
r = pProv.executarProxima();
ok('resultado de falha vira estado falhou', r.ok === false && r.falhou === true && r.provado === false && r.estado === 'falhou', r);

pProv = P.criarPilot({ executor: () => { throw new Error('tela sumiu'); } });
pProv.enfileirar({ tipo: 'clicar', alvo: 'botao' });
r = pProv.executarProxima();
ok('exceção do executor não derruba o Pilot', r.ok === false && r.falhou === true && r.estado === 'falhou' && /tela sumiu/.test(r.erro || ''), r);

pProv = P.criarPilot({ executor: () => 'ok', verificador: () => { throw new Error('sem leitura'); } });
pProv.enfileirar({ tipo: 'clicar', alvo: 'botao' });
r = pProv.executarProxima();
ok('verificador que lança erro não prova nada', r.ok === true && r.provado === false && r.estado === 'nao-provado', r);

pProv = P.criarPilot({ executor: () => ({ ok: true, provado: true }) });
pProv.enfileirar({ tipo: 'apagar', alvo: 'arquivo' });
r = pProv.executarProxima();
ok('confirmar ação sensível devolve provado', r.aguardando === true);
r = pProv.confirmar();
ok('confirmação mantém estado provado', r.ok === true && r.provado === true && r.estado === 'provado', r);

/* 4. STOP na fila: limpa a fila, cancela a pendente e trava até retomar/resetar. */
let executadas = 0;
const pStop = P.criarPilot({ executor: (a) => { executadas++; return { ok: true, provado: true }; } });
pStop.enfileirar({ tipo: 'clicar', alvo: 'a' });
pStop.enfileirar({ tipo: 'clicar', alvo: 'b' });
pStop.enfileirar({ tipo: 'clicar', alvo: 'c' });
ok('primeira executa', pStop.executarProxima().ok === true && executadas === 1);
const stop = pStop.parar();
ok('STOP limpa a fila e informa quantas pararam', stop.ok === true && stop.paradas === 2 && pStop.filaRestante() === 0 && pStop.estado() === 'parado', stop);
const aposStop = pStop.executarProxima();
ok('nada executa depois do STOP', aposStop.ok === false && aposStop.motivo === 'parado' && aposStop.parado === true && executadas === 1, aposStop);
ok('enfileirar depois do STOP não reativa a fila', pStop.enfileirar({ tipo: 'clicar', alvo: 'd' }) === true && pStop.estado() === 'parado' && executadas === 1);
ok('executarProxima segue parado com item novo', pStop.executarProxima().motivo === 'parado' && executadas === 1);
pStop.retomar();
ok('retomar volta a executar o que entrou depois', pStop.estado() === 'executando' && pStop.executarProxima().ok === true && executadas === 2, pStop.estado());

const pStopConf = P.criarPilot({ executor: () => { executadas++; return 'ok'; } });
const antesExec = executadas;
pStopConf.enfileirar({ tipo: 'enviar', alvo: 'form' });
pStopConf.executarProxima();
const sc = pStopConf.parar();
ok('STOP cancela ação aguardando confirmação', sc.ok === true && sc.cancelouAtual === true && pStopConf.estado() === 'parado' && executadas === antesExec, sc);
ok('confirmar depois do STOP não executa nada', pStopConf.confirmar().ok === false && executadas === antesExec);
const histStop = pStopConf.historico();
ok('cancelamento por STOP fica no histórico', histStop.length === 1 && histStop[0].cancelado === true && histStop[0].motivo === 'parado' && histStop[0].estado === 'cancelado', histStop);
pStopConf.resetar();
ok('resetar sai do estado parado', pStopConf.estado() === 'ocioso' && pStopConf.filaRestante() === 0);

const pParadoVazio = P.criarPilot({ executor: () => 'ok' });
pParadoVazio.parar();
pParadoVazio.retomar();
ok('retomar com fila vazia volta a ocioso', pParadoVazio.estado() === 'ocioso');

if (falhas) { console.log('\n' + falhas + ' falha(s).'); process.exit(1); }
console.log('\nModo Pilot: fila, confirmação, bloqueio de apps, resultado provado e STOP verificados (' + total + ' verificações aprovadas).');

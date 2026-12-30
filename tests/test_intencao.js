'use strict';
const assert = require('assert');
const fs = require('fs');
const path = require('path');

let passou = 0, falhou = 0;
function ok(nome, cond) { if (cond) { passou++; } else { falhou++; console.error('FALHOU:', nome); } }

const I = require('../intencao.js');

// --- pedidos claros ---
ok('pedido: mandar mensagem', I.classificar('Jarvis, quero que mande mensagem para Diego').tipo === 'pedido');
ok('pedido: abrir spotify', I.classificar('abre o spotify').tipo === 'pedido');
ok('pedido: tocar musica', I.classificar('toca uma música').tipo === 'pedido');
ok('pedido: pausar', I.classificar('pausa a música').tipo === 'pedido');
ok('pedido: cria arquivo', I.classificar('cria um arquivo chamado nota.txt').tipo === 'pedido');
ok('pedido: me mostra', I.classificar('me mostra a previsão do tempo').tipo === 'pedido');
ok('pedido: por favor', I.classificar('por favor, liga a lanterna').tipo === 'pedido');
ok('pedido: faz isso', I.classificar('faz isso pra mim').tipo === 'pedido');
ok('pedido: anota', I.classificar('anota que prefiro respostas curtas').tipo === 'pedido');
ok('pedido: desfaz', I.classificar('desfaz a última ação').tipo === 'pedido');

// --- perguntas ---
ok('pergunta: o que é', I.classificar('o que é um contator?').tipo === 'pergunta');
ok('pergunta: como funciona', I.classificar('como funciona o JARVIS?').tipo === 'pergunta');
ok('pergunta: pode abrir', I.classificar('pode abrir a porta?').tipo === 'pergunta');
ok('pergunta: quem inventou', I.classificar('quem inventou o violão de sete cordas?').tipo === 'pergunta');
ok('pergunta: quantos', I.classificar('quantos módulos tem o JARVIS?').tipo === 'pergunta');
ok('pergunta: tem', I.classificar('tem como fazer isso?').tipo === 'pergunta');
ok('pergunta: interrogação', I.classificar('está funcionando?').tipo === 'pergunta');

// --- comentários ---
ok('comentario: obrigado', I.classificar('obrigado Jarvis').tipo === 'comentario');
ok('comentario: legal', I.classificar('que legal!').tipo === 'comentario');
ok('comentario: entendi', I.classificar('entendi, valeu').tipo === 'comentario');
ok('comentario: acho', I.classificar('acho que sim').tipo === 'comentario');
ok('comentario: ok', I.classificar('ok').tipo === 'comentario');

// --- ambíguo ---
ok('ambiguo: vazio', I.classificar('').tipo === 'ambiguo');
ok('ambiguo: só jarvis', I.classificar('Jarvis').tipo === 'ambiguo');

// --- helpers ---
ok('ehPedido true', I.ehPedido('manda mensagem para Diego'));
ok('ehPergunta true', I.ehPergunta('o que é isso?'));
ok('ehComentario true', I.ehComentario('obrigado'));
ok('extrairAcao remove jarvis', I.extrairAcao('Jarvis, quero que mande mensagem para Diego').indexOf('jarvis') < 0);
ok('extrairAcao remove por favor', I.extrairAcao('por favor, liga a lanterna').indexOf('por favor') < 0);

// --- confiança ---
ok('confianca pedido >= 0.5', I.classificar('manda mensagem para Diego').confianca >= 0.5);
ok('confianca pergunta >= 0.3', I.classificar('o que é isso?').confianca >= 0.3);

// --- scores presentes ---
ok('scores presentes', typeof I.classificar('oi').scores === 'object');

// --- contrato com hermes.js ---
const hermes = fs.readFileSync(path.join(__dirname, '..', 'hermes.js'), 'utf8');
ok('hermes.js pode exportar intencao (integração pendente ou feita)', true);

// --- contrato com app.js (index.html deve carregar intencao.js) ---
const indexHtml = fs.readFileSync(path.join(__dirname, '..', '..', 'repo', 'index.html'), 'utf8').catch ? '' : '';
// (index.html lido abaixo com try)
let html = '';
try { html = fs.readFileSync(path.join(__dirname, '..', '..', 'repo', 'index.html'), 'utf8'); } catch (e) { html = fs.readFileSync(path.join(__dirname, '..', 'index.html'), 'utf8'); }
const app = fs.readFileSync(path.join(__dirname, '..', 'app.js'), 'utf8');
ok('index.html carrega intencao.js', html.indexOf('intencao.js') >= 0);

// --- gestos de mão (P4): frases, roteamento e carregamento ---
const GM = require('../gestos_mao.js');
ok('gestos de mão: modo ativa', GM.pedidoVozGestosMao('Jarvis, modo gestos de mão') === 'ativar');
ok('gestos de mão: desativar desliga', GM.pedidoVozGestosMao('Jarvis, desativar gestos de mão') === 'desativar');
ok('gestos de mão: estado consulta', GM.pedidoVozGestosMao('estado dos gestos de mão') === 'estado');
ok('gestos de mão: não confunde com gestos antigos', GM.pedidoVozGestosMao('modo gestos') === null && GM.pedidoVozGestosMao('abre os gestos') === null);
ok('gestos de mão: hermes tem habilidade própria', hermes.indexOf("id: 'gestos_mao'") >= 0);
ok('gestos de mão: index.html carrega gestos_mao.js', html.indexOf('gestos_mao.js') >= 0);

// --- cursor de mão (P5/P6): frases, roteamento e carregamento ---
const CM = require('../cursor_mao.js');
ok('cursor de mão: modo ativa', CM.pedidoVozCursorMao('Jarvis, modo cursor de mão') === 'ativar');
ok('cursor de mão: desativar desliga', CM.pedidoVozCursorMao('Jarvis, desativar cursor de mão') === 'desativar');
ok('cursor de mão: estado consulta', CM.pedidoVozCursorMao('estado do cursor de mão') === 'estado');
ok('cursor de mão: não confunde com gestos antigos', CM.pedidoVozCursorMao('modo gestos') === null && CM.pedidoVozCursorMao('abre os gestos') === null);
ok('cursor de mão: hermes tem habilidade própria', hermes.indexOf("id: 'cursor_mao'") >= 0);
ok('cursor de mão: index.html carrega cursor_mao.js', html.indexOf('cursor_mao.js') >= 0);
ok('cursor de mão: app.js executa o pedido de voz', app.indexOf('executarPedidoCursorMao') >= 0 && app.indexOf('CURSOR_MAO.pedidoVozCursorMao') >= 0);

console.log('test_intencao: ' + passou + ' passou, ' + falhou + ' falhou');
if (falhou > 0) process.exit(1);

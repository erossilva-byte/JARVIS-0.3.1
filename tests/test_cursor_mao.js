'use strict';
/* Cursor de mão (fase P5) — lógica pura no PC/web.
 * Espelha `flutter_app/tool/cursor_mao_test.dart` (paridade JS/Dart).
 */
const C = require('../cursor_mao.js');

let falhas = 0, total = 0;
function ok(nome, cond, det) {
  total++;
  if (cond) console.log('OK: ' + nome);
  else { falhas++; console.log('FALHA: ' + nome + (det !== undefined ? ' -> ' + JSON.stringify(det) : '')); }
}

const FRASES_VOZ_CURSOR_MAO = [
  'Jarvis, modo cursor de mão',
  'modo cursor de mão',
  'Jarvis, ativar cursor de mão',
  'ligar o modo cursor',
  'Jarvis, desativar cursor de mão',
  'desligar o modo cursor',
  'sair do modo cursor',
  'Jarvis, estado do cursor de mão',
];
const RESULTADOS_VOZ_CURSOR_MAO = [
  'ativar', 'ativar', 'ativar', 'ativar',
  'desativar', 'desativar', 'desativar', 'estado',
];

/* 1. As 5 ações do cursor. */
ok('5 ações do cursor definidas', C.ACOES_CURSOR.length === 5, C.ACOES_CURSOR.length);
ok('ação mover definida', C.ACOES_CURSOR[0].id === 'mover' && C.ACOES_CURSOR[0].nome === 'Mover');
ok('ação clicar definida', C.ACOES_CURSOR[1].id === 'clicar' && C.ACOES_CURSOR[1].nome === 'Clique');
ok('ação arrastar definida', C.ACOES_CURSOR[2].id === 'arrastar' && C.ACOES_CURSOR[2].nome === 'Arrastar');
ok('ação tocar definida', C.ACOES_CURSOR[3].id === 'tocar' && C.ACOES_CURSOR[3].nome === 'Toque por coordenada');
ok('ação zoom definida', C.ACOES_CURSOR[4].id === 'zoom' && C.ACOES_CURSOR[4].nome === 'Zoom');
for (const a of C.ACOES_CURSOR) {
  ok('descrição de ' + a.id + ' não vazia', a.descricao.length > 10);
}

/* 2. Limites honestos: sem modelo, sem dispatchGesture, sem câmera. */
ok('texto sem modelo exato', C.TEXTO_SEM_MODELO === 'Detecção de mãos requer modelo que não está instalado.');
ok('texto sem acessibilidade cita dispatchGesture', C.TEXTO_SEM_ACESSIBILIDADE.includes('dispatchGesture'));
ok('limites citam dispatchGesture e MediaPipe', C.LIMITES_CURSOR_MAO.some((l) => l.includes('dispatchGesture') && l.includes('MediaPipe')));
ok('limites dizem que execução real depende do ambiente', C.LIMITES_CURSOR_MAO.some((l) => l.includes('execução real depende do ambiente')));
ok('limites dizem que nenhuma imagem é gravada', C.LIMITES_CURSOR_MAO.some((l) => l.includes('Nenhuma imagem é gravada nem enviada.')));
ok('limites separam do gesto de virar o celular', C.LIMITES_CURSOR_MAO.some((l) => l.includes('Gestos e modo noturno')));

/* 3. Estado inicial e limites de área. */
const e0 = C.estadoInicialCursorMao(100, 80);
ok('estado inicial no centro', e0.x === 50 && e0.y === 40);
ok('estado inicial invisível', e0.visivel === false && e0.arrastando === false);
ok('estado inicial sem gesto', e0.ultimoGesto === null && e0.ultimaAcao === null);
ok('estado inicial com área informada', e0.largura === 100 && e0.altura === 80);
const ePadrao = C.estadoInicialCursorMao();
ok('estado inicial padrão usa 1920x1080', ePadrao.largura === 1920 && ePadrao.altura === 1080);
ok('limitar dentro da faixa', C.limitar(50, 0, 100) === 50);
ok('limitar abaixo do mínimo', C.limitar(-5, 0, 100) === 0);
ok('limitar acima do máximo', C.limitar(150, 0, 100) === 100);

/* 4. Mover o cursor. */
const m1 = C.moverCursorMao(e0, 10, 20);
ok('mover ok', m1.ok === true && m1.estado.x === 10 && m1.estado.y === 20);
ok('mover deixa visível', m1.estado.visivel === true);
ok('mover atualiza última ação', m1.estado.ultimaAcao === 'mover');
ok('mover feedback', m1.feedback === 'Cursor em 10, 20.');
ok('mover fora da área é recusado', C.moverCursorMao(e0, -1, 5).ok === false);
ok('mover fora da área devolve feedback', C.moverCursorMao(e0, 101, 5).feedback === C.TEXTO_COORDENADA_INVALIDA);
ok('mover além da largura é recusado', C.moverCursorMao(e0, 101, 5).ok === false);

/* 5. Clique. */
const cl = C.clicarCursorMao(e0, 30, 40);
ok('clique ok', cl.ok === true && cl.estado.x === 30 && cl.estado.y === 40);
ok('clique atualiza última ação', cl.estado.ultimaAcao === 'clicar');
ok('clique limpa arrasto', cl.estado.arrastando === false);
ok('clique sem coordenada usa posição atual', (() => {
  const e = C.moverCursorMao(e0, 7, 9).estado;
  const r = C.clicarCursorMao(e);
  return r.ok === true && r.estado.x === 7 && r.estado.y === 9;
})());
ok('clique fora da área é recusado', C.clicarCursorMao(e0, 200, 10).ok === false);

/* 6. Arrastar: iniciar e soltar. */
const arr = C.iniciarArrastoCursorMao(e0, 5, 6);
ok('iniciar arrasto ok', arr.ok === true && arr.estado.arrastando === true);
ok('iniciar arrasto marca início', arr.estado.inicioArrastoX === 5 && arr.estado.inicioArrastoY === 6);
ok('iniciar arrasto atualiza última ação', arr.estado.ultimaAcao === 'arrastar');
const sol = C.soltarArrastoCursorMao(arr.estado, 15, 16);
ok('soltar arrasto ok', sol.ok === true && sol.estado.arrastando === false);
ok('soltar arrasto move para o fim', sol.estado.x === 15 && sol.estado.y === 16);
ok('soltar arrasto limpa início', sol.estado.inicioArrastoX === null && sol.estado.inicioArrastoY === null);
ok('soltar sem arrasto é recusado', C.soltarArrastoCursorMao(e0).motivo === 'nao-arrastando');
ok('soltar fora da área é recusado', C.soltarArrastoCursorMao(arr.estado, 200, 10).ok === false);
ok('iniciar arrasto fora da área é recusado', C.iniciarArrastoCursorMao(e0, -1, 5).ok === false);

/* 7. Toque por coordenada (requer dispatchGesture). */
const toc = C.tocarCoordenadaCursorMao(e0, 12, 13);
ok('toque por coordenada ok', toc.ok === true && toc.estado.x === 12 && toc.estado.y === 13);
ok('toque por coordenada cita acessibilidade', toc.feedback.includes(C.TEXTO_SEM_ACESSIBILIDADE));
ok('toque por coordenada atualiza última ação', toc.estado.ultimaAcao === 'tocar');
ok('toque por coordenada fora da área é recusado', C.tocarCoordenadaCursorMao(e0, 200, 10).ok === false);

/* 8. Alvo e feedback. */
const al = C.definirAlvoCursorMao(e0, 'botao ok');
ok('definir alvo guarda o alvo', al.alvo === 'botao ok');
ok('feedback inicial é inativo', C.feedbackCursorMao(e0) === C.TEXTO_CURSOR_INATIVO);
ok('feedback depois de mover', C.feedbackCursorMao(m1.estado) === m1.feedback);

/* 9. Mapeamento gesto → cursor (integração com gestos_mao). */
const mp = C.gestoParaAcaoCursorMao('pinca');
ok('pinça mapeia para zoom', mp !== null && mp.gesto === 'pinca' && mp.acao.id === 'zoom' && mp.dx === 0 && mp.dy === 0);
const mc = C.gestoParaAcaoCursorMao('dois_toques');
ok('dois toques mapeiam para clique', mc !== null && mc.gesto === 'dois_toques' && mc.acao.id === 'clicar');
const md = C.gestoParaAcaoCursorMao('direita');
ok('mão direita mapeia para mover à direita', md !== null && md.acao.id === 'mover' && md.dx === C.PASSO_MOVER && md.dy === 0);
const me = C.gestoParaAcaoCursorMao('esquerda');
ok('mão esquerda mapeia para mover à esquerda', me !== null && me.acao.id === 'mover' && me.dx === -C.PASSO_MOVER && me.dy === 0);
ok('gesto desconhecido não mapeia', C.gestoParaAcaoCursorMao('voar') === null);

/* 10. Aplicar gesto ao cursor. */
const ap1 = C.aplicarGestoCursorMao(e0, 'dois_toques');
ok('aplicar dois toques clica', ap1.ok === true && ap1.estado.ultimaAcao === 'clicar' && ap1.estado.ultimoGesto === 'dois_toques');
const ap2 = C.aplicarGestoCursorMao(e0, 'direita');
ok('aplicar mão direita move', ap2.ok === true && ap2.estado.x === e0.x + C.PASSO_MOVER && ap2.estado.ultimaAcao === 'mover');
const ap3 = C.aplicarGestoCursorMao(e0, 'pinca');
ok('aplicar pinça registra zoom', ap3.ok === true && ap3.estado.ultimaAcao === 'zoom' && ap3.estado.ultimoGesto === 'pinca');
ok('aplicar gesto desconhecido é recusado', C.aplicarGestoCursorMao(e0, 'voar').motivo === 'gesto-desconhecido');
ok('aplicar gesto desconhecido devolve feedback', C.aplicarGestoCursorMao(e0, 'voar').feedback === C.TEXTO_GESTO_DESCONHECIDO);

/* 11. Integração com gestos_mao.js (quando disponível). */
ok('integrarGestosCursorMao é função', typeof C.integrarGestosCursorMao === 'function');

/* 12. Voz (frases exercitadas no Dart). */
FRASES_VOZ_CURSOR_MAO.forEach((frase, i) => {
  const pedido = C.pedidoVozCursorMao(frase);
  ok('frase "' + frase + '" → ' + RESULTADOS_VOZ_CURSOR_MAO[i], pedido === RESULTADOS_VOZ_CURSOR_MAO[i], pedido);
});
for (const frase of ['modo gestos', 'abre os gestos', 'cursor no rato', '', 'virar o celular']) {
  ok('frase "' + frase + '" não é comando do cursor', C.pedidoVozCursorMao(frase) === null, C.pedidoVozCursorMao(frase));
}
ok('texto estado inativo', C.textoEstadoCursorMao(e0) === C.TEXTO_CURSOR_INATIVO);
const vis = C.moverCursorMao(e0, 3, 4).estado;
ok('texto estado visível', C.textoEstadoCursorMao(vis).includes('Cursor de mão em 3, 4.'));

console.log('test_cursor_mao: ' + (total - falhas) + ' de ' + total + ' verificações');
if (falhas > 0) process.exit(1);

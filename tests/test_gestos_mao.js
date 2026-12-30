'use strict';
/* Gestos de mão (fase P4) — lógica pura no PC/web.
 * Espelha `flutter_app/tool/gestos_mao_test.dart` (paridade JS/Dart).
 */
const G = require('../gestos_mao.js');

let falhas = 0, total = 0;
function ok(nome, cond, det) {
  total++;
  if (cond) console.log('OK: ' + nome);
  else { falhas++; console.log('FALHA: ' + nome + (det !== undefined ? ' -> ' + JSON.stringify(det) : '')); }
}

const FRASES_VOZ_GESTOS_MAO = [
  'Jarvis, modo gestos de mão',
  'modo gestos de mão',
  'Jarvis, ativar gestos de mão',
  'ligar o modo gestos de mão',
  'Jarvis, desativar gestos de mão',
  'desligar o modo gestos de mão',
  'sair do modo gestos de mão',
  'Jarvis, estado dos gestos de mão',
];
const RESULTADOS_VOZ_GESTOS_MAO = [
  'ativar', 'ativar', 'ativar', 'ativar',
  'desativar', 'desativar', 'desativar', 'estado',
];

/* 1. Os 4 gestos e as 4 ações. */
ok('4 gestos definidos', G.GESTOS.length === 4, G.GESTOS.length);
ok('4 ações definidas', G.ACOES.length === 4, G.ACOES.length);
ok('gesto pinça → zoom', G.GESTOS[0].id === 'pinca' && G.GESTOS[0].nome === 'Pinça' && G.GESTOS[0].acao === 'zoom');
ok('gesto mão direita → avançar', G.GESTOS[1].id === 'direita' && G.GESTOS[1].nome === 'Mão direita' && G.GESTOS[1].acao === 'avancar');
ok('gesto mão esquerda → voltar', G.GESTOS[2].id === 'esquerda' && G.GESTOS[2].nome === 'Mão esquerda' && G.GESTOS[2].acao === 'voltar');
ok('gesto dois toques → clique', G.GESTOS[3].id === 'dois_toques' && G.GESTOS[3].nome === 'Dois toques' && G.GESTOS[3].acao === 'clique');
ok('ação zoom definida', G.ACOES[0].id === 'zoom' && G.ACOES[0].nome === 'Zoom');
ok('ação avançar definida', G.ACOES[1].id === 'avancar' && G.ACOES[1].nome === 'Avançar');
ok('ação voltar definida', G.ACOES[2].id === 'voltar' && G.ACOES[2].nome === 'Voltar');
ok('ação clique definida', G.ACOES[3].id === 'clique' && G.ACOES[3].nome === 'Clique');
for (const g of G.GESTOS) {
  ok('mapeamento de ' + g.id, G.mapearGestoGestosMao(g.id).acao.id === g.acao);
  ok('descrição de ' + g.id + ' não vazia', g.descricao.length > 20);
}
ok('gesto desconhecido não mapeia', G.mapearGestoGestosMao('voar') === null);
ok('id vazio não mapeia', G.mapearGestoGestosMao('') === null);

/* 2. Limite honesto: sem modelo de mãos, sem câmera. */
ok('texto sem modelo exato', G.TEXTO_SEM_MODELO === 'Detecção de mãos requer modelo que não está instalado.');
ok('limites citam MediaPipe Hands', G.LIMITES_GESTOS_MAO.some((l) => l.includes('MediaPipe Hands')));
ok('limites dizem que não acessa a câmera', G.LIMITES_GESTOS_MAO.some((l) => l.includes('sem acessar a câmera')));
ok('limites dizem que nenhuma imagem é gravada', G.LIMITES_GESTOS_MAO.some((l) => l.includes('Nenhuma imagem é gravada nem enviada.')));
ok('limites separam do gesto de virar o celular', G.LIMITES_GESTOS_MAO.some((l) => l.includes('Gestos e modo noturno')));
ok('timeout de 5 minutos', G.TEMPO_LIMITE_MS === 300000, G.TEMPO_LIMITE_MS);

/* 3. Modo de gestos: ativar, tempo restante, desativar e expirar. */
const T0 = 1000000;
let e = G.estadoInicialGestosMao();
ok('modo começa desligado', e.ativo === false && e.iniciadoEm === null && e.feedback === '');
ok('desligado não tem tempo restante', G.tempoRestanteGestosMao(e, T0) === 0);
ok('gesto com modo desligado é ignorado', G.reconhecerGestoGestosMao(e, 'pinca', T0).ok === false);
ok('modo desligado devolve feedback inativo', G.reconhecerGestoGestosMao(e, 'pinca', T0).feedback === G.TEXTO_MODO_INATIVO);
ok('feedback inicial é o texto de inativo', G.feedbackGestosMao(e) === G.TEXTO_MODO_INATIVO);

e = G.ativarModoGestosMao(e, T0);
ok('ativar liga o modo e marca o início', e.ativo === true && e.iniciadoEm === T0 && e.motivo === 'ativado');
ok('ativar devolve feedback com o limite honesto', e.feedback === G.TEXTO_MODO_ATIVADO && e.feedback.includes(G.TEXTO_SEM_MODELO));
ok('ativar lista os 4 gestos', ['pinça', 'mão direita', 'mão esquerda', 'dois toques'].every((n) => e.feedback.includes(n)));
ok('tempo restante cheio ao ativar', G.tempoRestanteGestosMao(e, T0) === 300000);
ok('tempo restante depois de 1 minuto', G.tempoRestanteGestosMao(e, T0 + 60000) === 240000);
ok('tempo restante nunca é negativo', G.tempoRestanteGestosMao(e, T0 + 999999) === 0);
ok('expirar antes do tempo mantém o modo', G.expirarGestosMao(e, T0 + 299999).ativo === true);
ok('expirar no limite desliga', G.expirarGestosMao(e, T0 + 300000).ativo === false);
ok('expirar devolve feedback de tempo', G.expirarGestosMao(e, T0 + 300000).feedback === G.TEXTO_MODO_EXPIRADO);
ok('expirar marca motivo tempo', G.expirarGestosMao(e, T0 + 300000).motivo === 'tempo');

/* 4. Gestos reconhecidos no modo ligado, com feedback visual e ação. */
const r1 = G.reconhecerGestoGestosMao(e, 'pinca', T0 + 1000);
ok('pinça reconhecida', r1.ok === true && r1.gesto.id === 'pinca' && r1.acao.id === 'zoom');
ok('feedback visual da pinça', r1.feedback === 'Gesto: Pinça. Aproxima ou afasta o conteúdo.');
ok('estado guarda último gesto e última ação', r1.estado.ultimoGesto === 'pinca' && r1.estado.ultimaAcao === 'zoom');
ok('reconhecer mantém o início do modo', r1.estado.iniciadoEm === T0);
const r2 = G.reconhecerGestoGestosMao(r1.estado, 'direita', T0 + 2000);
ok('mão direita avança', r2.ok === true && r2.acao.id === 'avancar' && r2.estado.ultimoGesto === 'direita');
const r3 = G.reconhecerGestoGestosMao(r2.estado, 'esquerda', T0 + 3000);
ok('mão esquerda volta', r3.ok === true && r3.acao.id === 'voltar' && r3.estado.ultimoGesto === 'esquerda');
const r4 = G.reconhecerGestoGestosMao(r3.estado, 'dois_toques', T0 + 4000);
ok('dois toques clicam', r4.ok === true && r4.acao.id === 'clique' && r4.estado.ultimoGesto === 'dois_toques');
ok('gesto desconhecido é recusado', G.reconhecerGestoGestosMao(e, 'voar', T0 + 1000).motivo === 'gesto-desconhecido');
ok('gesto desconhecido devolve feedback', G.reconhecerGestoGestosMao(e, 'voar', T0 + 1000).feedback === G.TEXTO_GESTO_DESCONHECIDO);
ok('gesto não renova o timeout', G.reconhecerGestoGestosMao(e, 'pinca', T0 + 299000).estado.iniciadoEm === T0);
const expirado = G.reconhecerGestoGestosMao(e, 'pinca', T0 + 300000);
ok('gesto depois do timeout é recusado', expirado.ok === false && expirado.motivo === 'tempo');
ok('gesto depois do timeout devolve feedback de tempo', expirado.feedback === G.TEXTO_MODO_EXPIRADO && expirado.estado.ativo === false);
ok('desativar desliga e devolve feedback', (() => { const d = G.desativarModoGestosMao(e); return d.ativo === false && d.feedback === G.TEXTO_MODO_DESATIVADO && d.iniciadoEm === null; })());
ok('desativar preserva motivo pedido', G.desativarModoGestosMao(e, 'voz').motivo === 'voz');

/* 5. Voz: mesmas frases exercitadas no Dart. */
FRASES_VOZ_GESTOS_MAO.forEach((frase, i) => {
  const pedido = G.pedidoVozGestosMao(frase);
  ok('frase "' + frase + '" → ' + RESULTADOS_VOZ_GESTOS_MAO[i], pedido === RESULTADOS_VOZ_GESTOS_MAO[i], pedido);
});
for (const frase of [
  'modo gestos',
  'abre os gestos',
  'modo noturno',
  'virar o celular para calar',
  'gestos de mão no rato',
  '',
]) {
  ok('frase "' + frase + '" não é comando de gestos de mão', G.pedidoVozGestosMao(frase) === null, G.pedidoVozGestosMao(frase));
}

/* 6. Execução por voz e estado. */
const vozLigar = G.executarPedidoVozGestosMao(G.estadoInicialGestosMao(), 'ativar', T0);
ok('pedido ativar liga o modo e fala', vozLigar.ok === true && vozLigar.estado.ativo === true && vozLigar.fala === G.TEXTO_MODO_ATIVADO);
ok('pedido ativar registra no histórico', vozLigar.registro === 'gestos de mao: modo ativado');
const vozEstado = G.executarPedidoVozGestosMao(vozLigar.estado, 'estado', T0 + 60000);
ok('pedido estado informa minutos restantes e limite', vozEstado.fala.includes('4 minutos restantes') && vozEstado.fala.includes(G.TEXTO_SEM_MODELO), vozEstado.fala);
ok('pedido estado registra ligado', vozEstado.registro === 'gestos de mao: ligado');
const vozEstado1 = G.executarPedidoVozGestosMao(G.ativarModoGestosMao(G.estadoInicialGestosMao(), T0), 'estado', T0 + 240000);
ok('pedido estado no último minuto usa singular', vozEstado1.fala.includes('1 minuto restante'), vozEstado1.fala);
const vozDesligar = G.executarPedidoVozGestosMao(vozLigar.estado, 'desativar', T0 + 1000);
ok('pedido desativar desliga e fala', vozDesligar.ok === true && vozDesligar.estado.ativo === false && vozDesligar.fala === G.TEXTO_MODO_DESATIVADO);
ok('pedido desativar registra no histórico', vozDesligar.registro === 'gestos de mao: modo desativado');
const vozEstadoOff = G.executarPedidoVozGestosMao(G.estadoInicialGestosMao(), 'estado', T0);
ok('pedido estado desligado fala desativado', vozEstadoOff.fala === G.TEXTO_MODO_DESATIVADO);
const vozExpirado = G.executarPedidoVozGestosMao(vozLigar.estado, 'estado', T0 + 300000);
ok('pedido estado depois do tempo desliga', vozExpirado.estado.ativo === false && vozExpirado.fala === G.TEXTO_MODO_EXPIRADO);
const vozInvalida = G.executarPedidoVozGestosMao(vozLigar.estado, 'dancar', T0);
ok('pedido inválido é recusado sem mudar o estado', vozInvalida.ok === false && vozInvalida.estado.ativo === true && vozInvalida.fala === G.TEXTO_PEDIDO_DESCONHECIDO);

console.log('test_gestos_mao: ' + (total - falhas) + ' de ' + total + ' verificações');
if (falhas > 0) process.exit(1);

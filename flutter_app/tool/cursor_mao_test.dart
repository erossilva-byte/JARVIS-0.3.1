import 'dart:io';

import 'package:jarvis_nova/core/cursor_mao.dart';

void main() {
  int falhas = 0;
  int total = 0;
  void ok(String nome, bool cond, [Object? det]) {
    total++;
    if (cond) {
      print('OK: $nome');
    } else {
      falhas++;
      print('FALHA: $nome${det != null ? ' -> $det' : ''}');
    }
  }

  const FRASES_VOZ_CURSOR_MAO = <String>[
    'Jarvis, modo cursor de mão',
    'modo cursor de mão',
    'Jarvis, ativar cursor de mão',
    'ligar o modo cursor',
    'Jarvis, desativar cursor de mão',
    'desligar o modo cursor',
    'sair do modo cursor',
    'Jarvis, estado do cursor de mão',
  ];
  const RESULTADOS_VOZ_CURSOR_MAO = <String>[
    'ativar', 'ativar', 'ativar', 'ativar',
    'desativar', 'desativar', 'desativar', 'estado',
  ];

  // 1. As 5 ações do cursor.
  ok('5 ações do cursor definidas', acoesCursorMao.length == 5, acoesCursorMao.length);
  ok('ação mover definida', acoesCursorMao[0].id == 'mover' && acoesCursorMao[0].nome == 'Mover');
  ok('ação clicar definida', acoesCursorMao[1].id == 'clicar' && acoesCursorMao[1].nome == 'Clique');
  ok('ação arrastar definida', acoesCursorMao[2].id == 'arrastar' && acoesCursorMao[2].nome == 'Arrastar');
  ok('ação tocar definida', acoesCursorMao[3].id == 'tocar' && acoesCursorMao[3].nome == 'Toque por coordenada');
  ok('ação zoom definida', acoesCursorMao[4].id == 'zoom' && acoesCursorMao[4].nome == 'Zoom');
  for (final a in acoesCursorMao) {
    ok('descrição de ${a.id} não vazia', a.descricao.length > 10);
  }

  // 2. Limites honestos.
  ok('texto sem modelo exato', textoSemModeloCursorMao == 'Detecção de mãos requer modelo que não está instalado.');
  ok('texto sem acessibilidade cita dispatchGesture', textoSemAcessibilidadeCursorMao.contains('dispatchGesture'));
  ok('limites citam dispatchGesture e MediaPipe',
      limitesCursorMao.any((l) => l.contains('dispatchGesture') && l.contains('MediaPipe')));
  ok('limites dizem que execução real depende do ambiente',
      limitesCursorMao.any((l) => l.contains('execução real depende do ambiente')));
  ok('limites dizem que nenhuma imagem é gravada',
      limitesCursorMao.any((l) => l.contains('Nenhuma imagem é gravada nem enviada.')));
  ok('limites separam do gesto de virar o celular',
      limitesCursorMao.any((l) => l.contains('Gestos e modo noturno')));

  // 3. Estado inicial e limites de área.
  final e0 = estadoInicialCursorMao(largura: 100, altura: 80);
  ok('estado inicial no centro', e0.x == 50 && e0.y == 40);
  ok('estado inicial invisível', e0.visivel == false && e0.arrastando == false);
  ok('estado inicial sem gesto', e0.ultimoGesto == null && e0.ultimaAcao == null);
  ok('estado inicial com área informada', e0.largura == 100 && e0.altura == 80);
  final ePadrao = estadoInicialCursorMao();
  ok('estado inicial padrão usa 1920x1080', ePadrao.largura == 1920 && ePadrao.altura == 1080);

  // 4. Mover o cursor.
  final m1 = moverCursorMao(e0, 10, 20);
  ok('mover ok', m1.ok == true && m1.estado.x == 10 && m1.estado.y == 20);
  ok('mover deixa visível', m1.estado.visivel == true);
  ok('mover atualiza última ação', m1.estado.ultimaAcao == 'mover');
  ok('mover feedback', m1.feedback == 'Cursor em 10, 20.');
  ok('mover fora da área é recusado', moverCursorMao(e0, -1, 5).ok == false);
  ok('mover fora da área devolve feedback', moverCursorMao(e0, 101, 5).feedback == textoCoordenadaInvalidaCursorMao);
  ok('mover além da largura é recusado', moverCursorMao(e0, 101, 5).ok == false);

  // 5. Clique.
  final cl = clicarCursorMao(e0, x: 30, y: 40);
  ok('clique ok', cl.ok == true && cl.estado.x == 30 && cl.estado.y == 40);
  ok('clique atualiza última ação', cl.estado.ultimaAcao == 'clicar');
  ok('clique limpa arrasto', cl.estado.arrastando == false);
  ok('clique sem coordenada usa posição atual', () {
    final e = moverCursorMao(e0, 7, 9).estado;
    final r = clicarCursorMao(e);
    return r.ok == true && r.estado.x == 7 && r.estado.y == 9;
  }());
  ok('clique fora da área é recusado', clicarCursorMao(e0, x: 200, y: 10).ok == false);

  // 6. Arrastar.
  final arr = iniciarArrastoCursorMao(e0, x: 5, y: 6);
  ok('iniciar arrasto ok', arr.ok == true && arr.estado.arrastando == true);
  ok('iniciar arrasto marca início', arr.estado.inicioArrastoX == 5 && arr.estado.inicioArrastoY == 6);
  ok('iniciar arrasto atualiza última ação', arr.estado.ultimaAcao == 'arrastar');
  final sol = soltarArrastoCursorMao(arr.estado, x: 15, y: 16);
  ok('soltar arrasto ok', sol.ok == true && sol.estado.arrastando == false);
  ok('soltar arrasto move para o fim', sol.estado.x == 15 && sol.estado.y == 16);
  ok('soltar arrasto limpa início', sol.estado.inicioArrastoX == null && sol.estado.inicioArrastoY == null);
  ok('soltar sem arrasto é recusado', soltarArrastoCursorMao(e0).motivo == 'nao-arrastando');
  ok('soltar fora da área é recusado', soltarArrastoCursorMao(arr.estado, x: 200, y: 10).ok == false);
  ok('iniciar arrasto fora da área é recusado', iniciarArrastoCursorMao(e0, x: -1, y: 5).ok == false);

  // 7. Toque por coordenada.
  final toc = tocarCoordenadaCursorMao(e0, 12, 13);
  ok('toque por coordenada ok', toc.ok == true && toc.estado.x == 12 && toc.estado.y == 13);
  ok('toque por coordenada cita acessibilidade', toc.feedback.contains(textoSemAcessibilidadeCursorMao));
  ok('toque por coordenada atualiza última ação', toc.estado.ultimaAcao == 'tocar');
  ok('toque por coordenada fora da área é recusado', tocarCoordenadaCursorMao(e0, 200, 10).ok == false);

  // 8. Alvo e feedback.
  final al = definirAlvoCursorMao(e0, 'botao ok');
  ok('definir alvo guarda o alvo', al.alvo == 'botao ok');
  ok('feedback inicial é inativo', feedbackCursorMao(e0) == textoCursorInativoCursorMao);
  ok('feedback depois de mover', feedbackCursorMao(m1.estado) == m1.feedback);

  // 9. Mapeamento gesto → cursor.
  final mp = gestoParaAcaoCursorMao('pinca');
  ok('pinça mapeia para zoom', mp != null && mp.gesto == 'pinca' && mp.acao.id == 'zoom' && mp.dx == 0 && mp.dy == 0);
  final mc = gestoParaAcaoCursorMao('dois_toques');
  ok('dois toques mapeiam para clique', mc != null && mc.gesto == 'dois_toques' && mc.acao.id == 'clicar');
  final md = gestoParaAcaoCursorMao('direita');
  ok('mão direita mapeia para mover à direita', md != null && md.acao.id == 'mover' && md.dx == passoMoverCursorMao && md.dy == 0);
  final me = gestoParaAcaoCursorMao('esquerda');
  ok('mão esquerda mapeia para mover à esquerda', me != null && me.acao.id == 'mover' && me.dx == -passoMoverCursorMao && me.dy == 0);
  ok('gesto desconhecido não mapeia', gestoParaAcaoCursorMao('voar') == null);

  // 10. Aplicar gesto ao cursor.
  final ap1 = aplicarGestoCursorMao(e0, 'dois_toques');
  ok('aplicar dois toques clica', ap1.ok == true && ap1.estado.ultimaAcao == 'clicar' && ap1.estado.ultimoGesto == 'dois_toques');
  final ap2 = aplicarGestoCursorMao(e0, 'direita');
  ok('aplicar mão direita move', ap2.ok == true && ap2.estado.x == e0.x + passoMoverCursorMao && ap2.estado.ultimaAcao == 'mover');
  final ap3 = aplicarGestoCursorMao(e0, 'pinca');
  ok('aplicar pinça registra zoom', ap3.ok == true && ap3.estado.ultimaAcao == 'zoom' && ap3.estado.ultimoGesto == 'pinca');
  ok('aplicar gesto desconhecido é recusado', aplicarGestoCursorMao(e0, 'voar').motivo == 'gesto-desconhecido');
  ok('aplicar gesto desconhecido devolve feedback', aplicarGestoCursorMao(e0, 'voar').feedback == textoGestoDesconhecidoCursorMao);

  // 11. Integração com gestos de mão.
  ok('integrarGestosCursorMao é verdadeiro', integrarGestosCursorMao() == true);

  // 12. Voz.
  for (var i = 0; i < FRASES_VOZ_CURSOR_MAO.length; i++) {
    final pedido = pedidoVozCursorMao(FRASES_VOZ_CURSOR_MAO[i]);
    ok('frase "${FRASES_VOZ_CURSOR_MAO[i]}" → ${RESULTADOS_VOZ_CURSOR_MAO[i]}',
        pedido == RESULTADOS_VOZ_CURSOR_MAO[i], pedido);
  }
  for (final frase in <String>['modo gestos', 'abre os gestos', 'cursor no rato', '', 'virar o celular']) {
    ok('frase "$frase" não é comando do cursor', pedidoVozCursorMao(frase) == null, pedidoVozCursorMao(frase));
  }
  ok('texto estado inativo', textoEstadoCursorMao(e0) == textoCursorInativoCursorMao);
  final vis = moverCursorMao(e0, 3, 4).estado;
  ok('texto estado visível', textoEstadoCursorMao(vis).contains('Cursor de mão em 3, 4.'));

  print('test_cursor_mao: ${total - falhas} de $total verificações');
  if (falhas > 0) exit(1);
}

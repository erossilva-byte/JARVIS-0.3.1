/* J.A.R.V.I.S. Nova — cursor de mão (fase P5, lógica pura).
 *
 * Sem detector real e sem toque sintético: este módulo define a lógica do
 * cursor de mão (posição, clique e arrastar), o mapeamento gesto → ação do
 * cursor e os limites honestos. A execução real depende de serviço de
 * acessibilidade (dispatchGesture) e de detecção de mãos (MediaPipe Hands),
 * que não estão disponíveis neste ambiente.
 *
 * Paridade: `flutter_app/lib/core/cursor_mao.dart` repete os mesmos ids,
 * nomes, descrições, textos e regras. `tests/test_p5_cursor_mao.py` confere.
 */
(function (raiz, fabrica) {
  var api = fabrica();
  if (typeof module === 'object' && module.exports) module.exports = api;
  if (raiz) raiz.CursorMaoJarvis = api;
})(typeof window !== 'undefined' ? window : (typeof globalThis !== 'undefined' ? globalThis : null), function () {
  'use strict';

  var LARGURA_PADRAO = 1920;
  var ALTURA_PADRAO = 1080;
  var PASSO_MOVER = 40;

  var TEXTO_SEM_MODELO = 'Detecção de mãos requer modelo que não está instalado.';
  var TEXTO_SEM_ACESSIBILIDADE = 'Toque por coordenada requer serviço de acessibilidade (dispatchGesture), que não está disponível neste ambiente.';
  var TEXTO_CURSOR_ATIVADO = 'Cursor de mão pronto. ' + TEXTO_SEM_MODELO + ' ' + TEXTO_SEM_ACESSIBILIDADE;
  var TEXTO_CURSOR_INATIVO = 'Cursor de mão desligado.';
  var TEXTO_COORDENADA_INVALIDA = 'Coordenada fora da área visível.';
  var TEXTO_GESTO_DESCONHECIDO = 'Gesto não reconhecido para o cursor.';
  var TEXTO_PEDIDO_DESCONHECIDO = 'Não entendi o pedido do cursor de mão.';

  var ACOES_CURSOR = [
    { id: 'mover', nome: 'Mover', descricao: 'Move o cursor para a posição indicada.' },
    { id: 'clicar', nome: 'Clique', descricao: 'Clica na posição atual do cursor.' },
    { id: 'arrastar', nome: 'Arrastar', descricao: 'Arrasta do ponto inicial até o ponto final.' },
    { id: 'tocar', nome: 'Toque por coordenada', descricao: 'Toca na coordenada indicada (requer dispatchGesture).' },
    { id: 'zoom', nome: 'Zoom', descricao: 'Aproxima ou afasta o conteúdo (pinça).' }
  ];

  var LIMITES_CURSOR_MAO = [
    'O controle real do celular com a mão requer serviço de acessibilidade (dispatchGesture) e detecção de mãos (MediaPipe), que não estão disponíveis neste ambiente.',
    'O módulo define apenas a lógica de posição, clique e arrasto; a execução real depende do ambiente.',
    'Nenhuma imagem é gravada nem enviada.',
    'Não confundir com “Gestos e modo noturno”: virar o celular para calar a voz é outro recurso.'
  ];

  function semAcento(texto) {
    var de = 'áàâãäéèêëíìîïóòôõöúùûüç';
    var para = 'aaaaaeeeeiiiiooooouuuuc';
    return String(texto == null ? '' : texto).toLowerCase().replace(/[áàâãäéèêëíìîïóòôõöúùûüç]/g, function (c) {
      return para.charAt(de.indexOf(c));
    });
  }

  function normalizar(texto) {
    return semAcento(texto)
      .replace(/[^a-z0-9 ]+/g, ' ')
      .replace(/\s+/g, ' ')
      .trim();
  }

  function limitar(valor, min, max) {
    var n = Number(valor);
    if (!isFinite(n)) n = 0;
    if (n < min) return min;
    if (n > max) return max;
    return Math.round(n);
  }

  function copiarEstado(e, largura, altura) {
    var l = largura != null ? largura : (e && e.largura != null ? e.largura : LARGURA_PADRAO);
    var a = altura != null ? altura : (e && e.altura != null ? e.altura : ALTURA_PADRAO);
    return {
      x: e && e.x != null ? e.x : 0,
      y: e && e.y != null ? e.y : 0,
      visivel: !!(e && e.visivel),
      arrastando: !!(e && e.arrastando),
      inicioArrastoX: e && e.inicioArrastoX != null ? e.inicioArrastoX : null,
      inicioArrastoY: e && e.inicioArrastoY != null ? e.inicioArrastoY : null,
      alvo: e && typeof e.alvo === 'string' ? e.alvo : '',
      ultimoGesto: e && e.ultimoGesto != null ? e.ultimoGesto : null,
      ultimaAcao: e && e.ultimaAcao != null ? e.ultimaAcao : null,
      feedback: e && typeof e.feedback === 'string' ? e.feedback : '',
      largura: l,
      altura: a
    };
  }

  function estadoInicialCursorMao(largura, altura) {
    var l = largura != null && largura > 0 ? Math.round(largura) : LARGURA_PADRAO;
    var a = altura != null && altura > 0 ? Math.round(altura) : ALTURA_PADRAO;
    return {
      x: Math.round(l / 2),
      y: Math.round(a / 2),
      visivel: false,
      arrastando: false,
      inicioArrastoX: null,
      inicioArrastoY: null,
      alvo: '',
      ultimoGesto: null,
      ultimaAcao: null,
      feedback: TEXTO_CURSOR_INATIVO,
      largura: l,
      altura: a
    };
  }

  function acharAcao(id) {
    for (var i = 0; i < ACOES_CURSOR.length; i++) if (ACOES_CURSOR[i].id === id) return ACOES_CURSOR[i];
    return null;
  }

  function dentroDosLimites(estado, x, y) {
    if (x < 0 || y < 0) return false;
    if (x > estado.largura || y > estado.altura) return false;
    return true;
  }

  function moverCursorMao(estado, x, y) {
    var atual = copiarEstado(estado);
    if (!dentroDosLimites(atual, x, y)) {
      return {
        ok: false,
        estado: atual,
        acao: null,
        motivo: 'fora-dos-limites',
        feedback: TEXTO_COORDENADA_INVALIDA
      };
    }
    var nx = limitar(x, 0, atual.largura);
    var ny = limitar(y, 0, atual.altura);
    var acao = acharAcao('mover');
    var novo = {
      x: nx,
      y: ny,
      visivel: true,
      arrastando: atual.arrastando,
      inicioArrastoX: atual.inicioArrastoX,
      inicioArrastoY: atual.inicioArrastoY,
      alvo: atual.alvo,
      ultimoGesto: atual.ultimoGesto,
      ultimaAcao: 'mover',
      feedback: 'Cursor em ' + nx + ', ' + ny + '.',
      largura: atual.largura,
      altura: atual.altura
    };
    return { ok: true, estado: novo, acao: acao, motivo: '', feedback: novo.feedback };
  }

  function clicarCursorMao(estado, x, y) {
    var atual = copiarEstado(estado);
    var cx = x != null ? x : atual.x;
    var cy = y != null ? y : atual.y;
    if (!dentroDosLimites(atual, cx, cy)) {
      return { ok: false, estado: atual, acao: null, motivo: 'fora-dos-limites', feedback: TEXTO_COORDENADA_INVALIDA };
    }
    var nx = limitar(cx, 0, atual.largura);
    var ny = limitar(cy, 0, atual.altura);
    var acao = acharAcao('clicar');
    var novo = {
      x: nx,
      y: ny,
      visivel: true,
      arrastando: false,
      inicioArrastoX: null,
      inicioArrastoY: null,
      alvo: atual.alvo,
      ultimoGesto: atual.ultimoGesto,
      ultimaAcao: 'clicar',
      feedback: 'Clique em ' + nx + ', ' + ny + '.',
      largura: atual.largura,
      altura: atual.altura
    };
    return { ok: true, estado: novo, acao: acao, motivo: '', feedback: novo.feedback };
  }

  function iniciarArrastoCursorMao(estado, x, y) {
    var atual = copiarEstado(estado);
    var cx = x != null ? x : atual.x;
    var cy = y != null ? y : atual.y;
    if (!dentroDosLimites(atual, cx, cy)) {
      return { ok: false, estado: atual, acao: null, motivo: 'fora-dos-limites', feedback: TEXTO_COORDENADA_INVALIDA };
    }
    var nx = limitar(cx, 0, atual.largura);
    var ny = limitar(cy, 0, atual.altura);
    var acao = acharAcao('arrastar');
    var novo = {
      x: nx,
      y: ny,
      visivel: true,
      arrastando: true,
      inicioArrastoX: nx,
      inicioArrastoY: ny,
      alvo: atual.alvo,
      ultimoGesto: atual.ultimoGesto,
      ultimaAcao: 'arrastar',
      feedback: 'Arrasto iniciado em ' + nx + ', ' + ny + '.',
      largura: atual.largura,
      altura: atual.altura
    };
    return { ok: true, estado: novo, acao: acao, motivo: 'inicio', feedback: novo.feedback };
  }

  function soltarArrastoCursorMao(estado, x, y) {
    var atual = copiarEstado(estado);
    if (!atual.arrastando) {
      return { ok: false, estado: atual, acao: null, motivo: 'nao-arrastando', feedback: 'Nenhum arrasto em andamento.' };
    }
    var cx = x != null ? x : atual.x;
    var cy = y != null ? y : atual.y;
    if (!dentroDosLimites(atual, cx, cy)) {
      return { ok: false, estado: atual, acao: null, motivo: 'fora-dos-limites', feedback: TEXTO_COORDENADA_INVALIDA };
    }
    var nx = limitar(cx, 0, atual.largura);
    var ny = limitar(cy, 0, atual.altura);
    var inicio = (atual.inicioArrastoX != null ? atual.inicioArrastoX : atual.x) + ', ' +
                 (atual.inicioArrastoY != null ? atual.inicioArrastoY : atual.y);
    var acao = acharAcao('arrastar');
    var novo = {
      x: nx,
      y: ny,
      visivel: true,
      arrastando: false,
      inicioArrastoX: null,
      inicioArrastoY: null,
      alvo: atual.alvo,
      ultimoGesto: atual.ultimoGesto,
      ultimaAcao: 'arrastar',
      feedback: 'Arrasto de ' + inicio + ' até ' + nx + ', ' + ny + '.',
      largura: atual.largura,
      altura: atual.altura
    };
    return { ok: true, estado: novo, acao: acao, motivo: 'fim', feedback: novo.feedback };
  }

  function tocarCoordenadaCursorMao(estado, x, y) {
    var atual = copiarEstado(estado);
    if (!dentroDosLimites(atual, x, y)) {
      return { ok: false, estado: atual, acao: null, motivo: 'fora-dos-limites', feedback: TEXTO_COORDENADA_INVALIDA };
    }
    var nx = limitar(x, 0, atual.largura);
    var ny = limitar(y, 0, atual.altura);
    var acao = acharAcao('tocar');
    var novo = {
      x: nx,
      y: ny,
      visivel: true,
      arrastando: false,
      inicioArrastoX: null,
      inicioArrastoY: null,
      alvo: atual.alvo,
      ultimoGesto: atual.ultimoGesto,
      ultimaAcao: 'tocar',
      feedback: 'Toque por coordenada em ' + nx + ', ' + ny + '. ' + TEXTO_SEM_ACESSIBILIDADE,
      largura: atual.largura,
      altura: atual.altura
    };
    return { ok: true, estado: novo, acao: acao, motivo: 'coordenada', feedback: novo.feedback };
  }

  function definirAlvoCursorMao(estado, alvo) {
    var atual = copiarEstado(estado);
    return {
      x: atual.x,
      y: atual.y,
      visivel: atual.visivel,
      arrastando: atual.arrastando,
      inicioArrastoX: atual.inicioArrastoX,
      inicioArrastoY: atual.inicioArrastoY,
      alvo: String(alvo == null ? '' : alvo),
      ultimoGesto: atual.ultimoGesto,
      ultimaAcao: atual.ultimaAcao,
      feedback: atual.feedback,
      largura: atual.largura,
      altura: atual.altura
    };
  }

  function gestoParaAcaoCursorMao(id) {
    var mapa = {
      'pinca': { gesto: 'pinca', acao: 'zoom', dx: 0, dy: 0 },
      'dois_toques': { gesto: 'dois_toques', acao: 'clicar', dx: 0, dy: 0 },
      'direita': { gesto: 'direita', acao: 'mover', dx: PASSO_MOVER, dy: 0 },
      'esquerda': { gesto: 'esquerda', acao: 'mover', dx: -PASSO_MOVER, dy: 0 }
    };
    var m = mapa[String(id == null ? '' : id)];
    return m ? { gesto: m.gesto, acao: acharAcao(m.acao), dx: m.dx, dy: m.dy } : null;
  }

  function aplicarGestoCursorMao(estado, gestoId, agora) {
    void agora;
    var atual = copiarEstado(estado);
    var mapa = gestoParaAcaoCursorMao(gestoId);
    if (!mapa || !mapa.acao) {
      return { ok: false, estado: atual, gesto: null, acao: null, motivo: 'gesto-desconhecido', feedback: TEXTO_GESTO_DESCONHECIDO };
    }
    if (mapa.acao.id === 'mover') {
      var r = moverCursorMao(atual, atual.x + mapa.dx, atual.y + mapa.dy);
      if (r.ok) {
        r.estado.ultimoGesto = mapa.gesto;
        r.estado.ultimaAcao = 'mover';
      }
      return { ok: r.ok, estado: r.estado, gesto: mapa.gesto, acao: mapa.acao, motivo: r.motivo, feedback: r.feedback };
    }
    if (mapa.acao.id === 'clicar') {
      var rc = clicarCursorMao(atual, atual.x, atual.y);
      if (rc.ok) {
        rc.estado.ultimoGesto = mapa.gesto;
        rc.estado.ultimaAcao = 'clicar';
      }
      return { ok: rc.ok, estado: rc.estado, gesto: mapa.gesto, acao: mapa.acao, motivo: rc.motivo, feedback: rc.feedback };
    }
    if (mapa.acao.id === 'zoom') {
      var novoZoom = {
        x: atual.x,
        y: atual.y,
        visivel: atual.visivel,
        arrastando: atual.arrastando,
        inicioArrastoX: atual.inicioArrastoX,
        inicioArrastoY: atual.inicioArrastoY,
        alvo: atual.alvo,
        ultimoGesto: mapa.gesto,
        ultimaAcao: 'zoom',
        feedback: 'Gesto: pinça. Aproxima ou afasta o conteúdo.',
        largura: atual.largura,
        altura: atual.altura
      };
      return { ok: true, estado: novoZoom, gesto: mapa.gesto, acao: mapa.acao, motivo: '', feedback: novoZoom.feedback };
    }
    return { ok: false, estado: atual, gesto: mapa.gesto, acao: mapa.acao, motivo: 'nao-implementado', feedback: TEXTO_PEDIDO_DESCONHECIDO };
  }

  function feedbackCursorMao(estado) {
    if (estado && typeof estado.feedback === 'string' && estado.feedback) return estado.feedback;
    return TEXTO_CURSOR_INATIVO;
  }

  function integrarGestosCursorMao() {
    return typeof window !== 'undefined' && !!window.GestosMaoJarvis;
  }

  function pedidoVozCursorMao(texto) {
    var n = normalizar(texto).replace(/^(?:jarvis|jarves|jervis|gervis|garvis|charvis|jarbis|jarvez|jarvs|jarvi)\b\s*/, '');
    if (!n) return null;
    if (/^(?:(?:ativar|ative|ligar|liga|iniciar|inicia|abrir|abre) (?:o )?(?:modo )?(?:cursor de mao|cursor)|modo cursor de mao|cursor de mao|modo cursor)$/.test(n)) return 'ativar';
    if (/^(?:desativar|desative|desligar|desliga|sair do|parar|para|encerrar|encerra) (?:o )?(?:modo )?(?:cursor de mao|cursor)$/.test(n)) return 'desativar';
    if (/^(?:estado|status|como (?:esta|ta)) (?:do |dos )?(?:o )?(?:modo )?(?:cursor de mao|cursor)$/.test(n)) return 'estado';
    return null;
  }

  function textoEstadoCursorMao(estado) {
    var atual = copiarEstado(estado);
    if (!atual.visivel) return TEXTO_CURSOR_INATIVO;
    return 'Cursor de mão em ' + atual.x + ', ' + atual.y + '. ' + TEXTO_SEM_MODELO;
  }

  function executarPedidoVozCursorMao(estado, pedido, agora) {
    void agora;
    if (pedido === 'ativar') {
      var ligado = estadoInicialCursorMao(estado && estado.largura ? estado.largura : LARGURA_PADRAO, estado && estado.altura ? estado.altura : ALTURA_PADRAO);
      ligado.visivel = true;
      ligado.feedback = TEXTO_CURSOR_ATIVADO;
      return { ok: true, estado: ligado, fala: TEXTO_CURSOR_ATIVADO, feedback: TEXTO_CURSOR_ATIVADO, registro: 'cursor de mao: modo ativado' };
    }
    if (pedido === 'desativar') {
      var desligado = estadoInicialCursorMao(estado && estado.largura ? estado.largura : LARGURA_PADRAO, estado && estado.altura ? estado.altura : ALTURA_PADRAO);
      desligado.visivel = false;
      desligado.feedback = TEXTO_CURSOR_INATIVO;
      return { ok: true, estado: desligado, fala: TEXTO_CURSOR_INATIVO, feedback: TEXTO_CURSOR_INATIVO, registro: 'cursor de mao: modo desativado' };
    }
    if (pedido === 'estado') {
      var atual = copiarEstado(estado);
      var fala = textoEstadoCursorMao(atual);
      return { ok: true, estado: atual, fala: fala, feedback: fala, registro: 'cursor de mao: ' + (atual.visivel ? 'ligado' : 'desligado') };
    }
    return { ok: false, estado: copiarEstado(estado), fala: TEXTO_PEDIDO_DESCONHECIDO, feedback: TEXTO_PEDIDO_DESCONHECIDO, registro: 'cursor de mao: pedido nao reconhecido' };
  }

  return {
    LARGURA_PADRAO: LARGURA_PADRAO,
    ALTURA_PADRAO: ALTURA_PADRAO,
    PASSO_MOVER: PASSO_MOVER,
    TEXTO_SEM_MODELO: TEXTO_SEM_MODELO,
    TEXTO_SEM_ACESSIBILIDADE: TEXTO_SEM_ACESSIBILIDADE,
    TEXTO_CURSOR_ATIVADO: TEXTO_CURSOR_ATIVADO,
    TEXTO_CURSOR_INATIVO: TEXTO_CURSOR_INATIVO,
    TEXTO_COORDENADA_INVALIDA: TEXTO_COORDENADA_INVALIDA,
    TEXTO_GESTO_DESCONHECIDO: TEXTO_GESTO_DESCONHECIDO,
    TEXTO_PEDIDO_DESCONHECIDO: TEXTO_PEDIDO_DESCONHECIDO,
    ACOES_CURSOR: ACOES_CURSOR,
    LIMITES_CURSOR_MAO: LIMITES_CURSOR_MAO,
    estadoInicialCursorMao: estadoInicialCursorMao,
    limitar: limitar,
    moverCursorMao: moverCursorMao,
    clicarCursorMao: clicarCursorMao,
    iniciarArrastoCursorMao: iniciarArrastoCursorMao,
    soltarArrastoCursorMao: soltarArrastoCursorMao,
    tocarCoordenadaCursorMao: tocarCoordenadaCursorMao,
    definirAlvoCursorMao: definirAlvoCursorMao,
    gestoParaAcaoCursorMao: gestoParaAcaoCursorMao,
    aplicarGestoCursorMao: aplicarGestoCursorMao,
    feedbackCursorMao: feedbackCursorMao,
    integrarGestosCursorMao: integrarGestosCursorMao,
    pedidoVozCursorMao: pedidoVozCursorMao,
    textoEstadoCursorMao: textoEstadoCursorMao,
    executarPedidoVozCursorMao: executarPedidoVozCursorMao
  };
});

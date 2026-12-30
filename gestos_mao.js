/* J.A.R.V.I.S. Nova — gestos de mão (fase P4, lógica pura).
 *
 * Sem detector real: este módulo define os 4 gestos (pinça, mão direita, mão
 * esquerda e dois toques), as 4 ações associadas (zoom, avançar, voltar e
 * clique), o mapeamento gesto → ação e o modo gestos de mão (ativar,
 * desativar, timeout de 5 minutos e feedback visual em texto).
 *
 * A detecção real de mãos (MediaPipe Hands) não está instalada: o módulo não
 * acessa a câmera, não grava imagem e diz isso com todas as letras.
 *
 * Paridade: `flutter_app/lib/core/gestos_mao.dart` repete os mesmos ids,
 * nomes, descrições, textos e regras. `tests/test_p4_gestos_mao.py` confere.
 */
(function (raiz, fabrica) {
  var api = fabrica();
  if (typeof module === 'object' && module.exports) module.exports = api;
  if (raiz) raiz.GestosMaoJarvis = api;
})(typeof window !== 'undefined' ? window : (typeof globalThis !== 'undefined' ? globalThis : null), function () {
  'use strict';

  var GESTOS = [
    { id: 'pinca', nome: 'Pinça', acao: 'zoom', descricao: 'Junta o polegar e o indicador para aproximar ou afastar o conteúdo.' },
    { id: 'direita', nome: 'Mão direita', acao: 'avancar', descricao: 'Mão direita aberta e virada para o lado: avança para o próximo item ou tela.' },
    { id: 'esquerda', nome: 'Mão esquerda', acao: 'voltar', descricao: 'Mão esquerda aberta e virada para o lado: volta para o item ou tela anterior.' },
    { id: 'dois_toques', nome: 'Dois toques', acao: 'clique', descricao: 'Dois toques rápidos com o indicador no ar: confirma o clique no alvo em foco.' }
  ];

  var ACOES = [
    { id: 'zoom', nome: 'Zoom', descricao: 'Aproxima ou afasta o conteúdo.' },
    { id: 'avancar', nome: 'Avançar', descricao: 'Avança para o próximo item ou tela.' },
    { id: 'voltar', nome: 'Voltar', descricao: 'Volta para o item ou tela anterior.' },
    { id: 'clique', nome: 'Clique', descricao: 'Confirma o alvo em foco.' }
  ];

  var TEMPO_LIMITE_MS = 5 * 60 * 1000;
  var TEXTO_SEM_MODELO = 'Detecção de mãos requer modelo que não está instalado.';
  var TEXTO_MODO_ATIVADO = 'Modo gestos de mão ativado. ' + TEXTO_SEM_MODELO + ' Gestos: pinça para zoom, mão direita para avançar, mão esquerda para voltar e dois toques para clique. O modo desliga sozinho em 5 minutos.';
  var TEXTO_MODO_DESATIVADO = 'Modo gestos de mão desativado.';
  var TEXTO_MODO_EXPIRADO = 'Modo gestos de mão desligado sozinho depois de 5 minutos.';
  var TEXTO_GESTO_DESCONHECIDO = 'Gesto não reconhecido.';
  var TEXTO_MODO_INATIVO = 'Modo gestos de mão desligado.';
  var TEXTO_PEDIDO_DESCONHECIDO = 'Não entendi o pedido de gestos de mão.';

  var LIMITES_GESTOS_MAO = [
    'A detecção real de mãos (MediaPipe Hands) não está disponível: o modo gestos de mão só define e mapeia os gestos, sem acessar a câmera.',
    'O modo gestos de mão desliga sozinho depois de 5 minutos.',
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

  function copiarEstado(e) {
    return {
      ativo: !!(e && e.ativo),
      iniciadoEm: e && e.iniciadoEm != null ? e.iniciadoEm : null,
      ultimoGesto: e && e.ultimoGesto != null ? e.ultimoGesto : null,
      ultimaAcao: e && e.ultimaAcao != null ? e.ultimaAcao : null,
      feedback: e && typeof e.feedback === 'string' ? e.feedback : '',
      motivo: e && typeof e.motivo === 'string' ? e.motivo : ''
    };
  }

  function estadoInicialGestosMao() {
    return { ativo: false, iniciadoEm: null, ultimoGesto: null, ultimaAcao: null, feedback: '', motivo: '' };
  }

  function tempoLimite(timeoutMs) {
    var n = Number(timeoutMs);
    return n > 0 ? Math.round(n) : TEMPO_LIMITE_MS;
  }

  function tempoRestanteGestosMao(estado, agora, timeoutMs) {
    if (!estado || !estado.ativo || estado.iniciadoEm == null) return 0;
    var limite = tempoLimite(timeoutMs);
    var passou = Math.max(0, Math.round(Number(agora) || 0) - estado.iniciadoEm);
    return passou >= limite ? 0 : limite - passou;
  }

  function ativarModoGestosMao(estado, agora, timeoutMs) {
    void timeoutMs;
    var inicio = Math.max(0, Math.round(Number(agora) || 0));
    return {
      ativo: true,
      iniciadoEm: inicio,
      ultimoGesto: null,
      ultimaAcao: null,
      feedback: TEXTO_MODO_ATIVADO,
      motivo: 'ativado'
    };
  }

  function desativarModoGestosMao(estado, motivo) {
    void estado;
    return {
      ativo: false,
      iniciadoEm: null,
      ultimoGesto: null,
      ultimaAcao: null,
      feedback: TEXTO_MODO_DESATIVADO,
      motivo: motivo || 'desativado'
    };
  }

  function expirarGestosMao(estado, agora, timeoutMs) {
    var atual = copiarEstado(estado);
    if (!atual.ativo) return atual;
    if (tempoRestanteGestosMao(atual, agora, timeoutMs) > 0) return atual;
    return {
      ativo: false,
      iniciadoEm: null,
      ultimoGesto: null,
      ultimaAcao: null,
      feedback: TEXTO_MODO_EXPIRADO,
      motivo: 'tempo'
    };
  }

  function acharGesto(id) {
    for (var i = 0; i < GESTOS.length; i++) if (GESTOS[i].id === id) return GESTOS[i];
    return null;
  }

  function acharAcao(id) {
    for (var i = 0; i < ACOES.length; i++) if (ACOES[i].id === id) return ACOES[i];
    return null;
  }

  function mapearGestoGestosMao(id) {
    var gesto = acharGesto(String(id == null ? '' : id));
    if (!gesto) return null;
    return { gesto: gesto, acao: acharAcao(gesto.acao) };
  }

  function reconhecerGestoGestosMao(estado, id, agora, timeoutMs) {
    var atual = expirarGestosMao(estado, agora, timeoutMs);
    if (!atual.ativo) {
      var expirou = atual.motivo === 'tempo';
      return {
        ok: false,
        estado: atual,
        gesto: null,
        acao: null,
        motivo: expirou ? 'tempo' : 'inativo',
        feedback: expirou ? atual.feedback : TEXTO_MODO_INATIVO
      };
    }
    var mapa = mapearGestoGestosMao(id);
    if (!mapa) {
      return {
        ok: false,
        estado: atual,
        gesto: null,
        acao: null,
        motivo: 'gesto-desconhecido',
        feedback: TEXTO_GESTO_DESCONHECIDO
      };
    }
    var feedback = 'Gesto: ' + mapa.gesto.nome + '. ' + mapa.acao.descricao;
    var novo = {
      ativo: true,
      iniciadoEm: atual.iniciadoEm,
      ultimoGesto: mapa.gesto.id,
      ultimaAcao: mapa.acao.id,
      feedback: feedback,
      motivo: ''
    };
    return { ok: true, estado: novo, gesto: mapa.gesto, acao: mapa.acao, motivo: '', feedback: feedback };
  }

  function feedbackGestosMao(estado) {
    if (estado && typeof estado.feedback === 'string' && estado.feedback) return estado.feedback;
    return TEXTO_MODO_INATIVO;
  }

  function pedidoVozGestosMao(texto) {
    var n = normalizar(texto).replace(/^(?:jarvis|jarves|jervis|gervis|garvis|charvis|jarbis|jarvez|jarvs|jarvi)\b\s*/, '');
    if (!n) return null;
    if (/^(?:desativar|desative|desligar|desliga|sair do|parar|para|encerrar|encerra) (?:o )?(?:modo )?gestos de mao$/.test(n)) return 'desativar';
    if (/^(?:(?:ativar|ative|ligar|liga|iniciar|inicia|entrar no|abrir|abre) (?:o )?(?:modo )?gestos de mao|modo gestos de mao|gestos de mao)$/.test(n)) return 'ativar';
    if (/^(?:estado|status|como (?:esta|ta)) (?:do |dos )?(?:o )?(?:modo )?gestos de mao$/.test(n)) return 'estado';
    return null;
  }

  function textoEstadoGestosMao(estado, agora, timeoutMs) {
    var atual = expirarGestosMao(estado, agora, timeoutMs);
    if (!atual.ativo) {
      return atual.motivo === 'tempo' ? TEXTO_MODO_EXPIRADO : TEXTO_MODO_DESATIVADO;
    }
    var restante = tempoRestanteGestosMao(atual, agora, timeoutMs);
    var minutos = Math.max(1, Math.ceil(restante / 60000));
    var tempo = minutos === 1 ? '1 minuto restante' : minutos + ' minutos restantes';
    return 'Modo gestos de mão ligado, com ' + tempo + '. ' + TEXTO_SEM_MODELO;
  }

  function executarPedidoVozGestosMao(estado, pedido, agora, timeoutMs) {
    if (pedido === 'ativar') {
      var ligado = ativarModoGestosMao(estado, agora, timeoutMs);
      return {
        ok: true,
        estado: ligado,
        fala: TEXTO_MODO_ATIVADO,
        feedback: TEXTO_MODO_ATIVADO,
        registro: 'gestos de mao: modo ativado'
      };
    }
    if (pedido === 'desativar') {
      var desligado = desativarModoGestosMao(estado, 'desativado');
      return {
        ok: true,
        estado: desligado,
        fala: TEXTO_MODO_DESATIVADO,
        feedback: TEXTO_MODO_DESATIVADO,
        registro: 'gestos de mao: modo desativado'
      };
    }
    if (pedido === 'estado') {
      var atual = expirarGestosMao(estado, agora, timeoutMs);
      var fala = textoEstadoGestosMao(atual, agora, timeoutMs);
      return {
        ok: true,
        estado: atual,
        fala: fala,
        feedback: fala,
        registro: 'gestos de mao: ' + (atual.ativo ? 'ligado' : 'desligado')
      };
    }
    return {
      ok: false,
      estado: copiarEstado(estado),
      fala: TEXTO_PEDIDO_DESCONHECIDO,
      feedback: TEXTO_PEDIDO_DESCONHECIDO,
      registro: 'gestos de mao: pedido nao reconhecido'
    };
  }

  return {
    GESTOS: GESTOS,
    ACOES: ACOES,
    TEMPO_LIMITE_MS: TEMPO_LIMITE_MS,
    TEXTO_SEM_MODELO: TEXTO_SEM_MODELO,
    TEXTO_MODO_ATIVADO: TEXTO_MODO_ATIVADO,
    TEXTO_MODO_DESATIVADO: TEXTO_MODO_DESATIVADO,
    TEXTO_MODO_EXPIRADO: TEXTO_MODO_EXPIRADO,
    TEXTO_GESTO_DESCONHECIDO: TEXTO_GESTO_DESCONHECIDO,
    TEXTO_MODO_INATIVO: TEXTO_MODO_INATIVO,
    TEXTO_PEDIDO_DESCONHECIDO: TEXTO_PEDIDO_DESCONHECIDO,
    LIMITES_GESTOS_MAO: LIMITES_GESTOS_MAO,
    estadoInicialGestosMao: estadoInicialGestosMao,
    tempoRestanteGestosMao: tempoRestanteGestosMao,
    ativarModoGestosMao: ativarModoGestosMao,
    desativarModoGestosMao: desativarModoGestosMao,
    expirarGestosMao: expirarGestosMao,
    mapearGestoGestosMao: mapearGestoGestosMao,
    reconhecerGestoGestosMao: reconhecerGestoGestosMao,
    feedbackGestosMao: feedbackGestosMao,
    pedidoVozGestosMao: pedidoVozGestosMao,
    textoEstadoGestosMao: textoEstadoGestosMao,
    executarPedidoVozGestosMao: executarPedidoVozGestosMao
  };
});

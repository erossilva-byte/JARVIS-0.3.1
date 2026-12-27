/* J.A.R.V.I.S. Nova — orquestrador do fluxo de voz/STT (puro).

   Máquina de estados de uma interação por voz: ocioso → ouvindo →
   transcrevendo → pensando → falando → ocioso, com erro e cancelado.
   Decide transições, retry com backoff, timeout, cancelamento e quando é
   seguro falar (microfone fechado, texto não vazio, voz disponível).
   Não abre microfone nem fala: só decide e transiciona. Sem DOM, rede.
*/
(function (raiz, fabrica) {
  const api = fabrica();
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  if (raiz) raiz.FluxoVoz = api;
})(typeof window !== 'undefined' ? window : null, function () {
  'use strict';

  const ESTADOS = ['ocioso', 'ouvindo', 'transcrevendo', 'pensando', 'falando', 'erro', 'cancelado'];
  const BACKOFF_BASE = 500;
  const BACKOFF_FATOR = 2;
  const BACKOFF_TETO = 8000;
  const MAX_HISTORICO = 50;

  function _agora(opts) {
    opts = opts || {};
    return (typeof opts.agora === 'number') ? opts.agora : Date.now();
  }

  function _registrar(fluxo, de, para, quando, motivo) {
    if (!Array.isArray(fluxo.historico)) fluxo.historico = [];
    fluxo.historico.push({ de: de, para: para, quando: quando, motivo: motivo || '' });
    if (fluxo.historico.length > MAX_HISTORICO) fluxo.historico.shift();
  }

  function _transicionar(fluxo, para, agora, motivo) {
    const de = fluxo.estado;
    if (de === para) {
      return { ok: true, estado: para, mudou: false };
    }
    fluxo.estado = para;
    _registrar(fluxo, de, para, agora, motivo);
    return { ok: true, estado: para, mudou: true };
  }

  function criarFluxo() {
    return {
      estado: 'ocioso',
      historico: [],
      tentativas: 0,
      inicioMs: null,
      canceladoMotivo: '',
      transcricao: '',
      resposta: ''
    };
  }

  function iniciar(fluxo, opts) {
    opts = opts || {};
    if (fluxo.estado !== 'ocioso' && fluxo.estado !== 'erro' && fluxo.estado !== 'cancelado') {
      return { ok: false, motivo: 'estado-invalido', estado: fluxo.estado };
    }
    if (fluxo.estado === 'erro' || fluxo.estado === 'cancelado') {
      fluxo.estado = 'ocioso';
    }
    const agora = _agora(opts);
    fluxo.inicioMs = agora;
    fluxo.tentativas = 0;
    fluxo.canceladoMotivo = '';
    fluxo.transcricao = '';
    fluxo.resposta = '';
    return _transicionar(fluxo, 'ouvindo', agora, 'iniciar');
  }

  function detectarFala(fluxo, opts) {
    opts = opts || {};
    if (fluxo.estado !== 'ouvindo') {
      return { ok: false, motivo: 'estado-invalido', estado: fluxo.estado };
    }
    const agora = _agora(opts);
    const texto = _str(opts.texto);
    if (!texto) {
      return { ok: true, estado: fluxo.estado, aguardando: true };
    }
    return _transicionar(fluxo, 'transcrevendo', agora, 'fala-detectada');
  }

  function _str(v) {
    if (v == null) return '';
    return String(v).trim();
  }

  function transcrever(fluxo, opts) {
    opts = opts || {};
    if (fluxo.estado !== 'transcrevendo') {
      return { ok: false, motivo: 'estado-invalido', estado: fluxo.estado };
    }
    const agora = _agora(opts);
    if (opts.ok === false || opts.erro) {
      fluxo.tentativas = (fluxo.tentativas || 0) + 1;
      return _transicionar(fluxo, 'erro', agora, 'stt-falhou: ' + (opts.erro || ''));
    }
    const texto = _str(opts.texto);
    if (!texto) {
      fluxo.tentativas = (fluxo.tentativas || 0) + 1;
      return _transicionar(fluxo, 'erro', agora, 'transcricao-vazia');
    }
    fluxo.transcricao = texto;
    return _transicionar(fluxo, 'pensando', agora, 'transcricao-pronta');
  }

  function pensar(fluxo, opts) {
    opts = opts || {};
    if (fluxo.estado !== 'pensando') {
      return { ok: false, motivo: 'estado-invalido', estado: fluxo.estado };
    }
    const agora = _agora(opts);
    if (opts.ok === false || opts.erro) {
      fluxo.tentativas = (fluxo.tentativas || 0) + 1;
      return _transicionar(fluxo, 'erro', agora, 'ia-falhou: ' + (opts.erro || ''));
    }
    const resposta = _str(opts.resposta);
    if (!resposta) {
      return _transicionar(fluxo, 'ocioso', agora, 'sem-resposta');
    }
    fluxo.resposta = resposta;
    return _transicionar(fluxo, 'falando', agora, 'resposta-pronta');
  }

  function falar(fluxo, opts) {
    opts = opts || {};
    if (fluxo.estado !== 'falando') {
      return { ok: false, motivo: 'estado-invalido', estado: fluxo.estado };
    }
    const agora = _agora(opts);
    if (opts.interrompido) {
      fluxo.canceladoMotivo = opts.motivo || 'interrompido';
      return _transicionar(fluxo, 'cancelado', agora, 'interrompido');
    }
    if (opts.ok === false || opts.erro) {
      fluxo.tentativas = (fluxo.tentativas || 0) + 1;
      return _transicionar(fluxo, 'erro', agora, 'tts-falhou: ' + (opts.erro || ''));
    }
    return _transicionar(fluxo, 'ocioso', agora, 'fala-concluida');
  }

  function cancelar(fluxo, opts) {
    opts = opts || {};
    const agora = _agora(opts);
    const motivo = opts.motivo || 'cancelado-pelo-usuario';
    if (fluxo.estado === 'ocioso') {
      return { ok: true, estado: 'ocioso', mudou: false };
    }
    fluxo.canceladoMotivo = motivo;
    return _transicionar(fluxo, 'cancelado', agora, motivo);
  }

  function recuperar(fluxo, opts) {
    opts = opts || {};
    const agora = _agora(opts);
    if (fluxo.estado === 'ocioso') {
      return { ok: true, estado: 'ocioso', mudou: false };
    }
    return _transicionar(fluxo, 'ocioso', agora, 'recuperado');
  }

  function podeFalar(fluxo, opts) {
    opts = opts || {};
    const texto = _str(opts.texto);
    if (!texto) return { pode: false, motivo: 'texto-vazio' };
    if (opts.microfoneAberto) return { pode: false, motivo: 'microfone-aberto' };
    const pol = opts.politicaVoz;
    if (pol && pol.rota === 'nenhuma') return { pode: false, motivo: 'sem-voz-disponivel' };
    return { pode: true, motivo: '' };
  }

  function retry(fluxo, opts) {
    opts = opts || {};
    const maxTentativas = (typeof opts.maxTentativas === 'number') ? opts.maxTentativas : 3;
    const tentativa = fluxo.tentativas || 0;
    if (tentativa >= maxTentativas) {
      return { podeRetentar: false, tentativa: tentativa, atrasoMs: 0, motivo: 'limite-de-tentativas' };
    }
    const atraso = Math.min(BACKOFF_BASE * Math.pow(BACKOFF_FATOR, tentativa), BACKOFF_TETO);
    return { podeRetentar: true, tentativa: tentativa + 1, atrasoMs: Math.round(atraso), motivo: '' };
  }

  function timeout(fluxo, opts) {
    opts = opts || {};
    const limiteMs = (typeof opts.limiteMs === 'number') ? opts.limiteMs : 30000;
    const agora = _agora(opts);
    if (fluxo.inicioMs == null) {
      return { expirado: false, restanteMs: limiteMs, decorridoMs: 0 };
    }
    const decorrido = agora - fluxo.inicioMs;
    const restante = limiteMs - decorrido;
    return { expirado: restante <= 0, restanteMs: Math.max(0, restante), decorridoMs: decorrido };
  }

  function resumo(fluxo) {
    const agora = Date.now();
    const duracao = fluxo.inicioMs != null ? agora - fluxo.inicioMs : 0;
    return {
      estado: fluxo.estado,
      tentativas: fluxo.tentativas || 0,
      duracaoMs: duracao,
      canceladoMotivo: fluxo.canceladoMotivo || '',
      totalTransicoes: (fluxo.historico || []).length
    };
  }

  function historico(fluxo) {
    return (fluxo.historico || []).slice();
  }

  return {
    ESTADOS: ESTADOS,
    BACKOFF_BASE: BACKOFF_BASE,
    BACKOFF_FATOR: BACKOFF_FATOR,
    BACKOFF_TETO: BACKOFF_TETO,
    criarFluxo: criarFluxo,
    iniciar: iniciar,
    detectarFala: detectarFala,
    transcrever: transcrever,
    pensar: pensar,
    falar: falar,
    cancelar: cancelar,
    recuperar: recuperar,
    podeFalar: podeFalar,
    retry: retry,
    timeout: timeout,
    resumo: resumo,
    historico: historico
  };
});
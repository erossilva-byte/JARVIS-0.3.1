/* J.A.R.V.I.S. Nova — escuta_voz: nível, atividade de voz e barge-in (Fase 4).
 *
 * (escuta.js, que já existia, cuida da captura com pré-roll e do detector de fluxo; este
 * módulo é outro: mede nível em dBFS e decide barge-in.)
 *
 * A Fase 4 pede "interromper a fala do Jarvis quando o usuário começar a falar (barge-in),
 * com cancelamento de eco" e "detecção de atividade de voz". O app cancelava a fala só por
 * botão: nada olhava o microfone enquanto ele falava.
 *
 * Este módulo é puro (sem DOM, sem rede, sem áudio do sistema): recebe blocos de amostras
 * float e devolve nível em dBFS, piso de ruído adaptativo e os eventos de início e fim de
 * fala. Assim o detector pode ser medido com sinais sintéticos, sem microfone.
 *
 * Decisões:
 *  - limiar = piso de ruído + margem; a margem cai conforme a sensibilidade sobe (15 → 6 dB);
 *  - o piso acompanha o ambiente devagar (3% por bloco) e só enquanto não há fala;
 *  - cauda (hangover) evita cortar a fala nas pausas naturais entre palavras;
 *  - barge-in exige fala contínua por um mínimo (padrão 300 ms), para tosse ou estalo não
 *    derrubarem a resposta.
 */
(function (raiz) {
  'use strict';

  var DB_MIN = -100;

  function limitar(v, min, max) {
    var n = Number(v);
    if (!isFinite(n)) return min;
    return Math.max(min, Math.min(max, n));
  }

  /** Nível RMS em dBFS e pico absoluto de um bloco de amostras. */
  function nivel(amostras) {
    if (!amostras || !amostras.length) return { db: DB_MIN, pico: 0 };
    var soma = 0, pico = 0;
    for (var i = 0; i < amostras.length; i++) {
      var v = amostras[i];
      soma += v * v;
      var a = Math.abs(v);
      if (a > pico) pico = a;
    }
    var rms = Math.sqrt(soma / amostras.length);
    var db = 20 * Math.log10(rms > 0 ? rms : 1e-10);
    if (db < DB_MIN) db = DB_MIN;
    if (db > 0) db = 0;
    return { db: Math.round(db * 10) / 10, pico: Math.round(pico * 1000) / 1000 };
  }

  /** Classificação honesta do que o microfone está entregando. */
  function classificar(db, pico) {
    if (Number(pico) >= 0.99) return 'saturado';
    if (!isFinite(db) || db <= -70) return 'mudo';
    if (db <= -45) return 'baixo';
    if (db <= -3) return 'bom';
    return 'saturado';
  }

  /**
   * Detector com memória: alimente com blocos de amostras; receba eventos.
   * Devolve { db, pico, limiar, ruidoDb, fala, estado, desdeFalaMs, inicio, fim, classe }.
   */
  function criarDetector(opcoes) {
    var o = opcoes || {};
    var sensibilidade = limitar(o.sensibilidade, 0, 1);
    var margemDb = 15 - 9 * sensibilidade;
    var falaMinMs = Math.max(40, Number(o.falaMinMs) || 120);
    var hangoverMs = Math.max(120, Number(o.hangoverMs) || 500);
    var pisoDb = isFinite(o.ruidoInicialDb) ? Number(o.ruidoInicialDb) : -60;

    var estadoAtual = 'silencio';
    var acimaMs = 0;
    var abaixoMs = 0;
    var desdeFalaMs = 0;

    function processar(amostras, taxa) {
      var taxaSegura = Number(taxa) > 0 ? Number(taxa) : 48000;
      var total = (amostras && amostras.length) ? amostras.length : 0;
      var duracaoMs = total ? (total / taxaSegura) * 1000 : 0;
      var n = nivel(amostras);
      var limiarDb = Math.max(pisoDb + margemDb, -72);
      var acimaDoLimiar = n.db > limiarDb;
      var anterior = estadoAtual;

      if (estadoAtual === 'silencio') {
        // O piso só aprende o ambiente quando ninguém está falando.
        if (!acimaDoLimiar) pisoDb = pisoDb * 0.97 + n.db * 0.03;
        acimaMs = acimaDoLimiar ? acimaMs + duracaoMs : 0;
        if (acimaMs >= falaMinMs) {
          estadoAtual = 'fala';
          // A fala começou quando a energia subiu, não agora: o tempo já decorrido conta.
          desdeFalaMs = acimaMs;
          abaixoMs = 0;
        }
      } else {
        if (acimaDoLimiar) {
          abaixoMs = 0;
          desdeFalaMs += duracaoMs;
        } else {
          abaixoMs += duracaoMs;
        }
        if (abaixoMs >= hangoverMs) {
          estadoAtual = 'silencio';
          acimaMs = 0;
          desdeFalaMs = 0;
        }
      }

      return {
        db: n.db,
        pico: n.pico,
        limiar: Math.round(limiarDb * 10) / 10,
        ruidoDb: Math.round(pisoDb * 10) / 10,
        fala: estadoAtual === 'fala',
        estado: estadoAtual,
        desdeFalaMs: Math.round(desdeFalaMs),
        inicio: anterior === 'silencio' && estadoAtual === 'fala',
        fim: anterior === 'fala' && estadoAtual === 'silencio',
        classe: classificar(n.db, n.pico)
      };
    }

    function estado() {
      return {
        estado: estadoAtual,
        desdeFalaMs: Math.round(desdeFalaMs),
        ruidoDb: Math.round(pisoDb * 10) / 10,
        sensibilidade: sensibilidade,
        margemDb: Math.round(margemDb * 10) / 10,
        falaMinMs: falaMinMs,
        hangoverMs: hangoverMs
      };
    }

    return { processar: processar, estado: estado };
  }

  /** Wake word com variantes fonéticas (tolerância a erros de STT). Referência: adewaskar WAKE. */
  var WAKE_VARIANTES_PADRAO = ['jarvis', 'travis', 'jervis', 'jarvys', 'java'];
  function wakeWordDetectado(texto, variantes) {
    var lista = Array.isArray(variantes) && variantes.length ? variantes : WAKE_VARIANTES_PADRAO;
    var norm = normalizarTexto(texto);
    if (!norm) return false;
    return lista.some(function (w) {
      var v = normalizarTexto(w);
      return v && norm.indexOf(v) >= 0;
    });
  }

  /** Eco filtrado em texto: quando não há cancelador acústico, o reconhecedor
   *  transcreve a própria fala do assistente. Compara o texto ouvido com a
   *  última frase falada e descarta se for eco. (referência: adewaskar isEcho) */
  function normalizarTexto(t) {
    return String(t || '').toLowerCase()
      .normalize ? String(t || '').toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '') : String(t || '').toLowerCase();
  }
  function isEcho(texto, ultimaFala) {
    var a = normalizarTexto(texto).trim();
    var b = normalizarTexto(ultimaFala).trim();
    if (!a || !b) return false;
    if (a === b) return true;
    // Eco parcial: a fala ouvida contém a frase do assistente ou vice-versa.
    if (a.length >= 6 && (b.indexOf(a) >= 0 || a.indexOf(b) >= 0)) return true;
    return false;
  }

  /** Barge-in: só interrompe com fala sustentada, nunca com um estalo. */
  function deveInterromper(estado, desdeFalaMs, minimoMs) {
    var minimo = Number(minimoMs) > 0 ? Number(minimoMs) : 300;
    return estado === 'fala' && Number(desdeFalaMs) >= minimo;
  }

  /* Junção de fala entre pausas (referência: adewaskar voice.ts CONTINUES/holdFor).
   * Uma pausa não é fim de frase. Se o texto termina em palavra de ligação,
   * pontuação de continuação ou frase muito curta, o turno espera e junta o
   * próximo trecho antes de responder. Frase completa segue sem espera. */
  var PADRAO_JUNCAO = { continueMs: 1600, maxHoldMs: 6000, maxPartes: 4, maxCaracteres: 600 };
  var CONTINUES = /\b(?:e|ou|mas|porem|porque|pois|que|se|quando|enquanto|como|entao|depois|antes|ate|para|pra|pro|por|pelo|pela|pelos|pelas|com|sem|sobre|entre|de|do|da|dos|das|em|no|na|nos|nas|num|numa|a|o|as|os|um|uma|uns|umas|meu|minha|meus|minhas|seu|sua|seus|suas|teu|tua|nosso|nossa|este|esta|esse|essa|aquele|aquela|isso|isto|ao|aos|nem|tambem|so|apenas|mais|menos|muito|pouco|tipo|la|aqui|ali|onde|qual|quais|quem|cujo|cuja|tal|quanto|quanta)$/i;
  var TRAILS = /[,;:–—-…]$/;
  var OVERRIDE = /\b(?:parar|pare|para|pausar|pausa|cancelar|cancela|chega|silencio|cala|quieto|quieta|espera|aguarda|desfazer|desfaz|obrigado|obrigada|valeu|tchau|sair|fecha|fechar|hora|horas|data|volume|lanterna|notificacoes|tarefas|diagnostico|ajuda|sim|nao|ok|confirmar|confirma|pode|bora|vamos|tudo bem)\b/i;

  function precisaContinuar(texto) {
    var original = String(texto == null ? '' : texto).trim();
    if (!original) return false;
    if (/[.!?]$/.test(original)) return false;
    if (TRAILS.test(original)) return true;
    var norm = normalizarTexto(original);
    var words = norm.split(/\s+/).filter(Boolean);
    if (!words.length) return false;
    if (CONTINUES.test(words[words.length - 1])) return true;
    if (words.length <= 2 && !OVERRIDE.test(norm)) return true;
    return false;
  }

  /** Milissegundos de espera antes de executar: 0 = frase completa, segura. */
  function holdFor(texto, opcoes) {
    var o = opcoes || {};
    var continueMs = Number(o.continueMs) > 0 ? Number(o.continueMs) : PADRAO_JUNCAO.continueMs;
    return precisaContinuar(texto) ? continueMs : 0;
  }

  function juntarFala(partes) {
    var lista = Array.isArray(partes) ? partes : [partes];
    var saida = [];
    lista.forEach(function (p) {
      var t = String(p == null ? '' : p).replace(/\s+/g, ' ').trim();
      if (t) saida.push(t);
    });
    return saida.join(' ').replace(/\s+/g, ' ').trim();
  }

  /** Acumula trechos de transcrição até a frase parecer completa ou atingir limites. */
  function criarJuncaoFala(opcoes) {
    var o = Object.assign({}, PADRAO_JUNCAO, opcoes || {});
    var continueMs = Math.max(1, Number(o.continueMs) || PADRAO_JUNCAO.continueMs);
    var maxPartes = Math.max(1, Math.floor(Number(o.maxPartes) || PADRAO_JUNCAO.maxPartes));
    var maxCaracteres = Math.max(20, Number(o.maxCaracteres) || PADRAO_JUNCAO.maxCaracteres);
    var maxTotalMs = Math.max(500, Number(o.maxHoldMs) || PADRAO_JUNCAO.maxHoldMs);
    var partes = [], inicio = null, continua = false, motivo = 'vazio';

    function snapshot() {
      var texto = juntarFala(partes);
      var pendente = continua && texto.length > 0;
      return { texto: texto, pendente: pendente, holdFor: pendente ? continueMs : 0, partes: partes.length, motivo: motivo };
    }
    function adicionar(texto, agora) {
      var limpo = String(texto == null ? '' : texto).replace(/\s+/g, ' ').trim();
      if (!limpo) return snapshot();
      var t = Number(agora);
      if (!isFinite(t)) t = Date.now();
      if (inicio === null) inicio = t;
      partes.push(limpo);
      var junto = juntarFala(partes);
      if (partes.length >= maxPartes || junto.length >= maxCaracteres || t - inicio >= maxTotalMs) {
        motivo = 'limite'; continua = false;
      } else if (precisaContinuar(junto)) {
        motivo = 'continua'; continua = true;
      } else {
        motivo = 'completa'; continua = false;
      }
      return snapshot();
    }
    function limpar() { partes = []; inicio = null; continua = false; motivo = 'vazio'; }

    return {
      adicionar: adicionar,
      texto: function () { return juntarFala(partes); },
      pendente: function () { return snapshot().pendente; },
      holdFor: function () { return snapshot().holdFor; },
      partes: function () { return partes.slice(); },
      limpar: limpar,
      opcoes: o
    };
  }

  /** Gravação até silêncio: devolve o trecho [inicio, fim] de um buffer de amostras.
   *  Referência: OpenUltron record_until_silence. */
  function gravarAteSilencio(amostras, opcoes) {
    var o = opcoes || {};
    var sr = Number(o.sampleRate) > 0 ? Number(o.sampleRate) : 16000;
    var janelaMs = Number(o.janelaMs) > 0 ? Number(o.janelaMs) : 30;
    var janela = Math.max(1, Math.round(sr * janelaMs / 1000));
    var silencioSeg = (Number(o.silenceSeconds) > 0 ? Number(o.silenceSeconds) : 1.5) * 1000;
    var inicioMax = (Number(o.startupSilenceSeconds) > 0 ? Number(o.startupSilenceSeconds) : 5) * 1000;
    var maxMs = (Number(o.maxSeconds) > 0 ? Number(o.maxSeconds) : 30) * 1000;
    var limiar = Number(o.silenceThreshold);
    if (!isFinite(limiar)) limiar = 0.01;
    var x = amostras || [];
    var totalMs = (x.length / sr) * 1000;
    var limite = Math.min(totalMs, maxMs);
    // Calcula RMS por janela.
    var janelas = [];
    for (var i = 0; i + janela <= x.length; i += janela) {
      var soma = 0;
      for (var k = 0; k < janela; k++) { var v = x[i + k]; soma += v * v; }
      janelas.push({ ini: i, ms: (i / sr) * 1000, rms: Math.sqrt(soma / janela) });
    }
    var inicio = -1, fim = -1, silencioAcum = 0, falou = false, abortou = true;
    var msAcumulado = 0;
    for (var j = 0; j < janelas.length; j++) {
      var jl = janelas[j];
      if (jl.ms > limite) break;
      if (jl.rms >= limiar) {
        if (inicio < 0) inicio = jl.ini;
        fim = jl.ini + janela;
        silencioAcum = 0;
        falou = true;
        abortou = false;
      } else {
        if (falou) {
          silencioAcum += janelaMs;
          if (silencioAcum >= silencioSeg) { break; }
          fim = jl.ini + janela;
        } else {
          msAcumulado += janelaMs;
          if (msAcumulado >= inicioMax) { abortou = true; break; }
        }
      }
    }
    if (!falou) return { inicio: -1, fim: -1, duracaoMs: 0, abortou: true, amostras: [] };
    if (fim < 0) fim = inicio;
    return {
      inicio: inicio,
      fim: fim,
      duracaoMs: Math.round(((fim - inicio) / sr) * 1000),
      abortou: abortou,
      amostras: Array.prototype.slice.call(x, inicio, fim)
    };
  }

  /** Resumo de uma sessão de medição: quanto tempo de fala, ruído, pico e classe dominante. */
  function resumir(leituras) {
    var lista = Array.isArray(leituras) ? leituras : [];
    var duracaoMs = 0, falaMs = 0, menorDb = null, maiorPico = 0;
    var contagem = {};
    lista.forEach(function (x) {
      if (!x) return;
      var ms = Number(x.ms) || 0;
      duracaoMs += ms;
      if (x.fala) falaMs += ms;
      if (isFinite(x.db) && (menorDb === null || x.db < menorDb)) menorDb = x.db;
      if (isFinite(x.pico) && x.pico > maiorPico) maiorPico = x.pico;
      if (x.classe) contagem[x.classe] = (contagem[x.classe] || 0) + 1;
    });
    var dominante = 'mudo', melhor = -1;
    Object.keys(contagem).forEach(function (k) {
      if (contagem[k] > melhor) { melhor = contagem[k]; dominante = k; }
    });
    return {
      duracaoMs: Math.round(duracaoMs),
      falaMs: Math.round(falaMs),
      silencioMs: Math.round(duracaoMs - falaMs),
      ruidoDb: menorDb === null ? DB_MIN : Math.round(menorDb * 10) / 10,
      pico: Math.round(maiorPico * 1000) / 1000,
      classificacao: dominante,
      saturado: maiorPico >= 0.99
    };
  }

  /* Palma (Fase 6.3, referência: adewaskar clap.ts). Não é só volume: exige silêncio
   * antes, subida quase instantânea até o pico e queda rápida, com tempo refratário
   * para uma palma não disparar duas vezes. Puro: recebe blocos de amostras. */
  function criarDetectorPalma(opcoes) {
    var o = opcoes || {};
    var limiarPico = isFinite(o.limiarPico) ? Number(o.limiarPico) : 0.35;
    var subidaDb = isFinite(o.subidaDb) ? Number(o.subidaDb) : 18;
    var quedaMs = Math.max(20, Number(o.quedaMs) || 140);
    var silencioAntesMs = Math.max(20, Number(o.silencioAntesMs) || 60);
    var refratarioMs = Math.max(0, Number(o.refratarioMs) || 700);
    var pisoDb = isFinite(o.ruidoInicialDb) ? Number(o.ruidoInicialDb) : -60;
    var estado = 'repouso'; // repouso | pico
    var repousoMs = 0, picoDb = -100, pico = 0, tPico = 0, t = 0, ultimaPalma = -Infinity;

    function processar(amostras, taxa) {
      var taxaSegura = Number(taxa) > 0 ? Number(taxa) : 48000;
      var n = nivel(amostras);
      var durMs = (amostras && amostras.length ? amostras.length : 0) / taxaSegura * 1000;
      t += durMs;
      var evento = false;
      if (estado === 'repouso') {
        var forte = n.pico >= limiarPico && (n.db - pisoDb) >= subidaDb;
        if (forte) {
          if (repousoMs >= silencioAntesMs) { estado = 'pico'; picoDb = n.db; pico = n.pico; tPico = t; }
          repousoMs = 0;
        } else {
          repousoMs += durMs;
          if (n.db < pisoDb + 10) pisoDb = pisoDb * 0.95 + n.db * 0.05;
        }
      } else {
        var desde = t - tPico;
        if (desde > quedaMs) {
          estado = 'repouso'; repousoMs = 0;
        } else if (n.db < picoDb - 6) {
          if (t - ultimaPalma >= refratarioMs) { evento = true; ultimaPalma = t; }
          estado = 'repouso'; repousoMs = 0;
        }
      }
      return { palma: evento, pico: evento ? pico : n.pico, db: n.db, ruidoDb: Math.round(pisoDb * 10) / 10, emMs: Math.round(t) };
    }

    function estadoAtual() { return { estado: estado, ruidoDb: Math.round(pisoDb * 10) / 10, emMs: Math.round(t) }; }
    return { processar: processar, estado: estadoAtual };
  }

  /** Analisa um trecho inteiro e diz se houve palma (primeiro evento). */
  function detectarPalma(amostras, opcoes) {
    var o = opcoes || {};
    var x = amostras || [];
    var taxa = Number(o.sampleRate) > 0 ? Number(o.sampleRate) : 16000;
    var janela = Math.max(1, Math.round(taxa * (Number(o.janelaMs) > 0 ? Number(o.janelaMs) : 20) / 1000));
    var det = criarDetectorPalma(o);
    for (var i = 0; i + janela <= x.length; i += janela) {
      var r = det.processar(x.slice(i, i + janela), taxa);
      if (r.palma) return { palma: true, pico: r.pico, db: r.db, posicaoMs: Math.round(i / taxa * 1000) };
    }
    return { palma: false, pico: 0, db: DB_MIN, posicaoMs: -1 };
  }

  /* Modos de voz explícitos (referência: adewaskar voice.ts). */
  var MODOS_VOZ = ['wake', 'command', 'guard', 'deaf'];
  function modoValido(modo) { return MODOS_VOZ.indexOf(modo) >= 0; }
  function nomeModo(modo) {
    switch (modo) {
      case 'wake': return 'ativacao';
      case 'command': return 'comando';
      case 'guard': return 'guarda';
      case 'deaf': return 'surdo';
      default: return 'desconhecido';
    }
  }

  var api = {
    DB_MIN: DB_MIN,
    MODOS_VOZ: MODOS_VOZ,
    PADRAO_JUNCAO: PADRAO_JUNCAO,
    CONTINUES: CONTINUES,
    TRAILS: TRAILS,
    OVERRIDE: OVERRIDE,
    precisaContinuar: precisaContinuar,
    holdFor: holdFor,
    juntarFala: juntarFala,
    criarJuncaoFala: criarJuncaoFala,
    modoValido: modoValido,
    nomeModo: nomeModo,
    nivel: nivel,
    classificar: classificar,
    criarDetector: criarDetector,
    deveInterromper: deveInterromper,
    resumir: resumir,
    isEcho: isEcho,
    normalizarTexto: normalizarTexto,
    gravarAteSilencio: gravarAteSilencio,
    wakeWordDetectado: wakeWordDetectado,
    criarDetectorPalma: criarDetectorPalma,
    detectarPalma: detectarPalma,
    WAKE_VARIANTES_PADRAO: WAKE_VARIANTES_PADRAO
  };

  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  if (raiz) raiz.EscutaVoz = api;
})(typeof window !== 'undefined' ? window : null);

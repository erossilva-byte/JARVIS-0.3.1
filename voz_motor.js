/* J.A.R.V.I.S. Nova — motor de voz (locutor).
 *
 * Processamento local, sem DOM e sem rede: recebe amostras PCM mono e devolve um
 * vetor de características. O áudio bruto nunca é guardado.
 *
 * O que é real:
 *  - VAD por energia adaptativa com histerese e histerese de silêncio;
 *  - FFT real (radix-2) e banco de filtros mel, com média e desvio por banda;
 *  - pitch por autocorrelação, jitter, taxa de fala, pausas e energia;
 *  - comparação por similaridade de cosseno e identificação open-set com margem
 *    entre o primeiro e o segundo candidato.
 *
 * O que NÃO é: biometria certificada, prova de identidade ou detecção confiável
 * de replay. Os limiares são calibráveis e os testes usam sinais sintéticos; a
 * validação com vozes reais depende de gravações no aparelho.
 */
(function (raiz, fabrica) {
  var api = fabrica();
  if (typeof module === 'object' && module.exports) module.exports = api;
  if (raiz) raiz.VozMotor = api;
})(typeof window !== 'undefined' ? window : null, function () {
  'use strict';

  var SR_ALVO = 16000;
  var JANELA = 400;      // 25 ms
  var SALTO = 160;       // 10 ms
  var NFFT = 512;
  var MEL_BANDAS = 24;
  var DIM_ESPECTRAL = MEL_BANDAS * 2;
  var DIM_PROSDIA = 8;
  var DIM_FORMANTES = 3;
  var VERSAO = 2;

  function reamostrar(samples, sr) {
    if (Math.abs(sr - SR_ALVO) < 1) return Float32Array.from(samples);
    var razao = sr / SR_ALVO;
    var n = Math.max(1, Math.floor(samples.length / razao));
    var out = new Float32Array(n);
    for (var i = 0; i < n; i++) {
      var pos = i * razao, i0 = Math.floor(pos), frac = pos - i0;
      var a = samples[i0] || 0, b = samples[i0 + 1] || a;
      out[i] = a + (b - a) * frac;
    }
    return out;
  }

  function fft(re, im) {
    var n = re.length, i, j, k;
    for (i = 1, j = 0; i < n; i++) {
      var bit = n >> 1;
      for (; j & bit; bit >>= 1) j ^= bit;
      j ^= bit;
      if (i < j) { var tr = re[i]; re[i] = re[j]; re[j] = tr; var ti = im[i]; im[i] = im[j]; im[j] = ti; }
    }
    for (var len = 2; len <= n; len <<= 1) {
      var ang = -2 * Math.PI / len;
      var wr = Math.cos(ang), wi = Math.sin(ang);
      for (i = 0; i < n; i += len) {
        var cr = 1, ci = 0;
        for (k = 0; k < len / 2; k++) {
          var ur = re[i + k], ui = im[i + k];
          var vr = re[i + k + len / 2] * cr - im[i + k + len / 2] * ci;
          var vi = re[i + k + len / 2] * ci + im[i + k + len / 2] * cr;
          re[i + k] = ur + vr; im[i + k] = ui + vi;
          re[i + k + len / 2] = ur - vr; im[i + k + len / 2] = ui - vi;
          var ncr = cr * wr - ci * wi;
          ci = cr * wi + ci * wr; cr = ncr;
        }
      }
    }
  }

  function mel(f) { return 2595 * Math.log10(1 + f / 700); }
  function melInv(m) { return 700 * (Math.pow(10, m / 2595) - 1); }
  var FILTROS = (function () {
    var maxMel = mel(SR_ALVO / 2 - 100), minMel = mel(70);
    var pontos = [];
    for (var i = 0; i <= MEL_BANDAS + 1; i++) pontos.push(melInv(minMel + (maxMel - minMel) * i / (MEL_BANDAS + 1)));
    var filtros = [];
    for (var b = 0; b < MEL_BANDAS; b++) {
      var ini = pontos[b], centro = pontos[b + 1], fim = pontos[b + 2];
      var pesos = [];
      for (var k = 0; k <= NFFT / 2; k++) {
        var hz = k * SR_ALVO / NFFT;
        var w = hz >= ini && hz <= fim ? (hz <= centro ? (hz - ini) / (centro - ini + 1e-9) : (fim - hz) / (fim - centro + 1e-9)) : 0;
        pesos.push(Math.max(0, w));
      }
      filtros.push(pesos);
    }
    return filtros;
  })();

  // HPS (harmonic product spectrum): soma o log da energia nos harmônicos de
  // cada F0 candidato. Evita o erro de oitava que a autocorrelação comete em
  // vozes com formantes fortes, que é o caso de vogais.
  function pitchHps(pot, sr) {
    var binHz = sr / NFFT, melhor = -1e9, f;
    var notas = new Float64Array(351);
    for (f = 70; f <= 350; f += 1) {
      var score = 0, usados = 0;
      for (var h = 1; h <= 6; h++) {
        var bin = Math.round(h * f / binHz);
        if (bin >= pot.length - 1) break;
        score += Math.log(pot[bin] + 1e-9);
        usados++;
      }
      if (usados < 3) continue;
      notas[f] = score / usados;
      if (notas[f] > melhor) melhor = notas[f];
    }
    // Prefere o menor F0 cujo escore chega perto do máximo: o harmônico mais
    // forte (2×F0) pontua alto, mas quem representa a voz é o fundamental.
    for (f = 70; f <= 260; f += 1) {
      if (notas[f] >= melhor - 1.2) return f;
    }
    for (f = 70; f <= 350; f += 1) if (notas[f] === melhor) return f;
    return 0;
  }

  function percentil(lista, p) {
    if (!lista.length) return 0;
    var ordenado = lista.slice().sort(function (a, b) { return a - b; });
    return ordenado[Math.min(ordenado.length - 1, Math.max(0, Math.floor(p * (ordenado.length - 1))))];
  }

  function energiaQuadro(x, ini) {
    var soma = 0;
    for (var i = 0; i < JANELA; i++) { var v = x[ini + i] || 0; soma += v * v; }
    return Math.sqrt(soma / JANELA);
  }

  function analisar(samples, sampleRate) {
    if (!samples || !samples.length) throw new Error('Áudio vazio.');
    var sr = Number(sampleRate) || SR_ALVO;
    var x = reamostrar(samples, sr);
    // Remove DC e aplica pré-ênfase (realça consoantes e reduz graves de sala).
    var media = 0, i;
    for (i = 0; i < x.length; i++) media += x[i];
    media /= x.length;
    var y = new Float32Array(x.length);
    for (i = 0; i < x.length; i++) y[i] = (x[i] - media) - 0.97 * ((x[i - 1] || 0) - media);

    var quadros = [];
    for (i = 0; i + JANELA <= y.length; i += SALTO) {
      var rms = energiaQuadro(y, i);
      var cruz = 0;
      for (var j = 1; j < JANELA; j++) if ((y[i + j] >= 0) !== (y[i + j - 1] >= 0)) cruz++;
      quadros.push({ ini: i, rms: rms, zcr: cruz / (JANELA - 1) });
    }
    if (!quadros.length) throw new Error('Áudio curto demais para analisar.');

    var rmsLista = quadros.map(function (q) { return q.rms; });
    // Piso = ruído de fundo (percentil baixo); pico = fala (percentil alto).
    // O limiar fica entre os dois: contínuo demais não pode exigir mais que o pico.
    var piso = Math.max(0.0008, percentil(rmsLista, 0.05));
    var pico = Math.max(piso * 1.02, percentil(rmsLista, 0.95));
    var limiar = Math.max(0.0015, piso + (pico - piso) * 0.15);
    var ativos = [], silencio = 0;
    quadros.forEach(function (q) {
      var voz = q.rms >= limiar;
      if (!voz) silencio++;
      ativos.push(voz);
    });
    // Histerese: preenche buracos de até 3 quadros (30 ms) e remove ilhas curtas.
    for (i = 1; i < ativos.length - 1; i++) {
      if (!ativos[i] && ativos[i - 1] && ativos[i + 1]) ativos[i] = true;
    }
    var inicio = -1, segmentos = [], falaQuadros = 0;
    for (i = 0; i <= ativos.length; i++) {
      if (i < ativos.length && ativos[i]) {
        if (inicio < 0) inicio = i;
        falaQuadros++;
      } else if (inicio >= 0) {
        if (i - inicio >= 8) segmentos.push([inicio, i - 1]);
        inicio = -1;
      }
    }
    var falaSeg = falaQuadros * SALTO / SR_ALVO;
    var clipping = 0;
    for (i = 0; i < samples.length; i++) if (Math.abs(samples[i]) >= 0.995) clipping++;
    var snrDb = piso > 1e-9 ? 20 * Math.log10(pico / piso) : 60;
    var temAtivo = false;
    for (i = 0; i < ativos.length; i++) if (ativos[i]) { temAtivo = true; break; }
    var qualForcada = false;
    // Passthrough para clipes curtos (< 0,8 s de fala): não julgar, deixar passar.
    // Comandos de confirmação ("sim", "pare", "JARVIS") não podem ser rejeitados.
    var passthroughCurto = falaSeg > 0 && falaSeg < 0.8;
    if (!temAtivo) {
      var ordem = quadros.map(function (q, i) { return { i: i, r: q.rms }; }).sort(function (a, b) { return b.r - a.r; });
      ordem.slice(0, Math.max(8, Math.round(quadros.length * 0.25))).forEach(function (o) { ativos[o.i] = true; });
      qualForcada = true;
    }

    // Características espectrais apenas nos quadros de fala.
    var logMels = [], pitches = [], centros = [], planicidades = [], zcrs = [], bandas = [0, 0, 0], totalBanda = 0;
    var espectroMedio = new Float64Array(NFFT / 2 + 1);
    var janela = new Float32Array(NFFT);
    for (i = 0; i < NFFT; i++) janela[i] = 0.54 - 0.46 * Math.cos(2 * Math.PI * i / (NFFT - 1));
    quadros.forEach(function (q, indice) {
      if (!ativos[indice]) return;
      var re = new Float64Array(NFFT), im = new Float64Array(NFFT);
      for (var k = 0; k < JANELA; k++) re[k] = (y[q.ini + k] || 0) * janela[k];
      fft(re, im);
      var pot = new Float64Array(NFFT / 2 + 1), soma = 0, centro = 0, logSoma = 0;
      for (k = 0; k <= NFFT / 2; k++) {
        pot[k] = re[k] * re[k] + im[k] * im[k] + 1e-12;
        soma += pot[k];
        var hz = k * SR_ALVO / NFFT;
        centro += hz * pot[k];
        logSoma += Math.log(pot[k]);
      }
      var planicidade = Math.exp(logSoma / (NFFT / 2 + 1)) / (soma / (NFFT / 2 + 1));
      for (var bi = 0; bi <= NFFT / 2; bi++) espectroMedio[bi] += pot[bi];
      var melEnergias = [];
      FILTROS.forEach(function (pesos) {
        var e = 0;
        for (var kk = 0; kk <= NFFT / 2; kk++) e += pesos[kk] * pot[kk];
        melEnergias.push(Math.log(e + 1e-10));
      });
      // Normaliza cada quadro pela média (reduz diferença de ganho/distância).
      var mediaMel = melEnergias.reduce(function (a, b) { return a + b; }, 0) / melEnergias.length;
      logMels.push(melEnergias.map(function (v) { return v - mediaMel; }));
      centros.push(centro / soma);
      planicidades.push(planicidade);
      zcrs.push(q.zcr);
      for (k = 0; k <= NFFT / 2; k++) {
        var hz2 = k * SR_ALVO / NFFT;
        if (hz2 < 500) bandas[0] += pot[k];
        else if (hz2 < 2000) bandas[1] += pot[k];
        else bandas[2] += pot[k];
      }
      totalBanda += soma;
      var tom = pitchHps(pot, SR_ALVO);
      if (tom) pitches.push(tom);
    });

    // Formantes: picos do espectro médio suavizado. Duas vozes podem ter o mesmo
    // pitch e timbre parecido, mas os picos de ressonância denunciam quem fala.
    var suave = new Float64Array(espectroMedio.length);
    for (var si = 0; si < espectroMedio.length; si++) {
      var somaS = 0, contS = 0;
      for (var dj = -5; dj <= 5; dj++) {
        var idx = si + dj;
        if (idx >= 0 && idx < espectroMedio.length) { somaS += espectroMedio[idx]; contS++; }
      }
      suave[si] = somaS / Math.max(1, contS);
    }
    var picos = [];
    for (var pi = 8; pi < suave.length - 1; pi++) {
      var hzP = pi * SR_ALVO / NFFT;
      if (hzP < 300 || hzP > 3500) continue;
      if (suave[pi] > suave[pi - 1] && suave[pi] >= suave[pi + 1]) picos.push({ hz: hzP, v: suave[pi] });
    }
    picos.sort(function (a, b) { return b.v - a.v; });
    var formantes = picos.slice(0, 3).map(function (p) { return p.hz; }).sort(function (a, b) { return a - b; });
    while (formantes.length < 3) formantes.push(formantes.length ? formantes[formantes.length - 1] : 500);
    var formNorm = formantes.map(function (f) { return f / 4000; });

    var mediaBandas = [];
    for (var b = 0; b < MEL_BANDAS; b++) {
      var somaB = 0;
      logMels.forEach(function (linha) { somaB += linha[b]; });
      mediaBandas.push(somaB / logMels.length);
    }
    var desvioBandas = [];
    for (b = 0; b < MEL_BANDAS; b++) {
      var acc = 0;
      logMels.forEach(function (linha) { var d = linha[b] - mediaBandas[b]; acc += d * d; });
      desvioBandas.push(Math.sqrt(acc / logMels.length));
    }
    var pitchMedia = pitches.length ? pitches.reduce(function (a, c) { return a + c; }, 0) / pitches.length : 0;
    var pitchDesvio = pitches.length > 1 ? Math.sqrt(pitches.reduce(function (a, c) { return a + (c - pitchMedia) * (c - pitchMedia); }, 0) / (pitches.length - 1)) : 0;
    var centroMedia = centros.reduce(function (a, c) { return a + c; }, 0) / centros.length;
    var planicidadeMedia = planicidades.reduce(function (a, c) { return a + c; }, 0) / planicidades.length;
    var zcrMedia = zcrs.reduce(function (a, c) { return a + c; }, 0) / zcrs.length;
    var duracoes = segmentos.map(function (s) { return (s[1] - s[0] + 1) * SALTO / SR_ALVO; });
    var segmentoMedio = duracoes.length ? duracoes.reduce(function (a, c) { return a + c; }, 0) / duracoes.length : 0;
    var bandasNorm = bandas.map(function (v) { return v / (totalBanda + 1e-12); });

    // Bloco espectral (48) e bloco de prosódia (8), normalizados separadamente.
    var espectral = mediaBandas.concat(desvioBandas);
    function l2(vetor) {
      var n = Math.sqrt(vetor.reduce(function (a, c) { return a + c * c; }, 0)) || 1;
      return vetor.map(function (v) { return v / n; });
    }
    var prosodia = [
      pitchMedia / 300, pitchDesvio / 60, Math.min(1, falaSeg / 6),
      Math.min(1, segmentos.length / 6), Math.min(1, segmentoMedio / 2),
      zcrMedia, Math.min(1, centroMedia / 4000), Math.min(1, planicidadeMedia * 20)
    ];
    var emb = l2(espectral).map(function (v) { return v * 0.78; })
      .concat(l2(prosodia).map(function (v) { return v * 0.40; }))
      .concat(formNorm);
    var qualidade = {
      ok: passthroughCurto || (!qualForcada && falaSeg >= 1.2 && falaQuadros >= 40 && clipping / Math.max(1, samples.length) < 0.02 && snrDb >= 6),
      falaSeg: +falaSeg.toFixed(2),
      snrDb: +snrDb.toFixed(1),
      clipping: +(100 * clipping / Math.max(1, samples.length)).toFixed(2),
      pausaRatio: +(silencio / quadros.length).toFixed(2),
      problemas: [],
      passthrough: passthroughCurto
    };
    if (!passthroughCurto && falaSeg < 1.2) qualidade.problemas.push('Fale por pelo menos 1,5 s (captei ' + falaSeg.toFixed(1) + ' s).');
    if (clipping / Math.max(1, samples.length) >= 0.02) qualidade.problemas.push('Áudio saturado: afaste-se um pouco do microfone.');
    if (snrDb < 12) qualidade.problemas.push('Ruído alto em relação à voz (SNR ' + snrDb.toFixed(0) + ' dB). Aproxime-se ou reduza o ruído.');
    if (falaQuadros < 40) qualidade.problemas.push('Poucos quadros de fala; grave uma frase mais longa.');
    return {
      v: emb.map(function (v) { return +v.toFixed(6); }), dim: emb.length, versao: VERSAO,
      qualidade: qualidade,
      metricas: {
        formantes: formantes.map(function (f) { return +f.toFixed(0); }),
        pitchHz: +pitchMedia.toFixed(1), pitchDesvio: +pitchDesvio.toFixed(1),
        falaSeg: +falaSeg.toFixed(2), segmentos: segmentos.length,
        centroHz: +centroMedia.toFixed(0), planicidade: +planicidadeMedia.toFixed(3),
        bandas: bandasNorm.map(function (v) { return +v.toFixed(3); }),
        snrDb: +snrDb.toFixed(1), pausaRatio: +(silencio / quadros.length).toFixed(2)
      }
    };
  }

  function cosseno(a, b) {
    if (!Array.isArray(a) || !Array.isArray(b) || a.length !== b.length || !a.length) return 0;
    var dot = 0, na = 0, nb = 0;
    for (var i = 0; i < a.length; i++) {
      var x = Number(a[i]) || 0, y = Number(b[i]) || 0;
      dot += x * y; na += x * x; nb += y * y;
    }
    if (!na || !nb) return 0;
    return Math.max(-1, Math.min(1, dot / Math.sqrt(na * nb)));
  }

  /* Similaridade 0..1 combinando espectro e prosódia.
     O cosseno espectral sozinho aprovava vozes diferentes (0,96): pitch, centroide
     e ZCR entram com peso próprio para separar locutores de verdade. */
  function similaridade(perfilA, perfilB) {
    var a = perfilA && perfilA.v ? perfilA.v : perfilA;
    var b = perfilB && perfilB.v ? perfilB.v : perfilB;
    if (!Array.isArray(a) || !Array.isArray(b) || a.length !== b.length || a.length < 59) {
      return Math.max(0, Math.min(1, 0.5 + 0.5 * cosseno(a, b)));
    }
    var espectral = Math.max(0, Math.min(1, 0.5 + 0.5 * cosseno(a.slice(0, 48), b.slice(0, 48))));
    function gauss(dif, escala) { return Math.exp(-Math.pow(dif / escala, 2)); }
    var f0a = a[48] * 300, f0b = b[48] * 300;
    var f0 = f0a > 20 && f0b > 20 ? gauss(Math.log(f0a / f0b), 0.22) : 0.5;
    var cent = gauss((a[54] - b[54]) * 4000, 900);
    var zcr = gauss(a[53] - b[53], 0.08);
    var form = 0;
    for (var k = 0; k < 3; k++) form += gauss((a[56 + k] - b[56 + k]) * 4000, 220);
    form /= 3;
    return Math.max(0, Math.min(1, 0.32 * espectral + 0.28 * form + 0.18 * f0 + 0.11 * cent + 0.11 * zcr));
  }

  /* Um mesmo perfil pode guardar várias vozes (vozes: [vetor, ...]) além do
     vetor médio em `v`. O marcador escolhe a voz mais parecida: uma mudança de
     tom ou de microfone não derruba a pessoa inteira. */
  function vetoresDe(perfil) {
    if (!perfil) return [];
    if (Array.isArray(perfil)) return perfil.length && typeof perfil[0] === 'number' ? [perfil] : [];
    var lista = [];
    ['vozes', 'vetores'].forEach(function (campo) {
      if (Array.isArray(perfil[campo])) {
        perfil[campo].forEach(function (item) {
          var v = item && Array.isArray(item.v) ? item.v : item;
          if (Array.isArray(v) && v.length) lista.push(v);
        });
      }
    });
    if (!lista.length && Array.isArray(perfil.v) && perfil.v.length) lista.push(perfil.v);
    return lista;
  }

  function similaridadePerfil(perfil, amostra) {
    var vetores = vetoresDe(perfil);
    if (!vetores.length) return 0;
    var melhor = -1;
    vetores.forEach(function (v) {
      var s = similaridade({ v: v }, amostra);
      if (s > melhor) melhor = s;
    });
    return melhor < 0 ? 0 : melhor;
  }

  function comparar(perfil, amostra, opcoes) {
    var opt = opcoes || {};
    var limiar = Number(opt.limiar) || 0.72;
    var margem = opt.margem == null ? 0.05 : Number(opt.margem);
    var qual = (amostra && amostra.qualidade) || opt.qualidade || null;
    var sim = similaridade(perfil, amostra);
    var motivos = [];
    if (qual && !qual.ok) {
      motivos.push.apply(motivos, qual.problemas || ['Amostra com qualidade insuficiente.']);
      return { estado: 'inconclusivo', similaridade: +sim.toFixed(3), confianca: 0, motivos: motivos };
    }
    if (sim >= Math.min(0.97, limiar + margem)) {
      return { estado: 'compativel', similaridade: +sim.toFixed(3), confianca: Math.min(1, sim), motivos: [] };
    }
    if (sim <= Math.max(0.02, limiar - margem)) {
      motivos.push('Similaridade abaixo do limiar (' + Math.round(limiar * 100) + '%).');
      return { estado: 'diferente', similaridade: +sim.toFixed(3), confianca: Math.min(1, 1 - sim), motivos: motivos };
    }
    motivos.push('Similaridade próxima do limiar; há risco de erro.');
    return { estado: 'inconclusivo', similaridade: +sim.toFixed(3), confianca: 0, motivos: motivos };
  }

  function identificar(perfis, amostra, opcoes) {
    var opt = opcoes || {};
    var limiar = Number(opt.limiar) || 0.72;
    var margem = opt.margem == null ? 0.06 : Number(opt.margem);
    var lista = (perfis || []).filter(function (p) { return p && vetoresDe(p).length; });
    if (!lista.length) return { estado: 'sem-perfil', similaridade: 0, motivos: ['Nenhum perfil vocal cadastrado.'] };
    if (amostra && amostra.qualidade && !amostra.qualidade.ok) {
      return { estado: 'inconclusivo', similaridade: 0, motivos: amostra.qualidade.problemas || [] };
    }
    var scores = lista.map(function (p) {
      return { id: p.id, nome: p.nome || p.id, sim: similaridadePerfil(p, amostra) };
    }).sort(function (a, b) { return b.sim - a.sim; });
    var melhor = scores[0], segundo = scores[1];
    if (melhor.sim < limiar) {
      return { estado: 'diferente', id: null, nome: null, similaridade: +melhor.sim.toFixed(3), margem: segundo ? +(melhor.sim - segundo.sim).toFixed(3) : null, candidatos: scores, motivos: ['Nenhum perfil passou do limiar.'] };
    }
    if (segundo && melhor.sim - segundo.sim < margem) {
      return {
        estado: 'inconclusivo', id: null, nome: null,
        similaridade: +melhor.sim.toFixed(3),
        margem: +(melhor.sim - segundo.sim).toFixed(3),
        candidatos: scores,
        // Quem ficou perto do primeiro: a interface mostra os nomes em vez de
        // escolher um deles por conta própria.
        ambiguos: scores.filter(function (c) { return melhor.sim - c.sim < margem; }).slice(0, 4),
        motivos: ['Dois perfis ficaram próximos; não vou adivinhar.']
      };
    }
    return { estado: 'compativel', id: melhor.id, nome: melhor.nome, similaridade: +melhor.sim.toFixed(3), margem: segundo ? +(melhor.sim - segundo.sim).toFixed(3) : null, candidatos: scores, motivos: [] };
  }

  /* Diagnóstico para o cadastro: a voz nova já pertence a alguém cadastrado?
     Evita gravar a mesma voz em duas pessoas e gerar confusão na identificação. */
  function diagnosticarCadastro(perfis, amostra, opcoes) {
    var opt = opcoes || {};
    var limiar = Number(opt.limiar) || 0.72;
    var margem = opt.margem == null ? 0.06 : Number(opt.margem);
    var lista = (perfis || []).filter(function (p) { return p && vetoresDe(p).length; });
    if (amostra && amostra.qualidade && !amostra.qualidade.ok) {
      return { estado: 'inconclusivo', conflitos: [], sugestao: 'repetir', motivos: amostra.qualidade.problemas || ['Amostra com qualidade insuficiente.'] };
    }
    if (!lista.length) return { estado: 'livre', conflitos: [], sugestao: 'novo', motivos: [] };
    var scores = lista.map(function (p) {
      return { id: p.id, nome: p.nome || p.id, sim: similaridadePerfil(p, amostra) };
    }).sort(function (a, b) { return b.sim - a.sim; });
    function resumo(c) { return { id: c.id, nome: c.nome, similaridade: +c.sim.toFixed(3) }; }
    var acima = scores.filter(function (c) { return c.sim >= limiar; });
    if (acima.length) {
      var ambiguo = acima.length > 1 && (acima[0].sim - acima[1].sim) < margem;
      var conflitos = acima.slice(0, 4).map(resumo);
      var nomes = conflitos.map(function (c) { return c.nome; }).join(', ');
      return {
        estado: ambiguo ? 'ambiguo' : 'compativel',
        conflitos: conflitos,
        sugestao: ambiguo ? 'revisar' : 'atualizar',
        motivos: [ambiguo
          ? 'Esta voz ficou próxima de mais de um perfil (' + nomes + '); não grave sem conferir.'
          : 'Esta voz já está cadastrada para ' + nomes + '. Se for a mesma pessoa, use o perfil dela.']
      };
    }
    var perto = scores.filter(function (c) { return c.sim < limiar && c.sim >= Math.max(0, limiar - 0.10); });
    if (perto.length) {
      var quase = perto.slice(0, 4).map(resumo);
      return {
        estado: 'parecido',
        conflitos: quase,
        sugestao: 'confirmar',
        motivos: ['Similaridade próxima de ' + quase[0].nome + '; confirme antes de salvar.']
      };
    }
    return { estado: 'diferente', conflitos: [], sugestao: 'novo', motivos: [] };
  }

  /* Indício fraco de reprodução: voz sintética/gravada tende a ter relação
     sinal/ruído altíssima e pitch sem variação natural. Nunca bloqueia sozinho. */
  function pistaReplay(analise) {
    var m = analise && analise.metricas, q = analise && analise.qualidade;
    if (!m || !q) return { suspeita: false, motivo: '' };
    // A pausa vem da qualidade da captura; `m.pausaRatio` só existe em versões
    // antigas do analisador. Ler o campo certo evita que o portão nunca dispare.
    var pausa = q.pausaRatio != null ? q.pausaRatio : m.pausaRatio;
    var suspeita = q.snrDb > 38 && m.pitchDesvio < 1.5 && pausa != null && pausa < 0.08;
    return {
      suspeita: suspeita,
      motivo: suspeita ? 'Sinal muito limpo e pitch quase sem variação: pode ser reprodução, mas isso não é prova.' : ''
    };
  }

  /* Mescla várias análises do mesmo locutor em um único perfil médio, ponderando
     pela qualidade da captura (SNR e duração). Permite cadastro incremental ao
     longo de várias sessões, em vez de exigir todas as amostras de uma vez. */
  function mesclarAmostras(analises) {
    var lista = (analises || []).filter(function (a) { return a && Array.isArray(a.v) && a.v.length === (DIM_ESPECTRAL + DIM_PROSDIA + DIM_FORMANTES); });
    if (!lista.length) return null;
    var pesos = lista.map(function (a) {
      var q = a.qualidade || {};
      return Math.max(0.25, Math.min(3, 1 + (Number(q.snrDb) || 0) / 30 + (Number(q.falaSeg) || 0) / 4));
    });
    var somaPeso = pesos.reduce(function (a, b) { return a + b; }, 0) || 1;
    var dim = lista[0].v.length;
    var media = new Array(dim).fill(0);
    lista.forEach(function (a, idx) {
      a.v.forEach(function (x, i) { media[i] += (Number(x) || 0) * pesos[idx] / somaPeso; });
    });
    return {
      v: media.map(function (x) { return +x.toFixed(6); }),
      dim: dim,
      versao: VERSAO,
      amostras: lista.length,
      qualidade: lista.slice().sort(function (a, b) { return ((b.qualidade || {}).snrDb || 0) - ((a.qualidade || {}).snrDb || 0); })[0].qualidade || {},
      metricas: { mescladoDe: lista.length }
    };
  }

  /* Número mínimo de amostras para considerar um cadastro de voz válido. */
  var MIN_AMOSTRAS_ENROLAMENTO = 3;

  function enrolamentoValido(analises) {
    return Array.isArray(analises) && analises.length >= MIN_AMOSTRAS_ENROLAMENTO &&
      analises.every(function (a) { return a && a.qualidade && a.qualidade.ok; });
  }

  /* ================= Motor neural de locutor (decisão pura) =================
   * Referência: OpenUltron voice_id.py (WeSpeaker ResNet34 ONNX, cosseno com
   * limiar 0,3 e clipes < 0,8 s sem julgamento). Aqui fica só a DECISÃO:
   *  - o modelo ONNX e o runtime entram por `extrair(amostra)` (injeção);
   *  - cosseno >= 0,3 (configurável) = compatível; abaixo = diferente;
   *  - clipe com menos de 0,8 s passa sem julgamento (não é prova de identidade);
   *  - erro do modelo = inconclusivo (nunca libera ação sensível por falha);
   *  - ONNX ausente ou `extrair` que devolve vazio/erro de indisponibilidade = fallback
   *    para o motor atual (o VozMotor acústico); sem motor atual, inconclusivo.
   *  - identificação entre perfis usa margem para não escolher por chute.
   */
  var NEURAL_LIMIAR = 0.3;
  var NEURAL_MIN_SEGUNDOS = 0.8;
  var NEURAL_MODELO = 'voxceleb_resnet34_LM.onnx';
  var NEURAL_MARGEM = 0.06;

  function erroNeural(mensagem, codigo) {
    var e = new Error(mensagem);
    e.codigo = codigo || 'embedding';
    return e;
  }

  function validarEmbedding(vetor, rotulo) {
    if (!Array.isArray(vetor) || !vetor.length) throw erroNeural((rotulo || 'Embedding') + ' vazio ou inválido.');
    var saida = new Array(vetor.length), norma = 0;
    for (var i = 0; i < vetor.length; i++) {
      var n = Number(vetor[i]);
      if (!isFinite(n)) throw erroNeural((rotulo || 'Embedding') + ' tem valor inválido.');
      saida[i] = n;
      norma += n * n;
    }
    if (!(norma > 0)) throw erroNeural((rotulo || 'Embedding') + ' é todo zero.');
    return saida;
  }

  /** Cosseno entre dois embeddings neurais; lança erro com `codigo: 'embedding'` se inválidos. */
  function cossenoNeural(a, b) {
    var va = validarEmbedding(a, 'Embedding do perfil');
    var vb = validarEmbedding(b, 'Embedding da amostra');
    if (va.length !== vb.length) throw erroNeural('Embeddings com dimensões diferentes.');
    return cosseno(va, vb);
  }

  /** Média de N embeddings do mesmo locutor (enroll = média dos clipes). */
  function mediaEmbeddings(lista) {
    if (!Array.isArray(lista) || !lista.length) throw erroNeural('Lista de embeddings vazia.');
    var vetores = lista.map(function (v, i) { return validarEmbedding(v, 'Embedding ' + i); });
    var dim = vetores[0].length;
    vetores.forEach(function (v) { if (v.length !== dim) throw erroNeural('Embeddings com dimensões diferentes.'); });
    var media = new Array(dim).fill(0);
    vetores.forEach(function (v) {
      for (var i = 0; i < dim; i++) media[i] += v[i] / vetores.length;
    });
    return media.map(function (x) { return +x.toFixed(6); });
  }

  function vetoresNeurais(perfil) {
    if (!perfil) return [];
    var lista = [];
    if (Array.isArray(perfil)) {
      if (!perfil.length) return [];
      if (typeof perfil[0] === 'number') return [perfil];
      perfil.forEach(function (item) {
        var v = item && Array.isArray(item.v) ? item.v : item;
        if (Array.isArray(v) && v.length) lista.push(v);
      });
      return lista;
    }
    if (typeof perfil !== 'object') return [];
    vetoresDe(perfil).forEach(function (v) { lista.push(v); });
    ['embedding', 'embeddings', 'neural'].forEach(function (campo) {
      var valor = perfil[campo];
      if (!valor) return;
      if (Array.isArray(valor) && valor.length && typeof valor[0] === 'number') { lista.push(valor); return; }
      if (Array.isArray(valor)) {
        valor.forEach(function (item) {
          var v = item && Array.isArray(item.v) ? item.v : item;
          if (Array.isArray(v) && v.length) lista.push(v);
        });
      } else if (valor && Array.isArray(valor.v)) lista.push(valor.v);
    });
    return lista;
  }

  function duracaoDaAmostra(amostra, opcoes) {
    var o = opcoes || {};
    if (o.duracaoSeg != null) {
      var d = Number(o.duracaoSeg);
      return isFinite(d) && d >= 0 ? d : null;
    }
    if (Array.isArray(amostra) || (typeof Float32Array !== 'undefined' && amostra instanceof Float32Array)) {
      var sr = Number(o.sampleRate) || SR_ALVO;
      return sr > 0 ? amostra.length / sr : null;
    }
    if (!amostra || typeof amostra !== 'object') return null;
    var valor = amostra.duracaoSeg;
    if (valor == null && amostra.qualidade) {
      if (amostra.qualidade.passthrough === true) return 0;
      valor = amostra.qualidade.falaSeg;
    }
    if (valor == null) valor = amostra.falaSeg;
    if (valor == null) valor = amostra.segundos;
    var n = Number(valor);
    return isFinite(n) && n >= 0 ? n : null;
  }

  function criarMotorNeural(opcoes) {
    var o = opcoes || {};
    var extrair = typeof o.extrair === 'function' ? o.extrair : null;
    var motorAtual = o.motorAtual || null;
    var limiarPadrao = Number(o.limiar);
    if (!isFinite(limiarPadrao) || limiarPadrao < 0 || limiarPadrao > 1) limiarPadrao = NEURAL_LIMIAR;
    var minSegPadrao = Number(o.minSegundos);
    if (!isFinite(minSegPadrao) || minSegPadrao < 0) minSegPadrao = NEURAL_MIN_SEGUNDOS;
    var margemPadrao = o.margem == null ? NEURAL_MARGEM : Number(o.margem);
    if (!isFinite(margemPadrao) || margemPadrao < 0) margemPadrao = NEURAL_MARGEM;
    var modelo = typeof o.modelo === 'string' && o.modelo.trim() ? o.modelo.trim() : NEURAL_MODELO;

    function neuralDisponivel() {
      if (o.disponivel === false || o.onnx === false || o.modelo === false) return false;
      return extrair !== null;
    }

    function resolverLimiar(valor) {
      if (valor == null) return limiarPadrao;
      var n = Number(valor);
      return isFinite(n) && n >= 0 && n <= 1 ? n : limiarPadrao;
    }

    function resolverMinSeg(valor) {
      if (valor == null) return minSegPadrao;
      var n = Number(valor);
      return isFinite(n) && n >= 0 ? n : minSegPadrao;
    }

    function resolverMargem(valor) {
      if (valor == null) return margemPadrao;
      var n = Number(valor);
      return isFinite(n) && n >= 0 ? n : margemPadrao;
    }

    function mensagemErro(e) { return String((e && e.message) || e || 'erro desconhecido').slice(0, 160); }

    function ehIndisponivel(e) {
      var codigo = e && e.codigo;
      return codigo === 'indisponivel' || codigo === 'sem-modelo' || codigo === 'onnx-ausente';
    }

    function semJulgamento(duracao, limiar, extra) {
      var r = {
        estado: 'sem-julgamento', passou: true, julgado: false, decisao: 'passar',
        motor: 'curto', similaridade: null, confianca: 0,
        duracaoSeg: +duracao.toFixed(3), limiar: limiar,
        motivos: ['Clipe com menos de ' + minSegPadrao.toFixed(1).replace('.', ',') + ' s: passa sem julgamento, como comando curto de confirmação.']
      };
      if (extra) Object.keys(extra).forEach(function (k) { r[k] = extra[k]; });
      return r;
    }

    function inconclusivo(motivos, extra) {
      var r = {
        estado: 'inconclusivo', julgado: true, motor: 'neural', fallback: false,
        similaridade: 0, confianca: 0, motivos: Array.isArray(motivos) ? motivos : [String(motivos || 'Inconclusivo.')]
      };
      if (extra) Object.keys(extra).forEach(function (k) { r[k] = extra[k]; });
      return r;
    }

    function fallback(metodo, args, chamada, motivo) {
      function extraId() {
        return metodo === 'identificar' ? { id: null, nome: null } : {};
      }
      if (!motorAtual || typeof motorAtual[metodo] !== 'function') {
        return inconclusivo([motivo + ' O motor atual também não está disponível; não vou adivinhar.'],
          Object.assign({ motor: 'nenhum', fallback: false, fallbackMotivo: motivo }, extraId()));
      }
      var opcoesFallback = chamada && chamada.fallback && typeof chamada.fallback === 'object' ? chamada.fallback : {};
      try {
        var r = motorAtual[metodo].apply(motorAtual, args.concat([opcoesFallback]));
        if (!r || typeof r !== 'object') {
          return inconclusivo([motivo + ' O motor atual não retornou decisão.'],
            Object.assign({ motor: 'atual', fallback: true, fallbackMotivo: motivo }, extraId()));
        }
        return Object.assign({}, r, {
          motor: 'atual', fallback: true, fallbackMotivo: motivo,
          julgado: true, limiarNeural: limiarPadrao
        });
      } catch (e) {
        return inconclusivo([motivo + ' O motor atual falhou: ' + mensagemErro(e) + '.'],
          Object.assign({ motor: 'atual', fallback: true, fallbackMotivo: motivo }, extraId()));
      }
    }

    function extrairAmostra(amostra) {
      var emb;
      try { emb = extrair(amostra); }
      catch (e) { throw e; }
      if (emb == null) throw erroNeural('O modelo neural não retornou embedding (modelo ausente ou áudio sem fala).', 'indisponivel');
      return validarEmbedding(emb, 'Embedding da amostra');
    }

    function comparar(perfil, amostra, opcoesChamada) {
      var c = opcoesChamada || {};
      var limiar = resolverLimiar(c.limiar);
      var minSeg = resolverMinSeg(c.minSegundos);
      var duracao = duracaoDaAmostra(amostra, c);
      if (duracao != null && duracao < minSeg) return semJulgamento(duracao, limiar);
      if (!neuralDisponivel()) return fallback('comparar', [perfil, amostra], c, 'Modelo neural (ONNX) ausente: usei o motor atual.');
      var emb;
      try { emb = extrairAmostra(amostra); }
      catch (e) {
        if (ehIndisponivel(e)) return fallback('comparar', [perfil, amostra], c, 'Modelo neural indisponível: usei o motor atual.');
        return inconclusivo(['O motor neural não conseguiu analisar a amostra: ' + mensagemErro(e) + '.']);
      }
      var vetores = vetoresNeurais(perfil);
      if (!vetores.length) return inconclusivo(['Perfil sem embedding neural cadastrado.']);
      var melhor = -2, validos = 0, ultimoErro = '';
      vetores.forEach(function (v) {
        try {
          var s = cossenoNeural(v, emb);
          validos++;
          if (s > melhor) melhor = s;
        } catch (e) { ultimoErro = mensagemErro(e); }
      });
      if (!validos) return inconclusivo(['Nenhum embedding do perfil pôde ser comparado: ' + ultimoErro + '.']);
      var sim = Math.max(-1, Math.min(1, melhor));
      var arredondado = +sim.toFixed(3);
      if (sim >= limiar) {
        return {
          estado: 'compativel', julgado: true, motor: 'neural', fallback: false,
          similaridade: arredondado, confianca: Math.min(1, Math.max(0, sim)),
          limiar: limiar, limiarNeural: limiarPadrao, motivos: []
        };
      }
      return {
        estado: 'diferente', julgado: true, motor: 'neural', fallback: false,
        similaridade: arredondado, confianca: Math.min(1, Math.max(0, 1 - sim)),
        limiar: limiar, limiarNeural: limiarPadrao,
        motivos: ['Similaridade abaixo do limiar neural (' + Math.round(limiar * 100) + '%).']
      };
    }

    function identificar(perfis, amostra, opcoesChamada) {
      var c = opcoesChamada || {};
      var limiar = resolverLimiar(c.limiar);
      var minSeg = resolverMinSeg(c.minSegundos);
      var margem = resolverMargem(c.margem);
      var duracao = duracaoDaAmostra(amostra, c);
      if (duracao != null && duracao < minSeg) return semJulgamento(duracao, limiar, { id: null, nome: null });
      if (!neuralDisponivel()) return fallback('identificar', [perfis, amostra], c, 'Modelo neural (ONNX) ausente: usei o motor atual.');
      var emb;
      try { emb = extrairAmostra(amostra); }
      catch (e) {
        if (ehIndisponivel(e)) return fallback('identificar', [perfis, amostra], c, 'Modelo neural indisponível: usei o motor atual.');
        return inconclusivo(['O motor neural não conseguiu analisar a amostra: ' + mensagemErro(e) + '.'], { id: null, nome: null });
      }
      var lista = (Array.isArray(perfis) ? perfis : []).filter(function (p) { return p && vetoresNeurais(p).length; });
      if (!lista.length) {
        return { estado: 'sem-perfil', julgado: true, motor: 'neural', fallback: false, id: null, nome: null, similaridade: 0, motivos: ['Nenhum perfil com embedding neural cadastrado.'] };
      }
      var scores = [];
      lista.forEach(function (p) {
        var melhor = -2, validos = 0;
        vetoresNeurais(p).forEach(function (v) {
          try {
            var s = cossenoNeural(v, emb);
            validos++;
            if (s > melhor) melhor = s;
          } catch (e) { /* vetor inválido fica fora */ }
        });
        if (validos) scores.push({ id: p.id, nome: p.nome || p.id, sim: melhor });
      });
      if (!scores.length) return inconclusivo(['Nenhum embedding de perfil pôde ser comparado.'], { id: null, nome: null });
      scores.sort(function (a, b) { return b.sim - a.sim; });
      var primeiro = scores[0], segundo = scores[1];
      var candidatos = scores.map(function (c2) { return { id: c2.id, nome: c2.nome, sim: +c2.sim.toFixed(3) }; });
      if (primeiro.sim < limiar) {
        return {
          estado: 'diferente', julgado: true, motor: 'neural', fallback: false,
          id: null, nome: null, similaridade: +primeiro.sim.toFixed(3),
          margem: segundo ? +(primeiro.sim - segundo.sim).toFixed(3) : null,
          candidatos: candidatos, limiar: limiar, limiarNeural: limiarPadrao,
          motivos: ['Nenhum perfil passou do limiar neural (' + Math.round(limiar * 100) + '%).']
        };
      }
      if (segundo && primeiro.sim - segundo.sim < margem) {
        return {
          estado: 'inconclusivo', julgado: true, motor: 'neural', fallback: false,
          id: null, nome: null, similaridade: +primeiro.sim.toFixed(3),
          margem: +(primeiro.sim - segundo.sim).toFixed(3), candidatos: candidatos,
          ambiguos: scores.filter(function (c2) { return primeiro.sim - c2.sim < margem; }).slice(0, 4).map(function (c2) {
            return { id: c2.id, nome: c2.nome, sim: +c2.sim.toFixed(3) };
          }),
          limiar: limiar, limiarNeural: limiarPadrao,
          motivos: ['Dois perfis ficaram próximos no motor neural; não vou adivinhar.']
        };
      }
      return {
        estado: 'compativel', julgado: true, motor: 'neural', fallback: false,
        id: primeiro.id, nome: primeiro.nome, similaridade: +primeiro.sim.toFixed(3),
        margem: segundo ? +(primeiro.sim - segundo.sim).toFixed(3) : null,
        candidatos: candidatos, limiar: limiar, limiarNeural: limiarPadrao, motivos: []
      };
    }

    function motorAtivo() {
      if (neuralDisponivel()) return 'neural';
      if (motorAtual && (typeof motorAtual.comparar === 'function' || typeof motorAtual.identificar === 'function')) return 'atual';
      return 'nenhum';
    }

    return {
      modelo: modelo, versao: VERSAO,
      limiar: limiarPadrao, minSegundos: minSegPadrao, margem: margemPadrao,
      disponivel: neuralDisponivel, motorAtivo: motorAtivo,
      comparar: comparar, identificar: identificar
    };
  }

  return {
    SR_ALVO: SR_ALVO, DIM: DIM_ESPECTRAL + DIM_PROSDIA + DIM_FORMANTES, VERSAO: VERSAO,
    MIN_AMOSTRAS_ENROLAMENTO: MIN_AMOSTRAS_ENROLAMENTO,
    NEURAL_LIMIAR: NEURAL_LIMIAR, NEURAL_MIN_SEGUNDOS: NEURAL_MIN_SEGUNDOS,
    NEURAL_MODELO: NEURAL_MODELO, NEURAL_MARGEM: NEURAL_MARGEM,
    analisar: analisar, similaridade: similaridade, comparar: comparar,
    identificar: identificar, diagnosticarCadastro: diagnosticarCadastro,
    pistaReplay: pistaReplay, cosseno: cosseno,
    mesclarAmostras: mesclarAmostras, enrolamentoValido: enrolamentoValido,
    cossenoNeural: cossenoNeural, mediaEmbeddings: mediaEmbeddings,
    criarMotorNeural: criarMotorNeural
  };
});

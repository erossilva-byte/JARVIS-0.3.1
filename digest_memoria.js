/* J.A.R.V.I.S. Nova — digest noturno de memória.
 *
 * Puro e sem armazenamento: olha as trocas de conversa do dia e devolve até 5
 * fatos declarados pela pessoa para REVISÃO. Nada é gravado na memória aqui;
 * quem aceitar/recusar é a tela ou o sistema de sugestões (memoria_sugestoes).
 *
 * Regras:
 *  - só entram trocas dentro da janela do dia (`inicio` até `agora`); o padrão
 *    de `inicio` é o começo do dia local de `agora`;
 *  - fato só sai da fala do usuário (`pergunta`); pergunta com `?`, ordem e
 *    dado sensível são ignorados;
 *  - textos repetidos (sem acento/caixa) contam uma vez;
 *  - no máximo 5 fatos, em ordem de horário da conversa;
 *  - a lista recebida nunca é modificada.
 */
(function (raiz, fabrica) {
  var api = fabrica();
  if (typeof module === 'object' && module.exports) module.exports = api;
  if (raiz) raiz.DigestMemoria = api;
})(typeof window !== 'undefined' ? window : (typeof globalThis !== 'undefined' ? globalThis : null), function () {
  'use strict';

  var MAX_FATOS = 5;
  var TEXTO_MAX = 220;
  var SENSIVEL = /(senha|passcode|token|chave\s*(?:api|de\s*api)?|cart[aã]o|cpf|cnpj|conta\s*banc|ag[eê]ncia|pix|biometria|cripto)/i;
  var PADROES = [
    /^(?:eu\s+)?(gosto\s+(?:muito\s+)?de\s+.{3,160})$/i,
    /^(?:eu\s+)?(n[aã]o\s+gosto\s+de\s+.{3,160})$/i,
    /^(?:eu\s+)?(prefiro\s+.{3,160})$/i,
    /^(?:eu\s+)?(moro\s+em\s+.{2,120})$/i,
    /^(?:eu\s+)?(trabalho\s+(?:com|em|como)\s+.{2,140})$/i,
    /^(?:meu|minha)\s+(nome|apelido|anivers[aá]rio|cidade|profiss[aã]o|time|cor favorita|comida favorita|m[uú]sica favorita)\s+(?:e|é|:)\s*(.{2,120})$/i,
    /^(?:eu\s+)?(estudo\s+.{2,120})$/i,
    /^(?:eu\s+)?(tenho\s+(?:um|uma)\s+(?:filho|filha|cachorro|gato|carro|moto|casa|apartamento|empresa|projeto)\b.{0,100})$/i
  ];

  function erro(mensagem, codigo) {
    var e = new Error(mensagem);
    e.codigo = codigo || 'digest';
    return e;
  }

  function limpar(txt) {
    return String(txt == null ? '' : txt)
      .replace(/[<>]/g, ' ')
      .replace(/\s+/g, ' ')
      .trim()
      .replace(/[.!?;:]+$/, '')
      .slice(0, TEXTO_MAX);
  }

  function normalizar(txt) {
    var s = String(txt == null ? '' : txt).toLowerCase();
    if (s.normalize) s = s.normalize('NFD').replace(/[\u0300-\u036f]/g, '');
    return s.replace(/[^a-z0-9 ]+/g, ' ').replace(/\s+/g, ' ').trim();
  }

  function hashChave(txt) {
    var h = 5381;
    var s = String(txt == null ? '' : txt);
    for (var i = 0; i < s.length; i++) h = (((h << 5) + h) + s.charCodeAt(i)) & 0x7fffffff;
    return ('00000000' + h.toString(16)).slice(-8);
  }

  function tempoDe(valor) {
    if (valor == null || valor === '') return null;
    if (typeof valor === 'number') return isFinite(valor) && valor >= 0 ? Math.round(valor) : null;
    if (valor instanceof Date) {
      var ms = valor.getTime();
      return isFinite(ms) && ms >= 0 ? ms : null;
    }
    if (typeof valor === 'string' && valor.trim()) {
      var d = Date.parse(valor);
      return isFinite(d) && d >= 0 ? d : null;
    }
    return null;
  }

  function inicioDoDiaLocal(ms) {
    var d = new Date(ms);
    return new Date(d.getFullYear(), d.getMonth(), d.getDate()).getTime();
  }

  function diaTexto(ms) {
    var d = new Date(ms);
    var mm = String(d.getMonth() + 1).padStart(2, '0');
    var dd = String(d.getDate()).padStart(2, '0');
    return d.getFullYear() + '-' + mm + '-' + dd;
  }

  /** Extrai fatos declarados em primeira pessoa. Devolve lista (0 ou 1 item). */
  function extrairFatos(texto) {
    if (/[?]/.test(String(texto == null ? '' : texto))) return [];
    var t = limpar(texto).replace(/^(?:jarvis|jarves|jervis|jarbis|jarvi)\b[\s,]*/i, '').trim();
    if (!t || t.length < 6) return [];
    if (SENSIVEL.test(t)) return [];
    for (var i = 0; i < PADROES.length; i++) {
      var m = t.match(PADROES[i]);
      if (!m) continue;
      var fato = m.length > 2 && m[1] && m[2] ? (m[1] + ' é ' + m[2]) : (m[1] || '');
      fato = limpar(fato);
      if (fato.length < 4 || SENSIVEL.test(fato)) return [];
      return [fato];
    }
    return [];
  }

  function textoDoUsuario(turno) {
    if (!turno || typeof turno !== 'object') return '';
    var campos = ['pergunta', 'texto', 'mensagem'];
    for (var i = 0; i < campos.length; i++) {
      if (typeof turno[campos[i]] === 'string' && turno[campos[i]].trim()) return turno[campos[i]];
    }
    return '';
  }

  /**
   * Monta o digest do dia.
   * opcoes: `{ agora, inicio, limite }` (`agora`/`inicio` em ms, Date ou ISO).
   * Devolve `{ ok, dia, inicio, fim, analisadas, ignoradas, fatos, resumo }`.
   */
  function montarDigest(trocas, opcoes) {
    try {
      if (!Array.isArray(trocas)) throw erro('Trocas inválidas: esperado lista.', 'trocas');
      var o = opcoes || {};
      var agora = o.agora == null ? Date.now() : tempoDe(o.agora);
      if (agora == null) throw erro('agora inválido.', 'opcoes');
      var inicio = o.inicio == null ? inicioDoDiaLocal(agora) : tempoDe(o.inicio);
      if (inicio == null) throw erro('inicio inválido.', 'opcoes');
      if (inicio > agora) throw erro('inicio não pode ficar depois de agora.', 'opcoes');
      var limite = o.limite == null ? MAX_FATOS : Number(o.limite);
      if (!isFinite(limite) || Math.floor(limite) < 1) limite = MAX_FATOS;
      limite = Math.min(MAX_FATOS, Math.floor(limite));

      var ordenadas = [];
      trocas.forEach(function (turno, indice) {
        var em = turno && typeof turno === 'object' ? tempoDe(turno.em) : null;
        if (em == null || em < inicio || em > agora) return;
        ordenadas.push({ turno: turno, em: em, indice: indice });
      });
      ordenadas.sort(function (a, b) { return a.em - b.em || a.indice - b.indice; });

      var vistos = {};
      var fatos = [];
      var analisadas = 0;
      var ignoradas = 0;
      for (var i = 0; i < ordenadas.length; i++) {
        var item = ordenadas[i];
        var texto = textoDoUsuario(item.turno);
        if (!texto.trim()) { ignoradas++; continue; }
        analisadas++;
        var achados = extrairFatos(texto);
        if (!achados.length) { ignoradas++; continue; }
        for (var j = 0; j < achados.length && fatos.length < limite; j++) {
          var chave = normalizar(achados[j]);
          if (!chave || vistos[chave]) continue;
          vistos[chave] = true;
          fatos.push({
            id: 'dg-' + hashChave(chave), texto: achados[j], chave: chave,
            em: item.em, origem: 'conversa'
          });
        }
      }
      var dia = diaTexto(agora);
      var resumo = fatos.length
        ? 'Digest de ' + dia + ': ' + fatos.length + ' fato(s) para revisar. Nada foi gravado na memória.'
        : 'Digest de ' + dia + ': nenhum fato novo para revisar.';
      return {
        ok: true, codigo: '', erro: '', dia: dia, inicio: inicio, fim: agora,
        analisadas: analisadas, ignoradas: ignoradas, fatos: fatos, resumo: resumo
      };
    } catch (e) {
      return {
        ok: false, codigo: (e && e.codigo) || 'digest', erro: String((e && e.message) || e),
        dia: '', inicio: null, fim: null, analisadas: 0, ignoradas: 0, fatos: [],
        resumo: ''
      };
    }
  }

  /** Texto numerado para a tela de revisão; vazio quando não há fatos. */
  function textoDoDigest(digest) {
    if (!digest || !digest.ok || !Array.isArray(digest.fatos) || !digest.fatos.length) return '';
    var linhas = ['Fatos de ' + digest.dia + ' para revisar:'];
    digest.fatos.forEach(function (fato, i) {
      linhas.push((i + 1) + '. ' + fato.texto);
    });
    linhas.push('Nada foi gravado na memória: aceite ou recuse cada fato.');
    return linhas.join('\n');
  }

  /* ---------- Aceitar / recusar fatos do digest (puro, não grava nada) ---------- */

  var TEMAS_NOTA = ['contextos', 'preferencias', 'projetos', 'rotinas'];

  /** Tema do cofre para um fato, pelos temas comuns ao PC e ao celular. */
  function temaDoFato(texto) {
    var t = normalizar(texto);
    if (/(^| )gosto |nao gosto|prefiro|preferencia/.test(t)) return 'preferencias';
    if (/projeto|empresa/.test(t)) return 'projetos';
    if (/rotina|todos os dias|sempre /.test(t)) return 'rotinas';
    return 'contextos';
  }

  function falhaDecisao(codigo, mensagem) {
    return {
      ok: false, codigo: codigo, erro: mensagem, acao: '', fato: null, nota: null,
      fatosRestantes: [], digestRestante: null, motivo: mensagem
    };
  }

  /**
   * Aceita ou recusa um fato do digest. Puro: o digest original não muda e
   * nada é gravado no cofre.
   *
   * `alvo` pode ser o id do fato (`"dg-..."`) ou o índice (0 em diante).
   * `opcoes`: `{ agora, importancia, origem }` (`origem`: `painel` ou `voz`).
   * Devolve `{ ok, codigo, erro, acao, fato, nota, fatosRestantes,
   * digestRestante, motivo }`; `nota` só existe em `aceitar`.
   */
  function decidirFatoDoDigest(digest, acao, alvo, opcoes) {
    try {
      if (!digest || typeof digest !== 'object' || Array.isArray(digest) ||
          digest.ok !== true || !Array.isArray(digest.fatos)) {
        return falhaDecisao('digest', 'Digest inválido ou indisponível.');
      }
      var o = opcoes || {};
      var agoraMs = o.agora == null ? Date.now() : tempoDe(o.agora);
      if (agoraMs == null) return falhaDecisao('opcoes', 'agora inválido.');
      var acaoNorm = normalizar(acao);
      if (acaoNorm === 'aceito' || acaoNorm === 'guardar' || acaoNorm === 'aprovar') acaoNorm = 'aceitar';
      if (acaoNorm === 'recusado' || acaoNorm === 'dispensar' || acaoNorm === 'ignorar') acaoNorm = 'recusar';
      if (acaoNorm !== 'aceitar' && acaoNorm !== 'recusar') {
        return falhaDecisao('acao', 'Decisão inválida: use aceitar ou recusar.');
      }
      var idx = -1;
      if (typeof alvo === 'number') {
        if (isFinite(alvo) && Math.floor(alvo) === alvo && alvo >= 0 && alvo < digest.fatos.length) idx = alvo;
      } else if (typeof alvo === 'string') {
        var idAlvo = alvo.trim();
        if (idAlvo) {
          for (var i = 0; i < digest.fatos.length; i++) {
            if (digest.fatos[i] && digest.fatos[i].id === idAlvo) { idx = i; break; }
          }
        }
      }
      if (idx < 0) return falhaDecisao('nao-encontrado', 'Fato não encontrado no digest.');
      var fato = digest.fatos[idx];
      if (!fato || typeof fato !== 'object') return falhaDecisao('fato', 'Fato inválido.');
      var nota = null;
      if (acaoNorm === 'aceitar') {
        var texto = limpar(fato.texto);
        if (!texto || texto.length < 4) {
          return falhaDecisao('fato', 'Fato vazio ou curto demais para virar nota.');
        }
        if (SENSIVEL.test(texto)) {
          return falhaDecisao('sensivel', 'Fato com dado sensível: não vou guardar na memória.');
        }
        var tema = temaDoFato(texto);
        var imp = Number(o.importancia);
        if (o.importancia == null || !isFinite(imp)) imp = 1;
        imp = Math.max(0, Math.min(3, Math.round(imp)));
        var origem = o.origem === 'voz' ? 'voz' : 'painel';
        var idNota = 'mem-' + hashChave(fato.chave || normalizar(texto));
        nota = {
          id: idNota, tema: tema, titulo: texto.slice(0, 80), texto: texto,
          tags: ['digest', tema], importancia: imp, origem: origem
        };
      }
      var restantes = [];
      for (var j = 0; j < digest.fatos.length; j++) {
        if (j !== idx) restantes.push(digest.fatos[j]);
      }
      var resumo = restantes.length
        ? 'Digest de ' + digest.dia + ': ' + restantes.length + ' fato(s) para revisar. Nada foi gravado na memória.'
        : 'Digest de ' + digest.dia + ': nenhum fato novo para revisar.';
      var digestRestante = Object.assign({}, digest, { fatos: restantes, resumo: resumo });
      return {
        ok: true, codigo: '', erro: '', acao: acaoNorm, fato: fato, nota: nota,
        fatosRestantes: restantes, digestRestante: digestRestante,
        motivo: acaoNorm === 'aceitar'
          ? 'Fato aceito: pronto para gravar no cofre (nada foi gravado aqui).'
          : 'Fato recusado: não será guardado na memória.'
      };
    } catch (e) {
      return falhaDecisao((e && e.codigo) || 'digest', String((e && e.message) || e));
    }
  }

  function aceitarFatoDoDigest(digest, alvo, opcoes) {
    return decidirFatoDoDigest(digest, 'aceitar', alvo, opcoes);
  }

  function recusarFatoDoDigest(digest, alvo, opcoes) {
    return decidirFatoDoDigest(digest, 'recusar', alvo, opcoes);
  }

  /* ---------- Agendamento do digest noturno (puro) ---------- */

  var HORA_INICIO_DIGEST = 22; // 22:00
  var HORA_FIM_DIGEST = 6;     // 06:00

  function mesmoDia(a, b) {
    if (a == null || b == null) return false;
    var da = new Date(a), db = new Date(b);
    return da.getFullYear() === db.getFullYear() &&
           da.getMonth() === db.getMonth() &&
           da.getDate() === db.getDate();
  }

  function naJanelaDigest(agoraMs, horaInicio, horaFim) {
    var hi = (horaInicio == null) ? HORA_INICIO_DIGEST : Number(horaInicio);
    var hf = (horaFim == null) ? HORA_FIM_DIGEST : Number(horaFim);
    if (!isFinite(hi) || hi < 0 || hi > 23) hi = HORA_INICIO_DIGEST;
    if (!isFinite(hf) || hf < 0 || hf > 23) hf = HORA_FIM_DIGEST;
    var d = new Date(agoraMs);
    var h = d.getHours();
    // janela que pode cruzar meia-noite
    if (hi < hf) return h >= hi && h < hf;
    if (hi > hf) return h >= hi || h < hf;
    return h === hi;
  }

  /**
   * Decide se o digest noturno deve rodar agora.
   * `opcoes`: `{ horaInicio, horaFim }` (horas 0–23).
   * Devolve `{ ok, codigo, erro, rodar, motivo, agora, ultimaExecucao,
   * naJanela, mesmoDia }`.
   */
  function deveRodarDigest(agora, ultimaExecucao, opcoes) {
    try {
      var agoraMs = tempoDe(agora == null ? Date.now() : agora);
      if (agoraMs == null) throw erro('agora inválido.', 'opcoes');
      var ultima = (ultimaExecucao == null) ? null : tempoDe(ultimaExecucao);
      if (ultimaExecucao != null && ultima == null) throw erro('ultimaExecucao inválida.', 'opcoes');
      var o = opcoes || {};
      var hi = o.horaInicio, hf = o.horaFim;
      var janela = naJanelaDigest(agoraMs, hi, hf);
      var mesmo = mesmoDia(agoraMs, ultima);
      var rodar = false;
      var motivo = '';
      if (!janela) {
        motivo = 'fora-da-janela';
      } else if (ultima == null) {
        rodar = true; motivo = 'primeira-execucao';
      } else if (mesmo) {
        motivo = 'ja-rodou-hoje';
      } else {
        rodar = true; motivo = 'janela-e-novo-dia';
      }
      return {
        ok: true, codigo: '', erro: '', rodar: rodar, motivo: motivo,
        agora: agoraMs, ultimaExecucao: ultima, naJanela: janela, mesmoDia: mesmo
      };
    } catch (e) {
      return {
        ok: false, codigo: (e && e.codigo) || 'digest', erro: String((e && e.message) || e),
        rodar: false, motivo: '', agora: null, ultimaExecucao: null,
        naJanela: false, mesmoDia: false
      };
    }
  }

  return {
    TEMAS_NOTA: TEMAS_NOTA,
    temaDoFato: temaDoFato,
    decidirFatoDoDigest: decidirFatoDoDigest,
    aceitarFatoDoDigest: aceitarFatoDoDigest,
    recusarFatoDoDigest: recusarFatoDoDigest,
    MAX_FATOS: MAX_FATOS,
    TEXTO_MAX: TEXTO_MAX,
    extrairFatos: extrairFatos,
    montarDigest: montarDigest,
    textoDoDigest: textoDoDigest,
    HORA_INICIO_DIGEST: HORA_INICIO_DIGEST,
    HORA_FIM_DIGEST: HORA_FIM_DIGEST,
    naJanelaDigest: naJanelaDigest,
    deveRodarDigest: deveRodarDigest
  };
});

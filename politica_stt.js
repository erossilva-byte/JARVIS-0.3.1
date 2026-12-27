/* J.A.R.V.I.S. Nova — política de transcrição (STT) local/nuvem e aviso de nuvem.
 *
 * Puro e sem rede: decide como transcrever o áudio (Groq Whisper na nuvem,
 * reconhecedor do Android ou reconhecimento local no aparelho) e diz, sem
 * rodeios, quando o áudio sai do aparelho. Reaproveita o aviso de nuvem da
 * `politica_voz.js` para o texto ser o mesmo na tela de ajustes.
 *
 * Preferências (`motor` do app.js):
 *  - `auto` (padrão): nuvem quando configurada e com rede, sem economia;
 *    preferindo local/economia, usa o local; senão Android; senão nuvem;
 *    senão nenhuma;
 *  - `groq` (aliases `nuvem`, `whisper`): só Groq Whisper; nunca cai no Android;
 *  - `android` (alias `aparelho`): reconhecedor do Android; nunca usa a nuvem;
 *  - `android-local` (aliases `local`, `offline`): só reconhecimento local.
 *
 * Regras de segurança:
 *  - `somenteLocal: true` proíbe a nuvem em qualquer preferência e só usa o
 *    reconhecimento local no aparelho (modelo local pronto);
 *  - o aviso de nuvem (`avisoNuvem`) e `saiDoAparelho: true` só existem quando
 *    a rota escolhida é a nuvem;
 *  - o reconhecedor do Android é do sistema: a rota `aparelho` avisa que ele
 *    pode usar a rede conforme o aparelho, sem o JARVIS enviar o áudio.
 */
(function (raiz, fabrica) {
  var politicaVoz = null;
  if (typeof module === 'object' && module.exports) {
    try { politicaVoz = require('./politica_voz.js'); } catch (e) { politicaVoz = null; }
  }
  if (!politicaVoz && raiz && raiz.PoliticaVoz) politicaVoz = raiz.PoliticaVoz;
  var api = fabrica(politicaVoz);
  if (typeof module === 'object' && module.exports) module.exports = api;
  if (raiz) raiz.PoliticaStt = api;
})(typeof window !== 'undefined' ? window : (typeof globalThis !== 'undefined' ? globalThis : null), function (PV) {
  'use strict';

  var PREFERENCIAS = ['auto', 'groq', 'android', 'android-local'];
  var ROTAS = ['nuvem', 'aparelho', 'aparelho-local', 'nenhuma'];
  var MOTORES = ['groq', 'android', 'android-local', 'nenhum'];
  var AVISO_NUVEM_STT = (PV && PV.AVISO_NUVEM_STT) ||
    'Atenção: o áudio do microfone sai do aparelho e vai para o serviço de transcrição na nuvem.';
  var AVISO_ANDROID = 'O reconhecimento do Android é do sistema e pode usar a rede conforme o aparelho; o JARVIS não envia o áudio para a nuvem por esta rota.';
  var ALIASES = {
    auto: 'auto',
    groq: 'groq', nuvem: 'groq', whisper: 'groq',
    android: 'android', aparelho: 'android',
    'android-local': 'android-local', local: 'android-local', offline: 'android-local'
  };
  var ROTULO_ROTA = {
    nuvem: 'transcrição na nuvem (Groq Whisper)',
    aparelho: 'reconhecimento do Android',
    'aparelho-local': 'reconhecimento local no aparelho',
    nenhuma: 'nenhuma transcrição'
  };
  var MOTOR_DA_ROTA = {
    nuvem: 'groq', aparelho: 'android', 'aparelho-local': 'android-local', nenhuma: 'nenhum'
  };

  function objetoSimples(v) {
    return v !== null && typeof v === 'object' && !Array.isArray(v);
  }

  function falha(codigo, mensagem) {
    return {
      ok: false, codigo: codigo, erro: mensagem, rota: 'nenhuma', motor: 'nenhum',
      preferencia: 'auto', motivo: '', aviso: mensagem, avisoNuvem: '',
      saiDoAparelho: false, economia: false, motivoEconomia: '',
      nuvemDisponivel: false, localDisponivel: false, modeloLocalDisponivel: false
    };
  }

  function resultado(rota, motivo, aviso, extras) {
    var x = extras || {};
    return {
      ok: true, codigo: '', erro: '', rota: rota, motor: MOTOR_DA_ROTA[rota],
      preferencia: x.preferencia || 'auto', motivo: motivo, aviso: aviso || '',
      avisoNuvem: rota === 'nuvem' ? AVISO_NUVEM_STT : '',
      saiDoAparelho: rota === 'nuvem',
      economia: !!x.economia, motivoEconomia: x.motivoEconomia || '',
      nuvemDisponivel: !!x.nuvemDisponivel,
      localDisponivel: !!x.localDisponivel,
      modeloLocalDisponivel: !!x.modeloLocalDisponivel
    };
  }

  /** Decide a rota da transcrição a partir do estado. Nunca lança. */
  function decidirPoliticaStt(estado) {
    if (estado != null && !objetoSimples(estado)) {
      return falha('estado', 'Estado de transcrição inválido: esperado objeto.');
    }
    var e = estado || {};
    var bruta = e.preferencia == null ? 'auto' : String(e.preferencia).trim().toLowerCase();
    if (!bruta) bruta = 'auto';
    var pref = ALIASES[bruta];
    if (!pref) {
      return falha('preferencia',
        'Preferência de transcrição desconhecida: use auto, groq, android ou android-local.');
    }
    var groqChave = e.groqComChave === true;
    var rede = e.redeDisponivel !== false;
    var androidPronto = e.androidPronto !== false;
    var localPronto = e.androidLocalPronto === true;
    var somenteLocal = e.somenteLocal === true;
    var preferirLocal = e.preferirLocal === true;
    var modoEssencial = e.modoEssencial === true;
    var redeMovel = e.redeMovel === true;
    var carregando = e.carregando !== false;
    var bateria = Number(e.bateria);
    if (e.bateria == null || !isFinite(bateria)) bateria = 100;
    bateria = Math.max(0, Math.min(100, Math.round(bateria)));
    var bateriaBaixa = bateria <= 20 && !carregando;
    var economia = modoEssencial || redeMovel || bateriaBaixa;
    var motivoEconomia = modoEssencial ? 'modo essencial ligado'
      : redeMovel ? 'rede móvel'
        : bateriaBaixa ? 'bateria em ' + bateria + '%' : '';
    var nuvemDisponivel = groqChave && rede;
    var localDisponivel = androidPronto || localPronto;
    var extras = {
      preferencia: pref, economia: economia, motivoEconomia: motivoEconomia,
      nuvemDisponivel: nuvemDisponivel, localDisponivel: localDisponivel,
      modeloLocalDisponivel: localPronto
    };

    function r(rota, motivo, aviso) { return resultado(rota, motivo, aviso, extras); }

    if (somenteLocal) {
      if (localPronto) {
        return r('aparelho-local', 'reconhecimento local no aparelho (modo somente local)', '');
      }
      return r('nenhuma', 'modo somente local pedido, mas não há modelo local pronto',
        'O modo somente local está ligado e não há reconhecimento no aparelho pronto: o áudio não sai do aparelho e a transcrição fica indisponível.');
    }
    if (pref === 'android-local') {
      if (localPronto) return r('aparelho-local', 'reconhecimento local no aparelho escolhido', '');
      return r('nenhuma', 'reconhecimento local escolhido, mas não está pronto',
        'O reconhecimento local no aparelho não está pronto; a preferência pede só o modo local.');
    }
    if (pref === 'android') {
      if (androidPronto) return r('aparelho', 'reconhecimento do Android escolhido', AVISO_ANDROID);
      return r('nenhuma', 'reconhecimento do Android escolhido, mas não está pronto',
        'O reconhecimento do Android não está pronto e a preferência não usa a nuvem.');
    }
    if (pref === 'groq') {
      if (nuvemDisponivel) {
        return r('nuvem', 'transcrição Groq Whisper escolhida',
          economia ? 'Nuvem escolhida: a economia (' + motivoEconomia + ') não troca a transcrição.' : '');
      }
      var motivoFalha = !groqChave ? 'falta a chave da Groq' : 'sem rede agora';
      return r('nenhuma', 'nuvem indisponível: ' + motivoFalha,
        'Transcrição na nuvem indisponível (' + motivoFalha + '); a preferência não usa o reconhecimento do aparelho.');
    }

    // auto
    if (preferirLocal || economia) {
      var modo = preferirLocal && economia
        ? 'reconhecimento local preferido (economia: ' + motivoEconomia + ')'
        : preferirLocal ? 'reconhecimento local preferido'
          : 'economia (' + motivoEconomia + '): reconhecimento no aparelho';
      if (localPronto) return r('aparelho-local', modo, '');
      if (androidPronto) {
        return r('aparelho', modo + '; sem modelo local, usando o reconhecimento do Android', AVISO_ANDROID);
      }
      if (nuvemDisponivel) {
        return r('nuvem', 'sem reconhecimento local pronto; usando a nuvem',
          'Não há reconhecimento local pronto' +
          (economia ? '; a economia (' + motivoEconomia + ') não impede a nuvem quando não há alternativa local' : '') + '.');
      }
      return r('nenhuma', 'sem reconhecimento local e sem nuvem disponível',
        'Nenhuma transcrição disponível: o áudio não sai do aparelho e a mensagem precisa ser digitada.');
    }
    if (nuvemDisponivel) {
      return r('nuvem', 'transcrição Groq Whisper configurada, com rede', '');
    }
    var faltaNuvem = !groqChave ? 'nuvem não configurada (falta a chave da Groq)' : 'sem rede';
    if (localPronto) {
      return r('aparelho-local', 'sem nuvem (' + faltaNuvem + '); usando o reconhecimento local no aparelho', '');
    }
    if (androidPronto) {
      return r('aparelho', 'sem nuvem (' + faltaNuvem + '); usando o reconhecimento do Android', AVISO_ANDROID);
    }
    return r('nenhuma', 'sem nuvem e sem reconhecimento no aparelho',
      'Nenhuma transcrição disponível: digite a mensagem.');
  }

  /** Aviso de nuvem para a tela (`stt`, `tts` etc.), delegado à política de voz. */
  function avisoDeNuvem(tipo) {
    if (PV && typeof PV.avisoDeNuvem === 'function') return PV.avisoDeNuvem(tipo);
    var t = String(tipo == null ? '' : tipo).trim().toLowerCase();
    if (t === 'stt' || t === 'transcricao' || t === 'áudio' || t === 'audio' || t === 'microfone') {
      return AVISO_NUVEM_STT;
    }
    return '';
  }

  /** Texto curto para a tela de ajustes. */
  function textoDaPoliticaStt(p) {
    if (!p) return 'Política de transcrição indisponível.';
    if (!p.ok) return 'Política de transcrição inválida: ' + (p.erro || 'erro desconhecido') + '.';
    var partes = ['Transcrição: ' + ROTULO_ROTA[p.rota] + ' — ' + p.motivo + '.'];
    if (p.aviso) partes.push(p.aviso);
    if (p.avisoNuvem) partes.push(p.avisoNuvem);
    return partes.join(' ');
  }

  function lerAjusteStt(ajustes, aparelho, chaves, padrao) {
    var fontes = [aparelho, ajustes];
    for (var i = 0; i < fontes.length; i++) {
      var f = fontes[i];
      if (!objetoSimples(f)) continue;
      for (var j = 0; j < chaves.length; j++) {
        if (Object.prototype.hasOwnProperty.call(f, chaves[j]) && f[chaves[j]] != null) {
          return f[chaves[j]];
        }
      }
    }
    return padrao;
  }

  function booStt(valor, padrao) {
    return valor === true ? true : valor === false ? false : padrao;
  }

  /** Monta o estado de STT a partir dos ajustes salvos e do aparelho (prioridade). */
  function estadoSttDosAjustes(ajustes, aparelho) {
    var pref = lerAjusteStt(ajustes, aparelho,
      ['preferencia_stt', 'preferenciaStt', 'motor', 'stt_motor', 'motor_stt'], 'auto');
    var prefTexto = String(pref == null ? '' : pref).trim();
    if (!prefTexto) prefTexto = 'auto';
    var bateriaBruta = lerAjusteStt(ajustes, aparelho, ['bateria'], 100);
    var bateria = typeof bateriaBruta === 'number' && isFinite(bateriaBruta)
      ? Math.round(bateriaBruta) : 100;
    return {
      preferencia: prefTexto,
      groqComChave: booStt(lerAjusteStt(ajustes, aparelho,
        ['groqComChave', 'groq_com_chave', 'stt_groq_com_chave'], false), false),
      redeDisponivel: booStt(lerAjusteStt(ajustes, aparelho,
        ['redeDisponivel', 'rede_disponivel'], true), true),
      androidPronto: booStt(lerAjusteStt(ajustes, aparelho,
        ['androidPronto', 'android_pronto', 'reconhecedor_android_pronto'], true), true),
      androidLocalPronto: booStt(lerAjusteStt(ajustes, aparelho,
        ['androidLocalPronto', 'android_local_pronto', 'modelo_local_pronto', 'modeloLocalPronto', 'local_pronto'], false), false),
      somenteLocal: booStt(lerAjusteStt(ajustes, aparelho,
        ['somenteLocal', 'somente_local', 'stt_somente_local'], false), false),
      preferirLocal: booStt(lerAjusteStt(ajustes, aparelho,
        ['preferirLocal', 'preferir_local', 'stt_preferir_local'], false), false),
      modoEssencial: booStt(lerAjusteStt(ajustes, aparelho,
        ['modoEssencial', 'modo_essencial'], false), false),
      redeMovel: booStt(lerAjusteStt(ajustes, aparelho,
        ['redeMovel', 'rede_movel'], false), false),
      bateria: bateria,
      carregando: booStt(lerAjusteStt(ajustes, aparelho, ['carregando'], true), true)
    };
  }

  /** Decide a transcrição direto dos ajustes salvos e do aparelho. */
  function decidirSttDosAjustes(ajustes, aparelho) {
    return decidirPoliticaStt(estadoSttDosAjustes(ajustes, aparelho));
  }

  return {
    PREFERENCIAS: PREFERENCIAS,
    ROTAS: ROTAS,
    MOTORES: MOTORES,
    AVISO_NUVEM_STT: AVISO_NUVEM_STT,
    AVISO_ANDROID: AVISO_ANDROID,
    decidirPoliticaStt: decidirPoliticaStt,
    estadoSttDosAjustes: estadoSttDosAjustes,
    decidirSttDosAjustes: decidirSttDosAjustes,
    avisoDeNuvem: avisoDeNuvem,
    textoDaPoliticaStt: textoDaPoliticaStt,
    avisosDaTela: function () { return [AVISO_NUVEM_STT]; }
  };
});

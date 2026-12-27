/* J.A.R.V.I.S. Nova — política de voz neural e aviso de nuvem.
 *
 * Puro e sem rede: decide qual voz deve falar (nuvem, neural baixada no
 * aparelho, voz do aparelho ou nenhuma) e diz, sem rodeios, quando o texto
 * sai do aparelho. Não substitui o `plano_fala.dart`: o app usa a mesma ideia
 * (economia em rede móvel/bateria baixa/modo essencial, escolha do usuário),
 * agora com a voz neural offline e o aviso de nuvem explícitos.
 *
 * Preferências:
 *  - `auto` (padrão): nuvem quando configurada, com rede e sem economia;
 *    senão voz neural baixada; senão voz do aparelho; senão nenhuma;
 *  - `aparelho`: só a síntese do aparelho; nunca usa nuvem;
 *  - `neural`: voz neural baixada; sem ela, voz do aparelho; nunca usa nuvem;
 *  - `nuvem` (ou `forcarNuvem: true`): nuvem quando houver chave, ligada e
 *    rede; a economia não troca a voz (igual a "sempre externa"); sem nuvem,
 *    cai para neural e depois aparelho, explicando o motivo.
 *
 * Aviso de nuvem:
 *  - só existe quando a rota escolhida é `nuvem` (`saiDoAparelho: true`);
 *  - `avisoDeNuvem('tts')` e `avisoDeNuvem('stt')` servem para a tela de
 *    ajustes mostrar o que sai do aparelho, mesmo antes de falar.
 */
(function (raiz, fabrica) {
  var api = fabrica();
  if (typeof module === 'object' && module.exports) module.exports = api;
  if (raiz) raiz.PoliticaVoz = api;
})(typeof window !== 'undefined' ? window : (typeof globalThis !== 'undefined' ? globalThis : null), function () {
  'use strict';

  var PREFERENCIAS = ['auto', 'aparelho', 'neural', 'nuvem'];
  var ROTAS = ['nuvem', 'neural', 'aparelho', 'nenhuma'];
  var SERVICO_NUVEM = 'Fish Audio';
  var AVISO_NUVEM_TTS = 'Atenção: o texto da resposta sai do aparelho e vai para o serviço de voz na nuvem (' + SERVICO_NUVEM + ').';
  var AVISO_NUVEM_STT = 'Atenção: o áudio do microfone sai do aparelho e vai para o serviço de transcrição na nuvem.';
  var ROTULO_ROTA = {
    nuvem: 'voz na nuvem', neural: 'voz neural baixada no aparelho',
    aparelho: 'voz do aparelho', nenhuma: 'nenhuma voz'
  };
  var VOZ_DA_ROTA = { nuvem: 'externa', neural: 'neural', aparelho: 'aparelho', nenhuma: 'nenhuma' };

  function objetoSimples(v) {
    return v !== null && typeof v === 'object' && !Array.isArray(v);
  }

  function falha(codigo, mensagem) {
    return {
      ok: false, codigo: codigo, erro: mensagem, rota: 'nenhuma', voz: 'nenhuma',
      motivo: '', aviso: mensagem, avisoNuvem: '', saiDoAparelho: false,
      economia: false, motivoEconomia: '', nuvemDisponivel: false, vozNeuralDisponivel: false
    };
  }

  function resultado(rota, motivo, aviso, extras) {
    var x = extras || {};
    return {
      ok: true, codigo: '', erro: '', rota: rota, voz: VOZ_DA_ROTA[rota],
      motivo: motivo, aviso: aviso || '',
      avisoNuvem: rota === 'nuvem' ? AVISO_NUVEM_TTS : '',
      saiDoAparelho: rota === 'nuvem',
      economia: !!x.economia, motivoEconomia: x.motivoEconomia || '',
      nuvemDisponivel: !!x.nuvemDisponivel, vozNeuralDisponivel: !!x.vozNeuralDisponivel
    };
  }

  /** Decide a rota da voz a partir do estado. Nunca lança. */
  function decidirPoliticaVoz(estado) {
    if (estado != null && !objetoSimples(estado)) {
      return falha('estado', 'Estado de voz inválido: esperado objeto.');
    }
    var e = estado || {};
    var pref = e.preferencia == null ? 'auto' : String(e.preferencia).trim().toLowerCase();
    if (pref === 'externa') pref = 'nuvem';
    if (pref === 'offline') pref = 'neural';
    if (PREFERENCIAS.indexOf(pref) < 0) {
      return falha('preferencia', 'Preferência de voz desconhecida: use ' + PREFERENCIAS.join(', ') + '.');
    }
    var motorPronto = e.motorAparelhoPronto !== false;
    var neural = e.vozNeuralOffline === true;
    var nuvemLigada = e.nuvemLigada === true;
    var nuvemComChave = e.nuvemComChave === true;
    var rede = e.redeDisponivel !== false;
    var redeMovel = e.redeMovel === true;
    var modoEssencial = e.modoEssencial === true;
    var carregando = e.carregando !== false;
    var forcarNuvem = e.forcarNuvem === true;
    var bateria = Number(e.bateria);
    if (e.bateria == null || !isFinite(bateria)) bateria = 100;
    bateria = Math.max(0, Math.min(100, Math.round(bateria)));
    var bateriaBaixa = bateria <= 20 && !carregando;
    var economia = modoEssencial || redeMovel || bateriaBaixa;
    var motivoEconomia = modoEssencial ? 'modo essencial ligado'
      : redeMovel ? 'rede móvel'
        : bateriaBaixa ? 'bateria em ' + bateria + '%' : '';
    var nuvemDisponivel = nuvemLigada && nuvemComChave && rede;
    var extras = {
      economia: economia, motivoEconomia: motivoEconomia,
      nuvemDisponivel: nuvemDisponivel, vozNeuralDisponivel: neural
    };

    function semNuvem(prefixo) {
      if (neural) return resultado('neural', prefixo.motivo, prefixo.aviso + ' Usando a voz neural baixada no aparelho.', extras);
      if (motorPronto) return resultado('aparelho', prefixo.motivo, prefixo.aviso + ' Usando a voz do aparelho.', extras);
      return resultado('nenhuma', prefixo.motivo,
        prefixo.aviso + ' Nenhuma voz respondeu neste aparelho: a resposta continua na tela.', extras);
    }

    if (pref === 'aparelho') {
      if (motorPronto) return resultado('aparelho', 'voz do aparelho escolhida', '', extras);
      return resultado('nenhuma', 'voz do aparelho escolhida, mas o motor não está pronto',
        'A voz do aparelho não está pronta e a preferência pede só o aparelho.', extras);
    }
    if (pref === 'neural') {
      if (neural) return resultado('neural', 'voz neural baixada escolhida', '', extras);
      if (motorPronto) {
        return resultado('aparelho', 'voz neural offline não instalada',
          'A voz neural offline não está instalada; usando a voz do aparelho.', extras);
      }
      return resultado('nenhuma', 'voz neural offline não instalada e motor do aparelho fora',
        'A voz neural offline não está instalada e a voz do aparelho não está pronta; a resposta continua na tela.', extras);
    }
    if (pref === 'nuvem' || forcarNuvem) {
      if (nuvemDisponivel) {
        return resultado('nuvem', 'voz na nuvem escolhida',
          economia ? 'Voz externa sempre: a economia (' + motivoEconomia + ') não troca a voz.' : '', extras);
      }
      var motivoFalha = !nuvemLigada ? 'a voz na nuvem está desligada'
        : !nuvemComChave ? 'falta a chave do serviço de voz'
          : 'sem rede agora';
      return semNuvem({
        motivo: 'nuvem indisponível: ' + motivoFalha,
        aviso: 'Voz na nuvem indisponível (' + motivoFalha + ').'
      });
    }

    // auto
    if (nuvemDisponivel && !economia) {
      return resultado('nuvem', 'voz na nuvem configurada, com rede e sem economia', '', extras);
    }
    if (economia) {
      var motivoEco = 'economia (' + motivoEconomia + ')';
      if (neural) {
        return resultado('neural', motivoEco,
          'Voz neural do aparelho (' + motivoEconomia + '): a voz na nuvem fica para quando a economia não estiver valendo.', extras);
      }
      if (motorPronto) {
        return resultado('aparelho', motivoEco,
          'Voz do aparelho (' + motivoEconomia + '): a voz externa fica para quando a economia não estiver valendo.', extras);
      }
      return resultado('nenhuma', motivoEco,
        'Economia ligada (' + motivoEconomia + ') e o motor do aparelho não está pronto: a resposta continua na tela.', extras);
    }
    if (!nuvemLigada || !nuvemComChave) {
      if (neural) return resultado('neural', 'voz neural baixada; nuvem não configurada', '', extras);
      if (motorPronto) return resultado('aparelho', 'voz do aparelho; nuvem não configurada', '', extras);
      return resultado('nenhuma', 'sem nuvem, sem voz neural e sem motor do aparelho',
        'Nenhuma voz disponível: a resposta continua na tela.', extras);
    }
    if (!rede) {
      if (neural) {
        return resultado('neural', 'sem rede; usando a voz neural baixada', 'Sem rede: a voz neural do aparelho assume.', extras);
      }
      if (motorPronto) {
        return resultado('aparelho', 'sem rede; usando a voz do aparelho', 'Sem rede: a voz do aparelho assume.', extras);
      }
      return resultado('nenhuma', 'sem rede e sem motor do aparelho',
        'Sem rede e sem voz local: a resposta continua na tela.', extras);
    }
    if (neural) return resultado('neural', 'voz neural baixada', '', extras);
    if (motorPronto) return resultado('aparelho', 'voz do aparelho', '', extras);
    return resultado('nenhuma', 'nenhuma voz disponível', 'Nenhuma voz disponível: a resposta continua na tela.', extras);
  }

  /** Aviso escrito do que sai do aparelho quando a rota é nuvem (`tts` ou `stt`). */
  function avisoDeNuvem(tipo) {
    var t = String(tipo == null ? '' : tipo).trim().toLowerCase();
    if (t === 'tts' || t === 'fala' || t === 'voz') return AVISO_NUVEM_TTS;
    if (t === 'stt' || t === 'transcricao' || t === 'transcrição' || t === 'audio' || t === 'áudio' || t === 'microfone') return AVISO_NUVEM_STT;
    return '';
  }

  /** Texto curto para a tela de ajustes. */
  function textoDaPolitica(p) {
    if (!p) return 'Política de voz indisponível.';
    if (!p.ok) return 'Política de voz inválida: ' + (p.erro || 'erro desconhecido') + '.';
    var partes = ['Voz escolhida: ' + ROTULO_ROTA[p.rota] + ' — ' + p.motivo + '.'];
    if (p.aviso) partes.push(p.aviso);
    if (p.avisoNuvem) partes.push(p.avisoNuvem);
    return partes.join(' ');
  }

  var LIMITES_FALA = { normal: 1800, economico: 600, essencial: 320 };

  /**
   * Plano de fala guiado pela política de voz (espelho de `plano_fala.dart`).
   * Puro: recebe o estado e devolve quem fala, o limite e o aviso de nuvem.
   * opcoes: `{ caracteres, microfoneAberto }`.
   */
  function planejarFala(estado, opcoes) {
    var o = opcoes || {};
    var caracteres = Number(o.caracteres);
    function silencio(aviso, motivo, codigo) {
      return {
        ok: false, codigo: codigo || 'silencio', erro: aviso,
        voz: 'nenhuma', rota: 'nenhuma', limiteCaracteres: 0,
        aviso: aviso || '', avisoNuvem: '', motivo: motivo || '',
        falar: false, economizou: false
      };
    }
    if (!isFinite(caracteres) || caracteres <= 0) {
      return silencio('Não há texto para falar.', '', 'texto');
    }
    if (o.microfoneAberto === true) {
      return silencio('O microfone está aberto: a fala espera ele fechar para não se ouvir e se ativar de novo.', '', 'microfone');
    }
    var p = decidirPoliticaVoz(estado);
    if (!p.ok) {
      return silencio(p.aviso || p.erro || 'Política de voz inválida.', '', p.codigo || 'politica');
    }
    if (p.rota === 'nenhuma') {
      return silencio(p.aviso || 'Nenhuma voz disponível: a resposta continua na tela.', p.motivo, 'sem-voz');
    }
    var e = estado || {};
    var limite;
    if (p.rota === 'nuvem') limite = LIMITES_FALA.normal;
    else if (e.modoEssencial === true) limite = LIMITES_FALA.essencial;
    else if (p.economia) limite = LIMITES_FALA.economico;
    else limite = LIMITES_FALA.normal;
    var voz = p.rota === 'nuvem' ? 'externa' : p.rota;
    return {
      ok: true, codigo: '', erro: '',
      voz: voz, rota: p.rota, limiteCaracteres: limite,
      aviso: p.aviso || '',
      avisoNuvem: p.rota === 'nuvem' ? p.avisoNuvem : '',
      motivo: p.motivo || '',
      falar: true,
      economizou: voz === 'aparelho' && limite < LIMITES_FALA.normal
    };
  }

  function lerAjusteVoz(ajustes, aparelho, chaves, padrao) {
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

  function boaVoz(valor, padrao) {
    return valor === true ? true : valor === false ? false : padrao;
  }

  /**
   * Monta o estado da política de voz a partir dos ajustes salvos e do estado
   * do aparelho (que tem prioridade). Aceita os nomes em snake_case e camelCase.
   */
  function estadoVozDosAjustes(ajustes, aparelho) {
    var pref = lerAjusteVoz(ajustes, aparelho,
      ['preferencia_voz', 'preferenciaVoz', 'preferencia'], 'auto');
    var prefTexto = String(pref == null ? '' : pref).trim();
    if (!prefTexto) prefTexto = 'auto';
    var bateriaBruta = lerAjusteVoz(ajustes, aparelho, ['bateria'], 100);
    var bateria = typeof bateriaBruta === 'number' && isFinite(bateriaBruta)
      ? Math.round(bateriaBruta) : 100;
    return {
      preferencia: prefTexto,
      motorAparelhoPronto: boaVoz(lerAjusteVoz(ajustes, aparelho,
        ['motorAparelhoPronto', 'motor_pronto', 'voz_motor_pronto', 'motorPronto'], true), true),
      vozNeuralOffline: boaVoz(lerAjusteVoz(ajustes, aparelho,
        ['vozNeuralOffline', 'voz_neural_baixada', 'vozNeuralBaixada', 'voz_neural_offline'], false), false),
      nuvemLigada: boaVoz(lerAjusteVoz(ajustes, aparelho,
        ['nuvemLigada', 'voz_nuvem_ligada', 'vozNuvemLigada'], false), false),
      nuvemComChave: boaVoz(lerAjusteVoz(ajustes, aparelho,
        ['nuvemComChave', 'voz_nuvem_com_chave', 'vozNuvemComChave'], false), false),
      redeDisponivel: boaVoz(lerAjusteVoz(ajustes, aparelho,
        ['redeDisponivel', 'rede_disponivel'], true), true),
      redeMovel: boaVoz(lerAjusteVoz(ajustes, aparelho,
        ['redeMovel', 'rede_movel'], false), false),
      modoEssencial: boaVoz(lerAjusteVoz(ajustes, aparelho,
        ['modoEssencial', 'modo_essencial'], false), false),
      bateria: bateria,
      carregando: boaVoz(lerAjusteVoz(ajustes, aparelho, ['carregando'], true), true),
      forcarNuvem: boaVoz(lerAjusteVoz(ajustes, aparelho,
        ['forcarNuvem', 'voz_sempre_nuvem', 'vozSempreNuvem', 'sempre_nuvem'], false), false)
    };
  }

  /**
   * Planeja a fala direto dos ajustes salvos e do aparelho, já aplicando a
   * política de voz. opcoes: `{ caracteres, microfoneAberto }`.
   */
  function planejarFalaDosAjustes(ajustes, opcoes, aparelho) {
    return planejarFala(estadoVozDosAjustes(ajustes, aparelho), opcoes);
  }

  return {
    PREFERENCIAS: PREFERENCIAS,
    ROTAS: ROTAS,
    SERVICO_NUVEM: SERVICO_NUVEM,
    AVISO_NUVEM_TTS: AVISO_NUVEM_TTS,
    AVISO_NUVEM_STT: AVISO_NUVEM_STT,
    decidirPoliticaVoz: decidirPoliticaVoz,
    planejarFala: planejarFala,
    estadoVozDosAjustes: estadoVozDosAjustes,
    planejarFalaDosAjustes: planejarFalaDosAjustes,
    LIMITES_FALA: LIMITES_FALA,
    avisoDeNuvem: avisoDeNuvem,
    textoDaPolitica: textoDaPolitica,
    avisosDaTela: function () { return [AVISO_NUVEM_TTS, AVISO_NUVEM_STT]; }
  };
});

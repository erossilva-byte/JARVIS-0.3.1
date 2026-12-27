/* J.A.R.V.I.S. Nova — lições por app na automação de tela.
 *
 * Puro e sem aparelho: guarda, por app (`pacote` Android), o caminho de toques
 * que já deu **resultado provado na tela**. Regras:
 *  - só grava quando quem chama confirma `provado: true`; sem prova, nada entra;
 *  - apps de banco, pagamento e senha ficam bloqueados: não gravam nem são
 *    sugeridos na leitura;
 *  - não guarda campo nem texto secreto (senha, token, PIN, CVV, cartão, CPF...);
 *    cada passo aceita só `tipo`, `alvo` e `confirmacao` (o texto que precisa
 *    aparecer na tela antes de confirmar);
 *  - a busca é pela mesma descrição (sem acento/caixa) ou por descrição muito
 *    parecida; devolve o plano com `conferirNaTela: true` e
 *    `executarAutomaticamente: false`: o executor confere a tela antes de
 *    confirmar e não repete efeito sem prova;
 *  - listas recebidas nunca são modificadas; o teto padrão é 50 lições.
 */
(function (raiz, fabrica) {
  var api = fabrica(raiz);
  if (typeof module === 'object' && module.exports) module.exports = api;
  if (raiz) raiz.LicoesApp = api;
})(typeof window !== 'undefined' ? window : (typeof globalThis !== 'undefined' ? globalThis : null), function (raiz) {
  'use strict';

  var MAX_LICOES = 50;
  var MAX_PASSOS = 12;
  var LIMITE_ALVO = 80;
  var LIMITE_OBJETIVO = 200;
  var MAX_VEZES = 9999;
  var TIPOS_PASSO = ['clicar', 'tocar', 'esperar'];
  var CAMPOS_PASSO = ['tipo', 'alvo', 'confirmacao'];
  var PACOTE_RE = /^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z0-9_]+)+$/;
  var SENSIVEL = /(senha|passcode|token|chave\s*(?:api|de\s*api)?|cart[aã]o|cpf|cnpj|conta\s*banc|ag[eê]ncia|pix|biometria|cvv|pin\b|cripto)/i;
  var PACOTES_BLOQUEADOS = [
    'com.nu.production', 'com.itau', 'br.com.bradesco', 'com.santander',
    'br.com.caixa', 'com.picpay', 'com.mercadopago', 'com.paypal',
    'com.lastpass', 'com.onepassword', 'com.x8bit.bitwarden',
    'com.google.android.apps.authenticator2', 'com.microsoft.authenticator',
    'com.authy', 'com.pagseguro', 'br.com.bb', 'com.bradescoseguros'
  ];
  var PALAVRAS_BLOQUEADAS = [
    'banco', 'bancos', 'bank', 'banking', 'nubank', 'nu bank', 'itau', 'bradesco',
    'santander', 'caixa economica', 'picpay', 'mercado pago', 'mercadopago',
    'pagseguro', 'paypal', 'pix', 'stone', 'infinitepay', 'senha', 'senhas',
    'password', 'passwords', 'gerenciador de senhas', 'cofre', 'keystore',
    'autenticador', 'authenticator', '1password', 'bitwarden', 'lastpass',
    'totp', 'cvv', 'cartao de credito', 'cartao de debito'
  ];

  function erro(mensagem, codigo) {
    var e = new Error(mensagem);
    e.codigo = codigo || 'licao';
    return e;
  }

  function semAcento(txt) {
    var s = String(txt == null ? '' : txt).toLowerCase();
    if (s.normalize) s = s.normalize('NFD').replace(/[\u0300-\u036f]/g, '');
    return s.replace(/\s+/g, ' ').trim();
  }

  function chaveObjetivo(txt) {
    return semAcento(txt).replace(/[^a-z0-9 ]+/g, ' ').replace(/\s+/g, ' ').trim();
  }

  function tokens(txt) {
    return chaveObjetivo(txt).split(' ').filter(function (p) {
      return p.length >= 3;
    });
  }

  function controla(txt) {
    return /[\u0000-\u001f\u007f]/.test(txt);
  }

  function hashChave(txt) {
    var h = 5381;
    for (var i = 0; i < txt.length; i++) h = (((h << 5) + h) + txt.charCodeAt(i)) & 0x7fffffff;
    return ('00000000' + h.toString(16)).slice(-8);
  }

  function normalizarPacote(pacote) {
    var p = typeof pacote === 'string' ? pacote.trim().toLowerCase() : '';
    return PACOTE_RE.test(p) && p.length <= 150 ? p : '';
  }

  function validarPacote(pacote) {
    return normalizarPacote(pacote) !== '';
  }

  function obterPilot() {
    if (typeof module === 'object' && module.exports) {
      try { return require('./pilot.js'); } catch (e) { /* segue */ }
    }
    if (raiz && raiz.Pilot) return raiz.Pilot;
    if (typeof globalThis !== 'undefined' && globalThis.Pilot) return globalThis.Pilot;
    return null;
  }

  /** App de banco, pagamento ou senha? Usa o Pilot quando disponível. */
  function appSensivel(pacote) {
    var p = normalizarPacote(pacote) || String(pacote == null ? '' : pacote).trim().toLowerCase();
    if (!p) return false;
    var P = obterPilot();
    if (P && typeof P.motivoBloqueio === 'function') {
      if (P.motivoBloqueio({ tipo: 'abrir_app', pacote: p })) return true;
    } else {
      for (var i = 0; i < PACOTES_BLOQUEADOS.length; i++) {
        if (p === PACOTES_BLOQUEADOS[i] || p.indexOf(PACOTES_BLOQUEADOS[i] + '.') === 0) return true;
      }
    }
    var n = semAcento(p).replace(/[._]+/g, ' ');
    for (var j = 0; j < PALAVRAS_BLOQUEADAS.length; j++) {
      var palav = PALAVRAS_BLOQUEADAS[j];
      if (n.indexOf(palav) >= 0) return true;
    }
    return false;
  }

  function tempoDe(valor, padrao) {
    if (valor == null || valor === '') return padrao;
    if (typeof valor === 'number') return isFinite(valor) && valor >= 0 ? Math.round(valor) : padrao;
    if (valor instanceof Date) {
      var ms = valor.getTime();
      return isFinite(ms) && ms >= 0 ? ms : padrao;
    }
    if (typeof valor === 'string' && valor.trim()) {
      var d = Date.parse(valor);
      return isFinite(d) && d >= 0 ? d : padrao;
    }
    return padrao;
  }

  function textoLimpo(valor, rotulo, maximo, minimo) {
    if (typeof valor !== 'string') throw erro(rotulo + ' deve ser texto.');
    var t = valor.trim();
    if (t.length < (minimo || 1)) throw erro(rotulo + ' está vazio.');
    if (t.length > maximo) throw erro(rotulo + ' passou de ' + maximo + ' caracteres.', 'limite');
    if (controla(t)) throw erro(rotulo + ' contém caractere de controle.');
    if (SENSIVEL.test(t)) throw erro(rotulo + ' parece conter dado secreto; não guardo isso em lição.', 'sensivel');
    return t;
  }

  function normalizarPasso(bruto, indice) {
    if (!bruto || typeof bruto !== 'object' || Array.isArray(bruto)) {
      throw erro('passos[' + indice + '] inválido.');
    }
    Object.keys(bruto).forEach(function (chave) {
      if (CAMPOS_PASSO.indexOf(chave) < 0) {
        throw erro('Campo desconhecido em passos[' + indice + ']: “' + chave + '”.', 'campo');
      }
    });
    var tipo = bruto.tipo == null ? 'clicar' : String(bruto.tipo).trim().toLowerCase();
    if (TIPOS_PASSO.indexOf(tipo) < 0) {
      throw erro('passos[' + indice + '].tipo inválido: use ' + TIPOS_PASSO.join(', ') + '.');
    }
    var alvo = textoLimpo(bruto.alvo, 'passos[' + indice + '].alvo', LIMITE_ALVO, 1);
    var confirmacao = '';
    if (bruto.confirmacao != null) {
      confirmacao = textoLimpo(bruto.confirmacao, 'passos[' + indice + '].confirmacao', LIMITE_ALVO, 1);
    }
    return { tipo: tipo, alvo: alvo, confirmacao: confirmacao };
  }

  function clonar(licao) {
    return {
      id: licao.id, pacote: licao.pacote, objetivo: licao.objetivo,
      chave: licao.chave, passos: licao.passos.map(function (p) {
        return { tipo: p.tipo, alvo: p.alvo, confirmacao: p.confirmacao || '' };
      }),
      vezes: licao.vezes, criadaEm: licao.criadaEm, ultimaEm: licao.ultimaEm
    };
  }

  function falha(codigo, mensagem, licoes) {
    return {
      ok: false, codigo: codigo, erro: mensagem,
      licoes: Array.isArray(licoes) ? licoes.slice() : [], licao: null
    };
  }

  /**
   * Registra (ou reforça) uma lição provada.
   * dados: `{ pacote, objetivo, passos, provado, agora }`; opções: `{ maximo }`.
   * Devolve `{ ok, codigo, erro, licoes, licao }`.
   */
  function registrarLicao(licoes, dados, opcoes) {
    var base = Array.isArray(licoes) ? licoes : [];
    try {
      if (!Array.isArray(licoes)) throw erro('Lições inválidas: esperado lista.', 'licoes');
      if (!dados || typeof dados !== 'object' || Array.isArray(dados)) throw erro('Dados da lição inválidos.');
      if (dados.provado !== true) {
        throw erro('Só guardo a lição depois de resultado provado na tela.', 'nao-provado');
      }
      var o = opcoes || {};
      var maximo = o.maximo == null ? MAX_LICOES : Number(o.maximo);
      if (!isFinite(maximo) || maximo < 1) maximo = MAX_LICOES;
      maximo = Math.min(200, Math.floor(maximo));

      var pacote = normalizarPacote(dados.pacote);
      if (!pacote) throw erro('Pacote do app inválido: use com.exemplo.app.', 'pacote');
      if (appSensivel(pacote)) {
        throw erro('Não guardo lição de banco, pagamento ou senha.', 'app-sensivel');
      }
      var objetivo = textoLimpo(dados.objetivo, 'objetivo', LIMITE_OBJETIVO, 3);
      var chave = chaveObjetivo(objetivo);
      if (!chave) throw erro('Objetivo inválido.');
      if (!Array.isArray(dados.passos) || dados.passos.length < 1) {
        throw erro('A lição precisa de pelo menos um passo.', 'passos');
      }
      if (dados.passos.length > MAX_PASSOS) {
        throw erro('Passou de ' + MAX_PASSOS + ' passos.', 'limite');
      }
      var passos = dados.passos.map(normalizarPasso);
      var agora = tempoDe(dados.agora, Date.now());
      if (dados.agora != null && tempoDe(dados.agora, null) == null) {
        throw erro('agora inválido.', 'opcoes');
      }
      var id = 'licao-' + hashChave(pacote + '|' + chave);
      var nova = base.map(clonar);
      var achou = -1;
      for (var i = 0; i < nova.length; i++) {
        if (nova[i].pacote === pacote && nova[i].chave === chave) { achou = i; break; }
      }
      var licao;
      if (achou >= 0) {
        licao = nova[achou];
        licao.objetivo = objetivo;
        licao.passos = passos;
        licao.vezes = Math.min(MAX_VEZES, (Number(licao.vezes) || 0) + 1);
        licao.ultimaEm = agora;
      } else {
        licao = {
          id: id, pacote: pacote, objetivo: objetivo, chave: chave, passos: passos,
          vezes: 1, criadaEm: agora, ultimaEm: agora
        };
        nova.push(licao);
      }
      if (nova.length > maximo) {
        nova.sort(function (a, b) { return (b.ultimaEm || 0) - (a.ultimaEm || 0); });
        nova = nova.slice(0, maximo);
      }
      return {
        ok: true, codigo: '', erro: '', licoes: nova.map(clonar),
        licao: clonar(licao)
      };
    } catch (e) {
      return falha((e && e.codigo) || 'licao', String((e && e.message) || e), base);
    }
  }

  function semelhanca(a, b) {
    var ta = tokens(a);
    var tb = tokens(b);
    if (!ta.length || !tb.length) return 0;
    var uniao = {};
    ta.concat(tb).forEach(function (t) { uniao[t] = true; });
    var inter = {};
    ta.forEach(function (t) { if (tb.indexOf(t) >= 0) inter[t] = true; });
    return Object.keys(inter).length / Object.keys(uniao).length;
  }

  /** Busca lição do app pelo objetivo (mesma chave ou palavras muito parecidas). */
  function buscarLicao(licoes, pacote, objetivo) {
    if (!Array.isArray(licoes)) return null;
    var p = normalizarPacote(pacote);
    if (!p || appSensivel(p)) return null;
    var chave = chaveObjetivo(objetivo);
    if (!chave) return null;
    var melhor = null;
    var melhorScore = 0;
    licoes.forEach(function (bruta) {
      if (!bruta || bruta.pacote !== p) return;
      if (bruta.chave === chave) { melhor = bruta; melhorScore = 1; return; }
      if (melhorScore < 1) {
        var s = semelhanca(bruta.objetivo, objetivo);
        if (s >= 0.6 && s > melhorScore) { melhor = bruta; melhorScore = s; }
      }
    });
    return melhor ? clonar(melhor) : null;
  }

  /**
   * Plano de toque para o executor: nunca é automático.
   * Devolve `{ ok:true, licao, passos, conferirNaTela:true, executarAutomaticamente:false }`.
   */
  function planoTocar(licoes, pacote, objetivo) {
    var licao = buscarLicao(licoes, pacote, objetivo);
    return {
      ok: true, codigo: '', erro: '', licao: licao,
      passos: licao ? licao.passos.map(function (p) {
        return { tipo: p.tipo, alvo: p.alvo, confirmacao: p.confirmacao || '' };
      }) : [],
      conferirNaTela: true, executarAutomaticamente: false,
      aviso: licao
        ? 'Confira o texto/estado na tela antes de confirmar cada passo.'
        : 'Nenhuma lição provada para este app e objetivo.'
    };
  }

  function removerLicao(licoes, pacote, objetivo) {
    if (!Array.isArray(licoes)) return [];
    var p = normalizarPacote(pacote);
    var chave = chaveObjetivo(objetivo);
    if (!p || !chave) return licoes.map(clonar).filter(Boolean);
    return licoes.filter(function (l) {
      return !(l && l.pacote === p && l.chave === chave);
    }).map(clonar);
  }

  function listarDoApp(licoes, pacote) {
    if (!Array.isArray(licoes)) return [];
    var p = normalizarPacote(pacote);
    if (!p || appSensivel(p)) return [];
    return licoes.filter(function (l) {
      return l && l.pacote === p;
    }).map(clonar).sort(function (a, b) {
      return (b.ultimaEm || 0) - (a.ultimaEm || 0);
    });
  }

  function limiteSalvo(opcoes) {
    var maximo = opcoes && opcoes.maximo != null ? Number(opcoes.maximo) : MAX_LICOES;
    if (!isFinite(maximo) || maximo < 1) maximo = MAX_LICOES;
    return Math.min(200, Math.floor(maximo));
  }

  /** Valida e normaliza uma lição salva (objeto ou lição já pronta). */
  function normalizarLicaoSalva(bruto) {
    if (!bruto || typeof bruto !== 'object' || Array.isArray(bruto)) {
      throw erro('Lição inválida.', 'licao');
    }
    var pacote = normalizarPacote(bruto.pacote);
    if (!pacote) throw erro('Pacote do app inválido: use com.exemplo.app.', 'pacote');
    if (appSensivel(pacote)) {
      throw erro('Não guardo lição de banco, pagamento ou senha.', 'app-sensivel');
    }
    var objetivo = textoLimpo(bruto.objetivo, 'objetivo', LIMITE_OBJETIVO, 3);
    var chave = chaveObjetivo(objetivo);
    if (!chave) throw erro('Objetivo inválido.', 'licao');
    if (!Array.isArray(bruto.passos) || bruto.passos.length < 1) {
      throw erro('A lição precisa de pelo menos um passo.', 'passos');
    }
    if (bruto.passos.length > MAX_PASSOS) {
      throw erro('Passou de ' + MAX_PASSOS + ' passos.', 'limite');
    }
    var passos = bruto.passos.map(normalizarPasso);
    var criada = tempoDe(bruto.criadaEm, null);
    var ultima = tempoDe(bruto.ultimaEm, null);
    if (criada == null) criada = ultima == null ? 0 : ultima;
    if (ultima == null) ultima = criada;
    var vezes = 1;
    if (bruto.vezes != null) {
      var v = Number(bruto.vezes);
      if (isFinite(v)) vezes = Math.round(v);
    }
    vezes = Math.max(1, Math.min(MAX_VEZES, vezes));
    return {
      id: 'licao-' + hashChave(pacote + '|' + chave),
      pacote: pacote, objetivo: objetivo, chave: chave, passos: passos,
      vezes: vezes, criadaEm: criada, ultimaEm: ultima
    };
  }

  /** Normaliza uma lista salva: descarta inválidas e junta duplicadas pela mais recente. */
  function normalizarListaSalva(lista, maximo) {
    var lim = limiteSalvo({ maximo: maximo });
    var saida = [];
    var vistos = Object.create(null);
    var ignoradas = 0, duplicadas = 0;
    if (!Array.isArray(lista)) return { licoes: [], ignoradas: 0, duplicadas: 0 };
    lista.forEach(function (bruta) {
      var l;
      try { l = normalizarLicaoSalva(bruta); } catch (e) { ignoradas++; return; }
      var k = l.pacote + '|' + l.chave;
      if (typeof vistos[k] !== 'number') {
        vistos[k] = saida.length;
        saida.push(l);
        return;
      }
      duplicadas++;
      var i = vistos[k], atual = saida[i];
      var vezes = Math.max(atual.vezes, l.vezes);
      var criada = Math.min(atual.criadaEm, l.criadaEm);
      if (l.ultimaEm >= atual.ultimaEm) {
        l.vezes = vezes; l.criadaEm = criada;
        saida[i] = l;
      } else {
        atual.vezes = vezes; atual.criadaEm = criada;
      }
    });
    if (saida.length > lim) {
      saida.sort(function (a, b) { return (b.ultimaEm || 0) - (a.ultimaEm || 0); });
      saida = saida.slice(0, lim);
    }
    return { licoes: saida, ignoradas: ignoradas, duplicadas: duplicadas };
  }

  /**
   * Serializa as lições válidas para texto JSON. Nunca lança: lição inválida,
   * de app bloqueado ou com segredo fica de fora; entrada inválida vira `[]`.
   */
  function serializarLicoes(licoes, opcoes) {
    var lista = licoes;
    if (lista && !Array.isArray(lista) && typeof lista === 'object' && Array.isArray(lista.licoes)) {
      lista = lista.licoes;
    }
    if (!Array.isArray(lista)) return '[]';
    return JSON.stringify(normalizarListaSalva(lista, opcoes && opcoes.maximo).licoes);
  }

  /**
   * Lê lições salvas em JSON (ou lista). Tolera vazio/nulo e itens inválidos:
   * devolve `{ ok, codigo, erro, licoes, ignoradas, duplicadas }`. Nunca lança.
   */
  function carregarLicoes(bruto, opcoes) {
    var lim = limiteSalvo(opcoes);
    function vazio() { return { licoes: [], ignoradas: 0, duplicadas: 0 }; }
    function falhaLeitura(codigo, mensagem) {
      return {
        ok: false, codigo: codigo, erro: mensagem,
        licoes: [], ignoradas: 0, duplicadas: 0
      };
    }
    var lista = bruto;
    if (lista == null) {
      var n0 = vazio();
      return { ok: true, codigo: '', erro: '', licoes: n0.licoes, ignoradas: 0, duplicadas: 0 };
    }
    if (typeof lista === 'string') {
      var txt = lista.trim();
      if (!txt) return { ok: true, codigo: '', erro: '', licoes: [], ignoradas: 0, duplicadas: 0 };
      try { lista = JSON.parse(txt); } catch (e) {
        return falhaLeitura('json', 'JSON inválido nas lições salvas.');
      }
    }
    if (lista && !Array.isArray(lista) && typeof lista === 'object' && Array.isArray(lista.licoes)) {
      lista = lista.licoes;
    }
    if (!Array.isArray(lista)) {
      return falhaLeitura('formato', 'Esperado uma lista de lições.');
    }
    var n = normalizarListaSalva(lista, lim);
    return { ok: true, codigo: '', erro: '', licoes: n.licoes, ignoradas: n.ignoradas, duplicadas: n.duplicadas };
  }

  /**
   * Junta duas listas de lições (por exemplo, de dois aparelhos). Mesmo
   * pacote+objetivo vira uma lição: passos da mais recente, maior `vezes` e
   * menor `criadaEm`; o teto vale no fim. No empate de `ultimaEm` com passos
   * diferentes, o local fica (ou o remoto, com `preferirRemotoEmEmpate: true`).
   * As entradas nunca são modificadas.
   */
  function mesclarLicoes(a, b, opcoes) {
    var o = opcoes || {};
    var lim = limiteSalvo(o);
    if (!Array.isArray(a) || !Array.isArray(b)) {
      return {
        ok: false, codigo: 'licoes', erro: 'Lições inválidas: esperado duas listas.',
        licoes: [], ignoradas: 0, duplicadas: 0
      };
    }
    var na = normalizarListaSalva(a, 200);
    var nb = normalizarListaSalva(b, 200);
    var saida = [];
    var vistos = Object.create(null);
    var ignoradas = na.ignoradas + nb.ignoradas;
    var duplicadas = 0;
    function juntar(l) {
      var k = l.pacote + '|' + l.chave;
      if (typeof vistos[k] !== 'number') {
        vistos[k] = saida.length;
        saida.push(l);
        return;
      }
      duplicadas++;
      var i = vistos[k], atual = saida[i];
      var vezes = Math.max(atual.vezes, l.vezes);
      var criada = Math.min(atual.criadaEm, l.criadaEm);
      var remotoVence = l.ultimaEm > atual.ultimaEm ||
        (l.ultimaEm === atual.ultimaEm && o.preferirRemotoEmEmpate === true);
      if (remotoVence) {
        l.vezes = vezes; l.criadaEm = criada;
        saida[i] = l;
      } else {
        atual.vezes = vezes; atual.criadaEm = criada;
      }
    }
    na.licoes.forEach(juntar);
    nb.licoes.forEach(juntar);
    if (saida.length > lim) {
      saida.sort(function (x, y) { return (y.ultimaEm || 0) - (x.ultimaEm || 0); });
      saida = saida.slice(0, lim);
    }
    return { ok: true, codigo: '', erro: '', licoes: saida, ignoradas: ignoradas, duplicadas: duplicadas };
  }

  return {
    MAX_LICOES: MAX_LICOES,
    MAX_PASSOS: MAX_PASSOS,
    TIPOS_PASSO: TIPOS_PASSO,
    validarPacote: validarPacote,
    appSensivel: appSensivel,
    registrarLicao: registrarLicao,
    buscarLicao: buscarLicao,
    planoTocar: planoTocar,
    removerLicao: removerLicao,
    listarDoApp: listarDoApp,
    serializarLicoes: serializarLicoes,
    carregarLicoes: carregarLicoes,
    mesclarLicoes: mesclarLicoes
  };
});

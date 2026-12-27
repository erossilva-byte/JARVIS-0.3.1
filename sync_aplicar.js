/* J.A.R.V.I.S. Nova — aplicação e conciliação do payload `jarvis-sync/1`.
 *
 * Puro e sem rede: recebe um payload de sincronização já verificado (ou o
 * envelope assinado, quando `SyncPacote` está disponível) e concilia as notas
 * de memória e as rotinas com o estado local. Nada é apagado.
 *
 * Regras de conciliação:
 *  - nota só no remoto entra; nota só no local fica (nunca é apagada);
 *  - mesma nota nos dois lados e mesmo conteúdo: nada muda;
 *  - mesma nota com conteúdo diferente: vence quem tem `atualizadaEm` (ou
 *    `atualizado`, usado pelo cofre do PC) mais recente;
 *  - mesma data de atualização com conteúdo diferente: conflito; o local é
 *    preservado e o conflito é informado (nada é sobrescrito sem saber quem é
 *    mais novo). Com `preferirRemotoEmEmpate: true`, o remoto vence no empate;
 *  - rotina: compara nome/hora/minuto/dias/passos/ativa. Igual nos dois lados,
 *    adota a maior `ultimaEm` (evita repetir o que já rodou). Diferente, vence
 *    a maior `ultimaEm`; empate vira conflito e o local fica.
 *
 * O resultado é uma lista nova (as entradas locais são preservadas como
 * estão), sem modificar os objetos recebidos. `resumo.alterou` diz se há algo
 * para gravar.
 */
(function (raiz, fabrica) {
  var api = fabrica(raiz);
  if (typeof module === 'object' && module.exports) module.exports = api;
  if (raiz) raiz.SyncAplicar = api;
})(typeof window !== 'undefined' ? window : (typeof globalThis !== 'undefined' ? globalThis : null), function (raiz) {
  'use strict';

  var PROTOCOLO = 'jarvis-sync/1';
  var VERSAO = 1;
  var MAX_LICOES = 200;

  function erro(mensagem, codigo) {
    var e = new Error(mensagem);
    e.codigo = codigo || 'payload';
    return e;
  }

  function objetoSimples(valor) {
    return valor !== null && typeof valor === 'object' && !Array.isArray(valor) &&
      Object.prototype.toString.call(valor) === '[object Object]';
  }

  function texto(valor) {
    return valor == null ? '' : String(valor);
  }

  function numero(valor, padrao) {
    var n = Number(valor);
    return isFinite(n) ? n : (padrao == null ? 0 : padrao);
  }

  function clonar(valor) {
    if (valor === undefined) return undefined;
    return JSON.parse(JSON.stringify(valor));
  }

  /** Objeto com chaves ordenadas para comparar conteúdo sem depender da ordem. */
  function ordenar(valor) {
    if (valor === null || typeof valor !== 'object') return valor;
    if (Array.isArray(valor)) return valor.map(ordenar);
    var saida = {};
    Object.keys(valor).sort().forEach(function (chave) {
      if (valor[chave] !== undefined) saida[chave] = ordenar(valor[chave]);
    });
    return saida;
  }

  function tempoDe(valor) {
    if (valor == null || valor === '') return 0;
    if (typeof valor === 'number') return isFinite(valor) && valor > 0 ? Math.round(valor) : 0;
    if (typeof valor === 'string' && valor.trim()) {
      var ms = Date.parse(valor);
      return isFinite(ms) && ms > 0 ? ms : 0;
    }
    return 0;
  }

  /** Momento de atualização da nota, aceitando o formato do pacote e o do cofre do PC. */
  function tempoDaNota(nota) {
    var campos = ['atualizadaEm', 'atualizado', 'atualizada', 'atualizadoEm'];
    for (var i = 0; i < campos.length; i++) {
      if (nota && nota[campos[i]] != null) {
        var ms = tempoDe(nota[campos[i]]);
        if (ms) return ms;
      }
    }
    return 0;
  }

  function tempoDaRotina(rotina) {
    return rotina && rotina.ultimaEm != null ? tempoDe(rotina.ultimaEm) : 0;
  }

  function idTexto(valor, rotulo) {
    if (typeof valor !== 'string' || !valor.trim()) {
      throw erro(rotulo + ' sem id válido.');
    }
    return valor.trim();
  }

  function idNumero(valor, rotulo) {
    if (typeof valor !== 'number' || !Number.isInteger(valor) || valor < 1) {
      throw erro(rotulo + ' com id inválido.');
    }
    return valor;
  }

  function conferirLista(valor, rotulo, valido) {
    if (valor == null) return [];
    if (!Array.isArray(valor)) throw erro(rotulo + ' deve ser lista.');
    var vistos = {};
    return valor.map(function (item, indice) {
      if (!objetoSimples(item)) throw erro(rotulo + '[' + indice + '] inválido.');
      var id = valido(item, rotulo + '[' + indice + ']');
      var chave = String(id);
      if (vistos[chave]) throw erro(rotulo + ' repetida(o) no pacote: ' + chave + '.');
      vistos[chave] = true;
      return item;
    });
  }

  function obterLicoesApp() {
    if (typeof module === 'object' && module.exports) {
      try { return require('./licoes_app.js'); } catch (e) { /* segue para o global */ }
    }
    if (raiz && raiz.LicoesApp) return raiz.LicoesApp;
    if (typeof globalThis !== 'undefined' && globalThis.LicoesApp) return globalThis.LicoesApp;
    return null;
  }

  function licoesValidas(valor, rotulo) {
    if (valor == null) return [];
    if (!Array.isArray(valor)) throw erro(rotulo + ' deve ser lista.');
    if (valor.length > MAX_LICOES) throw erro(rotulo + ' passou de ' + MAX_LICOES + ' lições.', 'limite');
    var L = obterLicoesApp();
    if (!L || typeof L.carregarLicoes !== 'function') {
      throw erro('Lições indisponíveis para conferir a sincronização.');
    }
    var r = L.carregarLicoes(valor, { maximo: MAX_LICOES });
    if (!r.ok) throw erro(r.erro || (rotulo + ' inválidas.'));
    if (r.ignoradas > 0 || r.duplicadas > 0) {
      throw erro(rotulo + ' contém lição inválida ou repetida.');
    }
    return r.licoes;
  }

  function conferirLocal(local) {
    if (!objetoSimples(local)) throw erro('Estado local inválido.');
    return {
      memoria: conferirLista(local.memoria, 'memoria', function (item, r) {
        return idTexto(item.id, r);
      }),
      rotinas: conferirLista(local.rotinas, 'rotinas', function (item, r) {
        return idNumero(item.id, r);
      }),
      licoes: licoesValidas(local.licoes, 'licoes locais')
    };
  }

  function conferirPayload(payload) {
    if (!objetoSimples(payload)) throw erro('Payload inválido.');
    if (payload.protocolo !== PROTOCOLO) {
      throw erro('Protocolo de sincronização desconhecido: use ' + PROTOCOLO + '.', 'protocolo');
    }
    if (payload.versao !== VERSAO) {
      throw erro('Versão de sincronização não suportada: use ' + VERSAO + '.', 'versao');
    }
    return {
      memoria: conferirLista(payload.memoria, 'memoria', function (item, r) {
        return idTexto(item.id, r);
      }),
      rotinas: conferirLista(payload.rotinas, 'rotinas', function (item, r) {
        return idNumero(item.id, r);
      }),
      licoes: licoesValidas(payload.licoes, 'licoes')
    };
  }

  function conteudoDaLicao(licao) {
    return JSON.stringify(ordenar({
      objetivo: texto(licao && licao.objetivo),
      passos: Array.isArray(licao && licao.passos) ? licao.passos.map(function (p) {
        return {
          tipo: texto(p && p.tipo),
          alvo: texto(p && p.alvo),
          confirmacao: texto(p && p.confirmacao)
        };
      }) : []
    }));
  }

  function conteudoDaNota(nota) {
    return JSON.stringify(ordenar({
      titulo: texto(nota.titulo),
      texto: texto(nota.texto),
      tema: texto(nota.tema || 'contextos'),
      tags: Array.isArray(nota.tags) ? nota.tags.map(texto) : [],
      importancia: numero(nota.importancia, 1),
      // O caminho é metadado de cada aparelho (SAF, pasta do PC): não é conteúdo.
      extras: objetoSimples(nota.extras) ? nota.extras : {}
    }));
  }

  function conteudoDaRotina(rotina) {
    var dias = Array.isArray(rotina.dias) ? rotina.dias.map(Number).sort(function (a, b) { return a - b; }) : [];
    var passos = Array.isArray(rotina.passos) ? rotina.passos.map(function (p) {
      return { tipo: texto(p && p.tipo), texto: texto(p && p.texto) };
    }) : [];
    return JSON.stringify(ordenar({
      nome: texto(rotina.nome),
      hora: numero(rotina.hora, 0),
      minuto: numero(rotina.minuto, 0),
      dias: dias,
      passos: passos,
      ativa: rotina.ativa !== false
    }));
  }

  function conciliarNotas(locais, remotas, opcoes) {
    var o = opcoes || {};
    var remotaPorId = {};
    remotas.forEach(function (n) { remotaPorId[n.id] = n; });
    var usadas = {};
    var conflitos = [];
    var contagem = { adicionadas: 0, atualizadas: 0, mantidas: 0, iguais: 0, conflitos: 0 };
    var saida = [];

    locais.forEach(function (local) {
      var remota = remotaPorId[local.id];
      if (!remota) {
        contagem.mantidas++;
        saida.push(clonar(local));
        return;
      }
      usadas[local.id] = true;
      if (conteudoDaNota(local) === conteudoDaNota(remota)) {
        contagem.iguais++;
        saida.push(clonar(local));
        return;
      }
      var tLocal = tempoDaNota(local);
      var tRemoto = tempoDaNota(remota);
      if (tRemoto > tLocal || (tRemoto === tLocal && o.preferirRemotoEmEmpate === true)) {
        contagem.atualizadas++;
        saida.push(clonar(remota));
        return;
      }
      if (tLocal > tRemoto) {
        contagem.mantidas++;
        saida.push(clonar(local));
        return;
      }
      contagem.conflitos++;
      conflitos.push({
        tipo: 'nota', id: local.id, titulo: texto(local.titulo || remota.titulo),
        motivo: 'mesma data de atualização com conteúdo diferente; versão local preservada'
      });
      saida.push(clonar(local));
    });

    remotas.forEach(function (remota) {
      if (usadas[remota.id]) return;
      contagem.adicionadas++;
      saida.push(clonar(remota));
    });

    return { itens: saida, contagem: contagem, conflitos: conflitos };
  }

  function conciliarRotinas(locais, remotas, opcoes) {
    var o = opcoes || {};
    var remotaPorId = {};
    remotas.forEach(function (r) { remotaPorId[r.id] = r; });
    var usadas = {};
    var conflitos = [];
    var contagem = { adicionadas: 0, atualizadas: 0, mantidas: 0, iguais: 0, conflitos: 0 };
    var saida = [];

    locais.forEach(function (local) {
      var remota = remotaPorId[local.id];
      if (!remota) {
        contagem.mantidas++;
        saida.push(clonar(local));
        return;
      }
      usadas[local.id] = true;
      var igual = conteudoDaRotina(local) === conteudoDaRotina(remota);
      var tLocal = tempoDaRotina(local);
      var tRemoto = tempoDaRotina(remota);
      if (igual) {
        var copia = clonar(local);
        var maior = Math.max(tLocal, tRemoto);
        if (maior > 0 && tempoDaRotina(copia) < maior) {
          copia.ultimaEm = maior;
          contagem.atualizadas++;
        } else {
          contagem.iguais++;
        }
        saida.push(copia);
        return;
      }
      if (tRemoto > tLocal || (tRemoto === tLocal && o.preferirRemotoEmEmpate === true)) {
        contagem.atualizadas++;
        saida.push(clonar(remota));
        return;
      }
      if (tLocal > tRemoto) {
        contagem.mantidas++;
        saida.push(clonar(local));
        return;
      }
      contagem.conflitos++;
      conflitos.push({
        tipo: 'rotina', id: local.id, nome: texto(local.nome || remota.nome),
        motivo: 'mesma última execução com conteúdo diferente; versão local preservada'
      });
      saida.push(clonar(local));
    });

    remotas.forEach(function (remota) {
      if (usadas[remota.id]) return;
      contagem.adicionadas++;
      saida.push(clonar(remota));
    });

    return { itens: saida, contagem: contagem, conflitos: conflitos };
  }

  function conciliarLicoes(locais, remotas, opcoes) {
    var o = opcoes || {};
    var L = obterLicoesApp();
    if (!L || typeof L.mesclarLicoes !== 'function') {
      throw erro('Lições indisponíveis para conciliar a sincronização.');
    }
    var resultado = L.mesclarLicoes(locais, remotas, {
      maximo: MAX_LICOES,
      preferirRemotoEmEmpate: o.preferirRemotoEmEmpate === true
    });
    if (!resultado.ok) throw erro(resultado.erro || 'Não consegui mesclar as lições.', resultado.codigo || 'licoes');
    var localPorChave = {};
    var remotaPorChave = {};
    locais.forEach(function (l) { localPorChave[l.pacote + '|' + l.chave] = l; });
    remotas.forEach(function (l) { remotaPorChave[l.pacote + '|' + l.chave] = l; });
    var conflitos = [];
    var contagem = { adicionadas: 0, atualizadas: 0, mantidas: 0, iguais: 0, conflitos: 0 };
    resultado.licoes.forEach(function (l) {
      var chave = l.pacote + '|' + l.chave;
      var local = localPorChave[chave];
      var remota = remotaPorChave[chave];
      if (!local) {
        contagem.adicionadas++;
        return;
      }
      if (!remota) {
        contagem.mantidas++;
        return;
      }
      var conflito = false;
      if (conteudoDaLicao(local) !== conteudoDaLicao(remota) &&
          tempoDe(local.ultimaEm) === tempoDe(remota.ultimaEm)) {
        if (o.preferirRemotoEmEmpate !== true) {
          conflito = true;
          contagem.conflitos++;
          conflitos.push({
            tipo: 'licao', id: l.id, titulo: texto(l.objetivo || local.objetivo),
            motivo: 'mesma última vez com passos diferentes; versão local preservada'
          });
        }
      }
      if (conflito) return;
      if (JSON.stringify(ordenar(l)) === JSON.stringify(ordenar(local))) {
        contagem.iguais++;
      } else {
        contagem.atualizadas++;
      }
    });
    return { itens: resultado.licoes, contagem: contagem, conflitos: conflitos };
  }

  function falha(codigo, mensagem) {
    return {
      ok: false, codigo: codigo || 'payload', erro: mensagem || '',
      memoria: [], rotinas: [], licoes: [], resumo: null, conflitos: [], alterou: false
    };
  }

  /**
   * Concilia o payload (já verificado) com o estado local.
   * Devolve `{ ok, memoria, rotinas, resumo, conflitos, alterou }` sem lançar erro.
   */
  function aplicarPayload(local, payload, opcoes) {
    var o = opcoes || {};
    try {
      var estado = conferirLocal(local || { memoria: [], rotinas: [] });
      var remoto = conferirPayload(payload);
      var notas = conciliarNotas(estado.memoria, remoto.memoria, o);
      var rotinas = conciliarRotinas(estado.rotinas, remoto.rotinas, o);
      var licoes = conciliarLicoes(estado.licoes, remoto.licoes, o);
      var conflitos = notas.conflitos.concat(rotinas.conflitos, licoes.conflitos);
      var alterou = (notas.contagem.adicionadas + notas.contagem.atualizadas +
        rotinas.contagem.adicionadas + rotinas.contagem.atualizadas +
        licoes.contagem.adicionadas + licoes.contagem.atualizadas) > 0;
      return {
        ok: true, codigo: '', erro: '',
        memoria: notas.itens,
        rotinas: rotinas.itens,
        licoes: licoes.itens,
        resumo: {
          memoria: notas.contagem,
          rotinas: rotinas.contagem,
          licoes: licoes.contagem,
          conflitos: conflitos.length
        },
        conflitos: conflitos,
        alterou: alterou
      };
    } catch (e) {
      return falha(e && e.codigo, String((e && e.message) || e));
    }
  }

  function obterSyncPacote() {
    if (typeof module === 'object' && module.exports) {
      try { return require('./sync_pacote.js'); } catch (e) { /* segue para o global */ }
    }
    if (raiz && raiz.SyncPacote) return raiz.SyncPacote;
    if (typeof globalThis !== 'undefined' && globalThis.SyncPacote) return globalThis.SyncPacote;
    return null;
  }

  /**
   * Verifica o envelope assinado (com `SyncPacote`) e aplica o payload.
   * Aceita as mesmas opções de `verificarPacote` mais as de conciliação.
   */
  function aplicarEnvelope(envelope, segredo, local, opcoes) {
    var o = opcoes || {};
    try {
      var SP = obterSyncPacote();
      if (!SP || typeof SP.verificarPacote !== 'function') {
        return falha('sem-verificador', 'SyncPacote não está disponível para verificar o envelope.');
      }
      var verificacao = SP.verificarPacote(envelope, segredo, o);
      if (!verificacao.ok) return falha(verificacao.codigo, verificacao.erro);
      var resultado = aplicarPayload(local, verificacao.payload, o);
      if (!resultado.ok) return resultado;
      resultado.payload = verificacao.payload;
      return resultado;
    } catch (e) {
      return falha(e && e.codigo, String((e && e.message) || e));
    }
  }

  return {
    PROTOCOLO: PROTOCOLO,
    VERSAO: VERSAO,
    MAX_LICOES: MAX_LICOES,
    conteudoDaNota: conteudoDaNota,
    conteudoDaLicao: conteudoDaLicao,
    conteudoDaRotina: conteudoDaRotina,
    aplicarPayload: aplicarPayload,
    aplicarEnvelope: aplicarEnvelope
  };
});

'use strict';

const path = require('path');

const SYNC = require(path.join(__dirname, 'sync_pacote.js'));
const APLICAR = require(path.join(__dirname, 'sync_aplicar.js'));
const PAREAMENTO = require(path.join(__dirname, 'platforms', 'desktop', 'pareamento.js'));

function erro(mensagem, codigo) {
  const e = new Error(mensagem);
  if (codigo) e.codigo = codigo;
  return e;
}

/// Segredo HMAC derivado do token de pareamento (compartilhado com o celular).
function segredoDePareamento(registro) {
  return String((registro && registro.token) || '').trim();
}

/// Monta o pacote local do PC a partir de notas/rotinas soltas.
function montarPacoteLocal(dados, segredo) {
  return SYNC.criarPacote(Object.assign({}, dados || {}, { origem: 'pc', destino: 'celular' }), segredo);
}

/// Concilia o payload recebido (já verificado) com o estado local do PC.
function conciliarPayloadLocal(dadosLocais, payload, opcoes) {
  return APLICAR.aplicarPayload(dadosLocais || { memoria: [], rotinas: [] }, payload, opcoes);
}

/// Envia o pacote ao celular pareado por HTTPS (impressão presa) e devolve o
/// pacote recebido, já verificado. Se `opcoes.local` for informado, concilia o
/// payload recebido com esse estado local e devolve `conciliado`.
async function sincronizarComCelular(registro, dadosLocais, opcoes) {
  const opts = opcoes || {};
  const buscar = opts.buscar || PAREAMENTO.requisitarHttps;
  if (!registro) throw erro('Nenhum celular pareado.', 'sem-pareamento');
  const segredo = segredoDePareamento(registro);
  if (!segredo) throw erro('Pareamento sem token: não dá para assinar a sincronização.', 'segredo');
  const pacoteLocal = montarPacoteLocal(dadosLocais, segredo);
  const url = 'https://' + registro.ip + ':' + registro.porta + '/jarvis/sync';
  const resposta = await buscar(url, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ pacote: pacoteLocal }),
    tempoLimiteMs: 10000,
    impressaoEsperada: registro.impressao || ''
  });
  let corpo = {};
  try { corpo = await resposta.json(); } catch (_) { corpo = {}; }
  if (!resposta.ok || !corpo.ok) {
    throw erro(String(corpo.erro || 'O celular recusou a sincronização (HTTP ' + resposta.status + ').'), 'sync');
  }
  const verificado = SYNC.verificarPacote(corpo.pacote, segredo, {
    agora: Date.now(),
    origem: 'celular',
    destino: 'pc'
  });
  if (!verificado.ok) {
    throw erro('Pacote recebido do celular não confere: ' + verificado.erro, verificado.codigo);
  }
  const resultado = { enviado: pacoteLocal, recebido: verificado.payload, resumo: verificado.resumo };
  if (opts.local) {
    const conciliado = conciliarPayloadLocal(opts.local, verificado.payload);
    if (!conciliado.ok) {
      throw erro('Não consegui conciliar o pacote recebido: ' + conciliado.erro, conciliado.codigo);
    }
    resultado.conciliado = conciliado;
  }
  return resultado;
}

module.exports = {
  segredoDePareamento: segredoDePareamento,
  montarPacoteLocal: montarPacoteLocal,
  conciliarPayloadLocal: conciliarPayloadLocal,
  sincronizarComCelular: sincronizarComCelular
};

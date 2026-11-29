/* Descoberta automática do celular na rede local — Node puro, sem Electron.
 *
 * O PC precisava digitar o IP do celular. Agora ele escuta a porta 47602 e o
 * celular se anuncia a cada dois segundos enquanto o pareamento está aberto.
 *
 * O anúncio **não autentica nada**: ele só diz “tem um celular neste IP”. Quem
 * manda no canal é a impressão do certificado, conferida no handshake TLS e
 * presa no pareamento. Anúncio forjado, portanto, na melhor das hipóteses
 * aparece na lista e falha ao conectar.
 *
 * Por que UDP em broadcast e não mDNS: o mesmo efeito na rede doméstica, sem
 * depender de serviço do sistema, e com código que dá para prender em teste. Se
 * a rede bloquear broadcast, digitar o IP continua funcionando.
 */
'use strict';

const dgram = require('dgram');

const PORTA_DESCOBERTA = 47602;
const VALIDADE_MS = 20000;
const TAMANHO_MAXIMO = 512;

function codigoCurto(impressao) {
  const limpa = String(impressao || '').replace(/[^0-9a-fA-F]/g, '').toUpperCase();
  if (limpa.length < 6) return '';
  return limpa.slice(0, 3) + '-' + limpa.slice(3, 6);
}

/// Lê um datagrama. Qualquer campo torto devolve `null` e o pacote é ignorado.
function lerAnuncio(texto, endereco, recebidoEm) {
  const bruto = String(texto || '');
  if (!bruto || bruto.length > TAMANHO_MAXIMO) return null;
  let dados;
  try {
    dados = JSON.parse(bruto);
  } catch (_) {
    return null;
  }
  if (!dados || typeof dados !== 'object') return null;
  if (dados.servico !== 'jarvis' || dados.tipo !== 'pareamento') return null;
  const nome = String(dados.nome || '').trim();
  const porta = Number(dados.porta);
  const impressao = String(dados.impressao || '').trim().toLowerCase();
  if (!nome || nome.length > 80) return null;
  if (!Number.isInteger(porta) || porta < 1024 || porta > 65535) return null;
  if (!/^[0-9a-f]{64}$/.test(impressao)) return null;
  return {
    nome: nome,
    endereco: String(endereco || '').replace(/^::ffff:/, ''),
    porta: porta,
    versao: String(dados.versao || ''),
    impressao: impressao,
    recebidoEm: recebidoEm === undefined ? Date.now() : recebidoEm
  };
}

/// Radar de celulares na rede.
function criarDescoberta(opcoes = {}) {
  const porta = Number(opcoes.porta) || PORTA_DESCOBERTA;
  const relogio = opcoes.relogio || (() => Date.now());
  const validade = Number(opcoes.validadeMs) || VALIDADE_MS;
  const achados = new Map();
  let soquete = null;

  function limpar(agora) {
    for (const [endereco, item] of achados) {
      if (agora - item.recebidoEm > validade) achados.delete(endereco);
    }
  }

  function registrar(item) {
    if (!item) return;
    const anterior = achados.get(item.endereco);
    // Mesmo IP anunciando de novo só atualiza a hora; o resto vem do pacote.
    achados.set(item.endereco, item);
    void anterior;
  }

  /// Celulares vivos, do mais recente para o mais antigo.
  function listar() {
    limpar(relogio());
    return Array.from(achados.values())
      .sort((a, b) => b.recebidoEm - a.recebidoEm)
      .map((item) => ({
        nome: item.nome,
        endereco: item.endereco,
        porta: item.porta,
        versao: item.versao,
        impressao: item.impressao,
        codigoCurto: codigoCurto(item.impressao)
      }));
  }

  function iniciar() {
    if (soquete) return Promise.resolve(porta);
    return new Promise((ok, falha) => {
      const s = dgram.createSocket({ type: 'udp4', reuseAddr: true });
      s.once('error', falha);
      s.on('message', (mensagem, origem) => {
        const texto = mensagem.toString('utf8');
        registrar(lerAnuncio(texto, origem && origem.address, relogio()));
      });
      s.bind(porta, '0.0.0.0', () => {
        s.removeListener('error', falha);
        soquete = s;
        // `porta: 0` pede porta livre (usado no teste): o retorno é a real.
        ok(s.address().port);
      });
    });
  }

  function fechar() {
    if (!soquete) return Promise.resolve();
    const s = soquete;
    soquete = null;
    achados.clear();
    return new Promise((ok) => s.close(() => ok()));
  }

  return {
    iniciar,
    fechar,
    listar,
    porta,
    portaAtual: () => (soquete ? soquete.address().port : 0),
    achados
  };
}

module.exports = {
  PORTA_DESCOBERTA,
  VALIDADE_MS,
  codigoCurto,
  lerAnuncio,
  criarDescoberta
};

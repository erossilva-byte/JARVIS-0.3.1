/* Cliente de pareamento do PC — Node puro, sem Electron.
 *
 * Espelha `flutter_app/lib/core/pareamento.dart` e `pareamento_service.dart`:
 * o PC lê o desafio em `/jarvis/info`, prova que sabe o código de 6 dígitos com
 * HMAC-SHA256, guarda o token de leitura e usa esse token só para pedir status.
 *
 * Protocolo `jarvis/2` (bloco 132): o PC lê `protocolo` e `recursos` do
 * celular e, quando ele anuncia `comando`, pode pedir uma ação da lista
 * fechada por `POST /jarvis/comando`. Celular antigo não anuncia nada e o PC
 * continua tratando como `jarvis/1`, só de leitura.
 *
 * Protocolo `jarvis/3` (bloco 171): com a ponte ligada, o PC aceita o endereço
 * do túnel (faixa 100.64.0.0/10 do Tailscale e nomes `*.ts.net`) e assina cada
 * comando com HMAC-SHA256, na mesma mensagem canônica do celular. Sem a ponte,
 * tudo continua como no protocolo 2: só rede local, sem assinatura.
 *
 * O que este arquivo não faz: descobrir sozinho (a escolha da Etapa 3 é IP
 * manual) e falar com endereço fora da rede local ou do túnel permitido.
 */
'use strict';

const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const https = require('https');

// Servidor de controle (bloco 144): aqui só entram a porta e o gerador de
// token. O módulo do servidor não depende deste arquivo, então não há ciclo.
const CONTROLE = require(path.join(__dirname, 'controle.js'));
const CERTIFICADO = require(path.join(__dirname, 'certificado.js'));

const PORTA_PADRAO = 47600;
const TEMPO_LIMITE_MS = 5000;

// Espelho de `flutter_app/lib/core/comando_remoto.dart`: o teste do bloco 132
// compara as listas para os dois lados não divergirem.
const PROTOCOLO = 'jarvis/2';
const PROTOCOLO_LEGADO = 'jarvis/1';
// Espelho de `core/ponte_remota.dart` (bloco 170): mesmo protocolo, mesmo
// recurso e mesma mensagem assinada. O teste do bloco 171 compara as duas.
const PROTOCOLO_PONTE = 'jarvis/3';
const RECURSO_STATUS = 'status';
const RECURSO_COMANDO = 'comando';
const RECURSO_PONTE = 'ponte';
const ACOES_REMOTAS = {
  abrir_tela: ['memoria', 'pessoas', 'visao', 'historico', 'conversa'],
  // Ações sem argumento: a lista vazia é o contrato, não esquecimento.
  abrir_conversa: [],
  iniciar_escuta: []
};

/// Lê o que o celular anunciou, aceitando quem não anuncia nada.
function lerNegociacao(dados) {
  const mapa = dados && typeof dados === 'object' ? dados : {};
  const bruto = String(mapa.protocolo || '').trim();
  const protocolo = bruto === PROTOCOLO || bruto === PROTOCOLO_LEGADO || bruto === PROTOCOLO_PONTE
    ? bruto
    : PROTOCOLO_LEGADO;
  const recursos = [];
  if (Array.isArray(mapa.recursos)) {
    for (const item of mapa.recursos) {
      const nome = String(item || '').trim();
      if ((nome === RECURSO_STATUS || nome === RECURSO_COMANDO || nome === RECURSO_PONTE) &&
          !recursos.includes(nome)) {
        recursos.push(nome);
      }
    }
  }
  if (!recursos.includes(RECURSO_STATUS)) recursos.unshift(RECURSO_STATUS);
  if (protocolo === PROTOCOLO_LEGADO && recursos.includes(RECURSO_COMANDO)) {
    recursos.splice(recursos.indexOf(RECURSO_COMANDO), 1);
  }
  return { protocolo: protocolo, recursos: recursos };
}

function aceitaComando(dados) {
  const lido = lerNegociacao(dados);
  return (lido.protocolo === PROTOCOLO || lido.protocolo === PROTOCOLO_PONTE) &&
    lido.recursos.includes(RECURSO_COMANDO);
}

/// Aceita o recurso da ponte assinada?
function aceitaPonte(dados) {
  const lido = lerNegociacao(dados);
  return lido.protocolo === PROTOCOLO_PONTE && lido.recursos.includes(RECURSO_PONTE);
}

/// Confere ação e argumento antes de qualquer rede.
function conferirPedidoDeComando(pedido = {}) {
  const acao = String(pedido.acao || '').trim();
  const permitidos = ACOES_REMOTAS[acao];
  if (!permitidos) {
    throw erro('Ação desconhecida: “' + acao + '”. Este PC só pede: ' +
      Object.keys(ACOES_REMOTAS).join(', ') + '.', 'acao');
  }
  const argumentos = pedido.argumentos && typeof pedido.argumentos === 'object' ? pedido.argumentos : {};
  if (permitidos.length === 0) {
    if (Object.keys(argumentos).length > 0) {
      throw erro('A ação “' + acao + '” não leva argumento.', 'argumento');
    }
    return { acao: acao, argumentos: {} };
  }
  const tela = String(argumentos.tela || '').trim();
  if (!permitidos.includes(tela)) {
    throw erro('Para “' + acao + '” o celular aceita: ' + permitidos.join(', ') + '.', 'argumento');
  }
  return { acao: acao, argumentos: { tela: tela } };
}

function normalizarCodigo(valor) {
  return String(valor === null || valor === undefined ? '' : valor).replace(/\D/g, '');
}

function codigoUtilizavel(valor) {
  const limpo = normalizarCodigo(valor);
  return limpo.length === 6 ? limpo : '';
}

function provaDePareamento(codigo, desafio) {
  return crypto
    .createHmac('sha256', Buffer.from(normalizarCodigo(codigo), 'utf8'))
    .update(String(desafio || ''), 'utf8')
    .digest('hex');
}

function enderecoDaRedeLocal(host) {
  const h = String(host || '').trim().toLowerCase().replace(/\[|\]/g, '');
  if (!h) return false;
  if (h === 'localhost' || h === '::1') return true;
  const ipv4 = /^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$/.exec(h);
  if (ipv4) {
    const p = [1, 2, 3, 4].map((i) => Number(ipv4[i]));
    if (p.some((n) => n > 255)) return false;
    if (p[0] === 127 || p[0] === 10) return true;
    if (p[0] === 192 && p[1] === 168) return true;
    if (p[0] === 172 && p[1] >= 16 && p[1] <= 31) return true;
    if (p[0] === 169 && p[1] === 254) return true;
    return false;
  }
  if (h.includes(':')) {
    return /^(fe8|fe9|fea|feb|fc|fd)/.test(h);
  }
  return false;
}

/// Faixa do Tailscale (100.64.0.0/10) e nomes MagicDNS `*.ts.net`.
function enderecoDeTunel(host) {
  const h = String(host || '').trim().toLowerCase().replace(/\[|\]/g, '');
  if (!h) return false;
  const ipv4 = /^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$/.exec(h);
  if (ipv4) {
    const p = [1, 2, 3, 4].map((i) => Number(ipv4[i]));
    if (p.some((n) => n > 255)) return false;
    return p[0] === 100 && p[1] >= 64 && p[1] <= 127;
  }
  if (!h.endsWith('.ts.net')) return false;
  const nome = h.slice(0, h.length - '.ts.net'.length);
  return /^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9-]+)*$/.test(nome);
}

/// LAN sempre vale; túnel só com `permitirTunel`.
function enderecoAceitoNaPonte(host, permitirTunel = false) {
  return enderecoDaRedeLocal(host) || (Boolean(permitirTunel) && enderecoDeTunel(host));
}

/// Chave da assinatura derivada do token — igual à do celular.
function chaveDaPonte(token) {
  return crypto
    .createHmac('sha256', String(token || '').trim())
    .update('jarvis/ponte/3', 'utf8')
    .digest('hex');
}

/// Mensagem canônica: protocolo, id, hora, ação e tela, um por linha.
function mensagemAssinada(pedido = {}) {
  return [
    PROTOCOLO_PONTE,
    String(pedido.id || '').trim().toLowerCase(),
    String(pedido.emitidoEm || '').trim(),
    String(pedido.acao || '').trim(),
    String((pedido.argumentos && pedido.argumentos.tela) || '').trim()
  ].join('\n');
}

/// Assinatura HMAC-SHA256 da mensagem canônica, em hexadecimal.
function assinarComando(token, pedido = {}) {
  return crypto
    .createHmac('sha256', chaveDaPonte(token))
    .update(mensagemAssinada(pedido), 'utf8')
    .digest('hex');
}

function enderecoDoCelular(bruto, portaPadrao = PORTA_PADRAO, permitirTunel = false) {
  let texto = String(bruto || '').trim();
  if (!texto) return null;
  texto = texto.replace(/^https?:\/\//i, '').replace(/\/+$/, '');
  let host = texto;
  let porta = portaPadrao;
  const ipv6 = /^\[([^\]]+)\](?::(\d+))?$/.exec(texto);
  if (ipv6) {
    host = ipv6[1];
    if (ipv6[2]) porta = Number(ipv6[2]);
  } else if (/^[^:]+:\d+$/.test(texto)) {
    const partes = texto.split(':');
    host = partes[0];
    porta = Number(partes[partes.length - 1]);
  }
  if (!Number.isInteger(porta) || porta <= 0 || porta > 65535) return null;
  if (!enderecoAceitoNaPonte(host, permitirTunel)) return null;
  return { host: host, porta: porta };
}

function erro(mensagem, codigo) {
  const e = new Error(mensagem);
  if (codigo) e.codigo = codigo;
  return e;
}

/// Requisição HTTPS sem autoridade certificadora: o certificado do celular é
/// autoassinado e a confiança vem da impressão presa no pareamento. Quando a
/// impressão não bate, o handshake é derrubado antes de qualquer segredo.
function requisitarHttps(url, opcoes = {}) {
  return new Promise((ok, falha) => {
    const alvo = new URL(url);
    const esperada = String(opcoes.impressaoEsperada || '').trim().toLowerCase();
    const ms = Number(opcoes.tempoLimiteMs) || TEMPO_LIMITE_MS;
    let visto = '';
    let concluido = false;
    const terminar = (fn, valor) => {
      if (concluido) return;
      concluido = true;
      clearTimeout(relogio);
      fn(valor);
    };
    const pedido = https.request({
      host: alvo.hostname,
      port: alvo.port || 443,
      path: alvo.pathname + alvo.search,
      method: opcoes.method || 'GET',
      headers: Object.assign({}, opcoes.headers || {}),
      rejectUnauthorized: false,
      // Sem reuso de conexão: cada pedido refaz o handshake, e a impressão do
      // certificado é conferida de novo em vez de herdar a de outra sessão.
      agent: false
    }, (resposta) => {
      // A impressão vale o que o socket desta resposta apresentou. (Conexão
      // reaproveitada não dispara `secureConnect` outra vez.)
      try {
        const peer = resposta.socket && resposta.socket.getPeerCertificate
          ? resposta.socket.getPeerCertificate()
          : null;
        if (peer && peer.raw) {
          visto = crypto.createHash('sha256').update(peer.raw).digest('hex');
        }
      } catch (_) { /* sem certificado legível: segue o que o handshake viu */ }
      let texto = '';
      const tamanhoMaximo = 1024 * 256;
      resposta.on('data', (parte) => {
        texto += parte;
        if (texto.length > tamanhoMaximo) {
          pedido.destroy(erro('O celular respondeu grande demais.', 'http'));
        }
      });
      resposta.on('end', () => {
        terminar(ok, {
          status: resposta.statusCode,
          ok: resposta.statusCode >= 200 && resposta.statusCode < 300,
          impressao: visto,
          texto: texto,
          json: async () => {
            try { return JSON.parse(texto || '{}'); } catch (_) { return {}; }
          }
        });
      });
      resposta.on('error', (e) => terminar(falha, erro('A conexão com o celular caiu: ' + e.message, 'rede')));
    });
    const relogio = setTimeout(() => {
      pedido.destroy(erro('O celular não respondeu em ' + Math.round(ms / 1000) + ' s. Confira se ele está na mesma rede e com o pareamento aberto.', 'tempo'));
    }, ms);
    pedido.on('socket', (soquete) => {
      soquete.on('secureConnect', () => {
        let bruto = null;
        try { bruto = soquete.getPeerCertificate(); } catch (_) { bruto = null; }
        if (!bruto || !bruto.raw) {
          terminar(falha, erro('O celular respondeu sem certificado. Atualize o app do celular.', 'canal'));
          pedido.destroy();
          return;
        }
        visto = crypto.createHash('sha256').update(bruto.raw).digest('hex');
        if (esperada && visto !== esperada) {
          terminar(falha, erro('O certificado do celular mudou. Se você reinstalou o app, esqueça o pareamento e pareie de novo.', 'certificado-mudou'));
          pedido.destroy();
        }
      });
    });
    pedido.on('error', (e) => {
      if (e && e.codigo) return terminar(falha, e);
      terminar(falha, erro('Não consegui falar com o celular em ' + alvo.host + '. Confira o IP e a rede local.', 'rede'));
    });
    if (opcoes.body) pedido.write(opcoes.body);
    pedido.end();
  });
}

/// Transporte injetável: o padrão é HTTPS com a impressão conferida.
async function comTempoLimite(fetchImpl, url, opcoes = {}, ms = TEMPO_LIMITE_MS, impressaoEsperada = '') {
  const pedido = Object.assign({}, opcoes, {
    tempoLimiteMs: ms,
    impressaoEsperada: impressaoEsperada || ''
  });
  try {
    return await fetchImpl(url, pedido);
  } catch (e) {
    if (e && e.codigo) throw e;
    const nome = e && e.name;
    if (nome === 'AbortError' || (e && e.name === 'TimeoutError')) {
      throw erro('O celular não respondeu em ' + Math.round(ms / 1000) + ' s. Confira se ele está na mesma rede e com o pareamento aberto.', 'tempo');
    }
    throw erro('Não consegui falar com o celular em ' + url + '. Confira o IP e a rede local.', 'rede');
  }
}

/// Credencial de controle gravada no pareamento; campo torto vira `null`.
function normalizarControle(dados) {
  if (!dados || typeof dados !== 'object') return null;
  const porta = Number(dados.porta);
  const token = String(dados.token || '').trim().toLowerCase();
  const certificado = String(dados.certificado || '').trim().toLowerCase();
  if (!Number.isInteger(porta) || porta < 1024 || porta > 65535) return null;
  if (!/^[0-9a-f]{64}$/.test(token)) return null;
  // Sem a impressão do certificado do PC, o celular não sabe com quem fala:
  // pareamento antigo continua só de leitura.
  if (!/^[0-9a-f]{64}$/.test(certificado)) return null;
  return { porta: porta, token: token, certificado: certificado };
}

/// Código curto da impressão, igual ao que as duas telas mostram.
function codigoCurto(impressao) {
  return CERTIFICADO.codigoCurto(impressao);
}

function normalizarRegistro(dados) {
  if (!dados || typeof dados !== 'object') return null;
  const dispositivo = String(dados.dispositivo || '').trim();
  const ip = String(dados.ip || '').trim();
  const token = String(dados.token || '').trim();
  const porta = Number(dados.porta);
  const impressao = String(dados.impressao || '').trim().toLowerCase();
  if (!dispositivo || !ip || !token) return null;
  if (!Number.isInteger(porta) || porta <= 0 || porta > 65535) return null;
  // Registro sem impressão é de antes do TLS (bloco 144): não dá para saber
  // com quem se falava, então pede pareamento novo.
  if (!/^[0-9a-f]{64}$/.test(impressao)) return null;
  // Pareamento gravado antes do protocolo 2 não tem estes campos: vira jarvis/1.
  const negociado = lerNegociacao(dados);
  return {
    dispositivo: dispositivo,
    ip: ip,
    porta: porta,
    token: token,
    criadoEm: String(dados.criadoEm || ''),
    impressao: impressao,
    protocolo: negociado.protocolo,
    recursos: negociado.recursos,
    controle: normalizarControle(dados.controle)
  };
}

function criarPareamento(opcoes = {}) {
  const arquivo = opcoes.arquivo;
  if (!arquivo) throw erro('criarPareamento precisa de um arquivo de registro');
  const buscar = opcoes.buscar || requisitarHttps;
  const nome = String(opcoes.nome || 'JARVIS no PC').slice(0, 80);
  const portaPadrao = Number(opcoes.portaPadrao) || PORTA_PADRAO;
  // Ponte de túnel: desligada, o PC continua recusando endereço fora da LAN.
  const permitirTunel = Boolean(opcoes.permitirTunel);
  // Impressão do certificado do servidor de controle deste PC. Vem do
  // `certificado.js` (arquivo `canal-pc.json`) e vai junto do token para o
  // celular saber a quem está mandando comando.
  const impressaoControle = typeof opcoes.impressaoControle === 'function'
    ? opcoes.impressaoControle
    : () => String(opcoes.impressaoControle || '');

  function ler() {
    try {
      const bruto = JSON.parse(fs.readFileSync(arquivo, 'utf8'));
      return normalizarRegistro(bruto && bruto.registro);
    } catch (_) {
      return null;
    }
  }

  function salvar(registro) {
    fs.mkdirSync(path.dirname(arquivo), { recursive: true });
    const temporario = arquivo + '.' + process.pid + '.tmp';
    fs.writeFileSync(temporario, JSON.stringify({ registro: registro }, null, 2), 'utf8');
    fs.renameSync(temporario, arquivo);
  }

  function credenciais(registro) {
    return { Authorization: 'Bearer ' + registro.token };
  }

  async function info(ip) {
    const alvo = enderecoDoCelular(ip, portaPadrao, permitirTunel);
    if (!alvo) {
      throw erro(permitirTunel
        ? 'Endereço fora da rede local e do túnel. Use o IP da LAN ou o endereço do Tailscale (100.64–127.x.x ou nome *.ts.net).'
        : 'Endereço fora da rede local. Use o IP que aparece no celular (192.168.x.x, 10.x.x.x ou 172.16–31.x.x).', 'endereco');
    }
    const url = 'https://' + alvo.host + ':' + alvo.porta + '/jarvis/info';
    // Antes de parear não há impressão presa: o certificado é aceito no
    // primeiro contato e passa a valer dali em diante.
    const resposta = await comTempoLimite(buscar, url, {});
    if (resposta.status === 409) {
      throw erro('O celular não está com o pareamento aberto. Abra “Pareamento Windows” no aparelho e toque em “Abrir pareamento”.', 'oferta');
    }
    if (!resposta.ok) {
      throw erro('O celular respondeu HTTP ' + resposta.status + ' ao pedido de informações.', 'http');
    }
    const corpo = await resposta.json();
    return Object.assign({}, corpo, { impressaoTls: resposta.impressao || '' });
  }

  async function estado() {
    const registro = ler();
    if (!registro) return { pareado: false };
    return {
      pareado: true,
      dispositivo: registro.dispositivo,
      ip: registro.ip,
      porta: registro.porta,
      endereco: registro.ip + ':' + registro.porta,
      desde: registro.criadoEm,
      impressao: registro.impressao,
      codigoCurto: codigoCurto(registro.impressao),
      protocolo: registro.protocolo,
      recursos: registro.recursos,
      podeComandar: aceitaComando(registro),
      podeControlarPc: Boolean(registro.controle),
      controlePorta: registro.controle ? registro.controle.porta : 0,
      controleCodigoCurto: registro.controle
        ? codigoCurto(registro.controle.certificado)
        : '',
      canalSeguro: true
    };
  }

  async function parear(pedido = {}) {
    const codigo = codigoUtilizavel(pedido.codigo);
    if (!codigo) throw erro('Digite os 6 dígitos que aparecem no celular.', 'codigo');
    const alvo = enderecoDoCelular(pedido.ip, portaPadrao, permitirTunel);
    if (!alvo) {
      throw erro(permitirTunel
        ? 'Endereço fora da rede local e do túnel. Use o IP da LAN ou o endereço do Tailscale.'
        : 'Endereço fora da rede local. Use o IP que aparece no celular.', 'endereco');
    }
    const dados = await info(pedido.ip);
    const desafio = String((dados && dados.desafio) || '');
    if (!desafio) throw erro('O celular não devolveu desafio de pareamento.', 'protocolo');
    const impressaoCelular = String((dados && dados.impressaoTls) || '').trim().toLowerCase();
    if (!/^[0-9a-f]{64}$/.test(impressaoCelular)) {
      throw erro('O celular não apresentou certificado TLS. Atualize o app do celular para parear com canal seguro.', 'canal');
    }
    const certificadoDoServidor = String(impressaoControle() || '').trim().toLowerCase();
    if (!/^[0-9a-f]{64}$/.test(certificadoDoServidor)) {
      throw erro('Este PC ainda não tem certificado do canal de controle. Reinicie o JARVIS no PC e tente de novo.', 'canal');
    }

    // O celular guarda esta credencial e passa a poder pedir ações ao PC
    // (bloco 144). Celular antigo ignora o campo e o pareamento segue de leitura.
    const credencialDeControle = {
      porta: CONTROLE.PORTA_CONTROLE,
      token: CONTROLE.novoToken(),
      certificado: certificadoDoServidor
    };
    const url = 'https://' + alvo.host + ':' + alvo.porta + '/jarvis/parear';
    const resposta = await comTempoLimite(buscar, url, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        dispositivo: nome,
        prova: provaDePareamento(codigo, desafio),
        controle: credencialDeControle
      })
    });
    let corpo = {};
    try { corpo = await resposta.json(); } catch (_) { corpo = {}; }
    if (resposta.status === 403) {
      const restam = corpo.tentativasRestantes;
      throw erro('Código incorreto.' + (typeof restam === 'number'
        ? ' Tentativas restantes: ' + restam + '.'
        : ' Gere outro código no celular.'), 'codigo-errado');
    }
    if (resposta.status === 410) {
      throw erro('O código expirou. Toque em “Gerar novo código” no celular.', 'expirado');
    }
    if (!resposta.ok || !corpo.token) {
      throw erro('O celular não concluiu o pareamento (HTTP ' + resposta.status + ').', 'http');
    }
    // A negociação pode vir no /info, na resposta do pareamento, ou (celular
    // antigo) em nenhum dos dois — nesse caso o registro fica jarvis/1.
    const negociado = lerNegociacao(corpo.recursos || corpo.protocolo ? corpo : dados);
    const registro = {
      dispositivo: String(corpo.dispositivo || nome),
      ip: alvo.host,
      porta: alvo.porta,
      token: String(corpo.token),
      criadoEm: new Date().toISOString(),
      impressao: impressaoCelular,
      protocolo: negociado.protocolo,
      recursos: negociado.recursos,
      controle: credencialDeControle
    };
    salvar(registro);
    return {
      pareado: true,
      dispositivo: registro.dispositivo,
      nomeCelular: String(corpo.nome || ''),
      ip: registro.ip,
      porta: registro.porta,
      endereco: registro.ip + ':' + registro.porta,
      protocolo: registro.protocolo,
      recursos: registro.recursos,
      impressao: registro.impressao,
      codigoCurto: codigoCurto(registro.impressao),
      controleCodigoCurto: registro.controle
        ? codigoCurto(registro.controle.certificado)
        : '',
      podeComandar: aceitaComando(registro),
      podeControlarPc: Boolean(registro.controle)
    };
  }

  async function status() {
    const registro = ler();
    if (!registro) throw erro('Nenhum celular pareado.', 'sem-pareamento');
    const url = 'https://' + registro.ip + ':' + registro.porta + '/jarvis/status';
    const resposta = await comTempoLimite(buscar, url, { headers: credenciais(registro) }, TEMPO_LIMITE_MS, registro.impressao);
    if (resposta.status === 401) {
      throw erro('O celular não reconhece mais este PC. Esqueça o pareamento e pareie de novo.', 'revogado');
    }
    if (!resposta.ok) throw erro('O celular respondeu HTTP ' + resposta.status + ' ao pedido de status.', 'http');
    return resposta.json();
  }

  /// Pede uma ação ao celular pareado.
  ///
  /// Recusa antes da rede quando o celular não anunciou `comando` — canal de
  /// leitura não recebe escrita, nem por engano de tela.
  async function enviarComando(pedido = {}) {
    const registro = ler();
    if (!registro) throw erro('Nenhum celular pareado.', 'sem-pareamento');
    if (!aceitaComando(registro)) {
      throw erro('Este celular está com o canal só de leitura (protocolo ' + registro.protocolo +
        '). Atualize o app do celular para usar comandos.', 'sem-recurso');
    }
    // Endereço do registro é conferido de novo: um pareamento feito com a
    // ponte ligada não pode falar depois que ela foi desligada.
    if (!enderecoAceitoNaPonte(registro.ip, permitirTunel)) {
      throw erro('O endereço deste pareamento não é mais aceito. Ligue a ponte ou pareie de novo na mesma rede.', 'endereco');
    }
    const conferido = conferirPedidoDeComando(pedido);
    const id = crypto.randomBytes(16).toString('hex');
    // Pelo túnel, o comando vai no protocolo 3 e assinado; na LAN, o protocolo
    // 2 sem assinatura continua valendo para o celular antigo.
    const doTunel = permitirTunel && enderecoDeTunel(registro.ip);
    const pedidoAssinado = {
      protocolo: doTunel ? PROTOCOLO_PONTE : PROTOCOLO,
      id: id,
      emitidoEm: new Date().toISOString(),
      acao: conferido.acao,
      argumentos: conferido.argumentos
    };
    if (doTunel) pedidoAssinado.assinatura = assinarComando(registro.token, pedidoAssinado);
    const url = 'https://' + registro.ip + ':' + registro.porta + '/jarvis/comando';
    const resposta = await comTempoLimite(buscar, url, {
      method: 'POST',
      headers: Object.assign({ 'Content-Type': 'application/json' }, credenciais(registro)),
      body: JSON.stringify(pedidoAssinado)
    }, TEMPO_LIMITE_MS, registro.impressao);
    let corpo = {};
    try { corpo = await resposta.json(); } catch (_) { corpo = {}; }
    if (resposta.status === 401) {
      throw erro('O celular não reconhece mais este PC. Esqueça o pareamento e pareie de novo.', 'revogado');
    }
    if (resposta.status === 409) {
      throw erro(String(corpo.erro || 'O celular recusou o comando por repetição ou prazo.'), 'recusado');
    }
    if (resposta.status === 429) {
      throw erro(String(corpo.erro || 'Comandos demais em pouco tempo.'), 'ritmo');
    }
    if (!resposta.ok || !corpo.ok) {
      throw erro(String(corpo.erro || 'O celular recusou o comando (HTTP ' + resposta.status + ').'), 'comando');
    }
    return { ok: true, id: String(corpo.id || id), resultado: corpo.resultado };
  }

  async function esquecer() {
    const registro = ler();
    if (registro) {
      // Avisa o celular; se ele não estiver na rede, o registro local sai do mesmo jeito.
      const url = 'https://' + registro.ip + ':' + registro.porta + '/jarvis/esquecer';
      try {
        await comTempoLimite(buscar, url, {
          method: 'POST',
          headers: credenciais(registro)
        }, 2000, registro.impressao);
      } catch (_) { /* melhor esforço: o esquecimento local não depende disso */ }
    }
    try { fs.unlinkSync(arquivo); } catch (_) { /* já não existia */ }
    return { esquecido: true };
  }

  return {
    ler,
    estado,
    info,
    parear,
    status,
    enviarComando,
    esquecer,
    permitirTunel
  };
}

module.exports = {
  PORTA_PADRAO,
  PROTOCOLO,
  PROTOCOLO_LEGADO,
  PROTOCOLO_PONTE,
  RECURSO_STATUS,
  RECURSO_COMANDO,
  RECURSO_PONTE,
  ACOES_REMOTAS,
  enderecoDeTunel,
  enderecoAceitoNaPonte,
  chaveDaPonte,
  mensagemAssinada,
  assinarComando,
  aceitaPonte,
  normalizarCodigo,
  normalizarControle,
  codigoCurto,
  requisitarHttps,
  codigoUtilizavel,
  provaDePareamento,
  enderecoDaRedeLocal,
  enderecoDoCelular,
  lerNegociacao,
  aceitaComando,
  conferirPedidoDeComando,
  criarPareamento
};

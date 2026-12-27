/* J.A.R.V.I.S. Nova — montador do pacote mágico Wake-on-LAN.
 *
 * Puro e sem rede: só transforma um MAC em bytes. Quem envia o datagrama UDP
 * (porta 9, broadcast) é a camada de plataforma, que depende de ambiente.
 *
 * Regras:
 *  - aceita MAC com `:`, `-`, `.` ou sem separador;
 *  - normaliza para maiúsculas com `:` (`AA:BB:CC:DD:EE:FF`);
 *  - recusa MAC inválido, multicast (primeiro octeto ímpar, bit 0 = 1),
 *    broadcast `FF:FF:FF:FF:FF:FF` e `00:00:00:00:00:00` — nenhum deles é
 *    alvo válido de Wake-on-LAN;
 *  - o pacote tem 102 bytes: 6 bytes 0xFF seguidos do MAC repetido 16 vezes.
 */
(function (raiz, fabrica) {
  var api = fabrica();
  if (typeof module === 'object' && module.exports) module.exports = api;
  if (raiz) raiz.WakeOnLan = api;
})(typeof window !== 'undefined' ? window : null, function () {
  'use strict';

  var TAMANHO_PACOTE = 102;
  var REPETICOES = 16;
  var PORTA_PADRAO = 9;
  var PREFIXO = 0xff;
  var MAC_BROADCAST = 'FFFFFFFFFFFF';
  var MAC_ZERO = '000000000000';

  function erro(mensagem, codigo) {
    var e = new Error(mensagem);
    if (codigo) e.codigo = codigo;
    return e;
  }

  /** Devolve `AA:BB:CC:DD:EE:FF` ou '' quando o MAC não serve. */
  function normalizarMac(valor) {
    if (valor == null) return '';
    var bruto = String(valor).trim().toUpperCase();
    if (!bruto) return '';
    var hex = bruto.replace(/[:.\-\s]/g, '');
    if (!/^[0-9A-F]{12}$/.test(hex)) return '';
    if (hex === MAC_BROADCAST || hex === MAC_ZERO) return '';
    // Bit 0 do primeiro octeto é o bit de grupo: 1 = multicast, não é estação.
    if ((parseInt(hex.slice(0, 2), 16) & 1) === 1) return '';
    return hex.match(/../g).join(':');
  }

  function macValido(valor) {
    return normalizarMac(valor) !== '';
  }

  /** Monta os 102 bytes do pacote mágico. Lança erro com `codigo: 'mac'` se o MAC for inválido. */
  function montarPacoteMagico(mac) {
    var normalizado = normalizarMac(mac);
    if (!normalizado) {
      throw erro('Endereço MAC inválido para Wake-on-LAN: ' + String(mac == null ? '' : mac) +
        '. Use um MAC unicast, por exemplo AA:BB:CC:DD:EE:FF.', 'mac');
    }
    var bytesMac = normalizado.split(':').map(function (parte) {
      return parseInt(parte, 16);
    });
    var pacote = new Uint8Array(TAMANHO_PACOTE);
    for (var i = 0; i < 6; i++) pacote[i] = PREFIXO;
    var pos = 6;
    for (var repeticao = 0; repeticao < REPETICOES; repeticao++) {
      for (var j = 0; j < 6; j++) pacote[pos++] = bytesMac[j];
    }
    return pacote;
  }

  /** Representação em hexadecimal minúsculo, útil para diagnóstico e teste. */
  function pacoteParaHex(pacote) {
    if (!pacote || typeof pacote.length !== 'number') return '';
    var saida = '';
    for (var i = 0; i < pacote.length; i++) {
      saida += ('0' + (pacote[i] & 0xff).toString(16)).slice(-2);
    }
    return saida;
  }

  var IPV4_RE = /^(25[0-5]|2[0-4]\d|1\d\d|[1-9]?\d)(\.(25[0-5]|2[0-4]\d|1\d\d|[1-9]?\d)){3}$/;

  function falhaEnvio(codigo, mensagem) {
    return { ok: false, codigo: codigo, erro: mensagem, mac: '', broadcast: '', porta: 0, bytes: 0 };
  }

  /**
   * Monta o pacote e entrega ao emissor informado, sem abrir socket aqui.
   * `enviar(pacote, broadcast, porta)` devolve `true` ou 102 quando enviou.
   * Quem envia de verdade (dgram no PC, RawDatagramSocket no Dart) é a
   * camada de plataforma; assim o fluxo inteiro é testado sem rede.
   */
  function enviarPacoteMagico(mac, opcoes) {
    var o = opcoes || {};
    var normalizado = normalizarMac(mac);
    if (!normalizado) {
      return falhaEnvio('mac', 'Endereço MAC inválido para Wake-on-LAN: ' + String(mac == null ? '' : mac) +
        '. Use um MAC unicast, por exemplo AA:BB:CC:DD:EE:FF.');
    }
    var broadcast = o.broadcast == null ? '255.255.255.255' : String(o.broadcast).trim();
    if (!IPV4_RE.test(broadcast)) return falhaEnvio('broadcast', 'Endereço de broadcast IPv4 inválido: ' + broadcast + '.');
    var porta = o.porta == null ? PORTA_PADRAO : o.porta;
    if (typeof porta !== 'number' || !Number.isInteger(porta) || porta < 1 || porta > 65535) {
      return falhaEnvio('porta', 'Porta UDP inválida: use um inteiro de 1 a 65535.');
    }
    if (typeof o.enviar !== 'function') {
      return falhaEnvio('sem-envio', 'Nenhum emissor UDP foi informado: o pacote não foi enviado.');
    }
    var pacote;
    try { pacote = montarPacoteMagico(normalizado); }
    catch (e) { return falhaEnvio(e.codigo || 'mac', String((e && e.message) || e)); }
    var retorno;
    try { retorno = o.enviar(pacote, broadcast, porta); }
    catch (e) { return falhaEnvio('falha-envio', 'Falha ao enviar o pacote: ' + String((e && e.message) || e)); }
    if (retorno !== true && retorno !== TAMANHO_PACOTE) {
      return falhaEnvio('falha-envio', 'O emissor não confirmou o envio do pacote de ' + TAMANHO_PACOTE + ' bytes.');
    }
    return {
      ok: true, codigo: '', erro: '', mac: normalizado,
      broadcast: broadcast, porta: porta, bytes: TAMANHO_PACOTE
    };
  }

  return {
    TAMANHO_PACOTE: TAMANHO_PACOTE,
    REPETICOES: REPETICOES,
    PORTA_PADRAO: PORTA_PADRAO,
    PREFIXO: PREFIXO,
    normalizarMac: normalizarMac,
    macValido: macValido,
    montarPacoteMagico: montarPacoteMagico,
    enviarPacoteMagico: enviarPacoteMagico,
    pacoteParaHex: pacoteParaHex
  };
});

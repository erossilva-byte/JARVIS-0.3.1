'use strict';
/* Wake-on-LAN: normalização de MAC e pacote mágico de 102 bytes. Sem rede. */
const W = require('../wake_on_lan.js');
let falhas = 0, total = 0;
function ok(n, c, d) { total++; if (c) console.log('OK: ' + n); else { falhas++; console.log('FALHA: ' + n + (d !== undefined ? ' -> ' + JSON.stringify(d) : '')); } }
function erroDe(fn) { try { fn(); return null; } catch (e) { return e; } }

ok('constantes do protocolo', W.TAMANHO_PACOTE === 102 && W.REPETICOES === 16 && W.PORTA_PADRAO === 9 && W.PREFIXO === 0xff);
ok('normaliza MAC com dois-pontos', W.normalizarMac('aa:bb:cc:dd:ee:ff') === 'AA:BB:CC:DD:EE:FF', W.normalizarMac('aa:bb:cc:dd:ee:ff'));
ok('normaliza MAC com hífen', W.normalizarMac('AA-BB-CC-DD-EE-FF') === 'AA:BB:CC:DD:EE:FF');
ok('normaliza MAC sem separador', W.normalizarMac('aabbccddeeff') === 'AA:BB:CC:DD:EE:FF');
ok('normaliza MAC estilo Cisco', W.normalizarMac('aabb.ccdd.eeff') === 'AA:BB:CC:DD:EE:FF');
ok('normaliza MAC com espaços nas pontas', W.normalizarMac('  AA:BB:CC:DD:EE:FF  ') === 'AA:BB:CC:DD:EE:FF');
ok('aceita MAC localmente administrado (bit 1)', W.macValido('02:11:22:33:44:55') === true);

ok('recusa vazio', W.macValido('') === false && W.macValido(null) === false);
ok('recusa tamanho errado', W.macValido('AA:BB:CC:DD:EE') === false && W.macValido('AA:BB:CC:DD:EE:FF:00') === false);
ok('recusa caractere não hexadecimal', W.macValido('AA:BB:CC:DD:EE:GG') === false);
ok('recusa multicast (primeiro octeto ímpar)', W.macValido('01:00:5E:00:00:01') === false && W.normalizarMac('33:33:00:00:00:01') === '');
ok('recusa broadcast FF:FF:FF:FF:FF:FF', W.macValido('FF:FF:FF:FF:FF:FF') === false);
ok('recusa MAC todo zero', W.macValido('00:00:00:00:00:00') === false);
ok('normalizarMac devolve vazio quando inválido', W.normalizarMac('invalido') === '');

const alvo = 'AA:BB:CC:DD:EE:FF';
const bytesMac = [0xaa, 0xbb, 0xcc, 0xdd, 0xee, 0xff];
const pacote = W.montarPacoteMagico(alvo);

ok('pacote tem 102 bytes', pacote.length === 102 && pacote instanceof Uint8Array, pacote.length);
ok('prefixo de 6 bytes 0xFF', Array.from(pacote.slice(0, 6)).every((b) => b === 0xff));
let repeticoesOk = true;
for (let i = 0; i < 16; i++) {
  const bloco = Array.from(pacote.slice(6 + i * 6, 6 + i * 6 + 6));
  if (JSON.stringify(bloco) !== JSON.stringify(bytesMac)) repeticoesOk = false;
}
ok('MAC repetido exatamente 16 vezes', repeticoesOk);
ok('último byte é o último octeto do MAC', pacote[101] === 0xff && pacote[100] === 0xee);

const pacote2 = W.montarPacoteMagico('aa-bb-cc-dd-ee-ff');
ok('formatos diferentes geram o mesmo pacote', Buffer.compare(Buffer.from(pacote), Buffer.from(pacote2)) === 0);

const hex = W.pacoteParaHex(pacote);
ok('hex tem 204 caracteres', hex.length === 204);
ok('hex começa com 12 letras f', hex.slice(0, 12) === 'ffffffffffff');
ok('hex termina com o MAC', hex.slice(-12) === 'aabbccddeeff');
ok('hex repete o MAC 16 vezes', hex === 'ffffffffffff' + 'aabbccddeeff'.repeat(16));
ok('pacoteParaHex tolera entrada inválida', W.pacoteParaHex(null) === '');

const e1 = erroDe(() => W.montarPacoteMagico('01:00:5E:00:00:01'));
ok('pacote mágico recusa multicast com erro mac', e1 && e1.codigo === 'mac' && /MAC inválido/.test(e1.message), e1 && e1.message);
const e2 = erroDe(() => W.montarPacoteMagico('nao-e-mac'));
ok('pacote mágico recusa MAC inválido com erro mac', e2 && e2.codigo === 'mac', e2 && e2.codigo);
const e3 = erroDe(() => W.montarPacoteMagico('FF:FF:FF:FF:FF:FF'));
ok('pacote mágico recusa broadcast', e3 && e3.codigo === 'mac');

/* Envio com emissor injetável (sem abrir socket de verdade). */
let chamadas = [];
let envio = W.enviarPacoteMagico(alvo, {
  enviar: function (bytes, endereco, porta) { chamadas.push({ bytes: bytes, endereco: endereco, porta: porta }); return true; }
});
ok('envio com emissor injetável confirma 102 bytes', envio.ok === true && envio.codigo === '' && envio.bytes === 102 && envio.mac === alvo, envio);
ok('envio usa broadcast e porta padrão', envio.broadcast === '255.255.255.255' && envio.porta === 9, envio);
ok('emissor recebe o mesmo pacote mágico', chamadas.length === 1 && Buffer.compare(Buffer.from(chamadas[0].bytes), Buffer.from(pacote)) === 0);
ok('emissor recebe endereço e porta padrão', chamadas[0].endereco === '255.255.255.255' && chamadas[0].porta === 9);

chamadas = [];
envio = W.enviarPacoteMagico('aa-bb-cc-dd-ee-ff', {
  broadcast: '192.168.0.255', porta: 7,
  enviar: function (bytes, endereco, porta) { chamadas.push(endereco + ':' + porta); return 102; }
});
ok('emissor pode confirmar o envio devolvendo 102', envio.ok === true && envio.broadcast === '192.168.0.255' && envio.porta === 7, envio);
ok('broadcast e porta escolhidos chegam ao emissor', chamadas[0] === '192.168.0.255:7', chamadas);
ok('MAC do envio é normalizado', envio.mac === alvo, envio.mac);

let chamou = false;
envio = W.enviarPacoteMagico(alvo, { enviar: function () { chamou = true; return false; } });
ok('emissor que recusa o envio vira falha-envio', envio.ok === false && envio.codigo === 'falha-envio' && chamou === true, envio);
envio = W.enviarPacoteMagico(alvo, { enviar: function () { throw new Error('rede caiu'); } });
ok('emissor que lança erro vira falha-envio com a mensagem', envio.ok === false && envio.codigo === 'falha-envio' && /rede caiu/.test(envio.erro), envio);
envio = W.enviarPacoteMagico(alvo, { enviar: function () { return 50; } });
ok('emissor com retorno inesperado vira falha-envio', envio.ok === false && envio.codigo === 'falha-envio', envio);

chamou = false;
envio = W.enviarPacoteMagico('01:00:5E:00:00:01', { enviar: function () { chamou = true; return true; } });
ok('MAC inválido recusa antes de chamar o emissor', envio.ok === false && envio.codigo === 'mac' && chamou === false, envio);
envio = W.enviarPacoteMagico(alvo);
ok('sem emissor devolve sem-envio sem lançar', envio.ok === false && envio.codigo === 'sem-envio', envio);
envio = W.enviarPacoteMagico(alvo, { enviar: function () { return true; }, broadcast: '300.1.1.1' });
ok('broadcast inválido é recusado', envio.ok === false && envio.codigo === 'broadcast', envio);
envio = W.enviarPacoteMagico(alvo, { enviar: function () { return true; }, broadcast: '192.168.0' });
ok('broadcast incompleto é recusado', envio.ok === false && envio.codigo === 'broadcast', envio);
envio = W.enviarPacoteMagico(alvo, { enviar: function () { return true; }, porta: 0 });
ok('porta zero é recusada', envio.ok === false && envio.codigo === 'porta', envio);
envio = W.enviarPacoteMagico(alvo, { enviar: function () { return true; }, porta: 70000 });
ok('porta acima de 65535 é recusada', envio.ok === false && envio.codigo === 'porta', envio);
envio = W.enviarPacoteMagico(alvo, { enviar: function () { return true; }, porta: 9.5 });
ok('porta fracionária é recusada', envio.ok === false && envio.codigo === 'porta', envio);

if (falhas) { console.log('\n' + falhas + ' falha(s).'); process.exit(1); }
console.log('\nWake-on-LAN: ' + total + ' verificações aprovadas.');

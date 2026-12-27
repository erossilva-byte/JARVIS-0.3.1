'use strict';
/* Política de transcrição (STT) local/nuvem e aviso de nuvem. Pura, sem rede. */
const P = require('../politica_stt.js');
const PV = require('../politica_voz.js');

let falhas = 0, total = 0;
function ok(nome, cond, det) {
  total++;
  if (cond) console.log('OK: ' + nome);
  else { falhas++; console.log('FALHA: ' + nome + (det !== undefined ? ' -> ' + JSON.stringify(det) : '')); }
}
const estado = (extra) => Object.assign({}, extra || {});

/* 1. Constantes, aviso de nuvem e compatibilidade com politica_voz. */
ok('preferências são auto, groq, android e android-local', P.PREFERENCIAS.join() === 'auto,groq,android,android-local');
ok('rotas são nuvem, aparelho, aparelho-local e nenhuma', P.ROTAS.join() === 'nuvem,aparelho,aparelho-local,nenhuma');
ok('motores são groq, android, android-local e nenhum', P.MOTORES.join() === 'groq,android,android-local,nenhum');
ok('aviso de nuvem é o mesmo da política de voz', P.AVISO_NUVEM_STT === PV.AVISO_NUVEM_STT && P.avisoDeNuvem('stt') === PV.avisoDeNuvem('stt'), P.AVISO_NUVEM_STT);
ok('aviso de nuvem aceita alias de transcrição', P.avisoDeNuvem('transcricao') === PV.avisoDeNuvem('stt') && P.avisoDeNuvem('microfone') === PV.avisoDeNuvem('stt'));
ok('aviso de nuvem de texto é delegado à voz', P.avisoDeNuvem('tts') === PV.avisoDeNuvem('tts'));
ok('aviso de nuvem desconhecido fica vazio', P.avisoDeNuvem('outro') === '' && P.avisoDeNuvem(null) === '');
ok('avisosDaTela lista o aviso de nuvem de STT', P.avisosDaTela().length === 1 && P.avisosDaTela()[0] === PV.AVISO_NUVEM_STT);
ok('aviso do Android explica o sistema', /Android/.test(P.AVISO_ANDROID) && /sistema/.test(P.AVISO_ANDROID) && /não envia/.test(P.AVISO_ANDROID), P.AVISO_ANDROID);

/* 2. Estado e preferência inválidos. */
let p = P.decidirPoliticaStt('x');
ok('estado que não é objeto devolve erro estado', p.ok === false && p.codigo === 'estado' && p.rota === 'nenhuma' && p.motor === 'nenhum', p);
ok('erro não sai do aparelho e não tem aviso de nuvem', p.saiDoAparelho === false && p.avisoNuvem === '' && p.economia === false);
p = P.decidirPoliticaStt({ preferencia: 'telepatia' });
ok('preferência desconhecida devolve erro preferencia', p.ok === false && p.codigo === 'preferencia' && /auto, groq, android ou android-local/.test(p.erro), p);
ok('preferência inválida não tem aviso de nuvem', p.avisoNuvem === '' && p.saiDoAparelho === false);
p = P.decidirPoliticaStt({});
ok('estado padrão usa o reconhecimento do Android', p.ok && p.rota === 'aparelho' && p.motor === 'android' && p.preferencia === 'auto', p);
ok('rota Android avisa que o sistema pode usar a rede', p.aviso === P.AVISO_ANDROID && p.saiDoAparelho === false && p.avisoNuvem === '', p.aviso);
p = P.decidirPoliticaStt({ preferencia: '' });
ok('preferência vazia vira auto', p.ok && p.preferencia === 'auto', p);

/* 3. Auto: nuvem configurada, sem nuvem, rede, local e nada. */
const nuvemConfig = estado({ groqComChave: true, redeDisponivel: true });
p = P.decidirPoliticaStt(nuvemConfig);
ok('auto com chave e rede escolhe a nuvem', p.ok && p.rota === 'nuvem' && p.motor === 'groq' && p.avisoNuvem === PV.AVISO_NUVEM_STT && p.saiDoAparelho === true, p);
ok('rota nuvem diz que está configurada e com rede', /configurada, com rede/.test(p.motivo), p.motivo);
ok('rota nuvem não tem aviso extra', p.aviso === '' && p.nuvemDisponivel === true && p.localDisponivel === true, p);
p = P.decidirPoliticaStt({ groqComChave: false });
ok('auto sem chave cai no Android', p.rota === 'aparelho' && /falta a chave da Groq/.test(p.motivo), p);
p = P.decidirPoliticaStt({ groqComChave: true, redeDisponivel: false });
ok('auto sem rede cai no Android', p.rota === 'aparelho' && /sem rede/.test(p.motivo) && p.nuvemDisponivel === false, p);
p = P.decidirPoliticaStt({ groqComChave: true, androidPronto: true, androidLocalPronto: true });
ok('auto prefere reconhecimento local pronto à nuvem? não: nuvem continua primeiro', p.rota === 'nuvem', p);
p = P.decidirPoliticaStt({ groqComChave: false, androidPronto: false, androidLocalPronto: true });
ok('auto sem nuvem e sem Android usa o local pronto', p.rota === 'aparelho-local' && p.motor === 'android-local', p);
p = P.decidirPoliticaStt({ groqComChave: false, androidPronto: true, androidLocalPronto: true });
ok('auto sem nuvem prefere o local pronto ao Android', p.rota === 'aparelho-local', p);
p = P.decidirPoliticaStt({ groqComChave: false, androidPronto: false, androidLocalPronto: false });
ok('auto sem nada devolve nenhuma e pede para digitar', p.rota === 'nenhuma' && p.motor === 'nenhum' && /digite a mensagem/.test(p.aviso), p);
ok('rota nenhuma não sai do aparelho nem tem aviso de nuvem', p.saiDoAparelho === false && p.avisoNuvem === '' && p.localDisponivel === false && p.modeloLocalDisponivel === false, p);

/* 4. Preferência explícita: groq, android e android-local. */
p = P.decidirPoliticaStt({ preferencia: 'groq', groqComChave: true, redeDisponivel: true });
ok('groq escolhido usa a nuvem com aviso', p.rota === 'nuvem' && p.motor === 'groq' && p.avisoNuvem === PV.AVISO_NUVEM_STT && p.saiDoAparelho, p);
p = P.decidirPoliticaStt({ preferencia: 'groq', groqComChave: false, androidPronto: true });
ok('groq sem chave não cai no Android', p.rota === 'nenhuma' && p.motor === 'nenhum' && /falta a chave da Groq/.test(p.aviso), p);
p = P.decidirPoliticaStt({ preferencia: 'groq', groqComChave: true, redeDisponivel: false, androidPronto: true });
ok('groq sem rede não cai no Android', p.rota === 'nenhuma' && /sem rede agora/.test(p.motivo), p);
ok('groq sem nuvem não tem aviso de nuvem', p.avisoNuvem === '' && p.saiDoAparelho === false, p);
p = P.decidirPoliticaStt({ preferencia: 'android', groqComChave: true, redeDisponivel: true });
ok('android escolhido usa o Android e nunca a nuvem', p.rota === 'aparelho' && p.motor === 'android' && p.avisoNuvem === '' && p.saiDoAparelho === false, p);
p = P.decidirPoliticaStt({ preferencia: 'android', androidPronto: false, groqComChave: true });
ok('Android escolhido e ausente devolve nenhuma', p.rota === 'nenhuma' && /não está pronto/.test(p.motivo), p);
p = P.decidirPoliticaStt({ preferencia: 'android-local', androidLocalPronto: true, groqComChave: true });
ok('android-local escolhido usa o reconhecimento local', p.rota === 'aparelho-local' && p.motor === 'android-local' && p.modeloLocalDisponivel && !p.saiDoAparelho, p);
p = P.decidirPoliticaStt({ preferencia: 'android-local', androidLocalPronto: false, androidPronto: true, groqComChave: true });
ok('android-local ausente não cai no Android nem na nuvem', p.rota === 'nenhuma' && /pede só o modo local/.test(p.aviso), p);

/* 5. Aliases de preferência. */
for (const [alias, esperado] of [['nuvem', 'groq'], ['whisper', 'groq'], ['aparelho', 'android'], ['local', 'android-local'], ['offline', 'android-local'], [' GROQ ', 'groq'], ['Android-Local', 'android-local']]) {
  p = P.decidirPoliticaStt({ preferencia: alias, groqComChave: true, androidLocalPronto: true });
  ok('alias "' + alias + '" resolve para ' + esperado, p.ok && p.preferencia === esperado, { pref: p.preferencia, rota: p.rota });
}

/* 6. On-device obrigatório (somenteLocal) bloqueia a nuvem. */
p = P.decidirPoliticaStt({ preferencia: 'groq', groqComChave: true, somenteLocal: true, androidLocalPronto: true });
ok('somenteLocal usa o local mesmo com preferência groq', p.rota === 'aparelho-local' && p.saiDoAparelho === false && p.avisoNuvem === '', p);
p = P.decidirPoliticaStt({ preferencia: 'groq', groqComChave: true, somenteLocal: true, androidLocalPronto: false });
ok('somenteLocal sem modelo local devolve nenhuma', p.rota === 'nenhuma' && p.saiDoAparelho === false && /áudio não sai do aparelho/.test(p.aviso), p);
p = P.decidirPoliticaStt({ preferencia: 'android', androidPronto: true, somenteLocal: true, androidLocalPronto: false });
ok('somenteLocal não aceita o Android do sistema sem modelo local', p.rota === 'nenhuma', p);
p = P.decidirPoliticaStt({ somenteLocal: true, androidLocalPronto: true });
ok('somenteLocal no auto usa o local', p.rota === 'aparelho-local', p);
ok('somenteLocal nunca tem aviso de nuvem', p.avisoNuvem === '' && p.saiDoAparelho === false, p);

/* 7. Preferir local e economia. */
p = P.decidirPoliticaStt({ groqComChave: true, preferirLocal: true, androidLocalPronto: true });
ok('preferirLocal usa o local pronto mesmo com nuvem', p.rota === 'aparelho-local' && p.motivo === 'reconhecimento local preferido' && p.saiDoAparelho === false, p);
p = P.decidirPoliticaStt({ groqComChave: true, preferirLocal: true, androidPronto: true, androidLocalPronto: false });
ok('preferirLocal sem modelo local usa o Android', p.rota === 'aparelho' && /sem modelo local/.test(p.motivo) && p.aviso === P.AVISO_ANDROID, p);
p = P.decidirPoliticaStt({ groqComChave: true, preferirLocal: true, androidPronto: false, androidLocalPronto: false });
ok('preferirLocal sem local usa a nuvem com aviso', p.rota === 'nuvem' && p.avisoNuvem === PV.AVISO_NUVEM_STT && /Não há reconhecimento local pronto/.test(p.aviso), p);
p = P.decidirPoliticaStt({ groqComChave: false, preferirLocal: true, androidPronto: false, androidLocalPronto: false });
ok('preferirLocal sem nada devolve nenhuma', p.rota === 'nenhuma' && /áudio não sai do aparelho/.test(p.aviso), p);

for (const [campo, valor, trecho] of [['modoEssencial', true, 'modo essencial ligado'], ['redeMovel', true, 'rede móvel'], ['bateria', 15, 'bateria em 15%']]) {
  const e = estado({ groqComChave: true, androidLocalPronto: true, carregando: false });
  e[campo] = valor;
  p = P.decidirPoliticaStt(e);
  ok('economia por ' + campo + ' prefere o local', p.rota === 'aparelho-local' && p.economia === true && p.motivoEconomia === trecho, p);
}
p = P.decidirPoliticaStt({ groqComChave: true, redeMovel: true, androidLocalPronto: false, androidPronto: true });
ok('economia sem local usa o Android', p.rota === 'aparelho' && p.economia && p.aviso === P.AVISO_ANDROID, p);
p = P.decidirPoliticaStt({ groqComChave: true, redeMovel: true, androidLocalPronto: false, androidPronto: false });
ok('economia sem local usa a nuvem com aviso de economia', p.rota === 'nuvem' && p.avisoNuvem === PV.AVISO_NUVEM_STT && /economia \(rede móvel\)/.test(p.aviso), p);
p = P.decidirPoliticaStt({ groqComChave: true, bateria: 15, carregando: false });
ok('bateria baixa e sem carregar entra em economia', p.economia === true && p.rota === 'aparelho' && p.motivoEconomia === 'bateria em 15%', p);
p = P.decidirPoliticaStt({ groqComChave: true, bateria: 15, carregando: true });
ok('bateria baixa carregando não é economia', p.economia === false && p.rota === 'nuvem', p);
p = P.decidirPoliticaStt({ groqComChave: true, bateria: 20, carregando: false });
ok('bateria em 20% ainda é economia', p.economia === true && p.motivoEconomia === 'bateria em 20%', p);
p = P.decidirPoliticaStt({ groqComChave: true, bateria: 21, carregando: false });
ok('bateria em 21% não é economia', p.economia === false && p.rota === 'nuvem', p);
p = P.decidirPoliticaStt({ groqComChave: true, bateria: -5, carregando: false, androidLocalPronto: true });
ok('bateria negativa é limitada a 0%', p.economia && p.motivoEconomia === 'bateria em 0%', p.motivoEconomia);
p = P.decidirPoliticaStt({ groqComChave: true, bateria: 999, carregando: false });
ok('bateria acima de 100 é limitada a 100%', p.economia === false && p.rota === 'nuvem', p);
p = P.decidirPoliticaStt({ groqComChave: true, bateria: 'x', carregando: false });
ok('bateria inválida cai em 100%', p.economia === false && p.rota === 'nuvem', p);
p = P.decidirPoliticaStt({ preferencia: 'groq', groqComChave: true, redeMovel: true });
ok('groq escolhido ignora a economia e avisa', p.rota === 'nuvem' && p.economia && /economia \(rede móvel\) não troca/.test(p.aviso), p);
p = P.decidirPoliticaStt({ groqComChave: true, preferirLocal: true, redeMovel: true, androidLocalPronto: true });
ok('preferir local e economia juntos citam os dois', p.rota === 'aparelho-local' && p.motivo === 'reconhecimento local preferido (economia: rede móvel)', p.motivo);

/* 8. Aviso de nuvem só existe na rota nuvem. */
const casos = [
  {}, nuvemConfig, { redeMovel: true }, { modoEssencial: true }, { bateria: 5, carregando: false },
  { preferencia: 'groq', groqComChave: true }, { preferencia: 'groq', groqComChave: false },
  { preferencia: 'android' }, { preferencia: 'android-local', androidLocalPronto: true },
  { somenteLocal: true, androidLocalPronto: true }, { somenteLocal: true, groqComChave: true },
  { preferirLocal: true, groqComChave: true }, { groqComChave: true, redeDisponivel: false },
  { groqComChave: false, androidPronto: false, androidLocalPronto: false },
];
for (const c of casos) {
  p = P.decidirPoliticaStt(c);
  const coerente = p.rota === 'nuvem'
    ? p.saiDoAparelho === true && p.avisoNuvem === PV.AVISO_NUVEM_STT
    : p.saiDoAparelho === false && p.avisoNuvem === '';
  ok('aviso de nuvem coerente com a rota (' + p.rota + ')', coerente, p);
  ok('motor corresponde à rota (' + p.rota + ')', p.motor === ({ nuvem: 'groq', aparelho: 'android', 'aparelho-local': 'android-local', nenhuma: 'nenhum' }[p.rota]), p);
}

/* 9. Texto para a tela. */
p = P.decidirPoliticaStt(nuvemConfig);
let t = P.textoDaPoliticaStt(p);
ok('texto da política cita a rota, o motivo e o aviso de nuvem', /Transcrição: transcrição na nuvem \(Groq Whisper\)/.test(t) && /configurada, com rede/.test(t) && t.includes(PV.AVISO_NUVEM_STT), t);
p = P.decidirPoliticaStt({ preferencia: 'android' });
t = P.textoDaPoliticaStt(p);
ok('texto da rota Android cita o reconhecimento e o aviso do sistema', /reconhecimento do Android/.test(t) && t.includes(P.AVISO_ANDROID) && !t.includes(PV.AVISO_NUVEM_STT), t);
ok('texto tolera nulo', P.textoDaPoliticaStt(null) === 'Política de transcrição indisponível.');
p = P.decidirPoliticaStt({ preferencia: 'x' });
ok('texto de política inválida explica', /inválida/.test(P.textoDaPoliticaStt(p)) && P.textoDaPoliticaStt(p).includes(p.erro), P.textoDaPoliticaStt(p));

if (falhas) { console.log('\n' + falhas + ' falha(s).'); process.exit(1); }
console.log('\nPolítica de transcrição local/nuvem: ' + total + ' verificações aprovadas.');

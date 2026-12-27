'use strict';
/* Ligação dos ajustes salvos + estado do aparelho às políticas de voz e STT. */
const V = require('../politica_voz.js');
const S = require('../politica_stt.js');

let falhas = 0, total = 0;
function ok(nome, cond, det) {
  total++;
  if (cond) console.log('OK: ' + nome);
  else { falhas++; console.log('FALHA: ' + nome + (det !== undefined ? ' -> ' + JSON.stringify(det) : '')); }
}

/* ---------- Voz ---------- */
let e = V.estadoVozDosAjustes(null);
ok('voz: padrões iguais aos de EstadoPoliticaVoz',
  e.preferencia === 'auto' && e.motorAparelhoPronto === true &&
  e.vozNeuralOffline === false && e.nuvemLigada === false &&
  e.nuvemComChave === false && e.redeDisponivel === true &&
  e.redeMovel === false && e.modoEssencial === false &&
  e.bateria === 100 && e.carregando === true && e.forcarNuvem === false, e);

e = V.estadoVozDosAjustes({
  preferencia_voz: 'aparelho', motor_pronto: false, voz_neural_baixada: true,
  voz_nuvem_ligada: true, voz_nuvem_com_chave: true, rede_disponivel: false,
  rede_movel: true, modo_essencial: true, bateria: 15, carregando: false,
  voz_sempre_nuvem: true
});
ok('voz: aceita snake_case dos ajustes',
  e.preferencia === 'aparelho' && e.motorAparelhoPronto === false &&
  e.vozNeuralOffline === true && e.nuvemLigada === true &&
  e.nuvemComChave === true && e.redeDisponivel === false &&
  e.redeMovel === true && e.modoEssencial === true &&
  e.bateria === 15 && e.carregando === false && e.forcarNuvem === true, e);

e = V.estadoVozDosAjustes({
  preferenciaVoz: 'neural', motorAparelhoPronto: false, vozNeuralOffline: true,
  nuvemLigada: true, nuvemComChave: true, redeDisponivel: false,
  redeMovel: true, modoEssencial: true, bateria: 25, carregando: false,
  forcarNuvem: true
});
ok('voz: aceita camelCase dos ajustes',
  e.preferencia === 'neural' && e.motorAparelhoPronto === false &&
  e.vozNeuralOffline === true && e.nuvemLigada === true &&
  e.nuvemComChave === true && e.redeDisponivel === false &&
  e.redeMovel === true && e.modoEssencial === true &&
  e.bateria === 25 && e.carregando === false && e.forcarNuvem === true, e);

const salvosVoz = {
  preferencia_voz: 'nuvem', voz_nuvem_ligada: true, voz_nuvem_com_chave: true,
  rede_disponivel: true, modo_essencial: true, bateria: 90, carregando: true
};
e = V.estadoVozDosAjustes(salvosVoz, {
  preferencia_voz: 'aparelho', rede_disponivel: false,
  modo_essencial: false, bateria: 12, carregando: false
});
ok('voz: estado do aparelho sobrescreve os ajustes salvos',
  e.preferencia === 'aparelho' && e.redeDisponivel === false &&
  e.modoEssencial === false && e.bateria === 12 && e.carregando === false &&
  e.nuvemLigada === true && e.nuvemComChave === true, e);

const vaziosVoz = V.estadoVozDosAjustes({
  preferencia_voz: '   ', motor_pronto: 'sim', bateria: 'cheia', carregando: 'não'
});
ok('voz: tipos inválidos voltam ao padrão',
  vaziosVoz.preferencia === 'auto' && vaziosVoz.motorAparelhoPronto === true &&
  vaziosVoz.bateria === 100 && vaziosVoz.carregando === true, vaziosVoz);

let plano = V.planejarFalaDosAjustes(null, { caracteres: 50 });
ok('plano: padrões falam pelo aparelho, sem aviso de nuvem',
  plano.ok === true && plano.falar === true && plano.rota === 'aparelho' &&
  plano.voz === 'aparelho' && plano.limiteCaracteres === V.LIMITES_FALA.normal &&
  plano.avisoNuvem === '' && plano.economizou === false, plano);

plano = V.planejarFalaDosAjustes({
  preferencia_voz: 'nuvem', voz_nuvem_ligada: true, voz_nuvem_com_chave: true
}, { caracteres: 50 });
ok('plano: preferência nuvem configurada usa voz externa com aviso de nuvem',
  plano.ok === true && plano.rota === 'nuvem' && plano.voz === 'externa' &&
  plano.avisoNuvem !== '' && plano.falar === true &&
  plano.limiteCaracteres === V.LIMITES_FALA.normal && plano.economizou === false, plano);

plano = V.planejarFalaDosAjustes(salvosVoz, { caracteres: 50 }, { preferencia_voz: 'aparelho' });
ok('plano: aparelho sobrescreve preferência da nuvem (sem aviso de nuvem) e mantém o modo essencial salvo',
  plano.ok === true && plano.rota === 'aparelho' && plano.voz === 'aparelho' &&
  plano.avisoNuvem === '' && plano.limiteCaracteres === V.LIMITES_FALA.essencial &&
  plano.economizou === true, plano);

plano = V.planejarFalaDosAjustes(salvosVoz, { caracteres: 50 }, {
  preferencia_voz: 'aparelho', modo_essencial: true
});
ok('plano: modo essencial encurta a fala do aparelho',
  plano.ok === true && plano.rota === 'aparelho' &&
  plano.limiteCaracteres === V.LIMITES_FALA.essencial &&
  plano.economizou === true, plano);

plano = V.planejarFalaDosAjustes(salvosVoz, { caracteres: 50 }, {
  preferencia_voz: 'aparelho', modo_essencial: false, rede_movel: true
});
ok('plano: rede móvel usa limite econômico',
  plano.ok === true && plano.limiteCaracteres === V.LIMITES_FALA.economico &&
  plano.economizou === true, plano);

plano = V.planejarFalaDosAjustes(salvosVoz, { caracteres: 50 }, {
  preferencia_voz: 'aparelho', modo_essencial: false, rede_movel: false,
  bateria: 15, carregando: false
});
ok('plano: bateria baixa fora do carregador economiza',
  plano.ok === true && plano.limiteCaracteres === V.LIMITES_FALA.economico &&
  plano.economizou === true, plano);

plano = V.planejarFalaDosAjustes({ preferencia_voz: 'aparelho' }, {
  caracteres: 50, microfoneAberto: true
});
ok('plano: microfone aberto manda calar',
  plano.ok === false && plano.falar === false && plano.codigo === 'microfone' &&
  plano.voz === 'nenhuma', plano);

plano = V.planejarFalaDosAjustes({ preferencia_voz: 'aparelho' }, { caracteres: 0 });
ok('plano: sem texto não fala', plano.ok === false && plano.falar === false && plano.codigo === 'texto');

plano = V.planejarFalaDosAjustes({ motor_pronto: false, nuvemLigada: false }, { caracteres: 50 });
ok('plano: sem motor e sem nuvem explica e não fala',
  plano.ok === false && plano.falar === false && plano.codigo === 'sem-voz' &&
  plano.aviso !== '', plano);

plano = V.planejarFalaDosAjustes({ preferencia_voz: 'telepatia' }, { caracteres: 50 });
ok('plano: preferência inválida é recusada',
  plano.ok === false && plano.falar === false && plano.codigo === 'preferencia', plano);

const estadoVoz = V.estadoVozDosAjustes(salvosVoz, { preferencia_voz: 'aparelho' });
ok('plano: planejarFalaDosAjustes equivale a planejarFala(estadoVozDosAjustes)',
  JSON.stringify(V.planejarFalaDosAjustes(salvosVoz, { caracteres: 80 }, { preferencia_voz: 'aparelho' })) ===
  JSON.stringify(V.planejarFala(estadoVoz, { caracteres: 80 })));

/* ---------- STT ---------- */
let st = S.estadoSttDosAjustes(null);
ok('stt: padrões iguais aos de EstadoPoliticaStt',
  st.preferencia === 'auto' && st.groqComChave === false &&
  st.redeDisponivel === true && st.androidPronto === true &&
  st.androidLocalPronto === false && st.somenteLocal === false &&
  st.preferirLocal === false && st.modoEssencial === false &&
  st.redeMovel === false && st.bateria === 100 && st.carregando === true, st);

st = S.estadoSttDosAjustes({
  preferencia_stt: 'android', stt_groq_com_chave: true, rede_disponivel: false,
  reconhecedor_android_pronto: false, local_pronto: true, stt_somente_local: true,
  stt_preferir_local: true, modo_essencial: true, rede_movel: true,
  bateria: 12, carregando: false
});
ok('stt: aceita snake_case dos ajustes',
  st.preferencia === 'android' && st.groqComChave === true &&
  st.redeDisponivel === false && st.androidPronto === false &&
  st.androidLocalPronto === true && st.somenteLocal === true &&
  st.preferirLocal === true && st.modoEssencial === true &&
  st.redeMovel === true && st.bateria === 12 && st.carregando === false, st);

st = S.estadoSttDosAjustes({
  preferenciaStt: 'groq', groqComChave: true, redeDisponivel: false,
  androidPronto: false, androidLocalPronto: true, somenteLocal: true,
  preferirLocal: true, modoEssencial: true, redeMovel: true,
  bateria: 12, carregando: false
});
ok('stt: aceita camelCase dos ajustes',
  st.preferencia === 'groq' && st.groqComChave === true &&
  st.redeDisponivel === false && st.androidPronto === false &&
  st.androidLocalPronto === true && st.somenteLocal === true &&
  st.preferirLocal === true && st.modoEssencial === true &&
  st.redeMovel === true && st.bateria === 12 && st.carregando === false, st);

st = S.estadoSttDosAjustes({ motor: 'groq' });
ok('stt: aceita alias motor', st.preferencia === 'groq');
st = S.estadoSttDosAjustes({ stt_motor: 'local' });
ok('stt: aceita alias stt_motor', st.preferencia === 'local');

const salvosStt = {
  preferencia_stt: 'groq', groq_com_chave: true, rede_disponivel: true,
  bateria: 80, carregando: true
};
st = S.estadoSttDosAjustes(salvosStt, {
  preferencia_stt: 'android', rede_disponivel: false, bateria: 10, carregando: false
});
ok('stt: estado do aparelho sobrescreve os ajustes salvos',
  st.preferencia === 'android' && st.groqComChave === true &&
  st.redeDisponivel === false && st.bateria === 10 && st.carregando === false, st);

const vaziosStt = S.estadoSttDosAjustes({
  preferencia_stt: '  ', groq_com_chave: 'sim', android_pronto: 'talvez',
  bateria: 'cheia', carregando: 'não'
});
ok('stt: tipos inválidos voltam ao padrão',
  vaziosStt.preferencia === 'auto' && vaziosStt.groqComChave === false &&
  vaziosStt.androidPronto === true && vaziosStt.bateria === 100 &&
  vaziosStt.carregando === true, vaziosStt);

let d = S.decidirSttDosAjustes({ preferencia_stt: 'groq', groq_com_chave: true });
ok('stt: preferência groq com chave usa nuvem e avisa',
  d.ok === true && d.rota === 'nuvem' && d.motor === 'groq' &&
  d.saiDoAparelho === true && d.avisoNuvem !== '', d);

d = S.decidirSttDosAjustes({ preferencia_stt: 'groq', groqComChave: true, redeDisponivel: false });
ok('stt: groq sem rede não cai no aparelho e não avisa nuvem',
  d.ok === true && d.rota === 'nenhuma' && d.saiDoAparelho === false &&
  d.avisoNuvem === '' && /sem rede/.test(d.aviso), d);

d = S.decidirSttDosAjustes({ preferencia_stt: 'android', groq_com_chave: true, rede_disponivel: true });
ok('stt: preferência android nunca usa nuvem',
  d.ok === true && d.rota === 'aparelho' && d.motor === 'android' &&
  d.saiDoAparelho === false && d.avisoNuvem === '' && d.aviso !== '', d);

d = S.decidirSttDosAjustes({ preferencia_stt: 'android', android_pronto: false, groq_com_chave: true });
ok('stt: android não pronto fica sem transcrição (sem nuvem)',
  d.ok === true && d.rota === 'nenhuma' && d.saiDoAparelho === false && d.avisoNuvem === '', d);

d = S.decidirSttDosAjustes({ groq_com_chave: true, rede_disponivel: true });
ok('stt: auto com chave e rede usa nuvem',
  d.ok === true && d.rota === 'nuvem' && d.saiDoAparelho === true && d.avisoNuvem !== '', d);

d = S.decidirSttDosAjustes({
  somente_local: true, local_pronto: true, groq_com_chave: true, rede_disponivel: true
});
ok('stt: somente local usa o local e não avisa nuvem',
  d.ok === true && d.rota === 'aparelho-local' && d.motor === 'android-local' &&
  d.saiDoAparelho === false && d.avisoNuvem === '' && d.localDisponivel === true, d);

d = S.decidirSttDosAjustes({ somente_local: true, groq_com_chave: true, rede_disponivel: true });
ok('stt: somente local sem modelo local não usa nuvem',
  d.ok === true && d.rota === 'nenhuma' && d.saiDoAparelho === false &&
  /somente local/i.test(d.aviso), d);

d = S.decidirSttDosAjustes({ somenteLocal: true, androidLocalPronto: true, motor: 'groq' });
ok('stt: somente local vence até preferência groq',
  d.ok === true && d.rota === 'aparelho-local' && d.preferencia === 'groq' &&
  d.avisoNuvem === '', d);

d = S.decidirSttDosAjustes({ modo_essencial: true, android_pronto: true });
ok('stt: modo essencial troca a nuvem pelo Android',
  d.ok === true && d.rota === 'aparelho' && d.motor === 'android' &&
  d.economia === true && d.motivoEconomia === 'modo essencial ligado' &&
  d.saiDoAparelho === false, d);

d = S.decidirSttDosAjustes({ preferir_local: true, local_pronto: true, groq_com_chave: true });
ok('stt: preferir local usa aparelho-local',
  d.ok === true && d.rota === 'aparelho-local' && d.saiDoAparelho === false, d);

d = S.decidirSttDosAjustes({ rede_movel: true, android_pronto: true, groq_com_chave: true });
ok('stt: rede móvel economiza e usa Android',
  d.ok === true && d.rota === 'aparelho' && d.economia === true &&
  d.motivoEconomia === 'rede móvel' && d.avisoNuvem === '', d);

d = S.decidirSttDosAjustes({ bateria: 10, carregando: false, android_pronto: true });
ok('stt: bateria baixa economiza',
  d.ok === true && d.rota === 'aparelho' && d.economia === true &&
  d.motivoEconomia === 'bateria em 10%', d);

d = S.decidirSttDosAjustes({ bateria: 10, carregando: true, groq_com_chave: true });
ok('stt: bateria baixa carregando não economiza', d.economia === false && d.rota === 'nuvem', d);

d = S.decidirSttDosAjustes({ preferencia_stt: 'telepatia' });
ok('stt: preferência inválida é recusada',
  d.ok === false && d.codigo === 'preferencia' && d.rota === 'nenhuma', d);

d = S.decidirSttDosAjustes(salvosStt, { preferencia_stt: 'android' });
ok('stt: aparelho sobrescreve preferência groq salva (sem nuvem)',
  d.ok === true && d.rota === 'aparelho' && d.saiDoAparelho === false &&
  d.avisoNuvem === '', d);

if (falhas) { console.log('\n' + falhas + ' falha(s).'); process.exit(1); }
console.log('\nAjustes → política de voz/STT: ' + total + ' verificações aprovadas.');

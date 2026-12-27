'use strict';
/* Política de voz neural e aviso de nuvem: rotas, economia, fallback e aviso. */
const P = require('../politica_voz.js');

let falhas = 0, total = 0;
function ok(nome, cond, det) {
  total++;
  if (cond) console.log('OK: ' + nome);
  else { falhas++; console.log('FALHA: ' + nome + (det !== undefined ? ' -> ' + JSON.stringify(det) : '')); }
}
function nuvemConfigurada(extra) {
  return Object.assign({ nuvemLigada: true, nuvemComChave: true, redeDisponivel: true, carregando: true, bateria: 100 }, extra || {});
}

/* 1. Avisos de nuvem escritos. */
ok('aviso TTS diz que o texto sai do aparelho e cita Fish Audio', /texto.*sai do aparelho.*Fish Audio/i.test(P.AVISO_NUVEM_TTS), P.AVISO_NUVEM_TTS);
ok('aviso STT diz que o áudio sai do aparelho', /áudio.*sai do aparelho/i.test(P.AVISO_NUVEM_STT), P.AVISO_NUVEM_STT);
ok('avisoDeNuvem tts e aliases', P.avisoDeNuvem('tts') === P.AVISO_NUVEM_TTS && P.avisoDeNuvem('fala') === P.AVISO_NUVEM_TTS && P.avisoDeNuvem('VOZ') === P.AVISO_NUVEM_TTS);
ok('avisoDeNuvem stt e aliases', P.avisoDeNuvem('stt') === P.AVISO_NUVEM_STT && P.avisoDeNuvem('transcricao') === P.AVISO_NUVEM_STT && P.avisoDeNuvem('microfone') === P.AVISO_NUVEM_STT);
ok('avisoDeNuvem desconhecido devolve vazio', P.avisoDeNuvem('outro') === '' && P.avisoDeNuvem(null) === '');
ok('tela lista os dois avisos', P.avisosDaTela().length === 2 && P.avisosDaTela().every((a) => /sai do aparelho/.test(a)));

/* 2. Padrão: sem nuvem configurada, voz do aparelho. */
let p = P.decidirPoliticaVoz();
ok('estado nulo usa padrões', p.ok === true && p.rota === 'aparelho' && p.voz === 'aparelho' && p.aviso === '', p);
ok('voz do aparelho não tem aviso de nuvem', p.avisoNuvem === '' && p.saiDoAparelho === false);
p = P.decidirPoliticaVoz({});
ok('estado vazio é aceito', p.ok === true && p.rota === 'aparelho', p);
p = P.decidirPoliticaVoz({ motorAparelhoPronto: false });
ok('sem motor e sem nada devolve nenhuma com aviso', p.ok === true && p.rota === 'nenhuma' && /Nenhuma voz disponível/.test(p.aviso), p);

/* 3. Nuvem configurada e sem economia: usa nuvem com aviso. */
p = P.decidirPoliticaVoz(nuvemConfigurada());
ok('auto escolhe nuvem quando configurada e com rede', p.ok === true && p.rota === 'nuvem' && p.voz === 'externa', p);
ok('rota nuvem marca saiDoAparelho e avisoNuvem', p.saiDoAparelho === true && p.avisoNuvem === P.AVISO_NUVEM_TTS && /sai do aparelho/.test(p.avisoNuvem), p);
ok('nuvem escolhida não tem aviso de troca', p.aviso === '');
ok('nuvem disponível é reportada', p.nuvemDisponivel === true);

/* 4. Economia tira a nuvem, mantém a semântica do plano de fala. */
const base = [nuvemConfigurada({ redeMovel: true }), nuvemConfigurada({ modoEssencial: true }), nuvemConfigurada({ bateria: 10, carregando: false })];
for (const estado of base) {
  p = P.decidirPoliticaVoz(estado);
  ok('economia (' + p.motivoEconomia + ') usa aparelho e avisa', p.rota === 'aparelho' && p.economia === true && /voz externa fica/.test(p.aviso) && p.avisoNuvem === '' && p.saiDoAparelho === false, p);
}
p = P.decidirPoliticaVoz(nuvemConfigurada({ redeMovel: true, vozNeuralOffline: true }));
ok('com voz neural baixada a economia usa a neural', p.rota === 'neural' && p.voz === 'neural' && /Voz neural do aparelho/.test(p.aviso) && p.saiDoAparelho === false, p);
p = P.decidirPoliticaVoz(nuvemConfigurada({ bateria: 10, carregando: true }));
ok('bateria baixa carregando não é economia', p.rota === 'nuvem' && p.economia === false, p);
p = P.decidirPoliticaVoz(nuvemConfigurada({ bateria: 21, carregando: false }));
ok('bateria 21% não é economia', p.rota === 'nuvem' && p.economia === false, p);
p = P.decidirPoliticaVoz(nuvemConfigurada({ bateria: 20, carregando: false }));
ok('bateria 20% solta é economia', p.rota === 'aparelho' && p.economia === true && /bateria em 20%/.test(p.motivoEconomia), p);

/* 5. Sem nuvem configurada ou sem rede: cai para neural/aparelho sem aviso falso. */
p = P.decidirPoliticaVoz({ vozNeuralOffline: true });
ok('auto sem nuvem usa voz neural baixada', p.rota === 'neural' && p.aviso === '' && p.avisoNuvem === '', p);
p = P.decidirPoliticaVoz({ vozNeuralOffline: true, motorAparelhoPronto: false });
ok('auto sem nuvem usa neural mesmo sem motor do aparelho', p.rota === 'neural', p);
p = P.decidirPoliticaVoz({ nuvemLigada: true, nuvemComChave: false });
ok('nuvem ligada sem chave não é configurada', p.rota === 'aparelho' && p.nuvemDisponivel === false && p.aviso === '', p);
p = P.decidirPoliticaVoz(nuvemConfigurada({ redeDisponivel: false }));
ok('sem rede usa aparelho e avisa', p.rota === 'aparelho' && /Sem rede/.test(p.aviso) && p.saiDoAparelho === false, p);
p = P.decidirPoliticaVoz(nuvemConfigurada({ redeDisponivel: false, vozNeuralOffline: true }));
ok('sem rede com neural usa neural e avisa', p.rota === 'neural' && /Sem rede/.test(p.aviso) && /neural/.test(p.aviso), p);
p = P.decidirPoliticaVoz(nuvemConfigurada({ redeDisponivel: false, vozNeuralOffline: true, motorAparelhoPronto: false }));
ok('sem rede, com neural, sem motor: ainda usa neural', p.rota === 'neural', p);
p = P.decidirPoliticaVoz(nuvemConfigurada({ redeDisponivel: false, motorAparelhoPronto: false }));
ok('sem rede e sem voz local: nenhuma com aviso', p.rota === 'nenhuma' && /Sem rede/.test(p.aviso), p);
// Nuvem configurada, rede, não economia, mas sem motor e sem neural não deveria acontecer (nuvem vence).
p = P.decidirPoliticaVoz(nuvemConfigurada({ motorAparelhoPronto: false }));
ok('nuvem disponível vence mesmo sem motor do aparelho', p.rota === 'nuvem', p);

/* 6. Preferências explícitas. */
p = P.decidirPoliticaVoz(nuvemConfigurada({ preferencia: 'aparelho', redeMovel: true, vozNeuralOffline: true }));
ok('preferência aparelho nunca usa nuvem nem neural', p.rota === 'aparelho' && p.saiDoAparelho === false, p);
p = P.decidirPoliticaVoz({ preferencia: 'aparelho', motorAparelhoPronto: false, nuvemLigada: true, nuvemComChave: true });
ok('preferência aparelho sem motor devolve nenhuma', p.rota === 'nenhuma' && /só o aparelho/.test(p.aviso), p);

p = P.decidirPoliticaVoz({ preferencia: 'neural', vozNeuralOffline: true, nuvemLigada: true, nuvemComChave: true });
ok('preferência neural usa a neural mesmo com nuvem pronta', p.rota === 'neural' && p.saiDoAparelho === false, p);
p = P.decidirPoliticaVoz({ preferencia: 'neural', vozNeuralOffline: false });
ok('preferência neural sem modelo cai no aparelho e avisa', p.rota === 'aparelho' && /não está instalada/.test(p.aviso), p);
p = P.decidirPoliticaVoz({ preferencia: 'neural', vozNeuralOffline: false, motorAparelhoPronto: false });
ok('preferência neural sem modelo e sem motor devolve nenhuma', p.rota === 'nenhuma' && /não está instalada/.test(p.aviso), p);

p = P.decidirPoliticaVoz(nuvemConfigurada({ preferencia: 'nuvem', redeMovel: true, vozNeuralOffline: true }));
ok('preferência nuvem ignora a economia e avisa', p.rota === 'nuvem' && /economia \(rede móvel\)/.test(p.aviso) && p.avisoNuvem !== '' && p.saiDoAparelho === true, p);
p = P.decidirPoliticaVoz({ preferencia: 'nuvem', forcarNuvem: true, nuvemLigada: true, nuvemComChave: false, vozNeuralOffline: true });
ok('preferência nuvem sem chave cai na neural e explica', p.rota === 'neural' && /falta a chave/.test(p.aviso) && p.avisoNuvem === '' && p.saiDoAparelho === false, p);
p = P.decidirPoliticaVoz({ preferencia: 'nuvem', nuvemLigada: true, nuvemComChave: true, redeDisponivel: false, motorAparelhoPronto: false });
ok('preferência nuvem sem rede e sem fallback devolve nenhuma', p.rota === 'nenhuma' && /Nenhuma voz respondeu/.test(p.aviso), p);
p = P.decidirPoliticaVoz({ forcarNuvem: true, nuvemLigada: true, nuvemComChave: true, redeDisponivel: true, redeMovel: true });
ok('forcarNuvem equivale à preferência nuvem', p.rota === 'nuvem' && p.economia === true, p);

/* 7. Aliases, validação e extremos. */
p = P.decidirPoliticaVoz(nuvemConfigurada({ preferencia: 'externa' }));
ok('alias externa vira nuvem', p.rota === 'nuvem', p);
p = P.decidirPoliticaVoz({ preferencia: 'offline', vozNeuralOffline: true });
ok('alias offline vira neural', p.rota === 'neural', p);
p = P.decidirPoliticaVoz({ preferencia: 'telepatia' });
ok('preferência desconhecida devolve erro', p.ok === false && p.codigo === 'preferencia' && p.rota === 'nenhuma' && p.avisoNuvem === '', p);
p = P.decidirPoliticaVoz('estranho');
ok('estado não objeto devolve erro', p.ok === false && p.codigo === 'estado', p);
p = P.decidirPoliticaVoz(nuvemConfigurada({ preferencia: 'NUVEM' }));
ok('preferência sem caixa e com espaços é aceita', p.rota === 'nuvem', p);
p = P.decidirPoliticaVoz(nuvemConfigurada({ bateria: 999 }));
ok('bateria acima de 100 é limitada', p.economia === false && p.rota === 'nuvem', p);
p = P.decidirPoliticaVoz(nuvemConfigurada({ bateria: -5, carregando: false }));
ok('bateria negativa vira 0% e conta como baixa', p.economia === true && /bateria em 0%/.test(p.motivoEconomia), p);
p = P.decidirPoliticaVoz(nuvemConfigurada({ bateria: 'ruim' }));
ok('bateria inválida usa 100%', p.economia === false && p.rota === 'nuvem', p);

for (const estado of [
  nuvemConfigurada(), nuvemConfigurada({ redeMovel: true }), { vozNeuralOffline: true },
  { preferencia: 'aparelho' }, { motorAparelhoPronto: false },
  { preferencia: 'nuvem', nuvemLigada: true, nuvemComChave: true, redeDisponivel: true }
]) {
  p = P.decidirPoliticaVoz(estado);
  const coerente = p.rota === 'nuvem'
    ? p.saiDoAparelho === true && p.avisoNuvem === P.AVISO_NUVEM_TTS
    : p.saiDoAparelho === false && p.avisoNuvem === '';
  ok('aviso de nuvem só existe na rota nuvem (' + p.rota + ')', coerente, p);
}

/* 8. Texto para a tela. */
p = P.decidirPoliticaVoz(nuvemConfigurada());
let t = P.textoDaPolitica(p);
ok('texto da política cita voz escolhida, motivo e aviso de nuvem', /Voz escolhida: voz na nuvem/.test(t) && /sai do aparelho/.test(t), t);
p = P.decidirPoliticaVoz({ preferencia: 'x' });
ok('texto de política inválida explica', /inválida/.test(P.textoDaPolitica(p)), P.textoDaPolitica(p));
ok('texto tolera nulo', P.textoDaPolitica(null) === 'Política de voz indisponível.');


/* 9. Plano de fala guiado pela política de voz. */
let pf = P.planejarFala(nuvemConfigurada(), { caracteres: 0 });
ok('sem texto não fala e explica', pf.ok === false && pf.voz === 'nenhuma' && pf.limiteCaracteres === 0 && pf.falar === false && /Não há texto/.test(pf.aviso), pf);
pf = P.planejarFala(nuvemConfigurada(), { caracteres: 10, microfoneAberto: true });
ok('microfone aberto cala mesmo com nuvem', pf.voz === 'nenhuma' && pf.falar === false && /microfone/.test(pf.aviso) && pf.avisoNuvem === '', pf);
pf = P.planejarFala(nuvemConfigurada(), { caracteres: 10 });
ok('nuvem vira voz externa com limite normal e aviso de nuvem', pf.ok === true && pf.voz === 'externa' && pf.rota === 'nuvem' && pf.limiteCaracteres === 1800 && pf.avisoNuvem === P.AVISO_NUVEM_TTS && pf.falar === true && pf.economizou === false && pf.motivo.length > 0, pf);
pf = P.planejarFala({}, { caracteres: 10 });
ok('sem nuvem usa o aparelho sem aviso de nuvem', pf.ok === true && pf.voz === 'aparelho' && pf.limiteCaracteres === 1800 && pf.avisoNuvem === '' && pf.falar === true && pf.economizou === false, pf);
pf = P.planejarFala({ redeMovel: true }, { caracteres: 10 });
ok('rede móvel encurta a fala do aparelho para o limite econômico', pf.voz === 'aparelho' && pf.limiteCaracteres === 600 && pf.economizou === true && /economia/.test(pf.aviso), pf);
pf = P.planejarFala({ modoEssencial: true }, { caracteres: 10 });
ok('modo essencial usa o limite essencial', pf.voz === 'aparelho' && pf.limiteCaracteres === 320 && pf.economizou === true, pf);
pf = P.planejarFala({ bateria: 10, carregando: false }, { caracteres: 10 });
ok('bateria baixa sem carregar encurta a fala', pf.voz === 'aparelho' && pf.limiteCaracteres === 600 && pf.economizou === true, pf);
pf = P.planejarFala({ bateria: 10, carregando: true }, { caracteres: 10 });
ok('bateria baixa carregando não encurta', pf.voz === 'aparelho' && pf.limiteCaracteres === 1800, pf);
pf = P.planejarFala({ vozNeuralOffline: true, redeMovel: true }, { caracteres: 10 });
ok('voz neural baixada assume em economia sem aviso de nuvem', pf.voz === 'neural' && pf.rota === 'neural' && pf.limiteCaracteres === 600 && pf.avisoNuvem === '', pf);
pf = P.planejarFala({ vozNeuralOffline: true, modoEssencial: true }, { caracteres: 10 });
ok('voz neural em modo essencial usa limite essencial', pf.voz === 'neural' && pf.limiteCaracteres === 320 && pf.avisoNuvem === '', pf);
pf = P.planejarFala(nuvemConfigurada({ preferencia: 'nuvem', redeMovel: true }), { caracteres: 10 });
ok('preferência nuvem mantém a externa e o texto inteiro em economia', pf.voz === 'externa' && pf.limiteCaracteres === 1800 && pf.avisoNuvem === P.AVISO_NUVEM_TTS && /sempre/.test(pf.aviso) && pf.economizou === false, pf);
pf = P.planejarFala(nuvemConfigurada({ forcarNuvem: true, modoEssencial: true }), { caracteres: 10 });
ok('sempre nuvem vence o modo essencial com aviso', pf.voz === 'externa' && pf.limiteCaracteres === 1800 && /sempre/.test(pf.aviso) && pf.avisoNuvem === P.AVISO_NUVEM_TTS, pf);
pf = P.planejarFala({ preferencia: 'nuvem', nuvemLigada: true, nuvemComChave: true, redeDisponivel: false, redeMovel: true }, { caracteres: 10 });
ok('nuvem indisponível em economia cai para o aparelho e encurta', pf.voz === 'aparelho' && pf.limiteCaracteres === 600 && pf.avisoNuvem === '' && pf.economizou === true, pf);
pf = P.planejarFala({ motorAparelhoPronto: false }, { caracteres: 10 });
ok('sem motor e sem nuvem não fala e explica na tela', pf.ok === false && pf.voz === 'nenhuma' && pf.limiteCaracteres === 0 && pf.falar === false && pf.aviso.length > 0 && pf.avisoNuvem === '', pf);
pf = P.planejarFala({ preferencia: 'aparelho', motorAparelhoPronto: false }, { caracteres: 10 });
ok('preferência aparelho sem motor cala em vez de usar a nuvem', pf.voz === 'nenhuma' && pf.falar === false && pf.avisoNuvem === '', pf);
pf = P.planejarFala({ preferencia: 'x' }, { caracteres: 10 });
ok('preferência inválida não fala e explica', pf.ok === false && pf.voz === 'nenhuma' && pf.falar === false && /desconhecida|inválida/.test(pf.aviso) && pf.avisoNuvem === '', pf);
pf = P.planejarFala('x', { caracteres: 10 });
ok('estado inválido não fala e explica', pf.ok === false && pf.voz === 'nenhuma' && pf.falar === false && /inválido/.test(pf.aviso), pf);
pf = P.planejarFala({ preferencia: 'neural', vozNeuralOffline: true, nuvemLigada: true, nuvemComChave: true }, { caracteres: 10 });
ok('preferência neural fica no aparelho sem aviso de nuvem', pf.voz === 'neural' && pf.limiteCaracteres === 1800 && pf.avisoNuvem === '', pf);
ok('limites do plano batem com o roteiro', P.LIMITES_FALA.normal === 1800 && P.LIMITES_FALA.economico === 600 && P.LIMITES_FALA.essencial === 320);

if (falhas) { console.log('\n' + falhas + ' falha(s).'); process.exit(1); }
console.log('\nPolítica de voz neural e aviso de nuvem: ' + total + ' verificações aprovadas.');

const assert = require('assert');
const M = require('../motor_ativacao.js');

let n = 0, falhas = 0;
function ok(nome, cond) { n++; if (!cond) { falhas++; console.log('FALHA:', nome); } }

const aparelhoCompleto = {
  kwsDisponivel: true,
  openwakewordDisponivel: true,
  whisperLocalDisponivel: true,
  whisperNuvemDisponivel: true
};

// auto qualidade -> openwakeword
let r = M.decidirMotor({}, aparelhoCompleto);
ok('auto qualidade escolhe openwakeword', r.rota === 'openwakeword');

// economia (bateria baixa) -> kws
r = M.decidirMotor({}, Object.assign({}, aparelhoCompleto, { bateriaBaixa: true }));
ok('bateria baixa escolhe kws', r.rota === 'kws' && r.economia === true);

// somente local bloqueia nuvem
r = M.decidirMotor({ somenteLocal: true }, Object.assign({}, aparelhoCompleto, { kwsDisponivel: false, openwakewordDisponivel: false, whisperLocalDisponivel: false }));
ok('somente local sem motor local -> nenhum', r.rota === 'nenhum');

// preferencia whisper-nuvem
r = M.decidirMotor({ motor_ativacao: 'whisper-nuvem' }, aparelhoCompleto);
ok('preferencia nuvem', r.rota === 'whisper-nuvem' && r.saiDoAparelho === true && r.avisoNuvem === true);

// somente local força fallback ao preferir nuvem
r = M.decidirMotor({ motor_ativacao: 'whisper-nuvem', somenteLocal: true }, aparelhoCompleto);
ok('somente local fallback', r.rota !== 'whisper-nuvem' && r.saiDoAparelho === false);

// rede movel aviso
r = M.decidirMotor({ motor_ativacao: 'whisper-nuvem' }, Object.assign({}, aparelhoCompleto, { redeMovel: true }));
ok('rede movel aviso nuvem', r.avisoNuvem === true);

// modo essencial -> economia
r = M.decidirMotor({}, Object.assign({}, aparelhoCompleto, { modoEssencial: true }));
ok('modo essencial economia', r.economia === true && (r.rota === 'kws' || r.rota === 'openwakeword'));

// sem nenhum motor
r = M.decidirMotor({}, { kwsDisponivel: false, openwakewordDisponivel: false, whisperLocalDisponivel: false, whisperNuvemDisponivel: false });
ok('sem motor -> nenhum', r.rota === 'nenhum');

console.log('Motor ativação: ' + (n - falhas) + '/' + n + ' verificações aprovadas.');
if (falhas) process.exit(1);
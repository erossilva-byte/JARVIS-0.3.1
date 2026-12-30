'use strict';
const assert = require('assert');
require('../cultura.js');
require('../academia.js');
const T = require('../treino_semanal.js');

// --- montar plano semanal ---
const calistenia = T.montarTreinoSemanal('calistenia');
assert.strictEqual(calistenia.objetivo, 'calistenia');
assert.strictEqual(calistenia.origem, 'jarvis');
assert.strictEqual(calistenia.dias.length, 7);
assert.strictEqual(calistenia.dias.filter((d) => !d.descanso).length, 4);
assert.ok(calistenia.dias.every((d) => d.horario && d.intervalo === 60));
assert.ok(calistenia.dias.filter((d) => !d.descanso).every((d) => d.exercicios.length >= 3));
assert.strictEqual(calistenia.dias.find((d) => d.dia === 'domingo').descanso, true);

const peso = T.montarTreinoSemanal('perder peso');
assert.strictEqual(peso.dias.filter((d) => !d.descanso).length, 3);
assert.strictEqual(T.montarTreinoSemanal('quero ganhar massa').objetivo, 'ganhar massa');
assert.strictEqual(T.montarTreinoSemanal('nada').objetivo, 'saúde e resistência');

// --- editar horário e intervalo ---
let plano = T.editarDia(calistenia, 'quarta', { horario: '7:05', intervalo: 45 });
assert.strictEqual(plano.dias.find((d) => d.dia === 'quarta').horario, '07:05');
assert.strictEqual(plano.dias.find((d) => d.dia === 'quarta').intervalo, 45);
assert.ok(plano.dias.find((d) => d.dia === 'quarta').exercicios.every((e) => e.intervalo === 45));
assert.strictEqual(T.editarDia(calistenia, 'quarta', { intervalo: 5 }).dias.find((d) => d.dia === 'quarta').intervalo, 10);
assert.strictEqual(T.editarDia(calistenia, 'inexistente', { horario: '10:00' }).dias.length, 7);
assert.notStrictEqual(plano, calistenia, 'edição não deve alterar o plano original');
assert.strictEqual(calistenia.dias.find((d) => d.dia === 'quarta').horario, '07:00');

// --- remover e sugerir exercício ---
const sexta = plano.dias.find((d) => d.dia === 'sexta');
const totalSexta = sexta.exercicios.length;
const removidoNome = sexta.exercicios[0].nome;
const semPrimeiro = T.removerExercicio(plano, 'sexta', 0);
assert.strictEqual(semPrimeiro.dias.find((d) => d.dia === 'sexta').exercicios.length, totalSexta - 1);
assert.ok(!semPrimeiro.dias.find((d) => d.dia === 'sexta').exercicios.some((e) => e.nome === removidoNome));
const idAntes = plano.dias.find((d) => d.dia === 'sexta').exercicios[0].id;
const sugerido = T.sugerirOutroExercicio(plano, 'sexta', 0);
const idDepois = sugerido.dias.find((d) => d.dia === 'sexta').exercicios[0].id;
assert.notStrictEqual(idDepois, idAntes, 'sugestão deve trocar o exercício');
assert.strictEqual(sugerido.dias.find((d) => d.dia === 'sexta').exercicios.length, totalSexta);

// --- remover dia e adicionar exercício em dia de descanso (treino próprio) ---
let vazio = T.removerDia(calistenia, 'segunda');
assert.strictEqual(vazio.dias.find((d) => d.dia === 'segunda').descanso, true);
assert.strictEqual(vazio.dias.find((d) => d.dia === 'segunda').exercicios.length, 0);
let proprio = T.adicionarExercicio(calistenia, 'domingo', 'flexao');
const domingo = proprio.dias.find((d) => d.dia === 'domingo');
assert.strictEqual(domingo.descanso, false);
assert.strictEqual(domingo.exercicios.length, 1);
assert.strictEqual(domingo.exercicios[0].id, 'flexao');
assert.strictEqual(domingo.nome, 'Treino personalizado');

// --- sugestão de outro treino no dia ---
const outroTreino = T.sugerirOutroTreino(calistenia, 'segunda');
assert.notStrictEqual(outroTreino.dias.find((d) => d.dia === 'segunda').foco,
  calistenia.dias.find((d) => d.dia === 'segunda').foco);
assert.ok(outroTreino.dias.find((d) => d.dia === 'segunda').exercicios.length >= 3);

// --- análise local ---
const analise = T.analisarTreino(calistenia);
assert.ok(analise.resumo.includes('Análise local'));
assert.ok(analise.resumo.includes('não substitui'));
assert.ok(Array.isArray(analise.pontos) && analise.pontos.length >= 1);
assert.ok(Array.isArray(analise.sugestoes));
const analiseVazia = T.analisarTreino(T.planoVazio());
assert.ok(analiseVazia.resumo.includes('Ainda não há'));
const todosIguais = T.montarTreinoSemanal('perder peso');
const a2 = T.analisarTreino(todosIguais);
assert.ok(a2.pontos.some((p) => p.includes('mesmo foco')));

// --- treino inspirado guarda o anterior e volta ---
const inspirado = T.montarTreinoInspirado(calistenia);
assert.ok(inspirado.anterior, 'inspirado deve guardar o treino anterior');
assert.strictEqual(inspirado.origem, 'inspirado');
const segAntes = calistenia.dias.find((d) => d.dia === 'segunda');
const segInsp = inspirado.dias.find((d) => d.dia === 'segunda');
assert.notStrictEqual(segInsp.foco, segAntes.foco);
assert.strictEqual(inspirado.dias.find((d) => d.dia === 'domingo').descanso, true);
const voltou = T.voltarTreinoAnterior(inspirado);
assert.deepStrictEqual(voltou.dias, calistenia.dias);
assert.strictEqual(T.voltarTreinoAnterior(calistenia), null);

// --- intenção por texto e voz ---
assert.deepStrictEqual(T.intencaoTreinoSemanal('monta um treino para perder peso'), { acao: 'montar', objetivo: 'perder peso' });
assert.deepStrictEqual(T.intencaoTreinoSemanal('quero treinos dedicados para calistenia'), { acao: 'montar', objetivo: 'calistenia' });
assert.deepStrictEqual(T.intencaoTreinoSemanal('monta meu treino'), { acao: 'montar', objetivo: 'saúde e resistência' });
assert.deepStrictEqual(T.intencaoTreinoSemanal('meus treinos'), { acao: 'abrir' });
assert.deepStrictEqual(T.intencaoTreinoSemanal('abre a aba de treinos'), { acao: 'abrir' });
assert.deepStrictEqual(T.intencaoTreinoSemanal('analisa meu treino'), { acao: 'analisar' });
assert.deepStrictEqual(T.intencaoTreinoSemanal('monta um treino inspirado no meu treino'), { acao: 'inspirado' });
assert.deepStrictEqual(T.intencaoTreinoSemanal('muda o treino de quarta para 19 horas'), { acao: 'horario', dia: 'quarta', hora: '19:00' });
assert.deepStrictEqual(T.intencaoTreinoSemanal('muda o treino de quarta para as 19:30'), { acao: 'horario', dia: 'quarta', hora: '19:30' });
assert.deepStrictEqual(T.intencaoTreinoSemanal('aumenta o intervalo para 60 segundos'), { acao: 'intervalo', intervalo: 60 });
assert.deepStrictEqual(T.intencaoTreinoSemanal('sugere outro exercício para sexta'), { acao: 'sugerir', dia: 'sexta' });
assert.deepStrictEqual(T.intencaoTreinoSemanal('tira a flexão de sexta'), { acao: 'remover', exercicio: 'flexao', dia: 'sexta' });
// não pode roubar comandos da Academia (P3)
assert.strictEqual(T.intencaoTreinoSemanal('treino de peito'), null);
assert.strictEqual(T.intencaoTreinoSemanal('próximo exercício'), null);
assert.strictEqual(T.intencaoTreinoSemanal('modo academia'), null);
assert.strictEqual(T.intencaoTreinoSemanal('parar treino'), null);
assert.strictEqual(T.intencaoTreinoSemanal('bom dia'), null);

// --- executar comandos ---
let r = T.executarComandoTreino(null, T.intencaoTreinoSemanal('monta um treino para perder peso'));
assert.strictEqual(r.ok, true);
assert.strictEqual(r.abrir, true);
assert.strictEqual(r.plano.dias.filter((d) => !d.descanso).length, 3);
r = T.executarComandoTreino(r.plano, T.intencaoTreinoSemanal('muda o treino de quarta para 19 horas'));
assert.strictEqual(r.ok, true);
assert.strictEqual(r.plano.dias.find((d) => d.dia === 'quarta').horario, '19:00');
r = T.executarComandoTreino(r.plano, T.intencaoTreinoSemanal('aumenta o intervalo para 60 segundos'));
assert.strictEqual(r.ok, true);
assert.ok(r.plano.dias.filter((d) => !d.descanso).every((d) => d.intervalo === 60));
r = T.executarComandoTreino(r.plano, T.intencaoTreinoSemanal('sugere outro exercício para sexta'));
assert.strictEqual(r.ok, true);
r = T.executarComandoTreino(r.plano, T.intencaoTreinoSemanal('tira a flexão de sexta'));
assert.strictEqual(r.ok, true);
const antesRemocao = r.plano.dias.find((d) => d.dia === 'sexta').exercicios.length;
r = T.executarComandoTreino(r.plano, T.intencaoTreinoSemanal('analisa meu treino'));
assert.strictEqual(r.ok, true);
assert.ok(r.mensagem.includes('Análise local'));
r = T.executarComandoTreino(r.plano, T.intencaoTreinoSemanal('monta um treino inspirado no meu treino'));
assert.strictEqual(r.ok, true);
assert.ok(r.plano.anterior);
r = T.executarComandoTreino(null, T.intencaoTreinoSemanal('monta um treino inspirado no meu treino'));
assert.strictEqual(r.ok, false);
r = T.executarComandoTreino(T.planoVazio(), T.intencaoTreinoSemanal('tira a flexão de sexta'));
assert.strictEqual(r.ok, false);
assert.ok(antesRemocao >= 0);

console.log('ok treino semanal P10: montar, editar, remover, sugerir, analisar, inspirado e voz');

// --- P11: cobertura ampliada do treino semanal ---
const FRASES_TREINO_P11 = [
  'monta um treino para perder peso', 'quero treinos dedicados para calistenia',
  'monta meu treino', 'meus treinos', 'abre a aba de treinos', 'abre treinos',
  'analisa meu treino', 'monta um treino inspirado no meu treino',
  'muda o treino de quarta para 19 horas', 'muda o treino de sábado para 8h30',
  'aumenta o intervalo para 60 segundos', 'sugere outro exercício para sexta',
  'sugere outro treino para quinta', 'tira a flexão de sexta', 'JARVIS, monta meu treino'
];
FRASES_TREINO_P11.forEach((frase) => {
  assert.ok(T.intencaoTreinoSemanal(frase), 'frase de treino não reconhecida: ' + frase);
});
assert.strictEqual(T.intencaoTreinoSemanal(''), null);
assert.strictEqual(T.intencaoTreinoSemanal(null), null);
assert.strictEqual(T.intencaoTreinoSemanal('modo academia'), null);
assert.strictEqual(T.intencaoTreinoSemanal('treino de costas'), null);
assert.strictEqual(T.intencaoTreinoSemanal('qual o exercício atual'), null);
assert.strictEqual(T.intencaoTreinoSemanal('parar treino'), null);
const baseP11 = T.montarTreinoSemanal('ganhar massa');
assert.strictEqual(T.removerExercicio(baseP11, 'segunda', 99).dias.length, 7);
assert.strictEqual(T.removerExercicio(baseP11, 'segunda', -1).dias.find((d) => d.dia === 'segunda').exercicios.length,
  baseP11.dias.find((d) => d.dia === 'segunda').exercicios.length);
assert.strictEqual(T.sugerirOutroExercicio(baseP11, 'segunda', 99).dias.find((d) => d.dia === 'segunda').exercicios[0].id,
  baseP11.dias.find((d) => d.dia === 'segunda').exercicios[0].id);
assert.strictEqual(T.adicionarExercicio(baseP11, 'segunda', 'nao-existe').dias.find((d) => d.dia === 'segunda').exercicios.length,
  baseP11.dias.find((d) => d.dia === 'segunda').exercicios.length);
assert.strictEqual(T.editarDia(baseP11, 'segunda', { intervalo: 9999 }).dias.find((d) => d.dia === 'segunda').intervalo, 600);
assert.strictEqual(T.editarDia(baseP11, 'segunda', { horario: 'hora errada' }).dias.find((d) => d.dia === 'segunda').horario, '07:00');
assert.strictEqual(baseP11.dias.find((d) => d.dia === 'segunda').intervalo, 60);
const analiseBaseP11 = T.analisarTreino(baseP11);
assert.ok(analiseBaseP11.pontos.length > 0);
assert.ok(Array.isArray(analiseBaseP11.sugestoes));
assert.ok(T.analisarTreino(T.montarTreinoSemanal('perder peso')).sugestoes.length > 0);
assert.ok(T.analisarTreino(T.planoVazio()).resumo.includes('Ainda não há'));
assert.strictEqual(T.voltarTreinoAnterior(null), null);
const inspP11 = T.montarTreinoInspirado(baseP11);
assert.ok(inspP11.anterior && inspP11.anterior.anterior === null);
assert.strictEqual(inspP11.origem, 'inspirado');
assert.ok(T.trechosTreino(inspP11).includes('Treino de ganhar massa'));
assert.ok(T.trechosTreino(T.planoVazio()).includes('nenhum dia definido'));
console.log('ok treino semanal P11: cobertura ampliada e frases compartilhadas');

// --- P12: treino/sessão de hoje ligado ao dia da semana do plano ---
const SEG = new Date(2026, 0, 5); // 05/01/2026 é segunda
const TER = new Date(2026, 0, 6);
const QUA = new Date(2026, 0, 7);
const DOM = new Date(2026, 0, 4);
const ACAD12 = require('../academia.js');
assert.strictEqual(T.diaDaSemana(SEG), 'segunda');
assert.strictEqual(T.diaDaSemana(TER), 'terca');
assert.strictEqual(T.diaDaSemana(QUA), 'quarta');
assert.strictEqual(T.diaDaSemana(DOM), 'domingo');
assert.strictEqual(T.diaDeHoje(calistenia, SEG), 'segunda');
const hojeSeg = T.treinoDeHoje(calistenia, SEG);
assert.strictEqual(hojeSeg.descanso, false);
assert.strictEqual(hojeSeg.dia, 'segunda');
assert.strictEqual(hojeSeg.rotulo, 'Segunda');
assert.strictEqual(hojeSeg.nome, 'Calistenia A — empurrar');
assert.strictEqual(hojeSeg.horario, '07:00');
assert.strictEqual(hojeSeg.trocado, false);
assert.ok(hojeSeg.mensagem.indexOf('Treino de hoje (Segunda)') === 0);
const hojeDom = T.treinoDeHoje(calistenia, DOM);
assert.strictEqual(hojeDom.descanso, true);
assert.ok(hojeDom.mensagem.includes('Hoje (Domingo) é dia de descanso no seu treino semanal.'));
assert.ok(hojeDom.mensagem.includes('Próximo treino: Segunda (Calistenia A — empurrar) às 07:00.'));
assert.ok(hojeDom.proximo && hojeDom.proximo.dia === 'segunda');
const hojeTer = T.treinoDeHoje(calistenia, TER);
assert.ok(hojeTer.descanso && hojeTer.mensagem.includes('Próximo treino: Quarta (Calistenia B — puxar)'));
assert.strictEqual(T.treinoDeHoje(null, SEG), null);
assert.strictEqual(T.treinoDeHoje(T.planoVazio(), SEG), null);
const sessaoSeg = T.criarSessaoDoDia(calistenia, 'segunda');
assert.ok(sessaoSeg && sessaoSeg.ok);
assert.strictEqual(sessaoSeg.origem, 'semanal');
assert.strictEqual(sessaoSeg.treino, 'Calistenia A — empurrar');
assert.strictEqual(sessaoSeg.indice, 0);
assert.strictEqual(sessaoSeg.exercicios.length, hojeSeg.exercicios.length);
assert.ok(sessaoSeg.exercicios.every((e) => e.comoFazer.length > 0));
assert.ok(ACAD12.fraseSessao(sessaoSeg).indexOf('Treino da semana: Calistenia A — empurrar. Exercício 1 de ') === 0);
assert.strictEqual(T.criarSessaoDoDia(calistenia, 'domingo'), null);
assert.strictEqual(T.criarSessaoDoDia(calistenia, 'inexistente'), null);
assert.strictEqual(T.criarSessaoDoDia(null, 'segunda'), null);
const trocado12 = T.definirDiaDeHoje(calistenia, 'sexta', SEG);
assert.strictEqual(trocado12.hojeDia, 'sexta');
assert.strictEqual(trocado12.hojeData, '2026-01-05');
assert.strictEqual(T.treinoDeHoje(trocado12, SEG).dia, 'sexta');
assert.strictEqual(T.treinoDeHoje(trocado12, SEG).trocado, true);
assert.strictEqual(T.treinoDeHoje(trocado12, QUA).dia, 'quarta');
assert.strictEqual(T.definirDiaDeHoje(calistenia, 'inexistente', SEG).hojeDia, '');
const r12a = T.trocarTreinoDeHoje(calistenia, 'sexta', SEG);
assert.strictEqual(r12a.ok, true);
assert.strictEqual(r12a.plano.hojeDia, 'sexta');
assert.strictEqual(r12a.mensagem, 'Treino de hoje trocado para Sexta: Calistenia C — pernas, às 07:00.');
assert.strictEqual(T.trocarTreinoDeHoje(calistenia, 'domingo', SEG).ok, false);
assert.strictEqual(T.trocarTreinoDeHoje(calistenia, 'domingo', SEG).mensagem,
  'Domingo é dia de descanso no seu treino semanal.');
assert.strictEqual(T.trocarTreinoDeHoje(calistenia, 'inexistente', SEG).mensagem,
  'Não encontrei esse dia no treino.');
assert.strictEqual(T.trocarTreinoDeHoje(null, 'sexta', SEG).mensagem,
  'Monte um treino semanal primeiro para escolher o treino de hoje.');
const FRASES_HOJE_P12 = [
  'treino de hoje', 'qual o treino de hoje', 'o que eu treino hoje', 'abre o treino de hoje',
  'troca o treino de hoje para quinta', 'muda a sessão de hoje para sexta',
  'troca o treino de hoje para segunda'
];
FRASES_HOJE_P12.forEach((frase) => {
  assert.ok(T.intencaoTreinoSemanal(frase), 'frase do treino de hoje não reconhecida: ' + frase);
});
assert.strictEqual(T.intencaoTreinoSemanal('treino de hoje').acao, 'hoje');
assert.strictEqual(T.intencaoTreinoSemanal('qual o treino de hoje').acao, 'hoje');
assert.strictEqual(T.intencaoTreinoSemanal('o que eu treino hoje').acao, 'hoje');
assert.strictEqual(T.intencaoTreinoSemanal('abre o treino de hoje').acao, 'hoje');
assert.deepStrictEqual(T.intencaoTreinoSemanal('troca o treino de hoje para quinta'), { acao: 'trocarHoje', dia: 'quinta' });
assert.deepStrictEqual(T.intencaoTreinoSemanal('muda a sessão de hoje para sexta'), { acao: 'trocarHoje', dia: 'sexta' });
assert.deepStrictEqual(T.intencaoTreinoSemanal('troca o treino de hoje para segunda'), { acao: 'trocarHoje', dia: 'segunda' });
assert.strictEqual(T.intencaoTreinoSemanal('treino de peito'), null);
assert.strictEqual(T.intencaoTreinoSemanal('próximo exercício'), null);
assert.strictEqual(T.intencaoTreinoSemanal('modo academia'), null);
assert.strictEqual(T.intencaoTreinoSemanal('parar treino'), null);
assert.strictEqual(T.intencaoTreinoSemanal('qual o exercício atual'), null);
assert.strictEqual(T.intencaoTreinoSemanal('o que faço agora'), null);
assert.strictEqual(T.intencaoTreinoSemanal('bom dia'), null);
assert.strictEqual(T.intencaoTreinoSemanal(''), null);
assert.strictEqual(T.intencaoTreinoSemanal(null), null);
let r12 = T.executarComandoTreino(calistenia, T.intencaoTreinoSemanal('treino de hoje'), SEG);
assert.strictEqual(r12.ok, true);
assert.strictEqual(r12.abrir, true);
assert.ok(r12.sessao && r12.sessao.origem === 'semanal');
assert.ok(r12.mensagem.includes('Treino de hoje (Segunda)'));
r12 = T.executarComandoTreino(calistenia, T.intencaoTreinoSemanal('treino de hoje'), DOM);
assert.strictEqual(r12.ok, true);
assert.strictEqual(r12.descanso, true);
assert.strictEqual(r12.sessao, null);
assert.ok(r12.mensagem.includes('descanso'));
r12 = T.executarComandoTreino(T.planoVazio(), T.intencaoTreinoSemanal('treino de hoje'), SEG);
assert.strictEqual(r12.ok, false);
assert.strictEqual(r12.mensagem, 'Monte um treino semanal primeiro para eu ver o treino de hoje.');
r12 = T.executarComandoTreino(calistenia, T.intencaoTreinoSemanal('troca o treino de hoje para quinta'), SEG);
assert.strictEqual(r12.ok, false);
assert.strictEqual(r12.mensagem, 'Quinta é dia de descanso no seu treino semanal.');
r12 = T.executarComandoTreino(calistenia, T.intencaoTreinoSemanal('troca o treino de hoje para sexta'), SEG);
assert.strictEqual(r12.ok, true);
assert.strictEqual(r12.plano.hojeDia, 'sexta');
assert.strictEqual(r12.plano.hojeData, '2026-01-05');
assert.ok(r12.mensagem.includes('Treino de hoje trocado para Sexta'));
r12 = T.executarComandoTreino(null, T.intencaoTreinoSemanal('troca o treino de hoje para sexta'), SEG);
assert.strictEqual(r12.ok, false);
console.log('ok treino semanal P12: treino de hoje, troca pelo dia da semana e sessão da Academia');

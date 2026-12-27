'use strict';
/* Digest noturno de memória: janela do dia, fatos revisáveis, dedupe e limite. */
const D = require('../digest_memoria.js');

let falhas = 0, total = 0;
function ok(nome, cond, det) {
  total++;
  if (cond) console.log('OK: ' + nome);
  else { falhas++; console.log('FALHA: ' + nome + (det !== undefined ? ' -> ' + JSON.stringify(det) : '')); }
}

const ONTEM = new Date(2026, 11, 26, 22, 0, 0).getTime();
const HOJE_INI = new Date(2026, 11, 27, 0, 0, 0).getTime();
const AGORA = new Date(2026, 11, 27, 23, 40, 0).getTime();
function troca(em, pergunta, resposta) {
  return { em: em, pergunta: pergunta, resposta: resposta || 'ok' };
}

/* 1. Extração de fatos. */
ok('extrai gosto em primeira pessoa', D.extrairFatos('Eu gosto de café sem açúcar').join() === 'gosto de café sem açúcar', D.extrairFatos('Eu gosto de café sem açúcar'));
ok('extrai preferência', D.extrairFatos('prefiro trabalhar de manhã').join() === 'prefiro trabalhar de manhã');
ok('extrai morada', D.extrairFatos('moro em Recife').join() === 'moro em Recife');
ok('extrai trabalho', D.extrairFatos('trabalho como eletricista').join() === 'trabalho como eletricista');
ok('extrai nome', D.extrairFatos('meu nome é Ana').join() === 'nome é Ana', D.extrairFatos('meu nome é Ana'));
ok('extrai estudo', D.extrairFatos('estudo engenharia elétrica').join() === 'estudo engenharia elétrica');
ok('extrai posse', D.extrairFatos('tenho um cachorro chamado Rex').join() === 'tenho um cachorro chamado Rex');
ok('remove chamado Jarvis antes', D.extrairFatos('Jarvis, eu prefiro chá').join() === 'prefiro chá', D.extrairFatos('Jarvis, eu prefiro chá'));
ok('ignora pergunta', D.extrairFatos('eu gosto de pizza?').length === 0);
ok('ignora ordem', D.extrairFatos('abra o app').length === 0);
ok('ignora terceiro', D.extrairFatos('ele gosta de futebol').length === 0);
ok('ignora dado sensível', D.extrairFatos('minha senha é 1234').length === 0);
ok('ignora token', D.extrairFatos('gosto de token').length === 0);
ok('ignora texto vazio', D.extrairFatos('   ').length === 0);
ok('ignora texto curto', D.extrairFatos('oi').length === 0);
ok('ignora texto nulo', D.extrairFatos(null).length === 0);

/* 2. Janela do dia e ordenação. */
const trocas = [
  troca(ONTEM, 'Eu gosto de café'),
  troca(new Date(2026, 11, 27, 9, 0).getTime(), 'Eu moro em Recife'),
  troca(new Date(2026, 11, 27, 10, 0).getTime(), 'O que é um capacitor?'),
  troca(new Date(2026, 11, 27, 11, 0).getTime(), 'Eu prefiro chá gelado'),
  troca(new Date(2026, 11, 27, 12, 0).getTime(), 'Eu prefiro cha gelado'),
  troca(AGORA + 60000, 'Eu estudo física'),
  troca(new Date(2026, 11, 27, 13, 0).getTime(), '   '),
  { em: 'data-ruim', pergunta: 'Eu gosto de praia' }
];
const antes = JSON.stringify(trocas);
const d = D.montarDigest(trocas, { agora: AGORA });
ok('digest ok', d.ok === true && d.dia === '2026-12-27', d);
ok('ignora fato de ontem', !d.fatos.some((f) => /café/.test(f.texto)), d.fatos);
ok('inclui fatos de hoje em ordem de horário', d.fatos.map((f) => f.chave).join('|') === 'moro em recife|prefiro cha gelado', d.fatos.map((f) => f.chave));
ok('remove duplicado sem acento/caixa', d.fatos.filter((f) => /cha gelado/.test(f.chave)).length === 1);
ok('turno vazio não conta como analisado', d.analisadas === 4 && d.ignoradas === 2, { a: d.analisadas, i: d.ignoradas });
ok('não inclui fato depois de agora', !d.fatos.some((f) => /fisica/.test(f.chave)));
ok('turno sem data válida é ignorado', d.fatos.length === 2);
ok('fatos têm id, chave, data e origem', d.fatos.every((f) => /^dg-[0-9a-f]{8}$/.test(f.id) && f.chave && typeof f.em === 'number' && f.origem === 'conversa'), d.fatos);
ok('resumo diz para revisar e que nada foi gravado', /2 fato\(s\) para revisar/.test(d.resumo) && /Nada foi gravado/.test(d.resumo), d.resumo);
ok('texto do digest numera os fatos', /1\. moro em Recife/.test(D.textoDoDigest(d)) && /2\. prefiro chá gelado/.test(D.textoDoDigest(d)), D.textoDoDigest(d));
ok('lista recebida não é modificada', JSON.stringify(trocas) === antes);

/* 3. Janela explícita e limite. */
const dOntem = D.montarDigest(trocas, { agora: AGORA, inicio: ONTEM });
ok('início explícito inclui ontem', dOntem.fatos.some((f) => /café/.test(f.texto)), dOntem.fatos);
ok('início explícito muda o dia só pelo agora', dOntem.dia === '2026-12-27');

const muitas = [];
for (let i = 0; i < 8; i++) {
  muitas.push(troca(HOJE_INI + (i + 1) * 60000, 'eu gosto de sabor' + String.fromCharCode(97 + i)));
}
const dLim = D.montarDigest(muitas, { agora: AGORA });
ok('no máximo 5 fatos', dLim.fatos.length === 5 && D.MAX_FATOS === 5, dLim.fatos.length);
ok('limite 2 devolve 2', D.montarDigest(muitas, { agora: AGORA, limite: 2 }).fatos.length === 2);
ok('limite 9 não passa de 5', D.montarDigest(muitas, { agora: AGORA, limite: 9 }).fatos.length === 5);
ok('limite zero cai no padrão 5', D.montarDigest(muitas, { agora: AGORA, limite: 0 }).fatos.length === 5);
const primeiros = D.montarDigest(muitas, { agora: AGORA });
ok('ordem é a da conversa, não a de chegada', primeiros.fatos[0].texto === 'gosto de sabora' && primeiros.fatos[4].texto === 'gosto de sabore', primeiros.fatos.map((f) => f.texto));

/* 4. Sem fatos, entradas alternativas e erros. */
const vazio = D.montarDigest([troca(HOJE_INI + 1000, 'Oi, tudo bem?')], { agora: AGORA });
ok('sem fatos devolve lista vazia e resumo honesto', vazio.ok === true && vazio.fatos.length === 0 && /nenhum fato novo/.test(vazio.resumo), vazio.resumo);
ok('texto do digest vazio sem fatos', D.textoDoDigest(vazio) === '');
const alternativo = D.montarDigest([{ em: AGORA - 1000, texto: 'eu gosto de música' }], { agora: AGORA });
ok('aceita campo texto quando não há pergunta', alternativo.fatos.length === 1 && /música/.test(alternativo.fatos[0].texto), alternativo.fatos);
ok('aceita data ISO', D.montarDigest([{ em: '2026-12-27T12:00:00', pergunta: 'eu gosto de chá' }], { agora: AGORA }).fatos.length === 1);
ok('troca nula é ignorada', D.montarDigest([null, troca(AGORA - 1000, 'eu gosto de filme')], { agora: AGORA }).fatos.length === 1);

ok('trocas não lista devolve erro', D.montarDigest(null, { agora: AGORA }).ok === false && D.montarDigest(null, { agora: AGORA }).codigo === 'trocas');
ok('agora inválido devolve erro', D.montarDigest([], { agora: 'ontem' }).codigo === 'opcoes');
ok('início inválido devolve erro', D.montarDigest([], { agora: AGORA, inicio: 'x' }).codigo === 'opcoes');
ok('início depois de agora devolve erro', D.montarDigest([], { agora: AGORA, inicio: AGORA + 1000 }).codigo === 'opcoes');
ok('erro devolve estrutura vazia', D.montarDigest('x').fatos.length === 0 && D.montarDigest('x').resumo === '');
ok('texto do digest tolera nulo', D.textoDoDigest(null) === '');

/* 5. Aceitar e recusar fatos do digest (puro, sem gravar no cofre). */
const base = D.montarDigest(trocas, { agora: AGORA });
const antesBase = JSON.stringify(base);
const alvoAceitar = base.fatos[0];
const alvoPref = base.fatos[1];

const aceito = D.aceitarFatoDoDigest(base, alvoAceitar.id, { agora: AGORA });
ok('aceitar devolve ok e ação aceitar', aceito.ok === true && aceito.acao === 'aceitar' && aceito.codigo === '', aceito);
ok('aceitar devolve o fato certo', aceito.fato && aceito.fato.id === alvoAceitar.id && aceito.fato.texto === alvoAceitar.texto, aceito.fato);
ok('aceitar gera nota pronta para o cofre', aceito.nota && /^mem-[0-9a-f]{8}$/.test(aceito.nota.id), aceito.nota && aceito.nota.id);
ok('nota usa o texto do fato como texto e título', aceito.nota.texto === 'moro em Recife' && aceito.nota.titulo === 'moro em Recife', aceito.nota);
ok('fato de morada vai para contextos', aceito.nota.tema === 'contextos' && aceito.nota.tags.join() === 'digest,contextos', aceito.nota);
ok('nota aceita tem importância 1 e origem painel', aceito.nota.importancia === 1 && aceito.nota.origem === 'painel', aceito.nota);
ok('motivo diz pronto para gravar, sem gravar aqui', /pronto para gravar no cofre/.test(aceito.motivo) && /nada foi gravado aqui/.test(aceito.motivo), aceito.motivo);
ok('aceitar não modifica o digest original', JSON.stringify(base) === antesBase && base.fatos.length === 2, base.fatos);
ok('restantes excluem o fato aceito', aceito.fatosRestantes.length === 1 && aceito.fatosRestantes[0].id === alvoPref.id, aceito.fatosRestantes);
ok('digestRestante tem resumo atualizado', aceito.digestRestante && aceito.digestRestante.fatos.length === 1 && /1 fato\(s\) para revisar/.test(aceito.digestRestante.resumo), aceito.digestRestante && aceito.digestRestante.resumo);
ok('texto do digest restante cita o fato que ficou', /prefiro chá gelado/.test(D.textoDoDigest(aceito.digestRestante)) && !/moro em Recife/.test(D.textoDoDigest(aceito.digestRestante)));

const aceitoPref = D.aceitarFatoDoDigest(base, alvoPref.id, { agora: AGORA });
ok('fato de preferência vai para preferencias', aceitoPref.ok && aceitoPref.nota.tema === 'preferencias' && aceitoPref.nota.tags.join() === 'digest,preferencias', aceitoPref.nota);
const aceitoIndice = D.aceitarFatoDoDigest(base, 1, { agora: AGORA });
ok('aceitar aceita índice 0 em diante', aceitoIndice.ok && aceitoIndice.fato.id === alvoPref.id && aceitoIndice.nota.texto === 'prefiro chá gelado', aceitoIndice.fato);
const idRepetido = D.aceitarFatoDoDigest(base, alvoAceitar.id, { agora: AGORA }).nota.id;
ok('id da nota é determinístico para o mesmo fato', idRepetido === aceito.nota.id, idRepetido);

const recusado = D.recusarFatoDoDigest(base, alvoAceitar.id);
ok('recusar devolve ok e ação recusar', recusado.ok === true && recusado.acao === 'recusar' && recusado.nota === null, recusado);
ok('recusar não gera nota e diz que não será guardado', recusado.nota === null && /não será guardado na memória/.test(recusado.motivo), recusado.motivo);
ok('recusar também atualiza os restantes', recusado.fatosRestantes.length === 1 && recusado.digestRestante.fatos[0].id === alvoPref.id);
ok('recusar não modifica o digest original', JSON.stringify(base) === antesBase);
const recusadoIndice = D.recusarFatoDoDigest(base, 0);
ok('recusar aceita índice', recusadoIndice.ok && recusadoIndice.fato.id === alvoAceitar.id);

const sequencia1 = D.aceitarFatoDoDigest(base, alvoAceitar.id, { agora: AGORA });
const sequencia2 = D.aceitarFatoDoDigest(sequencia1.digestRestante, alvoPref.id, { agora: AGORA });
ok('sequência aceita os dois fatos e zera restantes', sequencia2.ok && sequencia2.fatosRestantes.length === 0 && /nenhum fato novo/.test(sequencia2.digestRestante.resumo), sequencia2.digestRestante && sequencia2.digestRestante.resumo);
ok('aceitar de novo no digest restante não encontra o fato', D.aceitarFatoDoDigest(sequencia2.digestRestante, alvoAceitar.id).codigo === 'nao-encontrado' && D.aceitarFatoDoDigest(sequencia2.digestRestante, alvoAceitar.id).ok === false);
ok('texto do digest restante vazio fica vazio', D.textoDoDigest(sequencia2.digestRestante) === '');

const aliasGuardar = D.decidirFatoDoDigest(base, 'guardar', alvoAceitar.id, { agora: AGORA });
ok('ação guardar é alias de aceitar', aliasGuardar.ok && aliasGuardar.acao === 'aceitar', aliasGuardar);
const aliasIgnorar = D.decidirFatoDoDigest(base, 'ignorar', alvoAceitar.id);
ok('ação ignorar é alias de recusar', aliasIgnorar.ok && aliasIgnorar.acao === 'recusar', aliasIgnorar);
const acaoRuim = D.decidirFatoDoDigest(base, 'talvez', alvoAceitar.id);
ok('ação inválida devolve erro acao', acaoRuim.ok === false && acaoRuim.codigo === 'acao' && /Decisão inválida/.test(acaoRuim.erro), acaoRuim);
const acaoVazia = D.decidirFatoDoDigest(base, null, alvoAceitar.id);
ok('ação vazia devolve erro acao', acaoVazia.ok === false && acaoVazia.codigo === 'acao');

ok('digest nulo devolve erro digest', D.aceitarFatoDoDigest(null, 0).codigo === 'digest' && D.aceitarFatoDoDigest(null, 0).nota === null);
ok('digest com ok falso devolve erro digest', D.aceitarFatoDoDigest({ ok: false, fatos: [] }, 0).codigo === 'digest');
ok('digest sem lista de fatos devolve erro digest', D.recusarFatoDoDigest({ ok: true }, 0).codigo === 'digest');
ok('erro de decisão devolve estrutura vazia', (() => { const e = D.aceitarFatoDoDigest(null, 0); return Array.isArray(e.fatosRestantes) && e.fatosRestantes.length === 0 && e.digestRestante === null; })());
ok('alvo nulo não encontra fato', D.aceitarFatoDoDigest(base, null).codigo === 'nao-encontrado');
ok('id inexistente não encontra fato', D.aceitarFatoDoDigest(base, 'dg-inexistente').codigo === 'nao-encontrado');
ok('índice negativo não encontra fato', D.aceitarFatoDoDigest(base, -1).codigo === 'nao-encontrado');
ok('índice fora da lista não encontra fato', D.aceitarFatoDoDigest(base, 99).codigo === 'nao-encontrado');
ok('índice fracionário não encontra fato', D.aceitarFatoDoDigest(base, 1.5).codigo === 'nao-encontrado');
ok('id com espaço nas pontas é aceito', D.aceitarFatoDoDigest(base, ' ' + alvoAceitar.id + ' ', { agora: AGORA }).ok === true);

const forjadoSensivel = { ok: true, dia: '2026-12-27', fatos: [{ id: 'dg-00000001', texto: 'minha senha é 1234', chave: 'minha senha e 1234' }] };
const sensivel = D.aceitarFatoDoDigest(forjadoSensivel, 'dg-00000001');
ok('aceitar fato sensível é bloqueado', sensivel.ok === false && sensivel.codigo === 'sensivel' && sensivel.nota === null, sensivel);
ok('recusar fato sensível ainda é permitido', D.recusarFatoDoDigest(forjadoSensivel, 'dg-00000001').ok === true);
const forjadoCurto = { ok: true, dia: '2026-12-27', fatos: [{ id: 'dg-00000002', texto: '  ', chave: '' }] };
ok('fato vazio é recusado ao aceitar, mas pode ser recusado', D.aceitarFatoDoDigest(forjadoCurto, 0).codigo === 'fato' && D.recusarFatoDoDigest(forjadoCurto, 0).ok === true);
const forjadoLongo = { ok: true, dia: '2026-12-27', fatos: [{ id: 'dg-00000003', texto: 'gosto de ' + 'a'.repeat(200), chave: '' }] };
const notaLonga = D.aceitarFatoDoDigest(forjadoLongo, 0, { agora: AGORA });
ok('título da nota é cortado em 80 caracteres', notaLonga.ok && notaLonga.nota.titulo.length === 80 && /^mem-[0-9a-f]{8}$/.test(notaLonga.nota.id), notaLonga.nota && [notaLonga.nota.titulo.length, notaLonga.nota.id]);
ok('texto com tags é limpo na nota', D.aceitarFatoDoDigest({ ok: true, dia: '2026-12-27', fatos: [{ id: 'dg-00000004', texto: 'gosto de <b>café</b>', chave: 'gosto de b cafe b' }] }, 0).ok === false || D.aceitarFatoDoDigest({ ok: true, dia: '2026-12-27', fatos: [{ id: 'dg-00000004', texto: 'gosto de <b>café</b>', chave: 'gosto de b cafe b' }] }, 0).nota.texto.indexOf('<') < 0);

const imp3 = D.aceitarFatoDoDigest(base, alvoAceitar.id, { agora: AGORA, importancia: 3 });
ok('importância pode ser definida', imp3.nota.importancia === 3, imp3.nota.importancia);
const imp9 = D.aceitarFatoDoDigest(base, alvoAceitar.id, { agora: AGORA, importancia: 9 });
ok('importância acima de 3 é limitada', imp9.nota.importancia === 3, imp9.nota.importancia);
const impNeg = D.aceitarFatoDoDigest(base, alvoAceitar.id, { agora: AGORA, importancia: -2 });
ok('importância negativa vira 0', impNeg.nota.importancia === 0, impNeg.nota.importancia);
const impRuim = D.aceitarFatoDoDigest(base, alvoAceitar.id, { agora: AGORA, importancia: 'x' });
ok('importância inválida cai em 1', impRuim.nota.importancia === 1, impRuim.nota.importancia);
const origemVoz = D.aceitarFatoDoDigest(base, alvoAceitar.id, { agora: AGORA, origem: 'voz' });
ok('origem voz é respeitada', origemVoz.nota.origem === 'voz', origemVoz.nota.origem);
const origemRuim = D.aceitarFatoDoDigest(base, alvoAceitar.id, { agora: AGORA, origem: 'outra' });
ok('origem desconhecida vira painel', origemRuim.nota.origem === 'painel', origemRuim.nota.origem);
const agoraRuim = D.aceitarFatoDoDigest(base, alvoAceitar.id, { agora: 'ontem' });
ok('agora inválido devolve erro opcoes', agoraRuim.ok === false && agoraRuim.codigo === 'opcoes', agoraRuim);

ok('temaDoFato classifica gosto e preferência', D.temaDoFato('gosto de café') === 'preferencias' && D.temaDoFato('prefiro chá') === 'preferencias');
ok('temaDoFato classifica projeto e empresa', D.temaDoFato('tenho um projeto novo') === 'projetos' && D.temaDoFato('minha empresa') === 'projetos');
ok('temaDoFato classifica rotina', D.temaDoFato('minha rotina de manhã') === 'rotinas');
ok('temaDoFato cai em contextos', D.temaDoFato('moro em Recife') === 'contextos' && D.temaDoFato(null) === 'contextos');
ok('temas da nota são aceitos pelo cofre do PC e do celular', D.TEMAS_NOTA.join() === 'contextos,preferencias,projetos,rotinas');

if (falhas) { console.log('\n' + falhas + ' falha(s).'); process.exit(1); }
console.log('\nDigest noturno de memória: ' + total + ' verificações aprovadas.');

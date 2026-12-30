'use strict';
const assert = require('assert');
const M = require('../modos_chat.js');

// --- catálogo de modos ---
const modos = M.listarModos();
assert.strictEqual(modos.length, 5);
assert.deepStrictEqual(modos.map((m) => m.id), ['normal', 'estudo', 'personal', 'enem', 'investimento']);
assert.strictEqual(M.MODO_PADRAO, 'normal');
assert.strictEqual(M.normalizarModo(null), 'normal');
assert.strictEqual(M.normalizarModo(''), 'normal');
assert.strictEqual(M.normalizarModo('inexistente'), 'normal');
assert.strictEqual(M.normalizarModo('academia'), 'personal');
assert.strictEqual(M.normalizarModo('PERSONAL'), 'personal');
assert.strictEqual(M.modoValido('enem'), true);
assert.strictEqual(M.modoValido('xyz'), false);
assert.strictEqual(M.nomeModo('investimento'), 'Investimento');

// --- sugestões por modo ---
assert.ok(M.sugestoesModo('normal').includes('Bom dia'));
assert.ok(M.sugestoesModo('personal').some((s) => s.includes('calistenia')));
assert.ok(M.sugestoesModo('enem').some((s) => s.includes('redação')));
assert.ok(M.sugestoesModo('estudo').some((s) => s.includes('explique')));
assert.ok(M.sugestoesModo('investimento').some((s) => s.includes('renda fixa')));
const copia = M.sugestoesModo('normal');
copia.push('x');
assert.ok(!M.sugestoesModo('normal').includes('x'), 'sugestões não podem vazar do catálogo');

// --- detecção de assunto ---
assert.strictEqual(M.detectarModoPorAssunto('treino de peito'), 'personal');
assert.strictEqual(M.detectarModoPorAssunto('quero treinos dedicados para calistenia'), 'personal');
assert.strictEqual(M.detectarModoPorAssunto('meu foco é perder peso'), 'personal');
assert.strictEqual(M.detectarModoPorAssunto('qual a nota do ENEM?'), 'enem');
assert.strictEqual(M.detectarModoPorAssunto('corrija minha redação do ENEM'), 'enem');
assert.strictEqual(M.detectarModoPorAssunto('explique renda fixa e renda variável'), 'investimento');
assert.strictEqual(M.detectarModoPorAssunto('o que é CDB?'), 'investimento');
assert.strictEqual(M.detectarModoPorAssunto('me explique fotossíntese'), 'estudo');
assert.strictEqual(M.detectarModoPorAssunto('qual é a capital da França?'), '');
assert.strictEqual(M.detectarModoPorAssunto(''), '');

// --- aviso de troca ---
assert.strictEqual(M.mensagemTrocaModo('personal'), 'Modo Personal ativado porque o assunto é academia.');
assert.ok(M.mensagemTrocaModo('enem').includes('ENEM'));
assert.ok(M.mensagemTrocaModo('desconhecido').includes('Normal'));

console.log('ok modos: catálogo, sugestões, detecção de assunto e aviso de troca');

// --- P9: postura de conversa, intenção de troca e resposta local ---
assert.ok(M.instrucaoModo('estudo').includes('professor'));
assert.ok(M.instrucaoModo('enem').includes('ENEM'));
assert.ok(M.instrucaoModo('investimento').includes('educador financeiro'));
assert.ok(M.instrucaoModo('investimento').includes('Nunca prometa rendimento'));
assert.ok(M.instrucaoModo('personal').includes('treinador'));
assert.strictEqual(M.instrucaoModo('normal'), '');
assert.strictEqual(M.instrucaoModo('desconhecido'), '');

assert.deepStrictEqual(M.intencaoModoChat('modo estudo'), { acao: 'modo', modo: 'estudo', ligada: true });
assert.deepStrictEqual(M.intencaoModoChat('Jarvis, coloca o modo Personal'), { acao: 'modo', modo: 'personal', ligada: true });
assert.deepStrictEqual(M.intencaoModoChat('muda para o modo ENEM'), { acao: 'modo', modo: 'enem', ligada: true });
assert.deepStrictEqual(M.intencaoModoChat('modo investimentos'), { acao: 'modo', modo: 'investimento', ligada: true });
assert.deepStrictEqual(M.intencaoModoChat('volta para o normal'), { acao: 'modo', modo: 'normal', ligada: true });
assert.deepStrictEqual(M.intencaoModoChat('sair do modo'), { acao: 'modo', modo: 'normal', ligada: true });
assert.deepStrictEqual(M.intencaoModoChat('desliga a troca automática de modo'), { acao: 'auto', modo: '', ligada: false });
assert.deepStrictEqual(M.intencaoModoChat('liga a troca automática de modo'), { acao: 'auto', modo: '', ligada: true });
assert.strictEqual(M.intencaoModoChat('modo academia'), null, 'modo academia deve continuar abrindo a tela do Academia');
assert.strictEqual(M.intencaoModoChat('que horas são?'), null);

assert.ok(M.respostaLocalModo('estudo', 'x').includes('Modo Estudo ativo') && M.respostaLocalModo('estudo', 'x').includes('provedor'));
assert.ok(M.respostaLocalModo('enem', 'x').includes('Modo ENEM ativo'));
assert.ok(M.respostaLocalModo('investimento', 'x').includes('risco'));
assert.ok(M.respostaLocalModo('personal', 'x').includes('Modo Personal ativo'));
assert.strictEqual(M.respostaLocalModo('normal', 'x'), '');
assert.ok(M.descricaoModo('estudo').includes('ensina'));

console.log('ok modos P9: postura, intenção de troca e resposta local');

// --- P11: cobertura ampliada dos modos ---
const FRASES_MODOS_P11 = [
  'modo estudo', 'no modo enem', 'modo personal', 'modo investimento', 'modo investimentos',
  'modo normal', 'modo padrão', 'coloca o modo Personal', 'muda para o modo ENEM',
  'troca para o modo estudo', 'quero o modo investimento', 'volta para o normal',
  'volta ao normal', 'volte para o modo padrão', 'sair do modo', 'sai do modo personal',
  'desliga o modo', 'desliga a troca automática de modo', 'desligar a mudança automática',
  'liga a troca automática', 'ativa o modo automático', 'JARVIS, coloca o modo Estudo'
];
FRASES_MODOS_P11.forEach((frase) => {
  assert.ok(M.intencaoModoChat(frase), 'frase de modo não reconhecida: ' + frase);
});
assert.strictEqual(M.intencaoModoChat(''), null);
assert.strictEqual(M.intencaoModoChat('   '), null);
assert.strictEqual(M.intencaoModoChat(null), null);
assert.strictEqual(M.intencaoModoChat('modo desconhecido'), null);
assert.strictEqual(M.intencaoModoChat('qual é o meu modo?'), null);
assert.strictEqual(M.intencaoModoChat('modo academia'), null);
assert.strictEqual(M.intencaoModoChat('abre a academia'), null);
assert.ok(modos.every((m) => m.nome && m.descricao && m.sugestoes.length >= 3));
assert.ok(modos.every((m) => m.id === 'normal' || M.instrucaoModo(m.id).includes('MODO ')));
assert.ok(M.respostaLocalModo('estudo', 'x').includes('Ajustes'));
assert.ok(M.respostaLocalModo('enem', 'x').includes('redação'));
assert.ok(M.respostaLocalModo('investimento', 'x').includes('garantia de rendimento'));
assert.ok(M.respostaLocalModo('personal', 'x').includes('montar treinos locais'));
['estudo', 'enem', 'investimento', 'personal'].forEach((id) => {
  assert.notStrictEqual(M.descricaoModo(id), M.descricaoModo('normal'));
  assert.ok(M.mensagemTrocaModo(id).includes(M.nomeModo(id)));
});
console.log('ok modos P11: cobertura ampliada e frases compartilhadas');

// --- troca automática saindo de qualquer modo, com aviso e opção de voltar ---
assert.strictEqual(M.detectarTrocaModo('monta um treino para calistenia', 'normal'), 'personal');
assert.strictEqual(M.detectarTrocaModo('me explique fotossíntese', 'personal'), 'estudo');
assert.strictEqual(M.detectarTrocaModo('me explique fotossíntese', 'enem'), 'estudo');
assert.strictEqual(M.detectarTrocaModo('explique renda fixa e renda variável', 'estudo'), 'investimento');
assert.strictEqual(M.detectarTrocaModo('qual a nota do ENEM?', 'personal'), 'enem');
assert.strictEqual(M.detectarTrocaModo('o que é CDB?', 'normal'), 'investimento');
assert.strictEqual(M.detectarTrocaModo('monta um treino', 'personal'), '');
assert.strictEqual(M.detectarTrocaModo('me explique fotossíntese', 'estudo'), '');
assert.strictEqual(M.detectarTrocaModo('qual é a capital da França?', 'estudo'), '');
assert.strictEqual(M.detectarTrocaModo('', 'personal'), '');
assert.strictEqual(M.detectarTrocaModo(null, 'normal'), '');
assert.strictEqual(M.avisoTrocaModo('personal', 'normal'),
  'Modo Personal ativado porque o assunto é academia. Toque em Normal para voltar.');
assert.strictEqual(M.avisoTrocaModo('personal', 'estudo'),
  'Modo Personal ativado porque o assunto é academia. Toque em Estudo para voltar.');
assert.strictEqual(M.avisoTrocaModo('estudo', 'personal'),
  'Modo Estudo ativado. Toque em Personal para voltar.');
assert.strictEqual(M.avisoTrocaModo('enem', 'investimento'),
  'Modo ENEM ativado. Toque em Investimento para voltar.');
assert.strictEqual(M.avisoTrocaModo('investimento', 'normal'),
  'Modo Investimento ativado. Toque em Normal para voltar.');
assert.strictEqual(M.rotuloVoltarModo('normal'), 'Voltar ao Normal');
assert.strictEqual(M.rotuloVoltarModo('estudo'), 'Voltar ao Estudo');
assert.strictEqual(M.rotuloVoltarModo('personal'), 'Voltar ao Personal');
assert.strictEqual(M.rotuloVoltarModo('enem'), 'Voltar ao ENEM');
assert.strictEqual(M.rotuloVoltarModo('investimento'), 'Voltar ao Investimento');
assert.strictEqual(M.rotuloVoltarModo('inexistente'), 'Voltar ao Normal');
console.log('ok modos P13: troca automática saindo de qualquer modo, aviso e voltar');

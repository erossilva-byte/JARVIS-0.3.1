import 'package:jarvis_nova/core/modos_chat.dart';

void main() {
  final modos = listarModosChat();
  assert(modos.length == 5);
  assert(modos.map((m) => m.id).join(',') == 'normal,estudo,personal,enem,investimento');
  assert(modoChatPadrao == 'normal');
  assert(normalizarModoChat(null) == 'normal');
  assert(normalizarModoChat('') == 'normal');
  assert(normalizarModoChat('inexistente') == 'normal');
  assert(normalizarModoChat('academia') == 'personal');
  assert(normalizarModoChat('PERSONAL') == 'personal');
  assert(modoChatValido('enem'));
  assert(!modoChatValido('xyz'));
  assert(nomeModoChat('investimento') == 'Investimento');

  assert(sugestoesModoChat('normal').contains('Bom dia'));
  assert(sugestoesModoChat('personal').any((s) => s.contains('calistenia')));
  assert(sugestoesModoChat('enem').any((s) => s.contains('redação')));
  assert(sugestoesModoChat('estudo').any((s) => s.contains('explique')));
  assert(sugestoesModoChat('investimento').any((s) => s.contains('renda fixa')));

  assert(detectarModoPorAssunto('treino de peito') == 'personal');
  assert(detectarModoPorAssunto('quero treinos dedicados para calistenia') == 'personal');
  assert(detectarModoPorAssunto('meu foco é perder peso') == 'personal');
  assert(detectarModoPorAssunto('qual a nota do ENEM?') == 'enem');
  assert(detectarModoPorAssunto('corrija minha redação do ENEM') == 'enem');
  assert(detectarModoPorAssunto('explique renda fixa e renda variável') == 'investimento');
  assert(detectarModoPorAssunto('o que é CDB?') == 'investimento');
  assert(detectarModoPorAssunto('me explique fotossíntese') == 'estudo');
  assert(detectarModoPorAssunto('qual é a capital da França?').isEmpty);
  assert(detectarModoPorAssunto('').isEmpty);

  assert(mensagemTrocaModoChat('personal') ==
      'Modo Personal ativado porque o assunto é academia.');
  assert(mensagemTrocaModoChat('enem').contains('ENEM'));
  assert(mensagemTrocaModoChat('desconhecido').contains('Normal'));

  // --- P9: postura de conversa, intenção de troca e resposta local ---
  assert(instrucaoModoChat('estudo').contains('professor'));
  assert(instrucaoModoChat('enem').contains('ENEM'));
  assert(instrucaoModoChat('investimento').contains('educador financeiro'));
  assert(instrucaoModoChat('investimento').contains('Nunca prometa rendimento'));
  assert(instrucaoModoChat('personal').contains('treinador'));
  assert(instrucaoModoChat('normal').isEmpty);
  assert(instrucaoModoChat('desconhecido').isEmpty);

  final i1 = intencaoModoChat('modo estudo')!;
  assert(i1.acao == 'modo' && i1.modo == 'estudo' && i1.ligada);
  final i2 = intencaoModoChat('Jarvis, coloca o modo Personal')!;
  assert(i2.acao == 'modo' && i2.modo == 'personal');
  final i3 = intencaoModoChat('muda para o modo ENEM')!;
  assert(i3.modo == 'enem');
  final i4 = intencaoModoChat('modo investimentos')!;
  assert(i4.modo == 'investimento');
  final i5 = intencaoModoChat('volta para o normal')!;
  assert(i5.modo == 'normal');
  final i6 = intencaoModoChat('sair do modo')!;
  assert(i6.modo == 'normal');
  final i7 = intencaoModoChat('desliga a troca automática de modo')!;
  assert(i7.acao == 'auto' && !i7.ligada);
  final i8 = intencaoModoChat('liga a troca automática de modo')!;
  assert(i8.acao == 'auto' && i8.ligada);
  assert(intencaoModoChat('modo academia') == null);
  assert(intencaoModoChat('que horas são?') == null);

  assert(respostaLocalModoChat('estudo', 'x').contains('Modo Estudo ativo'));
  assert(respostaLocalModoChat('estudo', 'x').contains('provedor'));
  assert(respostaLocalModoChat('enem', 'x').contains('Modo ENEM ativo'));
  assert(respostaLocalModoChat('investimento', 'x').contains('risco'));
  assert(respostaLocalModoChat('personal', 'x').contains('Modo Personal ativo'));
  assert(respostaLocalModoChat('normal', 'x').isEmpty);
  assert(descricaoModoChat('estudo').contains('ensina'));
  print('ok modos chat P9');

  // --- P11: cobertura ampliada dos modos ---
  const FRASES_MODOS_P11 = <String>[
    'modo estudo', 'no modo enem', 'modo personal', 'modo investimento', 'modo investimentos',
    'modo normal', 'modo padrão', 'coloca o modo Personal', 'muda para o modo ENEM',
    'troca para o modo estudo', 'quero o modo investimento', 'volta para o normal',
    'volta ao normal', 'volte para o modo padrão', 'sair do modo', 'sai do modo personal',
    'desliga o modo', 'desliga a troca automática de modo', 'desligar a mudança automática',
    'liga a troca automática', 'ativa o modo automático', 'JARVIS, coloca o modo Estudo',
  ];
  for (final frase in FRASES_MODOS_P11) {
    assert(intencaoModoChat(frase) != null);
  }
  assert(intencaoModoChat('') == null);
  assert(intencaoModoChat('   ') == null);
  assert(intencaoModoChat(null) == null);
  assert(intencaoModoChat('modo desconhecido') == null);
  assert(intencaoModoChat('qual é o meu modo?') == null);
  assert(intencaoModoChat('modo academia') == null);
  assert(intencaoModoChat('abre a academia') == null);
  final todos = listarModosChat();
  assert(todos.every((m) => m.nome.isNotEmpty && m.descricao.isNotEmpty && m.sugestoes.length >= 3));
  assert(todos.every((m) => m.id == 'normal' || instrucaoModoChat(m.id).contains('MODO ')));
  assert(respostaLocalModoChat('estudo', 'x').contains('Ajustes'));
  assert(respostaLocalModoChat('enem', 'x').contains('redação'));
  assert(respostaLocalModoChat('investimento', 'x').contains('garantia de rendimento'));
  assert(respostaLocalModoChat('personal', 'x').contains('montar treinos locais'));
  for (final id in <String>['estudo', 'enem', 'investimento', 'personal']) {
    assert(descricaoModoChat(id) != descricaoModoChat('normal'));
    assert(mensagemTrocaModoChat(id).contains(nomeModoChat(id)));
  }
  print('ok modos chat P11');

  // --- troca automática saindo de qualquer modo, com aviso e opção de voltar ---
  assert(detectarTrocaModoChat('monta um treino para calistenia', 'normal') == 'personal');
  assert(detectarTrocaModoChat('me explique fotossíntese', 'personal') == 'estudo');
  assert(detectarTrocaModoChat('me explique fotossíntese', 'enem') == 'estudo');
  assert(detectarTrocaModoChat('explique renda fixa e renda variável', 'estudo') == 'investimento');
  assert(detectarTrocaModoChat('qual a nota do ENEM?', 'personal') == 'enem');
  assert(detectarTrocaModoChat('o que é CDB?', 'normal') == 'investimento');
  assert(detectarTrocaModoChat('monta um treino', 'personal') == '');
  assert(detectarTrocaModoChat('me explique fotossíntese', 'estudo') == '');
  assert(detectarTrocaModoChat('qual é a capital da França?', 'estudo') == '');
  assert(detectarTrocaModoChat('', 'personal') == '');
  assert(detectarTrocaModoChat(null, 'normal') == '');
  assert(avisoTrocaModoChat('personal', 'normal') ==
      'Modo Personal ativado porque o assunto é academia. Toque em Normal para voltar.');
  assert(avisoTrocaModoChat('personal', 'estudo') ==
      'Modo Personal ativado porque o assunto é academia. Toque em Estudo para voltar.');
  assert(avisoTrocaModoChat('estudo', 'personal') ==
      'Modo Estudo ativado. Toque em Personal para voltar.');
  assert(avisoTrocaModoChat('enem', 'investimento') ==
      'Modo ENEM ativado. Toque em Investimento para voltar.');
  assert(avisoTrocaModoChat('investimento', 'normal') ==
      'Modo Investimento ativado. Toque em Normal para voltar.');
  assert(rotuloVoltarModoChat('normal') == 'Voltar ao Normal');
  assert(rotuloVoltarModoChat('estudo') == 'Voltar ao Estudo');
  assert(rotuloVoltarModoChat('personal') == 'Voltar ao Personal');
  assert(rotuloVoltarModoChat('enem') == 'Voltar ao ENEM');
  assert(rotuloVoltarModoChat('investimento') == 'Voltar ao Investimento');
  assert(rotuloVoltarModoChat('inexistente') == 'Voltar ao Normal');
  print('ok modos chat P13');
}

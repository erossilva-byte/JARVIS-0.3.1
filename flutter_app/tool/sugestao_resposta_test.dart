// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/conta_google.dart';
import 'package:jarvis_nova/core/sugestao_resposta.dart';

void main() {
  const maria = EmailImportante(
    remetente: 'Maria Silva',
    emailRemetente: 'maria@exemplo.com',
    assunto: 'Reunião de quinta',
    resumo: 'Você pode confirmar a reunião de quinta às 10h?',
    pedeResposta: true,
  );
  const loja = EmailImportante(
    remetente: 'Loja',
    emailRemetente: 'ofertas@loja.com',
    assunto: 'Novidades',
    resumo: 'Ofertas da semana',
  );
  const joao = EmailImportante(
    remetente: 'João',
    emailRemetente: 'joao@exemplo.com',
    assunto: 'Proposta',
    resumo: 'Pode revisar a proposta?',
    pedeResposta: true,
  );

  // 1. Limite e sugestão local: honesta, curta e sem inventar fatos.
  assert(limiteSugestoesIA == 3, 'limite de sugestões com IA mudou');
  final local = sugestaoRespostaLocal(maria);
  assert(local.startsWith('Olá, Maria!'), 'saudação local errada: $local');
  assert(local.contains('Recebi seu e-mail sobre “Reunião de quinta”'),
      'sugestão local sem o assunto: $local');
  assert(local.contains('vou verificar'), 'sugestão local sem cautela');
  assert(!local.contains('10h'), 'sugestão local não pode confirmar horário');
  assert(!local.contains('confirmado'), 'sugestão local não pode confirmar');
  assert(local.length <= 240, 'sugestão local longa demais');
  final semNome = sugestaoRespostaLocal(const EmailImportante(
    remetente: '',
    assunto: '',
  ));
  assert(semNome.startsWith('Olá!'), 'sem nome deveria usar “Olá!”');
  assert(semNome.contains('seu e-mail'), 'sem assunto deveria dizer seu e-mail');
  final comArroba = sugestaoRespostaLocal(const EmailImportante(
    remetente: 'maria@exemplo.com',
    assunto: 'Oi',
  ));
  assert(comArroba.startsWith('Olá!'), 'endereço não vira nome na saudação');

  // 2. Pedido de resposta com sugestão reconhecido em várias formas.
  for (final frase in [
    'responda ao João com a sugestão',
    'responda para maria@exemplo.com com a sugestão',
    'responda ao João usando a sugestão',
    'prepare uma resposta para o João com a resposta sugerida',
    'responda ao João com a sugestão de resposta',
    'responda ao João com a sugestão, anexe a proposta.pdf',
  ]) {
    final pedido = pedidoDeRespostaComSugestao(frase);
    assert(pedido != null, 'frase não reconhecida: $frase');
  }
  final p1 = pedidoDeRespostaComSugestao('responda ao João com a sugestão')!;
  assert(p1.destinatario == 'João', 'destinatário errado: ${p1.destinatario}');
  assert(!p1.temEmail, 'João não tem endereço na frase');
  final p2 = pedidoDeRespostaComSugestao(
      'responda para maria@exemplo.com com a sugestão')!;
  assert(p2.email == 'maria@exemplo.com', 'endereço não extraído');
  final p3 = pedidoDeRespostaComSugestao(
      'responda ao João com a sugestão, anexe a proposta.pdf')!;
  assert(p3.destinatario == 'João', 'vírgula com anexo atrapalhou o nome');

  assert(
      pedidoDeRespostaComSugestao(
              'responda ao João dizendo que aceito a sugestão') ==
          null,
      'texto ditado com a palavra sugestão não pode virar sugestão pronta');
  assert(
      pedidoDeRespostaComSugestao(
              'responda ao João dizendo que aceito a reunião') ==
          null,
      'e-mail comum não é pedido de sugestão');
  assert(pedidoDeRespostaComSugestao('resuma os e-mails importantes de hoje') ==
      null, 'resumo não é pedido de sugestão');
  assert(pedidoDeRespostaComSugestao('com a sugestão') == null,
      'frase sem verbo e sem pessoa não pode virar pedido');

  // 3. Achar o e-mail da pessoa: endereço, nome, acento e sem chute.
  final emails = [loja, maria, joao];
  assert(emailParaResponder(emails, 'Maria')?.emailRemetente ==
      'maria@exemplo.com', 'busca por nome falhou');
  assert(emailParaResponder(emails, 'maria@exemplo.com')?.remetente ==
      'Maria Silva', 'busca por endereço falhou');
  assert(emailParaResponder(emails, 'joao')?.remetente == 'João',
      'busca sem acento falhou');
  assert(emailParaResponder(emails, 'Pedro') == null,
      'pessoa desconhecida não pode ser inventada');
  assert(emailParaResponder(const [], 'Maria') == null,
      'lista vazia não pode achar ninguém');
  const mariaVelha = EmailImportante(
    remetente: 'Maria Silva',
    emailRemetente: 'maria@exemplo.com',
    assunto: 'Antigo',
  );
  final ordenado = emailParaResponder([mariaVelha, maria], 'Maria Silva');
  assert(ordenado?.assunto == 'Reunião de quinta',
      'quem pede resposta deve vir primeiro');

  // 4. Assunto de resposta: não duplica “Re:”.
  assert(assuntoDeResposta('Reunião de quinta') == 'Re: Reunião de quinta',
      'assunto de resposta errado');
  assert(assuntoDeResposta('Re: Reunião de quinta') == 'Re: Reunião de quinta',
      'não pode duplicar Re:');
  assert(assuntoDeResposta('RE: assunto') == 'RE: assunto',
      'Re: maiúsculo deve ser mantido');
  assert(assuntoDeResposta('  ') == 'Re: sua mensagem',
      'sem assunto deveria usar padrão');

  // 5. Mensagens para o provedor: usam só o e-mail e pedem para não inventar.
  final mensagens = montarMensagensSugestaoResposta(maria);
  assert(mensagens.length == 2 && mensagens.first['role'] == 'system',
      'mensagens do provedor erradas');
  final sistema = mensagens.first['content']!;
  assert(sistema.contains('SOMENTE'), 'instrução sem limite de fonte');
  assert(sistema.contains('Não invente datas, valores, promessas'),
      'instrução sem guarda contra invenção');
  assert(sistema.contains('vai verificar e responder'),
      'instrução sem cautela para confirmação');
  final usuario = mensagens.last['content']!;
  assert(usuario.contains('Maria Silva') &&
      usuario.contains('maria@exemplo.com') &&
      usuario.contains('Reunião de quinta') &&
      usuario.contains('confirmar a reunião'),
      'mensagem do provedor sem os dados do e-mail: $usuario');

  // 6. Limpeza do texto vindo do provedor.
  assert(limparSugestaoResposta('  Olá, Maria! Tudo bem?  ') ==
      'Olá, Maria! Tudo bem?', 'limpeza simples falhou');
  assert(limparSugestaoResposta('Resposta sugerida: Olá, João!') ==
      'Olá, João!', 'rótulo não foi removido');
  assert(limparSugestaoResposta('```texto\nOlá!\nObrigado.\n```') ==
      'Olá!\nObrigado.', 'cercas de código não foram removidas');
  assert(limparSugestaoResposta('"Olá!"') == 'Olá!', 'aspas não removidas');
  assert(limparSugestaoResposta('   ') == null, 'texto vazio devia ser nulo');
  final gigante = limparSugestaoResposta('a' * 5000);
  assert(gigante != null && gigante.length <= limiteCaracteresSugestao,
      'texto do provedor não foi cortado no limite');

  // 7. Resumo: sugestão só aparece para quem tem sugestão ligada pela chave.
  final agora = DateTime(2026, 12, 16, 10);
  final sugestoes = {
    chaveEmailImportante(maria): 'Olá, Maria! Vou verificar e respondo em breve.',
  };
  final resumo = resumoDeEmails(emails, agora: agora, sugestoes: sugestoes);
  assert(resumo.contains('Resposta sugerida: Olá, Maria! Vou verificar'),
      'resumo sem a sugestão: $resumo');
  final linhas = resumo.split('\n');
  final iMaria = linhas.indexWhere((l) => l.contains('Maria Silva'));
  assert(iMaria >= 0, 'resumo sem a linha da Maria');
  assert(
      linhas[iMaria + 1] ==
          '  Resposta sugerida: Olá, Maria! Vou verificar e respondo em breve.',
      'sugestão precisa vir logo depois do e-mail da Maria: $linhas');
  final iLoja = linhas.indexWhere((l) => l.contains('Loja'));
  assert(iLoja >= 0 && !linhas[iLoja + 1].contains('Resposta sugerida'),
      'e-mail sem pedido de resposta não pode ganhar sugestão');
  final semMapa = resumoDeEmails(emails, agora: agora);
  assert(!semMapa.contains('Resposta sugerida'),
      'resumo sem sugestões não pode mudar de formato');
  assert(chaveEmailImportante(maria) == chaveEmailImportante(const EmailImportante(
          remetente: 'maria silva',
          emailRemetente: 'MARIA@exemplo.com',
          assunto: 'reunião de quinta')),
      'chave do e-mail deveria ignorar caixa');

  print('sugestao_resposta_test: ok');
}

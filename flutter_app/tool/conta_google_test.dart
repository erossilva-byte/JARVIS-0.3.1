import 'dart:convert';

import 'package:jarvis_nova/core/agenda.dart';
import 'package:jarvis_nova/core/conta_google.dart';

void main() {
  final agora = DateTime(2026, 12, 16, 10, 0);

  // 1. Escopos mínimos: quatro. Envio usa gmail.compose; gmail.modify só para
  // a lixeira (não pede gmail.send nem exclusão definitiva).
  assert(escoposGoogle.length == 4, 'quantidade de escopos mudou');
  assert(escoposGoogle.contains(escopoGmailLeitura), 'falta gmail.readonly');
  assert(escoposGoogle.contains(escopoGmailRascunho), 'falta gmail.compose');
  assert(escoposGoogle.contains(escopoGmailLixeira), 'falta gmail.modify');
  assert(escoposGoogle.contains(escopoAgendaGoogle), 'falta calendar.events');
  assert(
      !escoposGoogleTexto.contains('gmail.send'), 'escopo de envio proibido');
  assert(
      !escoposGoogleTexto.contains('mail.google.com'), 'escopo amplo demais');
  assert(!escoposGoogleTexto.contains('auth/calendar '), 'agenda ampla demais');
  assert(escoposGoogleTexto.split(' ').length == 4,
      'escopos separados por espaço');
  assert(descricaoEscoposGoogle.contains('só depois do seu sim'),
      'descrição sem guarda');
  assert(descricaoEscoposGoogle.contains('lixeira'), 'descrição sem a lixeira');

  // 2. Login por dispositivo: código, endereço, intervalo e prazo.
  final sol = interpretarSolicitacaoDispositivo({
    'device_code': 'dev-123',
    'user_code': 'ABCD-EFGH',
    'verification_url': 'https://www.google.com/device',
    'expires_in': 1800,
    'interval': 5,
  }, agora: agora);
  assert(sol.solicitacao != null, 'solicitação não lida: ${sol.erro}');
  assert(sol.solicitacao!.deviceCode == 'dev-123', 'device_code errado');
  assert(sol.solicitacao!.userCode == 'ABCD-EFGH', 'user_code errado');
  assert(sol.solicitacao!.urlVerificacao == 'https://www.google.com/device',
      'url errada');
  assert(sol.solicitacao!.intervalo == const Duration(seconds: 5),
      'intervalo errado');
  assert(sol.solicitacao!.expiraEm == agora.add(const Duration(seconds: 1800)),
      'prazo errado');
  final semUrl = interpretarSolicitacaoDispositivo({
    'device_code': 'd',
    'user_code': 'U',
  }, agora: agora);
  assert(semUrl.solicitacao!.urlVerificacao == urlVerificacaoGoogle,
      'sem url deveria usar a padrão');
  final recusado = interpretarSolicitacaoDispositivo(
      {'error': 'unauthorized_client'},
      agora: agora);
  assert(
      recusado.solicitacao == null &&
          recusado.erro!.contains('TVs e dispositivos'),
      'erro de cliente não explicado');
  final lixo = interpretarSolicitacaoDispositivo('nada', agora: agora);
  assert(lixo.solicitacao == null && lixo.erro != null, 'lixo aceito');

  // 3. Respostas de token: pendente, lento, negado, expirado, ok e erro.
  assert(
      interpretarRespostaToken({'error': 'authorization_pending'}, agora: agora)
              .estado ==
          EstadoToken.pendente,
      'pendente errado');
  final lento = interpretarRespostaToken({'error': 'slow_down', 'interval': 10},
      agora: agora);
  assert(
      lento.estado == EstadoToken.lento &&
          lento.intervalo == const Duration(seconds: 10),
      'slow_down errado');
  assert(
      interpretarRespostaToken({'error': 'access_denied'}, agora: agora)
              .estado ==
          EstadoToken.negado,
      'negado errado');
  assert(
      interpretarRespostaToken({'error': 'expired_token'}, agora: agora)
              .estado ==
          EstadoToken.expirado,
      'expirado errado');
  final erro =
      interpretarRespostaToken({'error': 'invalid_client'}, agora: agora);
  assert(
      erro.estado == EstadoToken.erro && erro.erro!.contains('ID do cliente'),
      'erro genérico errado: ${erro.erro}');
  final ok = interpretarRespostaToken({
    'access_token': 'tok-1',
    'refresh_token': 'ref-1',
    'expires_in': 3600,
    'scope': escoposGoogleTexto,
  }, agora: agora);
  assert(ok.ok && ok.conexao != null, 'token ok não lido');
  final conexao = ok.conexao!;
  assert(conexao.accessToken == 'tok-1' && conexao.refreshToken == 'ref-1',
      'tokens errados');
  assert(conexao.expiraEm == agora.add(const Duration(seconds: 3600)),
      'expiração errada');
  assert(conexao.escopos.length == 4, 'escopos do token não lidos');
  assert(conexao.podeUsar(agora), 'conexão nova deveria servir');
  assert(!conexao.expirando(agora), 'conexão nova não deveria expirar');
  assert(conexao.expirando(agora.add(const Duration(minutes: 59))),
      'margem de expiração não aplicada');
  assert(
      !conexao.toString().contains('tok-1') &&
          !conexao.toString().contains('ref-1'),
      'toString não pode vazar token');

  final semRefresh = ConexaoGoogle(
    accessToken: 'tok',
    refreshToken: '',
    expiraEm: agora.subtract(const Duration(minutes: 5)),
    escopos: const [],
    conectadaEm: agora,
  );
  assert(!semRefresh.podeUsar(agora), 'sem refresh e expirada deveria recusar');
  final comRefresh = semRefresh.copiarCom(refreshToken: 'ref');
  assert(comRefresh.podeUsar(agora), 'com refresh deveria poder renovar');

  // 4. Ida e volta do JSON da conexão; lixo vira null.
  final json =
      jsonEncode(conexao.copiarCom(email: 'maria@gmail.com').paraJson());
  final lida = ConexaoGoogle.deJson(json);
  assert(
      lida != null &&
          lida.accessToken == 'tok-1' &&
          lida.refreshToken == 'ref-1' &&
          lida.email == 'maria@gmail.com' &&
          lida.escopos.length == 4,
      'ida e volta da conexão falhou');
  assert(ConexaoGoogle.deJson(null) == null, 'null deveria virar null');
  assert(ConexaoGoogle.deJson('{quebrado') == null,
      'json quebrado deveria virar null');
  assert(ConexaoGoogle.deJson('{"accessToken":""}') == null,
      'conexão sem token deveria virar null');

  // 5. ID do cliente: validação que não confunde com segredo.
  assert(erroDeClienteId('') != null, 'vazio deveria falhar');
  assert(erroDeClienteId('GOCSPX-abc')!.contains('segredo'),
      'segredo deveria ser recusado com aviso');
  assert(erroDeClienteId('123-abc.apps.googleusercontent.com') == null,
      'id válido recusado');
  assert(erroDeClienteId('123-abc') != null, 'id sem sufixo aceito');
  assert(erroDeClienteId('123 abc.apps.googleusercontent.com') != null,
      'id com espaço aceito');

  // 6. E-mails: remetente, assunto, resumo e “pede resposta”.
  final rem = separarRemetente('"Maria Silva" <Maria@Exemplo.com>');
  assert(rem.nome == 'Maria Silva' && rem.email == 'maria@exemplo.com',
      'separação de remetente errada: $rem');
  final semNome = separarRemetente('<joao@exemplo.com>');
  assert(
      semNome.nome == 'joao@exemplo.com' && semNome.email == 'joao@exemplo.com',
      'remetente só com endereço errado');
  final msg = emailDeMensagemGmail({
    'snippet': 'Oi! Você pode confirmar a reunião de quinta? &amp; obrigado',
    'payload': {
      'headers': [
        {'name': 'From', 'value': 'Maria Silva <maria@exemplo.com>'},
        {'name': 'Subject', 'value': 'Reunião de quinta'},
      ],
    },
  });
  assert(msg != null, 'mensagem não lida');
  final lidaEmail = msg!;
  assert(
      lidaEmail.remetente == 'Maria Silva' &&
          lidaEmail.emailRemetente == 'maria@exemplo.com',
      'remetente da mensagem errado');
  assert(lidaEmail.assunto == 'Reunião de quinta', 'assunto errado');
  assert(
      lidaEmail.resumo.contains('& obrigado') &&
          !lidaEmail.resumo.contains('&amp;'),
      'resumo não limpo: ${lidaEmail.resumo}');
  assert(lidaEmail.pedeResposta, 'pergunta deveria pedir resposta');
  assert(!parecePedirResposta('Newsletter', 'Novidades da semana'),
      'newsletter não pede resposta');
  assert(emailDeMensagemGmail({'payload': {}}) == null,
      'mensagem vazia deveria virar null');

  final lista = ordenarEmailsImportantes([
    const EmailImportante(
        remetente: 'News', assunto: 'Novidades', resumo: 'Só avisos'),
    const EmailImportante(
        remetente: 'João',
        emailRemetente: 'joao@exemplo.com',
        assunto: 'Proposta',
        resumo: 'Pode confirmar?',
        pedeResposta: true),
  ]);
  assert(lista.first.remetente == 'João',
      'quem pede resposta deveria vir primeiro');
  final resumo = resumoDeEmails(lista, agora: agora);
  assert(resumo.contains('E-mails importantes hoje (16/12) (2):'),
      'cabeçalho do resumo errado: $resumo');
  assert(resumo.contains('João <joao@exemplo.com> — Proposta'),
      'resumo sem remetente e assunto');
  assert(resumo.contains('pede resposta'), 'resumo sem a marca de resposta');
  assert(resumo.contains('Pedem resposta: João.'),
      'rodapé sem quem pede resposta');
  final vazio = resumoDeEmails(const [], agora: agora);
  assert(vazio == 'Nenhum e-mail importante hoje (16/12).',
      'resumo vazio errado: $vazio');
  final consulta = consultaGmailImportantes(agora);
  final inicioSeg = DateTime(2026, 12, 16).millisecondsSinceEpoch ~/ 1000;
  assert(consulta == 'in:inbox after:$inicioSeg is:important',
      'consulta de importantes errada: $consulta');
  assert(consultaGmailNaoLidos(agora).endsWith('is:unread'),
      'consulta de não lidos errada');

  // 7. Rascunho: MIME com UTF-8, sem quebra de linha em cabeçalho.
  final rascunho = RascunhoEmail(
    destinatario: 'João',
    email: 'joao@exemplo.com',
    assunto: 'Resposta: reunião\r\nBcc: x@y.com',
    corpo: 'Aceito a reunião.\nAté quinta!',
  );
  final mime = mimeDeRascunho(rascunho);
  assert(mime.startsWith('To: joao@exemplo.com\r\n'), 'To errado: $mime');
  assert(!mime.contains('\r\nBcc:'), 'quebra de linha injetou cabeçalho');
  assert(mime.contains('Subject: =?UTF-8?B?'), 'assunto não codificado');
  assert(mime.contains('Content-Type: text/plain; charset=UTF-8'),
      'tipo do corpo ausente');
  assert(mime.contains('Aceito a reunião.\nAté quinta!'), 'corpo ausente');
  final corpo = corpoDeRascunhoGmail(rascunho);
  final mensagem = corpo['message'] as Map;
  final decodificado = utf8.decode(base64Url.decode(mensagem['raw'] as String));
  assert(decodificado == mime, 'base64url do rascunho não bate com o MIME');
  final assuntoMime = utf8.decode(base64.decode(
      RegExp(r'Subject: =\?UTF-8\?B\?([^?]+)\?=').firstMatch(mime)!.group(1)!));
  assert(assuntoMime.contains('Bcc'), 'assunto codificado não volta');

  // 8. Agenda do Google: fuso, ida, volta e participantes sem convite.
  final utc = DateTime.utc(2026, 12, 22, 18, 0);
  final rfc = rfc3339ComFuso(utc, fuso: const Duration(hours: -3));
  assert(rfc == '2026-12-22T15:00:00-03:00', 'RFC 3339 com fuso errado: $rfc');
  assert(DateTime.parse(rfc).toUtc() == utc, 'RFC 3339 mudou o instante');
  assert(
      rfc3339ComFuso(DateTime.utc(2026, 12, 22, 18), fuso: Duration.zero) ==
          '2026-12-22T18:00:00+00:00',
      'UTC errado');

  final reuniao = Compromisso(
    id: 'g-1',
    titulo: 'Reunião',
    inicio: DateTime(2026, 12, 22, 15, 0),
    duracaoMinutos: 60,
    participantes: const ['Maria', 'joao@exemplo.com'],
    local: 'Sala 2',
    notas: 'Levar proposta',
    criadoEm: agora,
    atualizadoEm: agora,
  );
  final corpoEvento = corpoEventoGoogle(reuniao);
  assert(corpoEvento['summary'] == 'Reunião', 'summary errado');
  assert(
      (corpoEvento['start'] as Map)['dateTime']
          .toString()
          .startsWith('2026-12-22T15:00:00'),
      'início do evento errado');
  assert(!corpoEvento.containsKey('attendees'),
      'participante sem convite: não pode mandar e-mail pelo Google');
  assert((corpoEvento['description'] as String).contains('Com: Maria'),
      'participante sem e-mail deveria ir para a descrição');
  assert((corpoEvento['description'] as String).contains('Levar proposta'),
      'notas deveriam ir para a descrição');

  final evento = eventoDeGoogle({
    'id': 'ev-1',
    'summary': 'Consulta médica',
    'start': {'dateTime': '2026-12-17T12:00:00.000Z'},
    'end': {'dateTime': '2026-12-17T13:00:00.000Z'},
    'attendees': [
      {'email': 'ana@exemplo.com', 'displayName': 'Dra. Ana'},
      {'email': 'b@exemplo.com'},
    ],
    'location': 'Clínica',
    'description': 'Levar exames',
  }, agora: agora);
  assert(
      evento != null &&
          evento.id == 'ev-1' &&
          evento.titulo == 'Consulta médica',
      'evento não lido');
  final lidoEvento = evento!;
  assert(lidoEvento.duracaoMinutos == 60, 'duração do evento errada');
  assert(lidoEvento.inicio.isUtc == false, 'início deveria vir no fuso local');
  assert(lidoEvento.participantes.join(',') == 'Dra. Ana,b@exemplo.com',
      'participantes do evento errados');
  assert(lidoEvento.local == 'Clínica' && lidoEvento.notas == 'Levar exames',
      'local/notas errados');
  final diaInteiro = eventoDeGoogle({
    'id': 'ev-2',
    'summary': 'Feriado',
    'start': {'date': '2026-12-25'},
    'end': {'date': '2026-12-26'},
  }, agora: agora);
  assert(diaInteiro != null, 'evento de dia inteiro não lido');
  final lidoDia = diaInteiro!;
  assert(
      lidoDia.inicio == DateTime(2026, 12, 25) &&
          lidoDia.duracaoMinutos == 24 * 60,
      'evento de dia inteiro errado');
  assert(eventoDeGoogle({'id': '', 'summary': 'x'}) == null,
      'evento sem id deveria virar null');
  final eventos = eventosDeGoogle({
    'items': [
      {
        'id': 'ev-1',
        'summary': 'A',
        'start': {'date': '2026-12-25'}
      },
      {'id': '', 'summary': 'ruim'},
      'lixo',
    ],
  }, agora: agora);
  assert(eventos.length == 1 && eventos.first.titulo == 'A',
      'lista de eventos errada');

  // 9. Reconhecimento de pedidos, sem sequestrar rascunho nem abrir app.
  assert(ehPedidoDeResumoDeEmails('resuma os e-mails importantes de hoje'),
      'resumo de e-mails não reconhecido');
  assert(ehPedidoDeResumoDeEmails('quais e-mails importantes eu tenho hoje'),
      'consulta de e-mails não reconhecida');
  assert(
      !ehPedidoDeResumoDeEmails(
          'responda ao João dizendo que aceito a reunião'),
      'rascunho não pode virar resumo');
  assert(
      !ehPedidoDeResumoDeEmails('escreva um e-mail para Maria dizendo que sim'),
      'rascunho com palavra e-mail não pode virar resumo');
  assert(!ehPedidoDeResumoDeEmails('resuma o documento'),
      'documento não é e-mail');
  assert(!ehPedidoDeResumoDeEmails('abre o Gmail'), 'abrir app não é resumo');
  assert(!ehPedidoDeResumoDeEmails('mostra os e-mails'),
      'mostrar app não é resumo');

  assert(ehPedidoDeRevogarGoogle('desconecte o Gmail'),
      'desconectar Gmail não reconhecido');
  assert(ehPedidoDeRevogarGoogle('revogue a conexão com o Google'),
      'revogar conexão não reconhecido');
  assert(ehPedidoDeRevogarGoogle('saia da conta do Google'),
      'sair da conta Google não reconhecido');
  assert(!ehPedidoDeRevogarGoogle('apague minha conta do Google'),
      'apagar conta Google não pode ser confundido com revogar');
  assert(!ehPedidoDeRevogarGoogle('desconecte o Bluetooth'),
      'outro aparelho não é Google');
  assert(!ehPedidoDeRevogarGoogle('responda ao João dizendo que aceito'),
      'rascunho não é revogar');

  // ignore: avoid_print
  print(
      'ok — conta Google: escopos mínimos, login, e-mails, rascunho e agenda');
}

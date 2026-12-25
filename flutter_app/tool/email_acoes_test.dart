import 'dart:io';

import 'package:jarvis_nova/core/agenda.dart';
import 'package:jarvis_nova/core/conta_google.dart';
import 'package:jarvis_nova/core/email_acoes.dart';

void main() {
  // 1. Enviar: “envie um e-mail para o João dizendo que…”.
  final env1 = pedidoDeEnvioEmail(
      'Envie um e-mail para o João dizendo que aceito a reunião');
  assert(env1 != null, 'pedido de envio deveria casar');
  final e1 = env1!;
  assert(e1.destinatario == 'o João' || e1.destinatario == 'João',
      'destinatário errado: ${e1.destinatario}');
  assert(e1.assunto == 'Mensagem', 'assunto padrão errado');
  assert(e1.corpo == 'Aceito a reunião.', 'corpo errado: ${e1.corpo}');

  // 2. Endereço, assunto e acento preservados.
  final env2 = pedidoDeEnvioEmail(
      'mande um email para maria@exemplo.com sobre a proposta dizendo que segue o contrato');
  assert(env2 != null && env2.email == 'maria@exemplo.com',
      'endereço não extraído');
  final e2 = env2!;
  assert(e2.assunto == 'A proposta', 'assunto errado: ${e2.assunto}');
  assert(e2.corpo == 'Segue o contrato.', 'corpo errado: ${e2.corpo}');

  // 3. Sem destinatário, sem texto ou sem palavra e-mail não é envio.
  assert(pedidoDeEnvioEmail('envie um e-mail para o João') == null,
      'sem texto não é envio');
  assert(
      pedidoDeEnvioEmail('envie uma mensagem para o João dizendo oi') == null,
      'mensagem comum não é e-mail');
  assert(
      pedidoDeEnvioEmail('mande o relatório para o chefe dizendo que pronto') ==
          null,
      'sem palavra e-mail não casa');
  assert(pedidoDeEnvioEmail('oi') == null, 'frase curta não casa');

  // 4. “e envie” no fim pede envio agora; “não envie” não.
  assert(frasePedeEnvioAgora('responda ao João dizendo que aceito e envie'),
      'e envie deveria pedir envio');
  assert(
      frasePedeEnvioAgora('mande agora!'), 'mande agora deveria pedir envio');
  assert(!frasePedeEnvioAgora('não envie ainda'), 'não envie não pede envio');
  assert(!frasePedeEnvioAgora('responda ao João dizendo que aceito'),
      'frase sem envie não pede envio');
  assert(!frasePedeEnvioAgora('não posso enviar'), 'enviar no fim não conta');

  // 5. Corpo sem o “e envie” do fim.
  assert(
      corpoSemPedidoDeEnvio('Aceito a reunião, e envie') == 'Aceito a reunião.',
      'não tirou o e envie');
  assert(
      corpoSemPedidoDeEnvio('Aceito a reunião e envie agora') ==
          'Aceito a reunião.',
      'não tirou o envie agora');
  assert(corpoSemPedidoDeEnvio('Aceito a reunião') == 'Aceito a reunião.',
      'corpo comum mudou');

  // 6. Apagar: “apague o e-mail da Maria”, “exclua o e-mail sobre a proposta”.
  final ap1 = pedidoDeApagarEmail('Apague o e-mail da Maria');
  assert(ap1 != null && ap1.alvo == 'Maria', 'alvo errado: ${ap1?.alvo}');
  final ap2 =
      pedidoDeApagarEmail('exclua o email sobre a proposta de contrato');
  assert(ap2 != null && ap2.alvo == 'proposta de contrato',
      'alvo errado: ${ap2?.alvo}');
  assert(pedidoDeApagarEmail('apague a conta Google') == null,
      'conta Google não é e-mail');
  assert(pedidoDeApagarEmail('apague a conexão do email') == null,
      'conexão não é e-mail');
  assert(pedidoDeApagarEmail('apague o e-mail') == null, 'sem alvo não apaga');

  // 7. Achar por remetente, endereço ou assunto.
  const maria = EmailImportante(
    id: 'm1',
    remetente: 'Maria Silva',
    emailRemetente: 'maria@exemplo.com',
    assunto: 'Proposta de contrato',
  );
  const joao = EmailImportante(
    id: 'j1',
    remetente: 'João Souza',
    emailRemetente: 'joao@exemplo.com',
    assunto: 'Reunião de sexta',
  );
  const emails = [maria, joao];
  assert(emailParaApagar(emails, 'Maria').email?.id == 'm1',
      'não achou pelo primeiro nome');
  assert(emailParaApagar(emails, 'maria@exemplo.com').email?.id == 'm1',
      'não achou pelo endereço');
  assert(emailParaApagar(emails, 'proposta de contrato').email?.id == 'm1',
      'não achou pelo assunto');
  assert(
      emailParaApagar(emails, 'Pedro').email == null &&
          !emailParaApagar(emails, 'Pedro').ambiguo,
      'não pode chutar entre desconhecidos');
  assert(emailParaApagar(const [], 'Maria').email == null,
      'lista vazia não acha nada');

  // 8. Ambiguidade: dois e-mails da mesma pessoa não viram chute.
  const maria2 = EmailImportante(
    id: 'm2',
    remetente: 'Maria Silva',
    emailRemetente: 'maria@exemplo.com',
    assunto: 'Nota fiscal',
  );
  final amb = emailParaApagar([maria, maria2], 'Maria');
  assert(amb.email == null && amb.ambiguo,
      'dois e-mails da Maria deveriam ser ambíguos');
  assert(emailParaApagar([maria, maria2], 'nota fiscal').email?.id == 'm2',
      'assunto desambigua');

  // 9. Envio pelo Gmail: usa o corpo de envio com o MIME em base64url, sem
  // mudar o corpo do rascunho.
  const rascunho = RascunhoEmail(
      destinatario: 'Maria',
      email: 'maria@exemplo.com',
      assunto: 'Resposta',
      corpo: 'Aceito a reunião.');
  final envio = corpoDeEnvioGmail(rascunho);
  assert(envio['raw'] is String && (envio['raw']! as String).isNotEmpty,
      'corpo de envio sem raw');
  final draft = corpoDeRascunhoGmail(rascunho);
  assert(draft['message'] is Map && draft['raw'] == null,
      'rascunho não pode virar envio');

  // 10. Mensagens ao usuário: dizem que é lixeira e que dá para recuperar.
  final conf = confirmacaoApagarEmail(maria);
  assert(conf.contains('lixeira') && conf.contains('recuperar'),
      'confirmação sem aviso de lixeira');
  assert(conf.contains('Responda sim ou não'), 'confirmação sem pergunta');
  assert(mensagemEmailNaLixeira(maria).contains('Nada foi apagado de vez'),
      'mensagem não tranquiliza sobre a lixeira');
  assert(mensagemApagarSemConta.contains('Nada foi apagado'),
      'mensagem sem conta precisa dizer que nada foi apagado');

  // 11. Novos escopos: gmail.modify só para a lixeira, sem gmail.send.
  assert(escoposGoogle.contains(escopoGmailLixeira), 'falta gmail.modify');
  assert(!escoposGoogleTexto.contains('gmail.send'), 'gmail.send proibido');
  assert(descricaoEscoposGoogle.contains('sim'), 'descrição sem aprovação');
  assert(
      emailDeMensagemGmail({
            'id': 'x1',
            'payload': {
              'headers': [
                {'name': 'From', 'value': 'Maria <maria@exemplo.com>'},
                {'name': 'Subject', 'value': 'Oi'},
              ],
            },
            'snippet': 'Olá',
          }, id: 'x1')
              ?.id ==
          'x1',
      'id do Gmail não ficou no e-mail');

  stdout.writeln(
      'OK: ações de e-mail — enviar, apagar, achar, ambiguidade, escopos e mensagens');
}

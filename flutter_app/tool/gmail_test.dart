// Teste puro do Gmail (Fase 4) com respostas simuladas.
// Rodar: dart --enable-asserts tool/gmail_test.dart
import 'dart:convert';

import '../lib/core/conta_google.dart';
import '../lib/core/gmail.dart';
import '../lib/core/google_resposta.dart';

void main() {
  var erros = 0;
  void check(bool cond, String msg) {
    if (!cond) {
      erros++;
      print('FALHA: $msg');
    }
  }

  // Consulta.
  check(ConsultaGmail.montar(naoLidas: true, importantes: true) ==
          'is:unread is:important',
      'consulta de importantes');
  check(ConsultaGmail.montar(de: 'joao@x.com', dias: 2, texto: 'proposta') ==
          'from:joao@x.com newer_than:2d proposta',
      'consulta com filtros');

  // Lista de IDs.
  final ids = lerIdsGmail('{"messages":[{"id":"m1"},{"id":"m2"}]}');
  check(ids.length == 2 && ids[0] == 'm1', 'lê ids da lista');
  check(lerIdsGmail('{"messages":[]}').isEmpty, 'lista vazia');
  check(lerIdsGmail('torto').isEmpty, 'JSON torto não estoura');

  // Leitura de mensagem.
  final corpo = base64Url.encode(utf8.encode('Corpo do e-mail'));
  final jsonMsg = jsonEncode({
    'id': 'm1',
    'threadId': 't1',
    'labelIds': ['UNREAD', 'IMPORTANT', 'STARRED'],
    'internalDate': '1700000000000',
    'snippet': 'Corpo…',
    'payload': {
      'mimeType': 'text/plain',
      'headers': [
        {'name': 'From', 'value': 'Joao <joao@x.com>'},
        {'name': 'Subject', 'value': 'Proposta'},
      ],
      'body': {'data': corpo},
    },
  });
  final msg = lerMensagemGmail(jsonMsg);
  check(msg.id == 'm1' && msg.assunto == 'Proposta', 'assunto e id');
  check(msg.de.contains('joao@x.com'), 'remetente');
  check(msg.corpo == 'Corpo do e-mail', 'corpo decodificado');
  check(msg.naoLida && msg.importante && msg.estrela, 'rótulos');
  check(msg.dataMs == 1700000000000, 'data');

  // Risco e confirmação.
  check(AcaoGmail.listar.risco == 0, 'listar tem risco 0');
  check(AcaoGmail.enviar.risco == 2 && AcaoGmail.enviar.exigeConfirmacao,
      'enviar tem risco 2 e exige confirmação');
  check(!AcaoGmail.listar.exigeConfirmacao, 'listar não exige confirmação');
  check(!podeExecutarGmail(AcaoGmail.enviar, confirmado: false),
      'enviar sem confirmação é bloqueado');
  check(podeExecutarGmail(AcaoGmail.enviar, confirmado: true),
      'enviar com confirmação é permitido');
  check(podeExecutarGmail(AcaoGmail.listar, confirmado: false),
      'listar roda sem confirmação');

  // Rascunho e envio: MIME em base64url.
  final rascunho = jsonDecode(montarCorpoRascunho(
      para: 'joao@x.com', assunto: 'Re: Proposta', corpo: 'Chego às 14h')) as Map;
  final raw = (rascunho['message'] as Map)['raw'] as String;
  final mime = utf8.decode(base64Url.decode(base64Url.normalize(raw)));
  check(mime.contains('To: joao@x.com'), 'MIME tem destinatário');
  check(mime.contains('Subject: Re: Proposta'), 'MIME tem assunto');
  check(mime.contains('Chego às 14h'), 'MIME tem corpo');
  check(!mime.contains('\n\n\n'), 'MIME sem linhas em branco extras');

  final envio = jsonDecode(montarCorpoEnvio(
      para: 'joao@x.com',
      assunto: 'Proposta',
      corpo: 'Segue',
      threadId: 't1',
      respostaA: '<abc@mail>')) as Map;
  check(envio['threadId'] == 't1', 'envio mantém thread');
  final mimeEnvio = utf8.decode(base64Url.decode(
      base64Url.normalize(envio['raw'] as String)));
  check(mimeEnvio.contains('In-Reply-To: <abc@mail>'), 'In-Reply-To no MIME');

  // Cabeçalho não aceita quebra de linha (evita injeção).
  final mimeInjetado = montarMimeGmail(
      para: 'a@b.com\r\nBcc: x@y.com', assunto: 'Oi\r\nX: y', corpo: 'ok');
  check(!mimeInjetado.contains('\r\nBcc:'), 'quebra de linha removida do To');
  check(!mimeInjetado.contains('\r\nX:'), 'quebra de linha removida do Subject');

  // Modificar rótulos.
  final mod = jsonDecode(montarCorpoModificar(remover: ['INBOX'])) as Map;
  check((mod['removeLabelIds'] as List).contains('INBOX'), 'arquivar remove INBOX');

  // Resumo falado.
  final resumo = resumirMensagensGmail([
    const MensagemGmail(id: '1', assunto: 'Proposta', de: 'Joao'),
    const MensagemGmail(id: '2', assunto: 'Nota', de: 'Ana'),
    const MensagemGmail(id: '3', assunto: 'Convite', de: 'Bia'),
    const MensagemGmail(id: '4', assunto: 'Quarto', de: 'Caio'),
  ]);
  check(resumo.contains('4 e-mails importantes'), 'informa o total real');
  check(resumo.contains('1. Proposta'), 'primeiro título');
  check(!resumo.contains('Quarto'), 'quarto fica de fora');

  // Escopos.
  final contaBase = ContaGoogleInfo(
    conectada: true,
    email: 'a@b.com',
    escopos: ContaGoogleRegras.escoposBase,
    expiraEmMs: 9999999999,
  );
  check(conferirEscoposGmail(contaBase, AcaoGmail.listar).ok,
      'listar tem escopo');
  final semEnviar = conferirEscoposGmail(contaBase, AcaoGmail.enviar);
  check(!semEnviar.ok && semEnviar.codigo == CodigoGoogle.semEscopo,
      'enviar sem escopo é recusado');
  check(semEnviar.erro.contains('enviar'), 'erro diz o que falta');

  // Erros HTTP.
  check(RespostaGoogle.deHttp(401).codigo == CodigoGoogle.precisaRenovar,
      '401 pede renovação');
  check(RespostaGoogle.deHttp(403).codigo == CodigoGoogle.semPermissao,
      '403 sem permissão');
  check(RespostaGoogle.deHttp(429).codigo == CodigoGoogle.limite, '429 limite');
  check(RespostaGoogle.deHttp(500).codigo == CodigoGoogle.rede, '5xx rede');
  check(urlGmail('messages').startsWith('https://gmail.googleapis.com/'),
      'URL oficial do Gmail');

  if (erros == 0) {
    print('OK: gmail — consulta, leitura, MIME, risco e confirmação (Fase 4).');
  } else {
    print('FALHOU: $erros problema(s).');
  }
}

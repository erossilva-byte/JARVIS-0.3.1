import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jarvis_nova/core/agenda.dart';
import 'package:jarvis_nova/core/conta_google.dart';
import 'package:jarvis_nova/services/conta_google_store.dart';
import 'package:jarvis_nova/services/google_service.dart';

class _CofreFalso implements CofreGoogle {
  String? valor;
  bool apagou = false;

  @override
  Future<String?> ler() async => valor;

  @override
  Future<void> gravar(String v) async {
    valor = v;
  }

  @override
  Future<void> apagar() async {
    apagou = true;
    valor = null;
  }
}

const _clienteTeste = '123-abc.apps.googleusercontent.com';

void main() {
  final agora = DateTime(2026, 12, 16, 10, 0);

  ConexaoGoogle conexao({String email = 'maria@gmail.com'}) => ConexaoGoogle(
        accessToken: 'tok-1',
        refreshToken: 'ref-1',
        expiraEm: agora.add(const Duration(hours: 1)),
        escopos: escoposGoogle,
        email: email,
        conectadaEm: agora,
      );

  GoogleService servico(
    _CofreFalso cofre,
    Future<http.Response> Function(http.Request) handler, {
    String cliente = _clienteTeste,
    List<Duration>? esperas,
  }) =>
      GoogleService(
        client: MockClient(handler),
        conta: ContaGoogleStore(cofre: cofre, agora: () => agora),
        configuracao: ConfiguracaoGoogle(clienteIdAmbiente: cliente),
        agora: () => agora,
        esperar: (d) async => esperas?.add(d),
      );

  Future<void> conectarCofre(_CofreFalso cofre) async {
    cofre.valor = jsonEncode(conexao().paraJson());
  }

  http.Response jsonOk(Object corpo) => http.Response(
        jsonEncode(corpo),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );

  test('sem tokens não está conectado; token expirado sem renovação também não',
      () async {
    final cofre = _CofreFalso();
    final google = servico(cofre, (_) async => http.Response('', 500));
    expect(await google.conexao(), isNull);

    cofre.valor = jsonEncode(ConexaoGoogle(
      accessToken: 'tok',
      refreshToken: '',
      expiraEm: agora.subtract(const Duration(minutes: 1)),
      escopos: const [],
      conectadaEm: agora,
    ).paraJson());
    expect(await google.conexao(), isNull);

    await conectarCofre(cofre);
    final lida = await google.conexao();
    expect(lida, isNotNull);
    expect(lida!.email, 'maria@gmail.com');
  });

  test('login por dispositivo: pede código, espera, renova intervalo e guarda',
      () async {
    final cofre = _CofreFalso();
    final esperas = <Duration>[];
    final pedidos = <String>[];
    var chamadasToken = 0;

    final google = servico(cofre, (request) async {
      final url = request.url.toString();
      pedidos.add(url);
      if (url == urlDispositivoGoogle) {
        expect(request.bodyFields['client_id'], _clienteTeste);
        expect(request.bodyFields['scope'], escoposGoogleTexto);
        return jsonOk({
          'device_code': 'dev-1',
          'user_code': 'ABCD-EFGH',
          'verification_url': 'https://www.google.com/device',
          'expires_in': 1800,
          'interval': 5,
        });
      }
      if (url == urlTokenGoogle) {
        chamadasToken++;
        expect(request.bodyFields['client_id'], _clienteTeste);
        expect(request.bodyFields['device_code'], 'dev-1');
        expect(request.bodyFields['grant_type'], tipoDispositivoGoogle);
        if (chamadasToken == 1) {
          return jsonOk({'error': 'authorization_pending'});
        }
        if (chamadasToken == 2) {
          return jsonOk({'error': 'slow_down', 'interval': 7});
        }
        return jsonOk({
          'access_token': 'tok-login',
          'refresh_token': 'ref-login',
          'expires_in': 3600,
          'scope': escoposGoogleTexto,
          'token_type': 'Bearer',
        });
      }
      if (url == '$urlApiGmail/users/me/profile') {
        expect(request.headers['authorization'], 'Bearer tok-login');
        return jsonOk({'emailAddress': 'maria@gmail.com'});
      }
      return http.Response('nao esperado: $url', 500);
    }, esperas: esperas);

    final solicitacao = await google.iniciarLogin();
    expect(solicitacao.userCode, 'ABCD-EFGH');
    expect(solicitacao.deviceCode, 'dev-1');
    expect(solicitacao.urlVerificacao, 'https://www.google.com/device');
    expect(solicitacao.intervalo, const Duration(seconds: 5));

    final conectada = await google.aguardarLogin(solicitacao);
    expect(conectada.accessToken, 'tok-login');
    expect(conectada.refreshToken, 'ref-login');
    expect(conectada.email, 'maria@gmail.com');
    expect(conectada.escopos, escoposGoogle);
    expect(esperas, const [
      Duration(seconds: 5),
      Duration(seconds: 5),
      Duration(seconds: 7),
    ]);
    expect(chamadasToken, 3);
    expect(pedidos.where((p) => p.contains('device/code')).length, 1);

    final salva = ConexaoGoogle.deJson(cofre.valor);
    expect(salva, isNotNull);
    expect(salva!.accessToken, 'tok-login');
    expect(salva.refreshToken, 'ref-login');
    expect(salva.email, 'maria@gmail.com');
  });

  test('login negado, expirado ou sem ID de cliente explica e não guarda nada',
      () async {
    final cofre = _CofreFalso();
    final negado = servico(cofre, (request) async {
      if (request.url.toString() == urlDispositivoGoogle) {
        return jsonOk({
          'device_code': 'd',
          'user_code': 'U-1',
          'verification_url': urlVerificacaoGoogle,
          'expires_in': 600,
          'interval': 1,
        });
      }
      return jsonOk({'error': 'access_denied'});
    });
    final sol = await negado.iniciarLogin();
    await expectLater(
      negado.aguardarLogin(sol),
      throwsA(isA<GoogleErro>().having(
          (e) => e.mensagem, 'mensagem', contains('não autorizou'))),
    );
    expect(cofre.valor, isNull);

    final expirada = SolicitacaoDispositivo(
      deviceCode: 'd',
      userCode: 'U',
      urlVerificacao: urlVerificacaoGoogle,
      intervalo: const Duration(seconds: 1),
      expiraEm: agora.subtract(const Duration(seconds: 1)),
    );
    await expectLater(
      negado.aguardarLogin(expirada),
      throwsA(isA<GoogleErro>()
          .having((e) => e.mensagem, 'mensagem', contains('expirou'))),
    );

    final semCliente = servico(cofre, (_) async => http.Response('', 500),
        cliente: '');
    await expectLater(
      semCliente.iniciarLogin(),
      throwsA(isA<GoogleErro>()
          .having((e) => e.mensagem, 'mensagem', contains('Falta o ID'))),
    );

    final cancelado = servico(cofre, (request) async {
      if (request.url.toString() == urlDispositivoGoogle) {
        return jsonOk({
          'device_code': 'd',
          'user_code': 'U-1',
          'verification_url': urlVerificacaoGoogle,
          'expires_in': 600,
          'interval': 1,
        });
      }
      return jsonOk({'error': 'authorization_pending'});
    });
    final sol2 = await cancelado.iniciarLogin();
    await expectLater(
      cancelado.aguardarLogin(sol2, ativo: () => false),
      throwsA(isA<GoogleErro>()
          .having((e) => e.mensagem, 'mensagem', contains('cancelado'))),
    );
  });

  test('lê e-mails importantes de hoje e, sem importantes, cai nos não lidos',
      () async {
    final cofre = _CofreFalso();
    await conectarCofre(cofre);
    final consultas = <String>[];
    final google = servico(cofre, (request) async {
      final url = request.url.toString();
      if (request.url.path == '/gmail/v1/users/me/messages') {
        expect(request.headers['authorization'], 'Bearer tok-1');
        final q = request.url.queryParameters['q'] ?? '';
        consultas.add(q);
        expect(request.url.queryParameters['maxResults'],
            '$limiteEmailsImportantes');
        if (q.contains('is:important')) {
          return jsonOk({
            'messages': [
              {'id': 'm1'},
            ],
          });
        }
        return jsonOk({
          'messages': [
            {'id': 'm2'},
            {'id': 'm3'},
          ],
        });
      }
      if (request.url.path.endsWith('/messages/m1')) {
        expect(request.url.queryParameters['format'], 'metadata');
        expect(request.url.queryParametersAll['metadataHeaders'],
            ['From', 'Subject']);
        return jsonOk({
          'snippet': 'Você pode confirmar a reunião de quinta?',
          'payload': {
            'headers': [
              {'name': 'From', 'value': 'Maria Silva <maria@exemplo.com>'},
              {'name': 'Subject', 'value': 'Reunião de quinta'},
            ],
          },
        });
      }
      return http.Response('nao esperado: $url', 500);
    });

    final emails = await google.emailsImportantes(agora: agora);
    expect(consultas, [consultaGmailImportantes(agora)]);
    expect(emails, hasLength(1));
    expect(emails.single.remetente, 'Maria Silva');
    expect(emails.single.emailRemetente, 'maria@exemplo.com');
    expect(emails.single.assunto, 'Reunião de quinta');
    expect(emails.single.pedeResposta, isTrue);

    // Sem marcados como importantes: busca os não lidos.
    consultas.clear();
    final cofre2 = _CofreFalso();
    await conectarCofre(cofre2);
    final google2 = servico(cofre2, (request) async {
      final url = request.url.toString();
      if (request.url.path == '/gmail/v1/users/me/messages') {
        final q = request.url.queryParameters['q'] ?? '';
        consultas.add(q);
        if (q.contains('is:important')) return jsonOk({});
        return jsonOk({
          'messages': [
            {'id': 'm9'},
          ],
        });
      }
      if (request.url.path.endsWith('/messages/m9')) {
        return jsonOk({
          'snippet': 'Novidades da semana',
          'payload': {
            'headers': [
              {'name': 'From', 'value': 'Loja <loja@exemplo.com>'},
              {'name': 'Subject', 'value': 'Ofertas'},
            ],
          },
        });
      }
      return http.Response('nao esperado: $url', 500);
    });
    final naoLidos = await google2.emailsImportantes(agora: agora);
    expect(consultas, [
      consultaGmailImportantes(agora),
      consultaGmailNaoLidos(agora),
    ]);
    expect(naoLidos.single.remetente, 'Loja');
    expect(naoLidos.single.pedeResposta, isFalse);
  });

  test('cria rascunho no Gmail sem nunca chamar o envio', () async {
    final cofre = _CofreFalso();
    await conectarCofre(cofre);
    final urls = <String>[];
    String? corpoRecebido;
    final google = servico(cofre, (request) async {
      urls.add(request.url.toString());
      if (request.url.toString() == '$urlApiGmail/users/me/drafts' &&
          request.method == 'POST') {
        expect(request.headers['authorization'], 'Bearer tok-1');
        corpoRecebido = request.body;
        return jsonOk({'id': 'draft-42'});
      }
      return http.Response('nao esperado: ${request.url}', 500);
    });

    final rascunho = RascunhoEmail(
      destinatario: 'Maria',
      email: 'maria@exemplo.com',
      assunto: 'Resposta',
      corpo: 'Aceito a reunião.',
    );
    final id = await google.criarRascunho(rascunho);
    expect(id, 'draft-42');
    expect(corpoRecebido, isNotNull);
    final corpo = jsonDecode(corpoRecebido!) as Map<String, dynamic>;
    final raw = (corpo['message'] as Map)['raw'] as String;
    final mime = utf8.decode(base64Url.decode(raw));
    expect(mime, contains('To: maria@exemplo.com'));
    expect(mime, contains('Aceito a reunião.'));
    expect(urls.where((u) => u.contains('/send')), isEmpty,
        reason: 'o JARVIS nunca pode chamar o envio do Gmail');
    expect(urls.single, '$urlApiGmail/users/me/drafts');

    final invalido = RascunhoEmail(
      destinatario: 'Maria',
      email: 'sem-arroba',
      assunto: 'Resposta',
      corpo: 'Oi.',
    );
    await expectLater(
      google.criarRascunho(invalido),
      throwsA(isA<GoogleErro>()),
    );
    expect(urls, hasLength(1));
  });

  test('cria rascunho no Gmail com documento anexado, sem chamar o envio',
      () async {
    final cofre = _CofreFalso();
    await conectarCofre(cofre);
    final urls = <String>[];
    String? corpoRecebido;
    final google = servico(cofre, (request) async {
      urls.add(request.url.toString());
      if (request.url.toString() == '$urlApiGmail/users/me/drafts' &&
          request.method == 'POST') {
        corpoRecebido = request.body;
        return jsonOk({'id': 'draft-77'});
      }
      return http.Response('nao esperado: ${request.url}', 500);
    });

    final bytes = utf8.encode('%PDF-1.4 proposta anexa');
    final rascunho = RascunhoEmail(
      destinatario: 'Maria',
      email: 'maria@exemplo.com',
      assunto: 'Proposta',
      corpo: 'Segue a proposta em anexo.',
      anexo: const AnexoRascunho(
        documentoId: 'doc-1',
        nome: 'proposta.pdf',
        mime: 'application/pdf',
        tamanhoBytes: 22,
      ),
    );
    final id = await google.criarRascunho(rascunho, anexoBytes: bytes);
    expect(id, 'draft-77');
    final corpo = jsonDecode(corpoRecebido!) as Map<String, dynamic>;
    final raw = (corpo['message'] as Map)['raw'] as String;
    final mime = utf8.decode(base64Url.decode(raw));
    expect(mime, contains('Content-Type: multipart/mixed; boundary='));
    expect(mime, contains('Segue a proposta em anexo.'));
    expect(mime, contains('Content-Type: application/pdf'));
    expect(mime, contains('Content-Disposition: attachment; filename='));
    expect(mime, contains(base64.encode(bytes)));
    expect(urls.where((u) => u.contains('/send')), isEmpty,
        reason: 'o JARVIS nunca pode chamar o envio do Gmail');
    expect(urls.single, '$urlApiGmail/users/me/drafts');

    // Anexo declarado sem bytes: recusa antes de chamar a rede.
    await expectLater(
      google.criarRascunho(rascunho),
      throwsA(isA<GoogleErro>()),
    );
    expect(urls, hasLength(1));
  });

  test('agenda do Google: consulta, cria, remarca e cancela eventos', () async {
    final cofre = _CofreFalso();
    await conectarCofre(cofre);
    final pedidos = <String>[];
    final corpos = <Map<String, dynamic>>[];
    final google = servico(cofre, (request) async {
      final chave = '${request.method} ${request.url.path}'
          '${request.url.query.isEmpty ? '' : '?${request.url.query}'}';
      pedidos.add(chave);
      if (request.method != 'GET' && request.method != 'DELETE') {
        corpos.add(jsonDecode(request.body) as Map<String, dynamic>);
      }
      if (request.method == 'GET' &&
          request.url.path == '/calendar/v3/calendars/primary/events') {
        expect(request.headers['authorization'], 'Bearer tok-1');
        expect(request.url.queryParameters['singleEvents'], 'true');
        expect(request.url.queryParameters['orderBy'], 'startTime');
        return jsonOk({
          'items': [
            {
              'id': 'ev-1',
              'summary': 'Consulta médica',
              'start': {'dateTime': '2026-12-17T12:00:00.000Z'},
              'end': {'dateTime': '2026-12-17T13:00:00.000Z'},
              'attendees': [
                {'email': 'ana@exemplo.com', 'displayName': 'Dra. Ana'},
              ],
            },
          ],
        });
      }
      if (request.method == 'POST' &&
          request.url.path == '/calendar/v3/calendars/primary/events') {
        final corpo = jsonDecode(request.body) as Map<String, dynamic>;
        expect(corpo['summary'], 'Reunião');
        expect(corpo['start'], isA<Map>());
        expect(corpo.containsKey('attendees'), isFalse,
            reason: 'não pode mandar convite por e-mail sem pedir');
        return jsonOk({
          'id': 'ev-2',
          'summary': corpo['summary'],
          'start': corpo['start'],
          'end': corpo['end'],
        });
      }
      if (request.method == 'PATCH' &&
          request.url.path == '/calendar/v3/calendars/primary/events/ev-2') {
        final corpo = jsonDecode(request.body) as Map<String, dynamic>;
        return jsonOk({
          'id': 'ev-2',
          'summary': corpo['summary'],
          'start': corpo['start'],
          'end': corpo['end'],
        });
      }
      if (request.method == 'DELETE' &&
          request.url.path == '/calendar/v3/calendars/primary/events/ev-2') {
        return http.Response('', 204);
      }
      return http.Response('nao esperado: $chave', 500);
    });

    final lista = await google.eventos(
        DateTime(2026, 12, 16), DateTime(2026, 12, 18));
    expect(lista, hasLength(1));
    expect(lista.single.titulo, 'Consulta médica');
    expect(lista.single.participantes, ['Dra. Ana']);
    final consulta = Uri.decodeFull(pedidos.first);
    expect(consulta, contains('timeMin=2026-12-16T00:00:00'));
    expect(consulta, contains('timeMax=2026-12-18T00:00:00'));

    final novo = Compromisso(
      id: '',
      titulo: 'Reunião',
      inicio: DateTime(2026, 12, 22, 15, 0),
      participantes: const ['Maria'],
      criadoEm: agora,
      atualizadoEm: agora,
    );
    final criado = await google.criarEvento(novo);
    expect(criado.id, 'ev-2');
    expect(criado.titulo, 'Reunião');
    expect((corpos.first['description'] as String).contains('Com: Maria'), isTrue);

    final remarcado = await google.atualizarEvento(
        criado.copiarCom(inicio: DateTime(2026, 12, 23, 9, 0)));
    expect(remarcado.id, 'ev-2');
    expect((corpos.last['start'] as Map)['dateTime'],
        contains('2026-12-23T09:00:00'));

    await google.cancelarEvento('ev-2');
    expect(pedidos.where((p) => p.startsWith('POST /calendar')), hasLength(1));
    expect(pedidos.where((p) => p.startsWith('PATCH /calendar')), hasLength(1));
    expect(pedidos.where((p) => p.startsWith('DELETE /calendar')), hasLength(1));
    expect(pedidos.where((p) => p.contains('/send')), isEmpty);
  });

  test('renova o token antes de expirar e mantém o token de renovação',
      () async {
    final cofre = _CofreFalso();
    cofre.valor = jsonEncode(ConexaoGoogle(
      accessToken: 'tok-velho',
      refreshToken: 'ref-1',
      expiraEm: agora.add(const Duration(seconds: 10)),
      escopos: escoposGoogle,
      email: 'maria@gmail.com',
      conectadaEm: agora,
    ).paraJson());
    final auth = <String?>[];
    final google = servico(cofre, (request) async {
      final url = request.url.toString();
      if (url == urlTokenGoogle) {
        expect(request.bodyFields['grant_type'], 'refresh_token');
        expect(request.bodyFields['refresh_token'], 'ref-1');
        expect(request.bodyFields['client_id'], _clienteTeste);
        return jsonOk({
          'access_token': 'tok-novo',
          'expires_in': 3600,
          'scope': escoposGoogleTexto,
        });
      }
      if (url.startsWith('$urlApiAgenda/calendars/primary/events')) {
        auth.add(request.headers['authorization']);
        return jsonOk({'items': <Object>[]});
      }
      return http.Response('nao esperado: $url', 500);
    });

    final lista = await google.eventos(
        DateTime(2026, 12, 16), DateTime(2026, 12, 17));
    expect(lista, isEmpty);
    expect(auth, ['Bearer tok-novo']);
    final salva = ConexaoGoogle.deJson(cofre.valor)!;
    expect(salva.accessToken, 'tok-novo');
    expect(salva.refreshToken, 'ref-1');
    expect(salva.email, 'maria@gmail.com');
  });

  test('resposta 401 renova uma vez e repete o pedido', () async {
    final cofre = _CofreFalso();
    await conectarCofre(cofre);
    final auth = <String?>[];
    final google = servico(cofre, (request) async {
      final url = request.url.toString();
      if (url == urlTokenGoogle) {
        return jsonOk({'access_token': 'tok-2', 'expires_in': 3600});
      }
      if (url.startsWith('$urlApiAgenda/calendars/primary/events')) {
        auth.add(request.headers['authorization']);
        if (auth.length == 1) return http.Response('', 401);
        return jsonOk({'items': <Object>[]});
      }
      return http.Response('nao esperado: $url', 500);
    });
    await google.eventos(DateTime(2026, 12, 16), DateTime(2026, 12, 17));
    expect(auth, ['Bearer tok-1', 'Bearer tok-2']);
  });

  test('renovação recusada apaga os tokens e explica', () async {
    final cofre = _CofreFalso();
    cofre.valor = jsonEncode(ConexaoGoogle(
      accessToken: 'tok-velho',
      refreshToken: 'ref-1',
      expiraEm: agora.add(const Duration(seconds: 10)),
      escopos: escoposGoogle,
      email: 'maria@gmail.com',
      conectadaEm: agora,
    ).paraJson());
    final google = servico(cofre, (request) async {
      if (request.url.toString() == urlTokenGoogle) {
        return http.Response(
            jsonEncode({'error': 'invalid_grant'}), 400,
            headers: {'content-type': 'application/json'});
      }
      return http.Response('nao esperado', 500);
    });
    await expectLater(
      google.eventos(DateTime(2026, 12, 16), DateTime(2026, 12, 17)),
      throwsA(isA<GoogleErro>()
          .having((e) => e.mensagem, 'mensagem', contains('expirou ou foi revogada'))),
    );
    expect(cofre.valor, isNull);
    expect(await google.conexao(), isNull);
  });

  test('revogar apaga os tokens locais mesmo sem resposta do Google', () async {
    final cofre = _CofreFalso();
    await conectarCofre(cofre);
    String? tokenEnviado;
    final google = servico(cofre, (request) async {
      if (request.url.toString() == urlRevogarGoogle) {
        tokenEnviado = request.bodyFields['token'];
        return http.Response('', 200);
      }
      return http.Response('nao esperado', 500);
    });
    expect(await google.revogar(), isTrue);
    expect(tokenEnviado, 'ref-1');
    expect(cofre.valor, isNull);
    expect(cofre.apagou, isTrue);
    expect(await google.conexao(), isNull);

    // Sem rede: tokens locais somem mesmo assim e o aviso é honesto.
    final cofre2 = _CofreFalso();
    await conectarCofre(cofre2);
    final offline = servico(cofre2, (request) async {
      throw Exception('sem rede');
    });
    expect(await offline.revogar(), isFalse);
    expect(cofre2.valor, isNull);
    expect(await offline.conexao(), isNull);

    // Sem conta: nada a revogar, continua “desconectado”.
    final vazio = _CofreFalso();
    final semConta = servico(vazio, (_) async => http.Response('', 500));
    expect(await semConta.revogar(), isTrue);
    expect(vazio.valor, isNull);
  });

  test('erro do Google vira mensagem clara, sem inventar sucesso', () async {
    final cofre = _CofreFalso();
    await conectarCofre(cofre);
    final negado = servico(cofre, (request) async => http.Response(
        jsonEncode({'error': {'message': 'forbidden'}}), 403,
        headers: {'content-type': 'application/json'}));
    await expectLater(
      negado.eventos(DateTime(2026, 12, 16), DateTime(2026, 12, 17)),
      throwsA(isA<GoogleErro>()
          .having((e) => e.mensagem, 'mensagem', contains('recusou este acesso'))),
    );

    final semConta = servico(_CofreFalso(), (_) async => http.Response('', 500));
    await expectLater(
      semConta.eventos(DateTime(2026, 12, 16), DateTime(2026, 12, 17)),
      throwsA(isA<GoogleErro>()
          .having((e) => e.mensagem, 'mensagem', contains('não está conectada'))),
    );
  });
}

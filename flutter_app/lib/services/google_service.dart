import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../core/agenda.dart';
import '../core/conta_google.dart';
import 'conta_google_store.dart';

/// Falha da conexão com o Google, já explicada em português.
class GoogleErro implements Exception {
  const GoogleErro(this.mensagem, {this.semRede = false});

  final String mensagem;

  /// `true` quando o problema foi de rede/tempo, não de autorização.
  final bool semRede;

  @override
  String toString() => mensagem;
}

/// Conexão opcional com Gmail e Google Calendar.
///
/// Login OAuth 2.0 pelo fluxo de dispositivo (o mais simples para aparelho
/// pessoal): o app pede um código curto ao Google, a pessoa autoriza no
/// navegador e o app troca o código por tokens. Não precisa de servidor, de
/// segredo de cliente nem de endereço de retorno.
///
/// Escopos mínimos (`gmail.readonly`, `gmail.compose`, `calendar.events`):
/// lê e-mails, cria rascunhos (nunca chama o envio) e vê/muda eventos.
/// Os tokens ficam no cofre seguro do aparelho; o backup não os leva.
class GoogleService {
  GoogleService({
    http.Client? client,
    ContaGoogleStore? conta,
    ConfiguracaoGoogle? configuracao,
    String? clienteIdAmbiente,
    DateTime Function()? agora,
    Future<void> Function(Duration)? esperar,
  })  : _client = client ?? http.Client(),
        conta = conta ?? ContaGoogleStore(agora: agora),
        configuracao = configuracao ??
            ConfiguracaoGoogle(clienteIdAmbiente: clienteIdAmbiente),
        _agora = agora ?? DateTime.now,
        _esperar = esperar ?? ((d) => Future<void>.delayed(d));

  static const esperaHttp = Duration(seconds: 20);

  final http.Client _client;

  /// Onde os tokens ficam guardados (cofre seguro do aparelho).
  final ContaGoogleStore conta;

  /// Onde fica o ID do cliente OAuth (preferências, não é segredo).
  final ConfiguracaoGoogle configuracao;

  final DateTime Function() _agora;
  final Future<void> Function(Duration) _esperar;

  DateTime get agora => _agora();

  String get clienteId => configuracao.clienteId;

  bool get temClienteId => erroDeClienteId(clienteId) == null;

  /// Conexão pronta para uso, ou `null` quando não conectada/expirada.
  Future<ConexaoGoogle?> conexao() async {
    final atual = await conta.ler();
    if (atual == null) return null;
    return atual.podeUsar(agora) ? atual : null;
  }

  Future<http.Response> _postForm(
      String url, Map<String, String> campos) async {
    try {
      return await _client
          .post(
            Uri.parse(url),
            headers: const {
              'Content-Type': 'application/x-www-form-urlencoded',
              'Accept': 'application/json',
            },
            body: campos,
          )
          .timeout(esperaHttp);
    } on TimeoutException {
      throw const GoogleErro(
        'O Google não respondeu a tempo. Confira a conexão e tente de novo.',
        semRede: true,
      );
    } on GoogleErro {
      rethrow;
    } catch (_) {
      throw const GoogleErro(
        'Não consegui falar com o Google. Confira a conexão e tente de novo.',
        semRede: true,
      );
    }
  }

  Map<String, dynamic>? _jsonDe(http.Response r) {
    try {
      final dados = jsonDecode(utf8.decode(r.bodyBytes));
      if (dados is Map<String, dynamic>) return dados;
      if (dados is Map) return Map<String, dynamic>.from(dados);
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Pede um código curto para a pessoa autorizar no navegador.
  Future<SolicitacaoDispositivo> iniciarLogin() async {
    final erroCliente = erroDeClienteId(clienteId);
    if (erroCliente != null) {
      throw GoogleErro(
        'Falta o ID do cliente OAuth do Google. Ele é grátis: crie em '
        'console.cloud.google.com/apis/credentials, tipo “TVs e dispositivos '
        'de entrada limitada”, e cole na tela de conexão. $erroCliente',
      );
    }
    final r = await _postForm(urlDispositivoGoogle, {
      'client_id': clienteId,
      'scope': escoposGoogleTexto,
    });
    final dados = _jsonDe(r);
    if (dados == null) {
      throw GoogleErro(
          'O Google respondeu de forma inesperada (código ${r.statusCode}).');
    }
    if (r.statusCode >= 400) {
      final codigo = dados['error']?.toString() ?? 'http_${r.statusCode}';
      throw GoogleErro(mensagemDeErroGoogle(codigo));
    }
    final resposta = interpretarSolicitacaoDispositivo(dados, agora: agora);
    final solicitacao = resposta.solicitacao;
    if (solicitacao == null) {
      throw GoogleErro(resposta.erro ?? 'O Google não devolveu o código.');
    }
    return solicitacao;
  }

  /// Espera a pessoa autorizar no navegador e guarda os tokens.
  ///
  /// [ativo] permite parar quando a janela for fechada. Renovações de tempo
  /// seguem o intervalo pedido pelo Google, inclusive no `slow_down`.
  Future<ConexaoGoogle> aguardarLogin(
    SolicitacaoDispositivo solicitacao, {
    bool Function()? ativo,
  }) async {
    var intervalo = solicitacao.intervalo;
    while (true) {
      if (ativo != null && !ativo()) {
        throw const GoogleErro('Login cancelado. Nada foi conectado.');
      }
      if (!agora.isBefore(solicitacao.expiraEm)) {
        throw const GoogleErro(
            'O código expirou. Toque em Conectar de novo para gerar outro.');
      }
      await _esperar(intervalo);
      if (ativo != null && !ativo()) {
        throw const GoogleErro('Login cancelado. Nada foi conectado.');
      }
      final r = await _postForm(urlTokenGoogle, {
        'client_id': clienteId,
        'device_code': solicitacao.deviceCode,
        'grant_type': tipoDispositivoGoogle,
      });
      final dados = _jsonDe(r);
      if (dados == null) {
        throw GoogleErro(
            'O Google respondeu de forma inesperada (código ${r.statusCode}).');
      }
      final resposta = interpretarRespostaToken(dados, agora: agora);
      switch (resposta.estado) {
        case EstadoToken.ok:
          var conexao = resposta.conexao!;
          final email = await _perfilGmail(conexao.accessToken);
          conexao = conexao.copiarCom(
            email: email ?? '',
            escopos: conexao.escopos.isEmpty ? escoposGoogle : null,
          );
          if (!await conta.salvar(conexao)) {
            throw const GoogleErro(
              'Não consegui guardar a conexão no cofre seguro do aparelho. '
              'Nada foi salvo.',
            );
          }
          return conexao;
        case EstadoToken.pendente:
          continue;
        case EstadoToken.lento:
          intervalo =
              resposta.intervalo ?? intervalo + const Duration(seconds: 5);
          continue;
        case EstadoToken.negado:
        case EstadoToken.expirado:
        case EstadoToken.erro:
          throw GoogleErro(resposta.erro ?? 'O Google recusou o login.');
      }
    }
  }

  Future<String?> _perfilGmail(String token) async {
    try {
      final r = await _client.get(
        Uri.parse('$urlApiGmail/users/me/profile'),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      ).timeout(esperaHttp);
      if (r.statusCode != 200) return null;
      final email = _jsonDe(r)?['emailAddress']?.toString().trim() ?? '';
      return email.isEmpty ? null : email;
    } catch (_) {
      return null;
    }
  }

  Future<ConexaoGoogle> garantirToken() async {
    final atual = await conta.ler();
    if (atual == null || !atual.podeUsar(agora)) {
      throw const GoogleErro(
        'Sua conta do Google não está conectada. Conecte em Tarefas → '
        'Agenda de compromissos → Conectar Google (opcional e grátis).',
      );
    }
    if (!atual.expirando(agora)) return atual;
    return _renovar(atual);
  }

  Future<ConexaoGoogle> _renovar(ConexaoGoogle atual) async {
    if (atual.refreshToken.trim().isEmpty) {
      await conta.apagar();
      throw const GoogleErro(
        'A conexão com o Google expirou. Conecte de novo em Tarefas → '
        'Agenda de compromissos.',
      );
    }
    final r = await _postForm(urlTokenGoogle, {
      'client_id': clienteId,
      'refresh_token': atual.refreshToken,
      'grant_type': 'refresh_token',
    });
    final dados = _jsonDe(r);
    final codigo = dados?['error']?.toString() ?? '';
    if (dados == null || r.statusCode >= 400 || codigo.isNotEmpty) {
      final qual = codigo.isEmpty ? 'http_${r.statusCode}' : codigo;
      if (qual == 'invalid_grant' || qual == 'expired_token') {
        await conta.apagar();
        throw const GoogleErro(
          'A autorização do Google expirou ou foi revogada. Conecte de novo '
          'em Tarefas → Agenda de compromissos.',
        );
      }
      throw GoogleErro(mensagemDeErroGoogle(qual));
    }
    final resposta = interpretarRespostaToken(dados, agora: agora);
    final renovada = resposta.conexao;
    if (renovada == null) {
      await conta.apagar();
      throw const GoogleErro(
          'Não consegui renovar a conexão com o Google. Conecte de novo.');
    }
    final nova = ConexaoGoogle(
      accessToken: renovada.accessToken,
      refreshToken: renovada.refreshToken.isEmpty
          ? atual.refreshToken
          : renovada.refreshToken,
      expiraEm: renovada.expiraEm,
      escopos: renovada.escopos.isEmpty ? atual.escopos : renovada.escopos,
      email: atual.email,
      conectadaEm: atual.conectadaEm,
    );
    await conta.salvar(nova);
    return nova;
  }

  Future<http.Response> _enviarApi(
    ConexaoGoogle conexao,
    String metodo,
    Uri uri,
    Map<String, Object?>? corpo,
  ) async {
    final headers = <String, String>{
      'Authorization': 'Bearer ${conexao.accessToken}',
      'Accept': 'application/json',
      if (corpo != null) 'Content-Type': 'application/json; charset=utf-8',
    };
    final texto = corpo == null ? null : jsonEncode(corpo);
    try {
      switch (metodo) {
        case 'GET':
          return await _client.get(uri, headers: headers).timeout(esperaHttp);
        case 'POST':
          return await _client
              .post(uri, headers: headers, body: texto)
              .timeout(esperaHttp);
        case 'PATCH':
          return await _client
              .patch(uri, headers: headers, body: texto)
              .timeout(esperaHttp);
        case 'DELETE':
          return await _client
              .delete(uri, headers: headers)
              .timeout(esperaHttp);
        default:
          throw StateError('Método HTTP não suportado: $metodo');
      }
    } on TimeoutException {
      throw const GoogleErro(
        'O Google não respondeu a tempo. Confira a conexão e tente de novo.',
        semRede: true,
      );
    } on GoogleErro {
      rethrow;
    } catch (_) {
      throw const GoogleErro(
        'Não consegui falar com o Google. Confira a conexão e tente de novo.',
        semRede: true,
      );
    }
  }

  String _mensagemDeHttp(http.Response r) {
    switch (r.statusCode) {
      case 400:
        return 'O Google não aceitou os dados enviados. Nada foi feito.';
      case 401:
        return 'Sua autorização do Google expirou ou foi revogada. Conecte de novo.';
      case 403:
        return 'O Google recusou este acesso. Confira se as permissões foram aceitas ao conectar.';
      case 404:
      case 410:
        return 'Não encontrei esse item no Google (pode ter sido apagado em outro lugar).';
      case 429:
      case 503:
        return 'O Google está ocupado agora. Tente de novo em instantes.';
      default:
        if (r.statusCode >= 500) {
          return 'O Google teve um erro interno. Tente de novo em instantes.';
        }
        return 'O Google recusou o pedido (código ${r.statusCode}).';
    }
  }

  Future<Map<String, dynamic>> _apiJson(
    String metodo,
    String url, {
    Map<String, dynamic>? query,
    Map<String, Object?>? corpo,
  }) async {
    var conexao = await garantirToken();
    final base = Uri.parse(url);
    final uri = query == null ? base : base.replace(queryParameters: query);
    var r = await _enviarApi(conexao, metodo, uri, corpo);
    if (r.statusCode == 401) {
      // O acesso pode ter expirado ou sido revogado antes da hora: renova uma vez.
      conexao = await _renovar(conexao);
      r = await _enviarApi(conexao, metodo, uri, corpo);
    }
    if (r.statusCode >= 400) {
      throw GoogleErro(_mensagemDeHttp(r));
    }
    return _jsonDe(r) ?? <String, dynamic>{};
  }

  // ---------------------------------------------------------------- Gmail

  Future<List<String>> _idsDeMensagens(String consulta) async {
    final dados = await _apiJson(
      'GET',
      '$urlApiGmail/users/me/messages',
      query: {
        'q': consulta,
        'maxResults': '$limiteEmailsImportantes',
      },
    );
    final mensagens = dados['messages'];
    if (mensagens is! List) return const [];
    return [
      for (final m in mensagens)
        if (m is Map && (m['id']?.toString().trim() ?? '').isNotEmpty)
          m['id'].toString().trim(),
    ];
  }

  /// Lê os e-mails importantes de hoje; se não houver marcados, lê os não lidos.
  Future<List<EmailImportante>> emailsImportantes({DateTime? agora}) async {
    final quando = agora ?? this.agora;
    var ids = await _idsDeMensagens(consultaGmailImportantes(quando));
    if (ids.isEmpty) {
      ids = await _idsDeMensagens(consultaGmailNaoLidos(quando));
    }
    final emails = <EmailImportante>[];
    for (final id in ids.take(limiteEmailsImportantes)) {
      final dados = await _apiJson(
        'GET',
        '$urlApiGmail/users/me/messages/${Uri.encodeComponent(id)}',
        query: {
          'format': 'metadata',
          'metadataHeaders': ['From', 'Subject'],
        },
      );
      final email = emailDeMensagemGmail(dados, id: id);
      if (email != null) emails.add(email);
    }
    return ordenarEmailsImportantes(emails);
  }

  /// Cria um rascunho no Gmail e devolve o identificador dele.
  ///
  /// Com [anexoBytes], o rascunho leva o documento anexado em
  /// `multipart/mixed`. Nunca chama o envio: quem revisa e toca em Enviar é a
  /// pessoa no Gmail.
  Future<String> criarRascunho(RascunhoEmail rascunho,
      {List<int>? anexoBytes}) async {
    if (extrairEmail(rascunho.email) == null) {
      throw const GoogleErro(
          'O endereço de e-mail do destinatário não parece válido.');
    }
    if (rascunho.anexo != null && (anexoBytes == null || anexoBytes.isEmpty)) {
      throw const GoogleErro('O anexo está sem conteúdo. Nada foi salvo.');
    }
    final dados = await _apiJson(
      'POST',
      '$urlApiGmail/users/me/drafts',
      corpo: corpoDeRascunhoGmail(rascunho, anexoBytes: anexoBytes),
    );
    final id = dados['id']?.toString().trim() ?? '';
    if (id.isEmpty) {
      throw const GoogleErro(
          'O Gmail não confirmou a criação do rascunho. Nada foi salvo.');
    }
    return id;
  }

  /// Envia um e-mail pelo Gmail. Só é chamado depois que a pessoa responde
  /// “sim” na tela: o JARVIS nunca manda sozinho. Usa o escopo `gmail.compose`.
  Future<String> enviarEmail(RascunhoEmail rascunho,
      {List<int>? anexoBytes}) async {
    if (extrairEmail(rascunho.email) == null) {
      throw const GoogleErro(
          'O endereço de e-mail do destinatário não parece válido. Nada foi enviado.');
    }
    if (rascunho.anexo != null && (anexoBytes == null || anexoBytes.isEmpty)) {
      throw const GoogleErro('O anexo está sem conteúdo. Nada foi enviado.');
    }
    final dados = await _apiJson(
      'POST',
      '$urlApiGmail/users/me/messages/send',
      corpo: corpoDeEnvioGmail(rascunho, anexoBytes: anexoBytes),
    );
    final id = dados['id']?.toString().trim() ?? '';
    if (id.isEmpty) {
      throw const GoogleErro(
          'O Gmail não confirmou o envio. Confira em Enviados antes de repetir.');
    }
    return id;
  }

  /// Move um e-mail para a lixeira do Gmail. Não apaga de vez: a pessoa pode
  /// recuperar na lixeira. Usa o escopo `gmail.modify`.
  Future<void> apagarEmail(String id) async {
    final limpo = id.trim();
    if (limpo.isEmpty) {
      throw const GoogleErro(
          'Não identifiquei o e-mail no Gmail. Nada foi apagado.');
    }
    try {
      await _apiJson('POST',
          '$urlApiGmail/users/me/messages/${Uri.encodeComponent(limpo)}/trash');
    } on GoogleErro catch (falha) {
      if (falha.mensagem.contains('recusou este acesso')) {
        throw const GoogleErro(
            'O Gmail recusou mover para a lixeira. Conecte a conta Google de '
            'novo em Tarefas → Agenda de compromissos → Conectar Google para '
            'aceitar a permissão de lixeira. Nada foi apagado.');
      }
      rethrow;
    }
  }

  // --------------------------------------------------------------- Agenda

  Future<List<Compromisso>> eventos(DateTime inicio, DateTime fim) async {
    final dados = await _apiJson(
      'GET',
      '$urlApiAgenda/calendars/primary/events',
      query: {
        'timeMin': rfc3339ComFuso(inicio),
        'timeMax': rfc3339ComFuso(fim),
        'singleEvents': 'true',
        'orderBy': 'startTime',
        'maxResults': '$limiteEventosGoogle',
      },
    );
    return eventosDeGoogle(dados, agora: agora);
  }

  Compromisso _comId(Compromisso c, String id) => Compromisso(
        id: id,
        titulo: c.titulo,
        inicio: c.inicio,
        duracaoMinutos: c.duracaoMinutos,
        participantes: c.participantes,
        local: c.local,
        notas: c.notas,
        criadoEm: c.criadoEm,
        atualizadoEm: agora,
      );

  Future<Compromisso> criarEvento(Compromisso c) async {
    final dados = await _apiJson(
      'POST',
      '$urlApiAgenda/calendars/primary/events',
      corpo: corpoEventoGoogle(c),
    );
    final salvo = eventoDeGoogle(dados, agora: agora);
    if (salvo != null) return salvo;
    final id = dados['id']?.toString().trim() ?? '';
    if (id.isEmpty) {
      throw const GoogleErro(
          'O Google Agenda não confirmou a criação do evento. Nada foi salvo.');
    }
    return _comId(c, id);
  }

  Future<Compromisso> atualizarEvento(Compromisso c) async {
    if (c.id.trim().isEmpty) {
      throw const GoogleErro('Evento sem identificador para remarcar.');
    }
    final dados = await _apiJson(
      'PATCH',
      '$urlApiAgenda/calendars/primary/events/${Uri.encodeComponent(c.id)}',
      corpo: corpoEventoGoogle(c),
    );
    final salvo = eventoDeGoogle(dados, agora: agora);
    return salvo ?? _comId(c, c.id);
  }

  Future<void> cancelarEvento(String id) async {
    if (id.trim().isEmpty) {
      throw const GoogleErro('Evento sem identificador para cancelar.');
    }
    await _apiJson(
      'DELETE',
      '$urlApiAgenda/calendars/primary/events/${Uri.encodeComponent(id)}',
    );
  }

  // -------------------------------------------------------------- revogar

  /// Revoga a conexão no Google (quando dá) e apaga os tokens locais.
  ///
  /// Devolve `false` quando os tokens locais foram apagados, mas não foi
  /// possível avisar o Google agora (sem rede). Depois disso o app não usa
  /// mais a conta: sem tokens locais, não há acesso.
  Future<bool> revogar() async {
    final atual = await conta.ler();
    var avisou = true;
    if (atual != null) {
      final token = atual.refreshToken.trim().isNotEmpty
          ? atual.refreshToken.trim()
          : atual.accessToken.trim();
      if (token.isNotEmpty) {
        try {
          final r = await _client.post(
            Uri.parse(urlRevogarGoogle),
            headers: const {
              'Content-Type': 'application/x-www-form-urlencoded',
            },
            body: {'token': token},
          ).timeout(esperaHttp);
          // 400 = token já inválido ou já revogado: para o app, está revogado.
          avisou = r.statusCode < 400 || r.statusCode == 400;
        } catch (_) {
          avisou = false;
        }
      }
    }
    final apagou = await conta.apagar();
    if (!apagou) {
      throw const GoogleErro(
        'Não consegui apagar os tokens do Google deste aparelho. Tente de novo.',
      );
    }
    return avisou;
  }
}

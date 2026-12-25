/// Conexão opcional com Gmail e Google Calendar — OAuth 2.0 gratuito, escopos
/// mínimos e dados no formato do Google.
///
/// Dart puro: sem Flutter, sem plugin e sem rede. O login e as chamadas HTTP
/// ficam em `services/google_service.dart`; os tokens ficam no cofre seguro do
/// aparelho (`services/conta_google_store.dart`) e nunca entram no backup.
///
/// Escopos mínimos escolhidos:
/// - `gmail.readonly`: só ler e-mails (não apaga, não marca, não envia);
/// - `gmail.compose`: criar rascunhos — o JARVIS nunca chama o envio;
/// - `calendar.events`: ver e mudar eventos da agenda, sem configurações da
///   conta nem compartilhamento de calendário.
library;

import 'dart:convert';

import 'agenda.dart';

const escopoGmailLeitura = 'https://www.googleapis.com/auth/gmail.readonly';
const escopoGmailRascunho = 'https://www.googleapis.com/auth/gmail.compose';

/// Mover e-mail para a lixeira. Não apaga de vez: a pessoa recupera no Gmail.
const escopoGmailLixeira = 'https://www.googleapis.com/auth/gmail.modify';
const escopoAgendaGoogle = 'https://www.googleapis.com/auth/calendar.events';

/// Os únicos escopos pedidos ao Google. Envio usa `gmail.compose` e só acontece
/// depois do “sim”; `gmail.modify` serve só para a lixeira (nada é apagado de vez).
const escoposGoogle = <String>[
  escopoGmailLeitura,
  escopoGmailRascunho,
  escopoGmailLixeira,
  escopoAgendaGoogle,
];

/// Escopos separados por espaço, como o OAuth pede.
const escoposGoogleTexto =
    '$escopoGmailLeitura $escopoGmailRascunho $escopoGmailLixeira $escopoAgendaGoogle';

/// Texto curto das permissões para explicar antes de conectar.
const descricaoEscoposGoogle =
    'Ler e responder e-mails, criar rascunhos, enviar só depois do seu sim, '
    'mover e-mails para a lixeira e ver e mudar eventos da agenda.';

const urlDispositivoGoogle = 'https://oauth2.googleapis.com/device/code';
const urlTokenGoogle = 'https://oauth2.googleapis.com/token';
const urlRevogarGoogle = 'https://oauth2.googleapis.com/revoke';
const urlApiGmail = 'https://gmail.googleapis.com/gmail/v1';
const urlApiAgenda = 'https://www.googleapis.com/calendar/v3';
const urlVerificacaoGoogle = 'https://www.google.com/device';
const urlConsoleGoogle = 'https://console.cloud.google.com/apis/credentials';
const tipoDispositivoGoogle = 'urn:ietf:params:oauth:grant-type:device_code';

/// Quantos e-mails entram no resumo do dia.
const limiteEmailsImportantes = 8;

/// Teto de eventos lidos em uma consulta à agenda do Google.
const limiteEventosGoogle = 100;

/// Renova o acesso um pouco antes de expirar.
const margemExpiracaoToken = Duration(seconds: 60);

/// Tamanho máximo do trecho de cada e-mail mostrado no resumo.
const tamanhoMaximoResumoEmail = 180;

String _semAcento(String texto) {
  const de = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
  const para = 'aaaaaeeeeiiiiooooouuuucn';
  final saida = StringBuffer();
  for (final rune in texto.toLowerCase().runes) {
    final caractere = String.fromCharCode(rune);
    final indice = de.indexOf(caractere);
    saida.write(indice < 0 ? caractere : para[indice]);
  }
  return saida.toString();
}

String _normalizar(String texto) => _semAcento(texto)
    .replaceAll(RegExp(r'[^a-z0-9@.:/+-]+'), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

String _dois(int v) => v.toString().padLeft(2, '0');

// ------------------------------------------------------------- conexão

/// Tokens e dados da conta Google conectada. Nunca aparece em texto de log:
/// `toString` mostra só o e-mail.
class ConexaoGoogle {
  const ConexaoGoogle({
    required this.accessToken,
    required this.refreshToken,
    required this.expiraEm,
    required this.escopos,
    this.email = '',
    required this.conectadaEm,
  });

  final String accessToken;
  final String refreshToken;
  final DateTime expiraEm;
  final List<String> escopos;
  final String email;
  final DateTime conectadaEm;

  bool expirando(DateTime agora) =>
      !expiraEm.isAfter(agora.add(margemExpiracaoToken));

  /// Dá para usar agora ou renovar com o token de renovação.
  bool podeUsar(DateTime agora) =>
      refreshToken.trim().isNotEmpty || !expirando(agora);

  ConexaoGoogle copiarCom({
    String? accessToken,
    String? refreshToken,
    DateTime? expiraEm,
    List<String>? escopos,
    String? email,
    DateTime? conectadaEm,
  }) =>
      ConexaoGoogle(
        accessToken: accessToken ?? this.accessToken,
        refreshToken: refreshToken ?? this.refreshToken,
        expiraEm: expiraEm ?? this.expiraEm,
        escopos: escopos ?? this.escopos,
        email: email ?? this.email,
        conectadaEm: conectadaEm ?? this.conectadaEm,
      );

  Map<String, Object?> paraJson() => <String, Object?>{
        'accessToken': accessToken,
        'refreshToken': refreshToken,
        'expiraEm': expiraEm.toIso8601String(),
        'escopos': escopos.toList(),
        'email': email,
        'conectadaEm': conectadaEm.toIso8601String(),
      };

  static ConexaoGoogle? deJson(String? bruto) {
    if (bruto == null || bruto.trim().isEmpty) return null;
    try {
      final dados = jsonDecode(bruto);
      if (dados is! Map) return null;
      final access = dados['accessToken'];
      final expira = DateTime.tryParse(dados['expiraEm'] as String? ?? '');
      if (access is! String || access.trim().isEmpty || expira == null) {
        return null;
      }
      final escoposBrutos = dados['escopos'];
      final escopos = escoposBrutos is List
          ? escoposBrutos
              .whereType<String>()
              .map((e) => e.trim())
              .where((e) => e.isNotEmpty)
              .toList()
          : const <String>[];
      final conectada =
          DateTime.tryParse(dados['conectadaEm'] as String? ?? '') ??
              DateTime.fromMillisecondsSinceEpoch(0);
      return ConexaoGoogle(
        accessToken: access.trim(),
        refreshToken: dados['refreshToken'] is String
            ? (dados['refreshToken'] as String).trim()
            : '',
        expiraEm: expira,
        escopos: escopos,
        email:
            dados['email'] is String ? (dados['email'] as String).trim() : '',
        conectadaEm: conectada,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  String toString() =>
      'ConexaoGoogle(${email.trim().isEmpty ? 'conta Google' : email})';
}

/// O que o app precisa mostrar para a pessoa autorizar o login no navegador.
class SolicitacaoDispositivo {
  const SolicitacaoDispositivo({
    required this.deviceCode,
    required this.userCode,
    required this.urlVerificacao,
    required this.intervalo,
    required this.expiraEm,
  });

  final String deviceCode;
  final String userCode;
  final String urlVerificacao;
  final Duration intervalo;
  final DateTime expiraEm;
}

class RespostaDispositivo {
  const RespostaDispositivo({this.solicitacao, this.erro});
  final SolicitacaoDispositivo? solicitacao;
  final String? erro;
}

/// Mensagem em português para um código de erro do OAuth do Google.
String mensagemDeErroGoogle(String codigo) {
  switch (codigo.trim()) {
    case 'invalid_client':
    case 'unauthorized_client':
      return 'O ID do cliente OAuth não foi aceito. Confira o ID e se o cliente é do tipo '
          '“TVs e dispositivos de entrada limitada”.';
    case 'invalid_grant':
      return 'A autorização do Google expirou ou foi revogada. Conecte de novo.';
    case 'invalid_scope':
      return 'O Google recusou as permissões pedidas.';
    case 'access_denied':
      return 'Você não autorizou a conexão com o Google. Nada foi conectado.';
    case 'expired_token':
      return 'O código expirou. Toque em Conectar de novo para gerar outro.';
    case 'authorization_pending':
      return 'Aguardando você autorizar no navegador…';
    case 'slow_down':
      return 'O Google pediu para esperar um pouco mais entre as verificações.';
    default:
      return 'O Google recusou o pedido (código: $codigo).';
  }
}

/// Lê a resposta de `device/code`.
RespostaDispositivo interpretarSolicitacaoDispositivo(
  Object? json, {
  required DateTime agora,
}) {
  if (json is! Map) {
    return const RespostaDispositivo(
        erro: 'O Google respondeu de forma inesperada.');
  }
  final erro = json['error']?.toString().trim() ?? '';
  if (erro.isNotEmpty) {
    return RespostaDispositivo(erro: mensagemDeErroGoogle(erro));
  }
  final deviceCode = json['device_code']?.toString().trim() ?? '';
  final userCode = json['user_code']?.toString().trim() ?? '';
  if (deviceCode.isEmpty || userCode.isEmpty) {
    return const RespostaDispositivo(
        erro: 'O Google não devolveu o código de conexão.');
  }
  final urlBruta = (json['verification_url'] ??
          json['verification_uri'] ??
          json['verification_uri_complete'] ??
          urlVerificacaoGoogle)
      .toString()
      .trim();
  final url = urlBruta.isEmpty ? urlVerificacaoGoogle : urlBruta;
  final expiraSeg =
      json['expires_in'] is num ? (json['expires_in'] as num).toInt() : 1800;
  final intervaloSeg =
      json['interval'] is num ? (json['interval'] as num).toInt() : 5;
  return RespostaDispositivo(
    solicitacao: SolicitacaoDispositivo(
      deviceCode: deviceCode,
      userCode: userCode,
      urlVerificacao: url,
      intervalo: Duration(seconds: intervaloSeg < 1 ? 1 : intervaloSeg),
      expiraEm: agora.add(Duration(seconds: expiraSeg < 60 ? 60 : expiraSeg)),
    ),
  );
}

enum EstadoToken { ok, pendente, lento, negado, expirado, erro }

class RespostaToken {
  const RespostaToken._(this.estado, {this.conexao, this.erro, this.intervalo});

  const RespostaToken.pendente() : this._(EstadoToken.pendente);
  const RespostaToken.negado(String mensagem)
      : this._(EstadoToken.negado, erro: mensagem);
  const RespostaToken.expirado(String mensagem)
      : this._(EstadoToken.expirado, erro: mensagem);
  const RespostaToken.erro(String mensagem)
      : this._(EstadoToken.erro, erro: mensagem);
  const RespostaToken.lento(Duration intervalo)
      : this._(EstadoToken.lento, intervalo: intervalo);
  const RespostaToken.ok(ConexaoGoogle conexao)
      : this._(EstadoToken.ok, conexao: conexao);

  final EstadoToken estado;
  final ConexaoGoogle? conexao;
  final String? erro;
  final Duration? intervalo;

  bool get ok => estado == EstadoToken.ok;
}

/// Lê a resposta de `token` (login por dispositivo ou renovação).
RespostaToken interpretarRespostaToken(Object? json,
    {required DateTime agora}) {
  if (json is! Map) {
    return const RespostaToken.erro('O Google respondeu de forma inesperada.');
  }
  final erro = json['error']?.toString().trim() ?? '';
  if (erro.isNotEmpty) {
    switch (erro) {
      case 'authorization_pending':
        return const RespostaToken.pendente();
      case 'slow_down':
        final seg =
            json['interval'] is num ? (json['interval'] as num).toInt() : 10;
        return RespostaToken.lento(Duration(seconds: seg < 1 ? 1 : seg));
      case 'access_denied':
        return RespostaToken.negado(mensagemDeErroGoogle(erro));
      case 'expired_token':
        return RespostaToken.expirado(mensagemDeErroGoogle(erro));
      default:
        return RespostaToken.erro(mensagemDeErroGoogle(erro));
    }
  }
  final access = json['access_token']?.toString().trim() ?? '';
  if (access.isEmpty) {
    return const RespostaToken.erro('O Google não devolveu o acesso.');
  }
  final expiraSeg =
      json['expires_in'] is num ? (json['expires_in'] as num).toInt() : 3600;
  final escopos = (json['scope']?.toString() ?? '')
      .split(RegExp(r'\s+'))
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();
  return RespostaToken.ok(ConexaoGoogle(
    accessToken: access,
    refreshToken: json['refresh_token']?.toString().trim() ?? '',
    expiraEm: agora.add(Duration(seconds: expiraSeg < 60 ? 60 : expiraSeg)),
    escopos: escopos,
    conectadaEm: agora,
  ));
}

/// Valida o ID do cliente OAuth colado pela pessoa (não é segredo).
String? erroDeClienteId(String bruto) {
  final id = bruto.trim();
  if (id.isEmpty) return 'Cole o ID do cliente OAuth do Google.';
  if (id.startsWith('GOCSPX-')) {
    return 'Esse é o segredo do cliente; o JARVIS não precisa dele. '
        'Cole o ID, que termina em .apps.googleusercontent.com.';
  }
  if (RegExp(r'\s').hasMatch(id) || id.length > 300) {
    return 'O ID do cliente não pode ter espaços nem passar de 300 caracteres.';
  }
  if (!id.endsWith('.apps.googleusercontent.com')) {
    return 'O ID do cliente termina em .apps.googleusercontent.com.';
  }
  return null;
}

// --------------------------------------------------------------- e-mails

/// Um e-mail do dia, já resumido para leitura em voz alta ou em texto.
class EmailImportante {
  const EmailImportante({
    this.id = '',
    required this.remetente,
    this.emailRemetente = '',
    required this.assunto,
    this.resumo = '',
    this.pedeResposta = false,
  });

  /// Identificador do Gmail; vazio quando o e-mail veio de teste ou resumo.
  final String id;
  final String remetente;
  final String emailRemetente;
  final String assunto;
  final String resumo;
  final bool pedeResposta;
}

/// Separa `Maria Silva <maria@exemplo.com>` em nome e endereço.
({String nome, String email}) separarRemetente(String cabecalho) {
  final texto = cabecalho.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (texto.isEmpty) return (nome: '', email: '');
  final email = extrairEmail(texto) ?? '';
  var nome = texto;
  final entreAspas = RegExp(r'^\s*"?([^"<]+?)"?\s*<').firstMatch(texto);
  if (entreAspas != null) {
    nome = entreAspas.group(1)!.trim();
  } else if (email.isNotEmpty) {
    nome =
        texto.replaceAll(email, '').replaceAll(RegExp(r'[<>"\s]+'), ' ').trim();
  }
  if (nome.isEmpty) nome = email;
  return (nome: nome, email: email);
}

String _limparResumo(String bruto) {
  var texto = bruto
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&nbsp;', ' ')
      .replaceAll(RegExp(r'<[^>]+>'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (texto.length > tamanhoMaximoResumoEmail) {
    texto = '${texto.substring(0, tamanhoMaximoResumoEmail - 1).trim()}…';
  }
  return texto;
}

/// Heurística simples: o e-mail parece pedir uma resposta sua?
bool parecePedirResposta(String assunto, String resumo) {
  final texto = _semAcento('$assunto $resumo');
  if (texto.contains('?')) return true;
  const gatilhos = <String>[
    'confirma',
    'confirmar',
    'confirmacao',
    'responda',
    'responder',
    'aguardo',
    'preciso',
    'precisamos',
    'urgente',
    'prazo',
    'me avise',
    'retorno',
    'aprova',
    'aprovacao',
    'qual a sua',
    'qual o seu',
    'quando pode',
    'voce pode',
    'favor responder',
    'duvida',
    'pendente',
  ];
  return gatilhos.any(texto.contains);
}

/// Lê uma mensagem do Gmail no formato `metadata` (From/Subject e trecho).
EmailImportante? emailDeMensagemGmail(Object? json, {String id = ''}) {
  if (json is! Map) return null;
  var de = '';
  var assunto = '';
  final payload = json['payload'];
  if (payload is Map) {
    final headers = payload['headers'];
    if (headers is List) {
      for (final h in headers) {
        if (h is! Map) continue;
        final nome = (h['name']?.toString() ?? '').toLowerCase().trim();
        final valor = h['value']?.toString() ?? '';
        if (nome == 'from') de = valor;
        if (nome == 'subject') assunto = valor;
      }
    }
  }
  final remetente = separarRemetente(de);
  final assuntoLimpo = assunto.replaceAll(RegExp(r'\s+'), ' ').trim();
  final resumo = _limparResumo(json['snippet']?.toString() ?? '');
  if (remetente.nome.isEmpty && assuntoLimpo.isEmpty && resumo.isEmpty) {
    return null;
  }
  return EmailImportante(
    id: id.trim(),
    remetente:
        remetente.nome.isEmpty ? 'Remetente desconhecido' : remetente.nome,
    emailRemetente: remetente.email,
    assunto: assuntoLimpo.isEmpty ? '(sem assunto)' : assuntoLimpo,
    resumo: resumo,
    pedeResposta: parecePedirResposta(assuntoLimpo, resumo),
  );
}

/// Quem pede resposta vem primeiro; depois quem tem nome/assunto.
List<EmailImportante> ordenarEmailsImportantes(List<EmailImportante> lista) {
  final copia = List<EmailImportante>.of(lista);
  final indices = <EmailImportante, int>{
    for (var i = 0; i < lista.length; i++) lista[i]: i,
  };
  copia.sort((a, b) {
    if (a.pedeResposta != b.pedeResposta) return a.pedeResposta ? -1 : 1;
    return (indices[a] ?? 0).compareTo(indices[b] ?? 0);
  });
  return copia.length > limiteEmailsImportantes
      ? copia.sublist(0, limiteEmailsImportantes)
      : copia;
}

/// Chave estável de um e-mail no resumo, para ligar a sugestão de resposta.
String chaveEmailImportante(EmailImportante e) =>
    '${e.emailRemetente.trim().toLowerCase()}|'
    '${e.remetente.trim().toLowerCase()}|${e.assunto.trim().toLowerCase()}';

/// Texto do resumo do dia: remetente, assunto, o que cada um quer e, quando
/// houver, a resposta sugerida (mapa por [chaveEmailImportante]).
String resumoDeEmails(
  List<EmailImportante> emails, {
  required DateTime agora,
  String periodo = 'hoje',
  Map<String, String> sugestoes = const {},
}) {
  final dia = '${_dois(agora.day)}/${_dois(agora.month)}';
  final lista = ordenarEmailsImportantes(emails);
  if (lista.isEmpty) {
    return 'Nenhum e-mail importante $periodo ($dia).';
  }
  final linhas = <String>[
    'E-mails importantes $periodo ($dia) (${lista.length}):',
  ];
  for (final e in lista) {
    final quem = e.emailRemetente.trim().isEmpty
        ? e.remetente
        : '${e.remetente} <${e.emailRemetente}>';
    final quer = e.resumo.isEmpty ? '' : ': ${e.resumo}';
    final marca = e.pedeResposta ? ' — pede resposta' : '';
    linhas.add('• $quem — ${e.assunto}$quer$marca');
    final sugestao = sugestoes[chaveEmailImportante(e)]?.trim() ?? '';
    if (sugestao.isNotEmpty) {
      var curta = sugestao.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (curta.length > 300) curta = '${curta.substring(0, 297)}…';
      linhas.add('  Resposta sugerida: $curta');
    }
  }
  final pedem =
      lista.where((e) => e.pedeResposta).map((e) => e.remetente).toList();
  linhas.add('');
  linhas.add(pedem.isEmpty
      ? 'Nenhum parece pedir resposta.'
      : 'Pedem resposta: ${pedem.join(', ')}.');
  return linhas.join('\n');
}

int _inicioDoDiaEmSegundos(DateTime agora) =>
    DateTime(agora.year, agora.month, agora.day).millisecondsSinceEpoch ~/ 1000;

/// Consulta Gmail: caixa de entrada de hoje, marcados como importantes.
String consultaGmailImportantes(DateTime agora) =>
    'in:inbox after:${_inicioDoDiaEmSegundos(agora)} is:important';

/// Consulta Gmail de reserva: caixa de entrada de hoje ainda não lida.
String consultaGmailNaoLidos(DateTime agora) =>
    'in:inbox after:${_inicioDoDiaEmSegundos(agora)} is:unread';

String _semQuebraDeLinha(String texto) =>
    texto.replaceAll(RegExp(r'[\r\n]+'), ' ').trim();

String _cabecalhoCodificado(String texto) =>
    '=?UTF-8?B?${base64.encode(utf8.encode(_semQuebraDeLinha(texto)))}?=';

/// Mensagem simples (texto sem formatação) do rascunho, em MIME.
const _limiteAnexoMime = limiteAnexoEmailBytes;
const _fronteiraAnexo = '----=_JarvisAnexo_8f2c1d';

String _nomeAnexoMime(String nome) {
  var limpo = nome.trim().split(RegExp(r'[\\/]')).last;
  limpo = limpo
      .replaceAll(RegExp(r'[\x00-\x1f\x7f"\\\\]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (limpo.isEmpty) limpo = 'anexo';
  return limpo;
}

String _nomeAnexoAscii(String nome) {
  final saida = StringBuffer();
  for (final rune in nome.runes) {
    if (rune >= 32 && rune < 127 && rune != 34 && rune != 92) {
      saida.writeCharCode(rune);
    } else {
      saida.write('_');
    }
  }
  final texto = saida.toString().trim();
  return texto.isEmpty ? 'anexo' : texto;
}

String _mimeSeguro(String mime) {
  final limpo = mime.trim();
  return RegExp(r'^[A-Za-z0-9.+-]+/[A-Za-z0-9.+-]+$').hasMatch(limpo)
      ? limpo
      : 'application/octet-stream';
}

String _base64EmLinhas(List<int> bytes) {
  final texto = base64.encode(bytes);
  final saida = StringBuffer();
  for (var i = 0; i < texto.length; i += 76) {
    if (i > 0) saida.write('\r\n');
    final fim = i + 76 > texto.length ? texto.length : i + 76;
    saida.write(texto.substring(i, fim));
  }
  return saida.toString();
}

/// Mensagem RFC 2822 do rascunho. Com anexo, vira `multipart/mixed` com o
/// documento em base64; [anexoBytes] é obrigatório nesse caso.
String mimeDeRascunho(RascunhoEmail rascunho, {List<int>? anexoBytes}) {
  final para = _semQuebraDeLinha(rascunho.email);
  final assunto = _semQuebraDeLinha(rascunho.assunto);
  final corpo = rascunho.corpo.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  final anexo = rascunho.anexo;
  if (anexo == null) {
    return 'To: $para\r\n'
        'Subject: ${_cabecalhoCodificado(assunto)}\r\n'
        'MIME-Version: 1.0\r\n'
        'Content-Type: text/plain; charset=UTF-8\r\n'
        'Content-Transfer-Encoding: 8bit\r\n'
        '\r\n'
        '$corpo\r\n';
  }
  final bytes = anexoBytes;
  if (bytes == null || bytes.isEmpty) {
    throw StateError('O anexo “${anexo.nome}” está sem conteúdo.');
  }
  if (bytes.length > _limiteAnexoMime) {
    throw StateError('O anexo “${anexo.nome}” passa do limite de 3 MB.');
  }
  final nome = _nomeAnexoMime(anexo.nome);
  final ascii = _nomeAnexoAscii(nome);
  final tipo = _mimeSeguro(anexo.mime);
  final nomeCodificado = Uri.encodeComponent(nome);
  return 'To: $para\r\n'
      'Subject: ${_cabecalhoCodificado(assunto)}\r\n'
      'MIME-Version: 1.0\r\n'
      'Content-Type: multipart/mixed; boundary="$_fronteiraAnexo"\r\n'
      '\r\n'
      '--$_fronteiraAnexo\r\n'
      'Content-Type: text/plain; charset=UTF-8\r\n'
      'Content-Transfer-Encoding: 8bit\r\n'
      '\r\n'
      '$corpo\r\n'
      '--$_fronteiraAnexo\r\n'
      'Content-Type: $tipo; name="$ascii"\r\n'
      'Content-Transfer-Encoding: base64\r\n'
      'Content-Disposition: attachment; filename="$ascii"; '
      "filename*=UTF-8''$nomeCodificado\r\n"
      '\r\n'
      '${_base64EmLinhas(bytes)}\r\n'
      '--$_fronteiraAnexo--\r\n';
}

/// Corpo da chamada `users/me/drafts`: mensagem pronta em base64url.
Map<String, Object?> corpoDeRascunhoGmail(
  RascunhoEmail rascunho, {
  List<int>? anexoBytes,
}) =>
    <String, Object?>{
      'message': <String, Object?>{
        'raw': base64Url.encode(
            utf8.encode(mimeDeRascunho(rascunho, anexoBytes: anexoBytes))),
      },
    };

/// Corpo da chamada `users/me/messages/send`: mensagem pronta em base64url.
Map<String, Object?> corpoDeEnvioGmail(
  RascunhoEmail rascunho, {
  List<int>? anexoBytes,
}) =>
    <String, Object?>{
      'raw': base64Url.encode(
          utf8.encode(mimeDeRascunho(rascunho, anexoBytes: anexoBytes))),
    };

// --------------------------------------------------------------- agenda

/// Data e hora em RFC 3339 com fuso, como o Google Calendar pede.
///
/// [fuso] é injetável para teste; sem ele usa o fuso local do aparelho.
String rfc3339ComFuso(DateTime d, {Duration? fuso}) {
  final offset = fuso ?? d.timeZoneOffset;
  final relogio = fuso == null ? d : d.add(fuso);
  final sinal = offset.isNegative ? '-' : '+';
  final minutos = offset.inMinutes.abs();
  return '${relogio.year.toString().padLeft(4, '0')}-'
      '${_dois(relogio.month)}-${_dois(relogio.day)}'
      'T${_dois(relogio.hour)}:${_dois(relogio.minute)}:${_dois(relogio.second)}'
      '$sinal${_dois(minutos ~/ 60)}:${_dois(minutos % 60)}';
}

/// Corpo de um evento no Google Calendar.
///
/// Participantes sem e-mail vão para a descrição e não como convidados, para o
/// Google não mandar convite por e-mail sem a pessoa pedir.
Map<String, Object?> corpoEventoGoogle(Compromisso c) {
  final semEmail = <String>[];
  final descricao = <String>[];
  if (c.notas.trim().isNotEmpty) descricao.add(c.notas.trim());
  for (final p in c.participantes) {
    if (extrairEmail(p) == null) semEmail.add(p.trim());
  }
  if (semEmail.isNotEmpty) descricao.add('Com: ${semEmail.join(', ')}');
  return <String, Object?>{
    'summary': c.titulo.trim(),
    if (c.local.trim().isNotEmpty) 'location': c.local.trim(),
    if (descricao.isNotEmpty) 'description': descricao.join('\n'),
    'start': <String, Object?>{
      'dateTime': rfc3339ComFuso(c.inicio),
    },
    'end': <String, Object?>{
      'dateTime': rfc3339ComFuso(c.fim),
    },
  };
}

DateTime? _tempoDoEvento(Object? bruto) {
  if (bruto is! Map) return null;
  final dataHora = bruto['dateTime']?.toString().trim() ?? '';
  if (dataHora.isNotEmpty) {
    final p = DateTime.tryParse(dataHora);
    if (p != null) return p.toLocal();
  }
  final dia = bruto['date']?.toString().trim() ?? '';
  if (dia.isNotEmpty) {
    final p = DateTime.tryParse(dia);
    if (p != null) return DateTime(p.year, p.month, p.day);
  }
  return null;
}

/// Lê um evento do Google Calendar como compromisso local.
Compromisso? eventoDeGoogle(Object? json, {DateTime? agora}) {
  if (json is! Map) return null;
  final id = json['id']?.toString().trim() ?? '';
  final titulo =
      json['summary']?.toString().replaceAll(RegExp(r'\s+'), ' ').trim() ?? '';
  if (id.isEmpty || titulo.isEmpty) return null;
  final inicio = _tempoDoEvento(json['start']);
  if (inicio == null) return null;
  final fim = _tempoDoEvento(json['end']);
  var duracao = fim == null
      ? duracaoPadraoCompromissoMinutos
      : fim.difference(inicio).inMinutes;
  if (duracao < 5) duracao = duracaoPadraoCompromissoMinutos;
  final participantes = <String>[];
  final convidados = json['attendees'];
  if (convidados is List) {
    for (final a in convidados) {
      if (a is! Map) continue;
      final nome = (a['displayName']?.toString() ?? '').trim();
      final email = (a['email']?.toString() ?? '').trim();
      final quem = nome.isNotEmpty ? nome : email;
      if (quem.isNotEmpty && !participantes.contains(quem)) {
        participantes.add(quem);
      }
    }
  }
  final quando = agora ?? DateTime.now();
  return Compromisso(
    id: id,
    titulo: titulo,
    inicio: inicio,
    duracaoMinutos: duracao,
    participantes: participantes,
    local:
        json['location'] is String ? (json['location'] as String).trim() : '',
    notas: json['description'] is String
        ? (json['description'] as String).trim()
        : '',
    criadoEm: quando,
    atualizadoEm: quando,
  );
}

/// Lê a lista de eventos de `events.list`.
List<Compromisso> eventosDeGoogle(Object? json, {DateTime? agora}) {
  if (json is! Map) return const [];
  final itens = json['items'];
  if (itens is! List) return const [];
  return itens
      .map((e) => eventoDeGoogle(e, agora: agora))
      .whereType<Compromisso>()
      .toList();
}

// ------------------------------------------------------------- pedidos

/// Reconhece “resuma os e-mails importantes de hoje” e parecidos.
///
/// Não captura rascunho (“responda ao João…”), abrir app nem outros assuntos.
bool ehPedidoDeResumoDeEmails(String texto) {
  final limpo = _normalizar(texto);
  if (limpo.isEmpty) return false;
  if (RegExp(r'^(abre|abrir|mostra|mostrar|mostre|exibe|exibir|exiba)\b')
      .hasMatch(limpo)) {
    return false;
  }
  if (RegExp(
          r'\b(responda|responder|responde|escreva|escrever|escreve|redija|redigir|redige|prepare|preparar|prepara|envie|enviar|manda|mandar)\b')
      .hasMatch(limpo)) {
    return false;
  }
  final falaEmail =
      RegExp(r'\b(e-?mails?|emails?|gmail|correio|caixa de entrada)\b')
          .hasMatch(limpo);
  if (!falaEmail) return false;
  return RegExp(
          r'\b(resuma|resumir|resume|resumo|quais|lista|listar|liste|leia|ler|le|o que tem|o que ha|tenho|chegou|chegaram)\b')
      .hasMatch(limpo);
}

/// Reconhece “desconecte o Gmail”, “revogue a conexão com o Google” e
/// parecidos. Nunca confunde com apagar a conta Google.
bool ehPedidoDeRevogarGoogle(String texto) {
  final limpo = _normalizar(texto);
  if (limpo.isEmpty) return false;
  final alvo = RegExp(r'\b(google|gmail)\b').hasMatch(limpo);
  if (!alvo) return false;
  final desconectar = RegExp(
          r'\b(desconecte|desconectar|desconecta|revogue|revogar|revoga|desvincule|desvincular|desvincula)\b')
      .hasMatch(limpo);
  if (desconectar) return true;
  if (RegExp(r'\b(sair|saia)\s+da\s+conta\s+(do\s+)?google\b')
      .hasMatch(limpo)) {
    return true;
  }
  return RegExp(
          r'\b(remova|remover|remove|apague|apagar|apaga)\s+(a\s+)?conexao\b')
      .hasMatch(limpo);
}

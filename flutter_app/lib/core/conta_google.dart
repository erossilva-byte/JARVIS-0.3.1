/// Conta Google (Fase 4) — regras puras de OAuth 2.0 com PKCE.
///
/// O app não guarda segredo de cliente: o fluxo usa autorização com PKCE
/// (S256), escopos incrementais e tokens guardados no cofre do Android
/// (Android Keystore). Nada aqui faz rede; as URLs e regras são conferidas
/// sem aparelho.
library;

import 'dart:convert';

/// Escopo OAuth pedido ao Google.
enum EscopoGoogle {
  gmailLeitura('https://www.googleapis.com/auth/gmail.readonly',
      'Ler seus e-mails', true),
  gmailModificar('https://www.googleapis.com/auth/gmail.modify',
      'Arquivar, etiquetar e marcar como lido', false),
  gmailEnviar('https://www.googleapis.com/auth/gmail.send',
      'Criar rascunhos e enviar e-mails', false),
  agendaLeitura('https://www.googleapis.com/auth/calendar.readonly',
      'Ler sua agenda', true),
  tarefasLeitura('https://www.googleapis.com/auth/tasks.readonly',
      'Ler suas tarefas', true);

  const EscopoGoogle(this.id, this.rotulo, this.base);

  /// URL oficial do escopo.
  final String id;

  /// Texto mostrado na tela de consentimento/estado.
  final String rotulo;

  /// Se entra no pedido inicial (leitura). Os demais são incrementais.
  final bool base;
}

/// Estado da conexão com a conta Google.
class ContaGoogleInfo {
  const ContaGoogleInfo({
    this.conectada = false,
    this.email = '',
    this.escopos = const [],
    this.expiraEmMs = 0,
    this.ultimoErro = '',
    this.atualizadaEmMs = 0,
  });

  final bool conectada;
  final String email;
  final List<String> escopos;

  /// Milissegundos desde 1970 em que o token de acesso vence.
  final int expiraEmMs;
  final String ultimoErro;
  final int atualizadaEmMs;

  bool temEscopo(EscopoGoogle escopo) => escopos.contains(escopo.id);

  Map<String, Object?> paraJson() => {
        'conectada': conectada,
        'email': email,
        'escopos': escopos,
        'expiraEmMs': expiraEmMs,
        'ultimoErro': ultimoErro,
        'atualizadaEmMs': atualizadaEmMs,
      };

  static ContaGoogleInfo deJson(Object? bruto) {
    Object? dados = bruto;
    if (dados is String) {
      try {
        dados = jsonDecode(dados);
      } catch (_) {
        return const ContaGoogleInfo();
      }
    }
    if (dados is! Map) return const ContaGoogleInfo();
    final escopos = <String>[];
    final lista = dados['escopos'];
    if (lista is List) {
      for (final item in lista) {
        if (item is String && item.isNotEmpty) escopos.add(item);
      }
    }
    return ContaGoogleInfo(
      conectada: dados['conectada'] == true,
      email: (dados['email'] ?? '').toString(),
      escopos: escopos,
      expiraEmMs: dados['expiraEmMs'] is num
          ? (dados['expiraEmMs'] as num).toInt()
          : 0,
      ultimoErro: (dados['ultimoErro'] ?? '').toString(),
      atualizadaEmMs: dados['atualizadaEmMs'] is num
          ? (dados['atualizadaEmMs'] as num).toInt()
          : 0,
    );
  }
}

/// Regras únicas do OAuth Google.
class ContaGoogleRegras {
  const ContaGoogleRegras._();

  static const String autorizacao =
      'https://accounts.google.com/o/oauth2/v2/auth';
  static const String token = 'https://oauth2.googleapis.com/token';
  static const String revogar = 'https://oauth2.googleapis.com/revoke';
  static const String redirectUri = 'com.jarvis.nova:/oauth2redirect';
  static const String chaveClienteRecurso = 'google_oauth_client_id';

  /// Renova o token quando faltam 5 minutos ou menos para vencer.
  static const Duration prazoRenovacao = Duration(minutes: 5);

  /// Escopos do pedido inicial.
  static List<String> get escoposBase =>
      [for (final e in EscopoGoogle.values) if (e.base) e.id];

  /// Escopos incrementais de cada ação que precisa de mais permissão.
  static const Map<String, List<EscopoGoogle>> incrementais = {
    'arquivar': [EscopoGoogle.gmailModificar],
    'etiquetar': [EscopoGoogle.gmailModificar],
    'marcarLido': [EscopoGoogle.gmailModificar],
    'enviar': [EscopoGoogle.gmailEnviar],
    'rascunho': [EscopoGoogle.gmailEnviar],
    'responder': [EscopoGoogle.gmailEnviar],
    'criarEvento': [EscopoGoogle.agendaLeitura],
  };

  /// Todos os escopos conhecidos, sem repetição, na ordem declarada.
  static List<String> get todosOsEscopos =>
      [for (final e in EscopoGoogle.values) e.id];

  /// `true` quando o código OAuth tem formato plausível.
  static bool codigoValido(String codigo) {
    final limpo = codigo.trim();
    return limpo.length >= 8 && !limpo.contains(RegExp(r'\s'));
  }

  /// O verificador PKCE precisa ter 43 a 128 caracteres do alfabeto seguro.
  static bool verifierValido(String verifier) =>
      RegExp(r'^[A-Za-z0-9\-._~]{43,128}$').hasMatch(verifier);

  /// `true` quando o `state` recebido é o mesmo enviado e não está vazio.
  static bool stateConfere(String? recebido, String enviado) =>
      recebido != null &&
      enviado.isNotEmpty &&
      recebido.length == enviado.length &&
      _constanteIgual(recebido, enviado);

  static bool _constanteIgual(String a, String b) {
    var diferenca = 0;
    for (var i = 0; i < a.length; i++) {
      diferenca |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diferenca == 0;
  }

  /// Endereço de consentimento com PKCE S256, acesso offline e `state`.
  static String urlAutorizacao({
    required String clientId,
    required String codeChallenge,
    required String state,
    List<String>? escopos,
  }) {
    final lista = (escopos ?? escoposBase).join(' ');
    final query = {
      'client_id': clientId,
      'redirect_uri': redirectUri,
      'response_type': 'code',
      'scope': lista,
      'access_type': 'offline',
      'include_granted_scopes': 'true',
      'prompt': 'consent',
      'code_challenge': codeChallenge,
      'code_challenge_method': 'S256',
      'state': state,
    };
    return Uri.parse(autorizacao).replace(queryParameters: query).toString();
  }

  /// Precisa renovar o acesso quando ainda não há token ou ele venceu/está
  /// perto de vencer.
  static bool precisaRenovar(int expiraEmMs, {required int agoraMs}) =>
      expiraEmMs <= 0 || expiraEmMs - agoraMs <= prazoRenovacao.inMilliseconds;

  /// Conectada quando há token válido e e-mail conhecido.
  static bool estaConectada(ContaGoogleInfo info, {required int agoraMs}) =>
      info.conectada &&
      info.email.isNotEmpty &&
      info.expiraEmMs > agoraMs;

  /// Escopos que faltam para uma ação incremental.
  static List<EscopoGoogle> escoposFaltando(
      ContaGoogleInfo info, String acao) {
    final pedidos = incrementais[acao] ?? const <EscopoGoogle>[];
    return [for (final e in pedidos) if (!info.temEscopo(e)) e];
  }

  /// Desafio S256 = base64url(SHA-256(verificador)) sem preenchimento.
  static String desafioS256(String verifier) {
    final digest = sha256Bytes(utf8.encode(verifier));
    return base64UrlEncode(digest).replaceAll('=', '');
  }

  /// Texto honesto quando falta o ID de cliente OAuth.
  static const String avisoSemCliente =
      'Conta Google não configurada neste APK. Crie um projeto no Google Cloud, '
      'ative Gmail API, Google Calendar API e Tasks API, gere um cliente OAuth '
      'Android para o pacote com.jarvis.nova e preencha google_oauth_client_id. '
      'O ID de cliente não é segredo; nenhum segredo fica no APK.';

  /// Texto de confirmação de desconexão.
  static const String textoDesconectar =
      'Desconectar apaga os tokens e o cache de e-mail e agenda deste aparelho '
      'e revoga o acesso no Google. Você pode conectar de novo quando quiser.';
}

/// SHA-256 em Dart puro (sem dependência) para o desafio PKCE.
List<int> sha256Bytes(List<int> mensagem) {
  const k = <int>[
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1,
    0x923f82a4, 0xab1c5ed5, 0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
    0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786,
    0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147,
    0x06ca6351, 0x14292967, 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
    0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b,
    0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a,
    0x5b9cca4f, 0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
    0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
  ];
  var h0 = 0x6a09e667, h1 = 0xbb67ae85, h2 = 0x3c6ef372, h3 = 0xa54ff53a;
  var h4 = 0x510e527f, h5 = 0x9b05688c, h6 = 0x1f83d9ab, h7 = 0x5be0cd19;
  final dados = List<int>.from(mensagem);
  final bitLen = dados.length * 8;
  dados.add(0x80);
  while (dados.length % 64 != 56) {
    dados.add(0);
  }
  for (var i = 7; i >= 0; i--) {
    dados.add((bitLen >> (i * 8)) & 0xff);
  }
  int rotr(int x, int n) => ((x >> n) | (x << (32 - n))) & 0xffffffff;
  for (var bloco = 0; bloco < dados.length; bloco += 64) {
    final w = List<int>.filled(64, 0);
    for (var i = 0; i < 16; i++) {
      final j = bloco + i * 4;
      w[i] = ((dados[j] << 24) |
              (dados[j + 1] << 16) |
              (dados[j + 2] << 8) |
              dados[j + 3]) &
          0xffffffff;
    }
    for (var i = 16; i < 64; i++) {
      final s0 = rotr(w[i - 15], 7) ^ rotr(w[i - 15], 18) ^ (w[i - 15] >> 3);
      final s1 = rotr(w[i - 2], 17) ^ rotr(w[i - 2], 19) ^ (w[i - 2] >> 10);
      w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & 0xffffffff;
    }
    var a = h0, b = h1, c = h2, d = h3, e = h4;
    var f = h5, g = h6, h = h7;
    for (var i = 0; i < 64; i++) {
      final s1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25);
      final ch = (e & f) ^ ((~e & 0xffffffff) & g);
      final temp1 = (h + s1 + ch + k[i] + w[i]) & 0xffffffff;
      final s0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22);
      final maj = (a & b) ^ (a & c) ^ (b & c);
      final temp2 = (s0 + maj) & 0xffffffff;
      h = g;
      g = f;
      f = e;
      e = (d + temp1) & 0xffffffff;
      d = c;
      c = b;
      b = a;
      a = (temp1 + temp2) & 0xffffffff;
    }
    h0 = (h0 + a) & 0xffffffff;
    h1 = (h1 + b) & 0xffffffff;
    h2 = (h2 + c) & 0xffffffff;
    h3 = (h3 + d) & 0xffffffff;
    h4 = (h4 + e) & 0xffffffff;
    h5 = (h5 + f) & 0xffffffff;
    h6 = (h6 + g) & 0xffffffff;
    h7 = (h7 + h) & 0xffffffff;
  }
  final saida = <int>[];
  for (final v in [h0, h1, h2, h3, h4, h5, h6, h7]) {
    saida
      ..add((v >> 24) & 0xff)
      ..add((v >> 16) & 0xff)
      ..add((v >> 8) & 0xff)
      ..add(v & 0xff);
  }
  return saida;
}

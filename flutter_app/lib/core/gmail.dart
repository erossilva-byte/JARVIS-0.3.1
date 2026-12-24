/// Gmail (Fase 4) — regras puras de consulta, leitura, rascunho e envio.
///
/// Nada aqui faz rede nem guarda token: o serviço e a ponte Android cuidam
/// disso. Aqui ficam as regras que dá para conferir com resposta simulada:
/// consulta, leitura da resposta da API, montagem do MIME, risco por ação e
/// a trava de envio só depois de confirmação.
library;

import 'dart:convert';

import 'conta_google.dart';
import 'google_resposta.dart';

/// Ação que pode ser pedida ao Gmail.
enum AcaoGmail {
  listar(0, 'listar e-mails'),
  ler(0, 'ler um e-mail'),
  buscar(0, 'buscar e-mails'),
  criarRascunho(1, 'criar rascunho'),
  responder(1, 'responder (rascunho)'),
  arquivar(1, 'arquivar'),
  etiquetar(1, 'etiquetar'),
  marcarLido(1, 'marcar como lido'),
  enviar(2, 'enviar e-mail');

  const AcaoGmail(this.risco, this.rotulo);

  /// Risco 0 (leitura), 1 (muda a caixa mas reversível) e 2 (envio).
  final int risco;
  final String rotulo;

  /// Só envio exige confirmação explícita antes de sair.
  bool get exigeConfirmacao => risco >= 2;

  /// Escopo incremental necessário, quando houver.
  List<EscopoGoogle> get escopos =>
      ContaGoogleRegras.incrementais[name] ?? const <EscopoGoogle>[];
}

/// Regra de execução: ação de risco 2 não roda sem `confirmado == true`.
bool podeExecutarGmail(AcaoGmail acao, {required bool confirmado}) =>
    !acao.exigeConfirmacao || confirmado;

/// Mensagem já lida da API do Gmail.
class MensagemGmail {
  const MensagemGmail({
    required this.id,
    this.threadId = '',
    this.de = '',
    this.assunto = '',
    this.resumo = '',
    this.dataMs = 0,
    this.naoLida = false,
    this.importante = false,
    this.estrela = false,
    this.corpo = '',
    this.rotulos = const [],
  });

  final String id;
  final String threadId;
  final String de;
  final String assunto;
  final String resumo;
  final int dataMs;
  final bool naoLida;
  final bool importante;
  final bool estrela;
  final String corpo;
  final List<String> rotulos;

  Map<String, Object?> paraJson() => {
        'id': id,
        'threadId': threadId,
        'de': de,
        'assunto': assunto,
        'resumo': resumo,
        'dataMs': dataMs,
        'naoLida': naoLida,
        'importante': importante,
        'estrela': estrela,
        'corpo': corpo,
        'rotulos': rotulos,
      };

  static MensagemGmail deJson(Object? bruto) {
    if (bruto is! Map) return const MensagemGmail(id: '');
    final rotulos = <String>[];
    final lista = bruto['rotulos'] ?? bruto['labelIds'];
    if (lista is List) {
      for (final item in lista) {
        if (item is String) rotulos.add(item);
      }
    }
    final etiquetas = bruto['rotulos'] ?? bruto['labelIds'];
    bool tem(String l) =>
        etiquetas is List && etiquetas.contains(l);
    return MensagemGmail(
      id: (bruto['id'] ?? '').toString(),
      threadId: (bruto['threadId'] ?? '').toString(),
      de: (bruto['de'] ?? bruto['from'] ?? '').toString(),
      assunto: (bruto['assunto'] ?? bruto['subject'] ?? '').toString(),
      resumo: (bruto['resumo'] ?? bruto['snippet'] ?? '').toString(),
      dataMs: bruto['dataMs'] is num
          ? (bruto['dataMs'] as num).toInt()
          : int.tryParse('${bruto['internalDate'] ?? ''}') ?? 0,
      naoLida: bruto['naoLida'] == true || tem('UNREAD'),
      importante: bruto['importante'] == true || tem('IMPORTANT'),
      estrela: bruto['estrela'] == true || tem('STARRED'),
      corpo: (bruto['corpo'] ?? '').toString(),
      rotulos: rotulos,
    );
  }
}

/// Monta consultas do Gmail no formato de busca oficial.
class ConsultaGmail {
  const ConsultaGmail._();

  static const String importantes = 'is:unread is:important';

  /// Monta uma consulta com os filtros informados.
  static String montar({
    String texto = '',
    bool naoLidas = false,
    bool importantes = false,
    String de = '',
    int? dias,
  }) {
    final partes = <String>[];
    if (naoLidas) partes.add('is:unread');
    if (importantes) partes.add('is:important');
    if (de.trim().isNotEmpty) partes.add('from:${de.trim()}');
    if (dias != null && dias > 0) partes.add('newer_than:${dias}d');
    if (texto.trim().isNotEmpty) partes.add(texto.trim());
    return partes.join(' ');
  }
}

/// Extrai os IDs da resposta `users.messages.list`.
List<String> lerIdsGmail(String corpo) {
  final dados = _json(corpo);
  if (dados is! Map) return const [];
  final mensagens = dados['messages'];
  if (mensagens is! List) return const [];
  final ids = <String>[];
  for (final item in mensagens) {
    if (item is Map && item['id'] != null) ids.add(item['id'].toString());
  }
  return ids;
}

/// Lê a resposta `users.messages.get` (formato completo).
MensagemGmail lerMensagemGmail(String corpo) {
  final dados = _json(corpo);
  if (dados is! Map) return const MensagemGmail(id: '');
  final id = (dados['id'] ?? '').toString();
  final threadId = (dados['threadId'] ?? '').toString();
  final rotulos = <String>[];
  final labels = dados['labelIds'];
  if (labels is List) {
    for (final item in labels) {
      if (item is String) rotulos.add(item);
    }
  }
  final cabecalhos = _cabecalhos(dados);
  final texto = _textoDoPayload(dados['payload']);
  final dataMs = int.tryParse('${dados['internalDate'] ?? ''}') ?? 0;
  final snippet = (dados['snippet'] ?? '').toString();
  return MensagemGmail(
    id: id,
    threadId: threadId,
    de: cabecalhos['from'] ?? '',
    assunto: cabecalhos['subject'] ?? '',
    resumo: snippet,
    dataMs: dataMs,
    naoLida: rotulos.contains('UNREAD'),
    importante: rotulos.contains('IMPORTANT'),
    estrela: rotulos.contains('STARRED'),
    corpo: texto.isEmpty ? snippet : texto,
    rotulos: rotulos,
  );
}

Map<String, String> _cabecalhos(Map dados) {
  final saida = <String, String>{};
  final payload = dados['payload'];
  if (payload is! Map) return saida;
  final headers = payload['headers'];
  if (headers is! List) return saida;
  for (final h in headers) {
    if (h is Map && h['name'] != null) {
      saida[h['name'].toString().toLowerCase()] =
          (h['value'] ?? '').toString();
    }
  }
  return saida;
}

String _textoDoPayload(Object? payload) {
  if (payload is! Map) return '';
  final mime = (payload['mimeType'] ?? '').toString().toLowerCase();
  final corpo = payload['body'];
  if (corpo is Map && corpo['data'] != null) {
    if (mime == 'text/plain' || mime == 'text/html' || mime.isEmpty) {
      try {
        final bytes = base64Url.decode(base64Url.normalize('${corpo['data']}'));
        final texto = utf8.decode(bytes, allowMalformed: true);
        return mime == 'text/html'
            ? texto.replaceAll(RegExp(r'<[^>]*>'), ' ').trim()
            : texto.trim();
      } catch (_) {
        return '';
      }
    }
  }
  final partes = payload['parts'];
  if (partes is List) {
    for (final parte in partes) {
      final texto = _textoDoPayload(parte);
      if (texto.trim().isNotEmpty) return texto.trim();
    }
  }
  return '';
}

/// Monta o MIME de uma mensagem em texto simples (UTF-8).
String montarMimeGmail({
  required String para,
  required String assunto,
  required String corpo,
  String respostaA = '',
}) {
  final linhas = <String>[
    'To: ${_limparCabecalho(para)}',
    'Subject: ${_limparCabecalho(assunto)}',
    if (respostaA.trim().isNotEmpty)
      'In-Reply-To: ${_limparCabecalho(respostaA)}',
    'MIME-Version: 1.0',
    'Content-Type: text/plain; charset=UTF-8',
    'Content-Transfer-Encoding: 8bit',
    '',
    corpo,
  ];
  return linhas.join('\r\n');
}

String _limparCabecalho(String valor) =>
    valor.replaceAll(RegExp(r'[\r\n]+'), ' ').trim();

/// Corpo JSON para criar rascunho (`users.drafts.create`).
String montarCorpoRascunho({
  required String para,
  required String assunto,
  required String corpo,
  String threadId = '',
  String respostaA = '',
}) {
  final mime = montarMimeGmail(
      para: para, assunto: assunto, corpo: corpo, respostaA: respostaA);
  final mensagem = <String, Object?>{
    'raw': base64UrlEncode(utf8.encode(mime)).replaceAll('=', ''),
    if (threadId.trim().isNotEmpty) 'threadId': threadId.trim(),
  };
  return jsonEncode({'message': mensagem});
}

/// Corpo JSON para enviar (`users.messages.send`).
String montarCorpoEnvio({
  required String para,
  required String assunto,
  required String corpo,
  String threadId = '',
  String respostaA = '',
}) {
  final mime = montarMimeGmail(
      para: para, assunto: assunto, corpo: corpo, respostaA: respostaA);
  return jsonEncode({
    'raw': base64UrlEncode(utf8.encode(mime)).replaceAll('=', ''),
    if (threadId.trim().isNotEmpty) 'threadId': threadId.trim(),
  });
}

/// Corpo JSON para modificar rótulos (`users.messages.modify`).
String montarCorpoModificar({
  List<String> adicionar = const [],
  List<String> remover = const [],
}) =>
    jsonEncode({
      'addLabelIds': adicionar,
      'removeLabelIds': remover,
    });

/// Frase curta de resumo das mensagens importantes.
String resumirMensagensGmail(List<MensagemGmail> mensagens, {int limite = 3}) {
  final validas = [for (final m in mensagens) if (m.assunto.isNotEmpty) m];
  if (validas.isEmpty) return 'Nenhum e-mail importante encontrado.';
  final partes = <String>[];
  for (var i = 0; i < validas.length && i < limite; i++) {
    final m = validas[i];
    final remetente = m.de.isEmpty ? '' : ' — ${m.de}';
    partes.add('${i + 1}. ${m.assunto}$remetente');
  }
  final total = validas.length;
  return 'Você tem ${total == 1 ? '1 e-mail importante' : '$total e-mails importantes'}: '
      '${partes.join('; ')}.';
}

/// Endereço da API do Gmail para a ação pedida.
String urlGmail(String caminho) =>
    'https://gmail.googleapis.com/gmail/v1/users/me/$caminho';

/// Verifica se a conta tem os escopos da ação; se faltar, explica quais.
RespostaGoogle conferirEscoposGmail(ContaGoogleInfo conta, AcaoGmail acao) {
  final faltam = ContaGoogleRegras.escoposFaltando(conta, acao.name);
  if (faltam.isEmpty) return const RespostaGoogle.ok(null);
  final nomes = faltam.map((e) => e.rotulo).join(', ');
  return RespostaGoogle.erro(
    CodigoGoogle.semEscopo,
    'A conta conectada não tem permissão para ${acao.rotulo}. '
    'Reconecte autorizando: $nomes.',
  );
}

Object? _json(String corpo) {
  try {
    return jsonDecode(corpo);
  } catch (_) {
    return null;
  }
}

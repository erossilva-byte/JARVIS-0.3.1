/// Sugestão de resposta para e-mails importantes — Dart puro.
///
/// Sem Flutter, sem plugin e sem rede. Reconhece “responda ao João com a
/// sugestão”, acha o e-mail de hoje daquela pessoa, monta uma sugestão local
/// simples e honesta (sem provedor de IA) ou as mensagens para o provedor
/// configurado. Nada aqui envia: o texto vira rascunho só depois do “sim”.
library;

import 'agenda.dart';
import 'conta_google.dart';

/// Quantos e-mails do resumo usam o provedor de IA; os demais ficam com a
/// sugestão local, para não gastar várias chamadas de uma vez.
const limiteSugestoesIA = 3;

/// Teto de tamanho do texto sugerido.
const limiteCaracteresSugestao = 1200;

/// “responda ao João com a sugestão” reconhecido na frase.
class PedidoRespostaSugestao {
  const PedidoRespostaSugestao({
    required this.destinatario,
    required this.email,
    required this.textoOriginal,
  });

  final String destinatario;
  final String email;
  final String textoOriginal;

  bool get temEmail => email.trim().isNotEmpty;
}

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

String _normalizar(String texto) =>
    _semAcento(texto).replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();

String _recorte(String texto, int limite) {
  final limpo = texto.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (limpo.length <= limite) return limpo;
  return '${limpo.substring(0, limite - 1).trimRight()}…';
}

String _primeiroNome(String remetente) {
  final limpo = remetente
      .replaceAll(RegExp(r'[<>"]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (limpo.isEmpty || limpo.contains('@')) return '';
  final primeiro = limpo.split(' ').first;
  return primeiro.length > 30 ? '' : primeiro;
}

/// Sugestão local, sem IA e sem inventar nada: agradece, diz que recebeu e
/// que vai verificar. Serve de reserva quando não há provedor configurado ou
/// quando o provedor falha.
String sugestaoRespostaLocal(EmailImportante email) {
  final nome = _primeiroNome(email.remetente);
  final abertura = nome.isEmpty ? 'Olá!' : 'Olá, $nome!';
  final assunto = email.assunto.trim();
  final sobre = assunto.isEmpty
      ? 'seu e-mail'
      : 'seu e-mail sobre “${_recorte(assunto, 70)}”';
  return '$abertura Recebi $sobre e vou verificar. Respondo em breve.';
}

const _falaSugestao = <String>[
  'com a sugestao',
  'com sugestao',
  'usando a sugestao',
  'use a sugestao',
  'usa a sugestao',
  'com a resposta sugerida',
  'com o texto sugerido',
  'sugestao de resposta',
  'resposta sugerida',
];

final _verboPedido = RegExp(
  r'\b(responda|responder|responde|redija|redigir|redige|escreva|escrever|'
  r'escreve|prepare|preparar|prepara|envie|enviar|mande|mandar)\b',
);

/// Reconhece “responda ao João com a sugestão” (ou “usando a sugestão”,
/// “com a resposta sugerida”).
///
/// Devolve nulo quando a frase não pede uma resposta pronta com sugestão —
/// “responda ao João dizendo que aceito a sugestão” continua sendo um pedido
/// de e-mail comum, com o texto ditado.
PedidoRespostaSugestao? pedidoDeRespostaComSugestao(String texto) {
  final original = texto.trim();
  if (original.length < 8) return null;
  final limpo = _normalizar(original);
  if (!_falaSugestao.any(limpo.contains)) return null;
  if (!_verboPedido.hasMatch(limpo)) return null;
  final dest = RegExp(
    r'\b(?:responda|responder|responde|redija|redigir|redige|escreva|escrever|'
    r'escreve|prepare|preparar|prepara|envie|enviar|mande|mandar)\s+'
    r'(?:uma\s+)?(?:resposta\s+|e-?mail\s+|email\s+)?'
    r'(?:para|pra|pro|aos|ao|a|à)\s+(?:o\s+|a\s+|os\s+|as\s+|sr\.?\s+|sra\.?\s+)?'
    r'(.+?)(?=\s+(?:com|usando|use|usa)\s+(?:a\s+|o\s+)?(?:sugest|resposta\s+suger|texto\s+suger)'
    r'|\s+(?:dizendo|falando|com\s+o\s+texto|no\s+gmail|pelo\s+gmail)\b|[,;:]|$)',
    caseSensitive: false,
  ).firstMatch(original);
  if (dest == null) return null;
  final destinatario = dest
      .group(1)!
      .trim()
      .replaceAll(RegExp(r'[.!?,;:]+$'), '')
      .trim();
  if (destinatario.isEmpty) return null;
  return PedidoRespostaSugestao(
    destinatario: destinatario,
    email: extrairEmail(destinatario) ?? '',
    textoOriginal: original,
  );
}

/// Acha o e-mail de hoje da pessoa citada, sem chutar entre desconhecidos.
///
/// Endereço completo vale mais; depois nome inteiro; depois palavra do nome ou
/// do endereço. Quem pede resposta vem primeiro.
EmailImportante? emailParaResponder(
  List<EmailImportante> emails,
  String destinatario,
) {
  final ordenados = ordenarEmailsImportantes(emails);
  final alvoEmail = extrairEmail(destinatario);
  if (alvoEmail != null) {
    for (final e in ordenados) {
      if (e.emailRemetente.trim().toLowerCase() == alvoEmail.toLowerCase()) {
        return e;
      }
    }
    return null;
  }
  final alvo = _normalizar(destinatario);
  if (alvo.isEmpty) return null;
  final tokens = alvo.split(' ').where((t) => t.length >= 2).toList();
  EmailImportante? melhor;
  var melhorPontos = 0;
  for (final e in ordenados) {
    final nome = _normalizar(e.remetente);
    final local = _normalizar(e.emailRemetente.split('@').first);
    var pontos = 0;
    if (nome == alvo || local == alvo) {
      pontos = 3;
    } else if (nome.isNotEmpty &&
        (nome.contains(alvo) || (alvo.length >= 3 && alvo.contains(nome)))) {
      pontos = 2;
    } else {
      for (final t in tokens) {
        if ((nome.isNotEmpty &&
                RegExp('(?:^| )${RegExp.escape(t)}(?: |\$)').hasMatch(nome)) ||
            (local.isNotEmpty && local.contains(t))) {
          pontos = 1;
          break;
        }
      }
    }
    if (pontos > melhorPontos) {
      melhor = e;
      melhorPontos = pontos;
      if (pontos == 3) break;
    }
  }
  return melhor;
}

/// Assunto do rascunho de resposta: não repete “Re:” nem inventa assunto.
String assuntoDeResposta(String assunto) {
  final limpo = assunto.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (limpo.isEmpty) return 'Re: sua mensagem';
  if (RegExp(r'^re\s*:', caseSensitive: false).hasMatch(limpo)) return limpo;
  return 'Re: $limpo';
}

/// Instrução para o provedor de IA: curto, em português e sem inventar fatos.
const instrucaoSugestaoResposta =
    'Você é o JARVIS Nova, assistente em português do Brasil. Escreva uma '
    'resposta curta (no máximo 3 frases) para o e-mail abaixo. Use SOMENTE as '
    'informações dadas. Não invente datas, valores, promessas, senhas nem fatos. '
    'Se o e-mail pede uma confirmação ou informação que você não tem, diga que '
    'vai verificar e responder. Não use listas, negrito, emojis nem "Assunto:". '
    'Devolva só o texto da resposta, com saudação simples.';

/// Mensagens para o provedor configurado montarem a sugestão de resposta.
List<Map<String, String>> montarMensagensSugestaoResposta(
  EmailImportante email,
) =>
    [
      {'role': 'system', 'content': instrucaoSugestaoResposta},
      {
        'role': 'user',
        'content': 'Remetente: ${email.remetente}\n'
            'E-mail: ${email.emailRemetente}\n'
            'Assunto: ${email.assunto}\n'
            'Trecho do e-mail: ${email.resumo}\n\n'
            'Escreva a sugestão de resposta.',
      },
    ];

/// Limpa o texto vindo do provedor: tira cercas de código, rótulo, aspas e
/// espaços sobrando; corta no limite. Nulo quando não sobra texto.
String? limparSugestaoResposta(String bruto) {
  var texto = bruto.trim();
  if (texto.isEmpty) return null;
  if (texto.startsWith('```')) {
    texto = texto
        .replaceFirst(RegExp(r'^```[A-Za-z0-9_-]*\s*'), '')
        .replaceFirst(RegExp(r'\s*```$'), '')
        .trim();
  }
  texto = texto
      .replaceFirst(
        RegExp(
          r'^(?:resposta\s+sugerida|sugest[aã]o(?:\s+de\s+resposta)?|resposta)\s*:\s*',
          caseSensitive: false,
        ),
        '',
      )
      .trim();
  texto = texto
      .replaceAll(RegExp(r'^[\u201c\u201d"\x27]+|[\u201c\u201d"\x27]+$'), '')
      .trim();
  texto = texto.replaceAll(RegExp(r'\n{3,}'), '\n\n');
  if (texto.length > limiteCaracteresSugestao) {
    texto =
        '${texto.substring(0, limiteCaracteresSugestao - 1).trimRight()}…';
  }
  return texto.isEmpty ? null : texto;
}

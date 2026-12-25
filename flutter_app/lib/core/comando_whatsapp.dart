/// Comandos de mensagem via WhatsApp — contrato puro, sem Flutter e sem rede.
///
/// Entende frases como “JARVIS, mande mensagem para Kelin”, “manda WhatsApp
/// para Ana dizendo que chego às 9”, “envie mensagem para o João via WhatsApp
/// com o texto oi”, e monta o link de abertura do WhatsApp com o texto pronto.
library;

/// Um comando de mensagem pelo WhatsApp.
class ComandoWhatsApp {
  const ComandoWhatsApp({
    required this.destino,
    this.texto = '',
    this.app = 'whatsapp',
  });

  /// Nome ou número do destinatário, como foi dito.
  final String destino;

  /// Texto da mensagem, quando veio junto.
  final String texto;

  /// App usado (whatsapp ou whatsapp_business).
  final String app;

  bool get pronto => destino.trim().isNotEmpty;

  bool get temTexto => texto.trim().isNotEmpty;

  String get resumo {
    final alvo = destino.trim().isEmpty ? 'sem destinatário' : destino.trim();
    if (texto.trim().isEmpty) return 'mensagem para $alvo no WhatsApp';
    return 'mensagem para $alvo no WhatsApp: "$texto"';
  }

  String get fraseFalada {
    final alvo = destino.trim().isEmpty ? 'o contato' : destino.trim();
    if (texto.trim().isEmpty) return 'Abrindo o WhatsApp na conversa com $alvo.';
    return 'Abrindo o WhatsApp com a mensagem para $alvo pronta.';
  }

  /// Link de abertura do WhatsApp com o texto pronto (wa.me).
  String get link {
    final numero = destino.trim().replaceAll(RegExp(r'[^0-9+]'), '');
    final base = numero.isEmpty
        ? 'https://wa.me/'
        : 'https://wa.me/$numero';
    if (texto.trim().isEmpty) return base;
    final codificado = Uri.encodeComponent(texto.trim());
    return '$base?text=$codificado';
  }

  Map<String, Object?> paraMapa() => <String, Object?>{
        'destino': destino,
        'texto': texto,
        'app': app,
      };

  static ComandoWhatsApp? deMapa(Object? bruto) {
    if (bruto is! Map) return null;
    final destino = (bruto['destino'] ?? '').toString().trim();
    if (destino.isEmpty) return null;
    final texto = (bruto['texto'] ?? '').toString();
    final app = (bruto['app'] ?? 'whatsapp').toString().trim();
    return ComandoWhatsApp(
      destino: destino,
      texto: texto,
      app: app.isEmpty ? 'whatsapp' : app,
    );
  }
}

/// Marcadores que indicam um pedido de mensagem (manda, envia, escreve, fala).
const gatilhosMensagemWhatsApp = <String>[
  'manda',
  'mandar',
  'mande',
  'envia',
  'enviar',
  'envie',
  'escreve',
  'escrever',
  'fala',
  'falar',
  'diz',
  'dizer',
];

/// Marcadores que indicam WhatsApp.
const gatilhosAppWhatsApp = <String>[
  'whatsapp',
  'whats',
  'zap',
  'wpp',
  'whats app',
];

/// `true` quando o texto fala de WhatsApp.
bool falaDeWhatsApp(String texto) {
  final limpo = texto.trim().toLowerCase();
  if (limpo.isEmpty) return false;
  for (final g in gatilhosAppWhatsApp) {
    if (limpo.contains(g)) return true;
  }
  return false;
}

/// `true` quando o texto é um pedido de mensagem.
bool pedeMensagemWhatsApp(String texto) {
  final limpo = texto.trim().toLowerCase();
  if (limpo.isEmpty) return false;
  for (final g in gatilhosMensagemWhatsApp) {
    if (RegExp('\\b$g\\b').hasMatch(limpo)) return true;
  }
  return limpo.contains('mensagem');
}

/// Marcador de texto da mensagem (“dizendo”, “com o texto”, “que”).
final _marcadorTextoWhatsApp = RegExp(
  r'\b(?:dizendo(?:\s+que)?|falando(?:\s+que)?|com\s+o\s+texto|texto|que)\b',
  caseSensitive: false,
);

/// Extrai o texto da mensagem, se veio junto.
String extrairTextoWhatsApp(String texto) {
  final original = texto.trim();
  final achado = _marcadorTextoWhatsApp.firstMatch(original);
  if (achado == null) return '';
  var corpo = original.substring(achado.end).trim();
  corpo = corpo.replaceFirst(RegExp(r'^[:,\-–—]\s*'), '').trim();
  corpo = corpo.replaceFirst(RegExp(r'^que\s+', caseSensitive: false), '').trim();
  return corpo;
}

/// Remove conectores e a citação do app para chegar ao destinatário.
String _limparDestinoWhatsApp(String trecho) {
  var t = trecho.replaceAll(RegExp(r'[:\"“”]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  final conectores = RegExp(
    r'^(jarvis|manda|mandar|mande|envia|enviar|envie|escreve|escrever|fala|falar|'
    r'mensagem|msg|texto|um|uma|para|pra|pro|a|ao|no|na|pelo|pela|via|'
    r'o|os|as|contato|contatos|whatsapp|whats|zap|wpp)\b\s*',
    caseSensitive: false,
  );
  var anterior = '';
  while (t != anterior) {
    anterior = t;
    t = t.replaceFirst(conectores, '').trim();
  }
  t = t.replaceFirst(RegExp(r'\s+(o|a|os|as|no|na|do|da)$', caseSensitive: false), '').trim();
  // Remove a citação do app no meio.
  t = t.replaceAll(RegExp(r'\b(whatsapp|whats|zap|wpp)\b', caseSensitive: false), ' ');
  t = t.replaceAll(RegExp(r'\s+'), ' ').trim();
  // Remove conector solto que sobrou ("Kelin no" → "Kelin").
  t = t.replaceFirst(RegExp(r'\s+(o|a|os|as|no|na|do|da)$', caseSensitive: false), '').trim();
  return t;
}

/// Interpreta o pedido de mensagem via WhatsApp.
///
/// Devolve `null` quando não é um pedido de mensagem do WhatsApp; a conversa
/// normal continua funcionando para o resto.
ComandoWhatsApp? interpretarComandoWhatsApp(String texto) {
  final original = texto.trim();
  if (original.isEmpty) return null;
  // Remove cortesia inicial ("JARVIS, ...") antes de extrair o destinatário.
  final semCortesia = original.replaceFirst(
      RegExp(r'^(?:jarvis|ei jarvis|oi jarvis)[\s,]*', caseSensitive: false),
      '');
  final limpo = semCortesia.toLowerCase();
  if (!pedeMensagemWhatsApp(limpo)) return null;
  if (!falaDeWhatsApp(limpo) && !limpo.contains('mensagem')) return null;
  // Se não citou WhatsApp mas falou "mensagem", ainda pode ser SMS/e-mail;
  // aqui só seguimos quando WhatsApp foi citado OU quando não há outro app.
  if (!falaDeWhatsApp(limpo)) {
    // Sem citação explícita de WhatsApp, não assumimos WhatsApp.
    return null;
  }

  final corpo = extrairTextoWhatsApp(semCortesia);
  // Destino: tudo antes do marcador de texto, sem a citação do app.
  var trecho = semCortesia;
  final achadoTexto = _marcadorTextoWhatsApp.firstMatch(trecho);
  if (achadoTexto != null) trecho = trecho.substring(0, achadoTexto.start);
  final destino = _limparDestinoWhatsApp(trecho);
  if (destino.isEmpty && corpo.isEmpty) return null;
  if (destino.isEmpty) return null;

  return ComandoWhatsApp(destino: destino, texto: corpo, app: 'whatsapp');
}

/// Alias de função.
ComandoWhatsApp? interpretarMensagemWhatsApp(String texto) =>
    interpretarComandoWhatsApp(texto);
ComandoWhatsApp? interpretarWhatsApp(String texto) =>
    interpretarComandoWhatsApp(texto);
ComandoWhatsApp? pedidoWhatsApp(String texto) =>
    interpretarComandoWhatsApp(texto);
ComandoWhatsApp? comandoWhatsApp(String texto) =>
    interpretarComandoWhatsApp(texto);

/// `true` quando o texto é um comando de WhatsApp pronto (destino presente).
bool comandoWhatsAppPronto(String texto) {
  final c = interpretarComandoWhatsApp(texto);
  return c != null && c.pronto;
}

/// Mensagem honesta quando não foi possível preparar o WhatsApp.
const mensagemWhatsAppIndisponivel =
    'Não consegui preparar a mensagem no WhatsApp. Verifique se o app está '
    'instalado.';

/// Aliases de classe/tipo.
typedef MensagemWhatsApp = ComandoWhatsApp;
typedef PedidoWhatsApp = ComandoWhatsApp;
typedef WhatsAppCommand = ComandoWhatsApp;
typedef WhatsAppMessage = ComandoWhatsApp;

/// Ações de e-mail além do rascunho — Dart puro.
///
/// Reconhece “envie um e-mail para o João dizendo que…”, “apague o e-mail do
/// João” / “apague o e-mail sobre a proposta” e acha o e-mail certo entre os de
/// hoje. Nada aqui fala com a rede: enviar e apagar só acontecem depois do
/// “sim”, em `GoogleService`.
library;

import 'agenda.dart';
import 'conta_google.dart';

/// “apague o e-mail do João”, “exclua o e-mail sobre a proposta”.
class PedidoApagarEmail {
  const PedidoApagarEmail({required this.alvo, required this.textoOriginal});

  /// Nome, endereço ou trecho do assunto dito pela pessoa.
  final String alvo;
  final String textoOriginal;
}

/// Resultado da busca do e-mail a apagar: um só, nenhum ou mais de um.
class ResultadoEmailApagar {
  const ResultadoEmailApagar({this.email, this.ambiguo = false});

  final EmailImportante? email;
  final bool ambiguo;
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
    _semAcento(texto).replaceAll(RegExp(r'[^a-z0-9@._-]+'), ' ').trim();

List<String> _palavras(String texto) =>
    _normalizar(texto).split(' ').where((p) => p.isNotEmpty).toList();

String _capitalizar(String texto) {
  final limpo = texto.trim();
  if (limpo.isEmpty) return limpo;
  return '${limpo[0].toUpperCase()}${limpo.substring(1)}';
}

String _limparCorpo(String bruto) {
  var corpo = bruto.trim();
  corpo = corpo.replaceAll(RegExp(r'^["“”]+|["“”]+$'), '').trim();
  if (corpo.isEmpty) return '';
  corpo = _capitalizar(corpo);
  if (!RegExp(r'[.!?…]$').hasMatch(corpo)) corpo = '$corpo.';
  if (corpo.length > 2000) corpo = '${corpo.substring(0, 1997)}...';
  return corpo;
}

/// “envie um e-mail para o João dizendo que aceito a reunião” e
/// “mande um email para maria@exemplo.com sobre a proposta dizendo que sim”.
///
/// Devolve nulo quando a frase não pede para mandar um e-mail com destinatário
/// e texto. “Mande uma mensagem no WhatsApp” não casa: exige a palavra e-mail.
PedidoEmail? pedidoDeEnvioEmail(String texto) {
  final original = texto.trim();
  if (original.length < 8) return null;
  final dest = RegExp(
    r'^\s*(?:jarvis[, ]+)?(?:envie|enviar|envia|mande|mandar|manda|dispare|disparar)\s+'
    r'(?:um\s+|o\s+|a\s+)?(?:e-?mail|email|gmail|correio)\s+'
    r'(?:para|pra|pro|aos|ao|a|à)\s+'
    r'(?:o\s+|a\s+|os\s+|as\s+|sr\.?\s+|sra\.?\s+)?(.+?)'
    r'(?=\s+(?:dizendo|falando|informando|avisando|sobre|assunto|com\s+o\s+texto|no\s+gmail|pelo\s+gmail|por\s+e-?mail|por\s+email)\b|\s+texto\s*:|[,;:]|$)',
    caseSensitive: false,
  ).firstMatch(original);
  if (dest == null) return null;
  final destinatario =
      dest.group(1)!.trim().replaceAll(RegExp(r'[.!?,;:]+$'), '').trim();
  if (destinatario.isEmpty) return null;

  final cauda = original.substring(dest.end);
  final conteudo = RegExp(
    r'\b(?:dizendo(?:\s+que)?|falando(?:\s+que)?|informando(?:\s+que)?|avisando(?:\s+que)?|com\s+o\s+texto\s*:?|texto\s*:)\s*(.+)$',
    caseSensitive: false,
  ).firstMatch(cauda);
  if (conteudo == null) return null;
  final corpo = _limparCorpo(conteudo.group(1)!);
  if (corpo.isEmpty) return null;

  final sobre = RegExp(
    r'\b(?:sobre|assunto)\s*:?\s*(.+?)(?=\s+(?:dizendo|falando|informando|avisando|com\s+o\s+texto)\b|\s+texto\s*:|[,;]|$)',
    caseSensitive: false,
  ).firstMatch(cauda);
  var assunto = sobre == null ? '' : _capitalizar(sobre.group(1)!.trim());
  if (assunto.isEmpty) assunto = 'Mensagem';

  return PedidoEmail(
    destinatario: destinatario,
    email: extrairEmail(destinatario) ?? '',
    assunto: assunto,
    corpo: corpo,
    textoOriginal: original,
  );
}

/// A frase termina pedindo para mandar agora (“… e envie”, “mande”)? Serve para
/// “responda ao João dizendo que aceito e envie” e para a sugestão de resposta.
/// “Não envie” e “não posso enviar” não contam.
bool frasePedeEnvioAgora(String texto) {
  final limpo = _normalizar(texto).replaceAll(RegExp(r'[^a-z0-9 ]+'), ' ');
  final t = limpo.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (t.isEmpty) return false;
  if (RegExp(r'\b(nao|nunca)\s+(?:me\s+)?(?:envie|mande|envia|manda)\b')
      .hasMatch(t)) {
    return false;
  }
  return RegExp(
    r'(?:^|\s)(?:e\s+)?(?:envie|envia|mande|manda)(?:\s+(?:agora|ja|mesmo|tudo|o\s+e\s*mail|o\s+email|o\s+rascunho))?$',
  ).hasMatch(t);
}

/// Tira o “e envie” do fim do texto ditado: ele é ordem, não parte da mensagem.
String corpoSemPedidoDeEnvio(String corpo) {
  var c = corpo.trim();
  c = c.replaceAll(
      RegExp(
          r'[,\s]+e\s+(?:envie|envia|mande|manda|envie\s+agora|mande\s+agora)\s*[.!]?$',
          caseSensitive: false),
      '');
  c = c.replaceAll(
      RegExp(r'[,\s]+(?:envie|mande)\s+agora\s*[.!]?$', caseSensitive: false),
      '');
  c = c.trim();
  if (c.isEmpty) return c;
  if (!RegExp(r'[.!?…]$').hasMatch(c)) c = '$c.';
  return c;
}

/// Reconhece “apague o e-mail do João”, “exclua o e-mail sobre a proposta”,
/// “delete a mensagem da Maria”. Pedidos sobre a conta ou a conexão Google não
/// entram aqui (têm fluxo próprio).
PedidoApagarEmail? pedidoDeApagarEmail(String texto) {
  final original = texto.trim();
  if (original.length < 8) return null;
  final limpo = _normalizar(original);
  if (RegExp(r'\b(conta|conexao|ligacao|aplicativo|app)\b').hasMatch(limpo)) {
    return null;
  }
  final m = RegExp(
    r'\b(?:apague|apagar|apaga|exclua|excluir|exclui|delete|deletar|deleta|remova|remover|remove|jogue fora|joga fora)\s+'
    r'(?:o\s+|a\s+|esse\s+|este\s+)?(?:e-?mail|email|mensagem)\s+'
    r'(?:de|do|da|dos|das|sobre|que\s+(?:tem|fala|trata)|chamado|chamada|intitulado)\s+'
    r'(?:(?:o|a|os|as)\s+)?(.+)$',
    caseSensitive: false,
  ).firstMatch(original);
  if (m == null) return null;
  final alvo = m.group(1)!.trim().replaceAll(RegExp(r'[.!?,;:]+$'), '').trim();
  if (alvo.length < 2) return null;
  return PedidoApagarEmail(alvo: alvo, textoOriginal: original);
}

/// Acha o e-mail de hoje a apagar, sem chutar: endereço vale mais que nome, e
/// nome ou assunto que servem para mais de um e-mail devolvem [ambiguo].
ResultadoEmailApagar emailParaApagar(
    List<EmailImportante> emails, String alvo) {
  if (emails.isEmpty) return const ResultadoEmailApagar();
  final a = _normalizar(alvo);
  if (a.isEmpty) return const ResultadoEmailApagar();
  final alvoEmail = extrairEmail(alvo);

  List<EmailImportante> porEndereco() => alvoEmail == null
      ? const []
      : emails
          .where((e) =>
              e.emailRemetente.trim().toLowerCase() == alvoEmail.toLowerCase())
          .toList();
  final termos = _palavras(alvo);
  List<EmailImportante> porRemetente() => termos.isEmpty
      ? const []
      : emails.where((e) {
          final nome = e.remetente;
          final n = _normalizar(nome);
          if (n == a) return true;
          final partes = _palavras(nome);
          return termos.every((t) =>
              partes.contains(t) ||
              n.contains(t) ||
              t == e.emailRemetente.toLowerCase());
        }).toList();
  bool assuntoCasa(EmailImportante e) {
    if (termos.isEmpty) return false;
    final s = _normalizar(e.assunto);
    return termos.every(s.contains);
  }

  List<EmailImportante> porAssunto() => emails.where(assuntoCasa).toList();

  for (final grupo in [porEndereco(), porRemetente(), porAssunto()]) {
    if (grupo.isEmpty) continue;
    if (grupo.length == 1) {
      return ResultadoEmailApagar(email: grupo.first);
    }
    return const ResultadoEmailApagar(ambiguo: true);
  }
  return const ResultadoEmailApagar();
}

/// Como o e-mail aparece nas mensagens: `João Silva <joao@exemplo.com>`.
String rotuloEmail(EmailImportante e) => e.emailRemetente.trim().isEmpty
    ? e.remetente
    : '${e.remetente} <${e.emailRemetente}>';

/// Texto mostrado antes do “sim” para apagar um e-mail.
String confirmacaoApagarEmail(EmailImportante e) =>
    'Vou mover para a lixeira o e-mail de ${rotuloEmail(e)} — ${e.assunto}. '
    'Confirma? Responda sim ou não. A lixeira do Gmail guarda o e-mail por 30 '
    'dias e você pode recuperar; nada é apagado de vez.';

/// Mensagem depois de mover para a lixeira.
String mensagemEmailNaLixeira(EmailImportante e) =>
    'E-mail de ${rotuloEmail(e)} — ${e.assunto} movido para a lixeira do Gmail. '
    'Nada foi apagado de vez; dá para recuperar na lixeira.';

/// Mensagem quando a conta Google não está conectada.
const mensagemApagarSemConta =
    'Para apagar um e-mail, preciso da sua conta do Google conectada. A conexão '
    'é opcional e gratuita em Tarefas → Agenda de compromissos → Conectar '
    'Google. Nada foi apagado.';

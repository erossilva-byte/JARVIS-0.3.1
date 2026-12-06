/// Pedidos de notificação entendidos na fala.
///
/// A tela do aparelho já lia as notificações, resumia com a IA e respondia pelo
/// campo da própria notificação (`RemoteInput`). O que faltava era chegar lá
/// **falando**: “leia minhas notificações”, “resuma o que chegou” e “responde
/// para o João que estou chegando”.
///
/// Este arquivo é Dart puro: decide o que foi pedido, escolhe a notificação
/// alvo e monta a frase falada. Quem chama o Android é
/// `services/tarefas_da_voz.dart`, e quem responde sem abrir o app é
/// `JarvisNotificacaoListener.kt`.
///
/// A regra que vale aqui é a mesma do resto do app: nada é inventado. Sem
/// notificação respondível, o pedido não finge que enviou — devolve o motivo.
library;

import 'aparelho.dart';
import 'entrega_mensagem.dart';

const _dePara = 'áàâãäéèêëíìîïóòôõöúùûüç';
const _para = 'aaaaaeeeeiiiiooooouuuuc';

String _simples(String texto) {
  final saida = StringBuffer();
  for (final rune in texto.toLowerCase().runes) {
    final caractere = String.fromCharCode(rune);
    final indice = _dePara.indexOf(caractere);
    saida.write(indice < 0 ? caractere : _para[indice]);
  }
  return saida.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// O pedido já reconhecido, sem executar nada.
sealed class PedidoDeNotificacao {
  const PedidoDeNotificacao();

  /// Texto curto do pedido; vai para o histórico do aparelho.
  String get resumo;
}

/// Ler as notificações em voz alta, ou pedir o resumo tático delas.
class LerNotificacoes extends PedidoDeNotificacao {
  const LerNotificacoes({
    this.app = '',
    this.pacote = '',
    this.limite = 5,
    this.resumir = false,
  });

  /// Nome do app citado (“as notificações do WhatsApp”); vazio para todos.
  final String app;

  /// Pacote do app citado, quando conhecido.
  final String pacote;

  /// Quantas notificações ler, das mais recentes para as antigas.
  final int limite;

  /// Verdadeiro em “resuma minhas mensagens”: quem responde é a IA.
  final bool resumir;

  @override
  String get resumo {
    final de = app.isEmpty ? '' : ' do $app';
    return resumir ? 'resumir as notificações$de' : 'ler as notificações$de';
  }
}

/// Responder pelo campo da própria notificação, sem abrir o aplicativo.
class ResponderNotificacao extends PedidoDeNotificacao {
  const ResponderNotificacao({
    required this.texto,
    this.destino = '',
    this.app = '',
    this.pacote = '',
    this.ultima = false,
  });

  /// O que sai escrito na notificação, exatamente como foi ditado.
  final String texto;

  /// Pessoa citada (“para o João”); vazia quando o pedido é “essa mensagem”.
  final String destino;

  final String app;
  final String pacote;

  /// Verdadeiro em “responde a última mensagem”: vale a mais recente.
  final bool ultima;

  /// Alvo do pedido em uma linha, para o histórico.
  @override
  String get resumo {
    final para = destino.trim().isEmpty ? 'a última mensagem' : destino.trim();
    final pelo = app.isEmpty ? '' : ' pelo $app';
    return 'responder $para$pelo: "$texto"';
  }
}

final _falaDeNotificacao = RegExp(
  r'\bnotificac(?:ao|oes|aozinha|oeszinhas|aozinhas)\b',
);
final _falaDeMensagem = RegExp(r'\b(mensagem|mensagens|mensagenzinha|msgs?)\b');
final _falaDeAviso = RegExp(r'\b(aviso|avisos|alerta|alertas)\b');

/// Verbos de quem quer ver/listar o que chegou.
final _verboDeLer = RegExp(
  r'\b(le|ler|leia|leiam|ver|veja|ve|mostra|mostrar|mostre|lista|listar|'
  r'liste|quais|resume|resumir|resuma|resumo|chegou|chegaram|chamou|chamaram|'
  r'tem|tenho|novidade|novidades)\b',
);

/// Formas de pergunta que pedem a lista mesmo sem verbo de leitura.
final _perguntaDeChegada = RegExp(
  r'\b(quem me chamou|quem chamou|quem me procurou|quem mandou|quem escreveu|'
  r'o que chegou|chegou alguma coisa|chegou algo|alguma mensagem nova|'
  r'mensagem nova|tem mensagem|alguma novidade|novidades|o que tenho de novo|'
  r'o que tem de novo|alguma notificacao|tem notificacao)\b',
);

/// Verbos de envio: “manda mensagem para a Ana” não é leitura de notificação.
final _verboDeEnvio = RegExp(
  r'\b(manda|mandar|mande|envia|enviar|envie|escreve|escrever|escreva|'
  r'fala|falar|fale)\b',
);

final _pedeResumo = RegExp(
  r'\b(resume|resumir|resuma|resumo|resumindo|sinopse)\b',
);

/// Lê o pedido de notificação inteiro; `null` quando a frase é outra coisa.
PedidoDeNotificacao? pedidoDeNotificacao(String texto) {
  final original = texto.trim();
  final limpo = _simples(original);
  if (limpo.isEmpty) return null;
  final resposta = _pedidoDeResposta(original, limpo);
  if (resposta != null) return resposta;
  return _pedidoDeLeitura(original, limpo);
}

PedidoDeNotificacao? _pedidoDeLeitura(String texto, String limpo) {
  final sobreNotificacao = _falaDeNotificacao.hasMatch(limpo);
  final sobreMensagem =
      _falaDeMensagem.hasMatch(limpo) || _falaDeAviso.hasMatch(limpo);
  // “O que chegou?” e “quem me chamou?” não citam notificação nem mensagem,
  // mas pedem exatamente a mesma lista.
  final pergunta = _perguntaDeChegada.hasMatch(limpo);
  if (!sobreNotificacao && !sobreMensagem && !pergunta) return null;
  // “Ler a tela” é automação de tela, tratada antes por `InterpretadorTela`.
  if (limpo.contains('tela')) return null;
  if (!pergunta && !_verboDeLer.hasMatch(limpo)) return null;
  // “Manda mensagem para a Ana” é envio, não leitura — a não ser que a frase
  // fale de notificação explicitamente.
  if (!sobreNotificacao && _verboDeEnvio.hasMatch(limpo)) return null;

  final app = appMensagemCitado(texto);
  final resumir = _pedeResumo.hasMatch(limpo);
  final todas = RegExp(r'\b(todas|todos|tudo)\b').hasMatch(limpo);
  return LerNotificacoes(
    app: app?.nome ?? '',
    pacote: app?.pacote ?? '',
    limite: todas ? 8 : 5,
    resumir: resumir,
  );
}

final _verboDeResposta = RegExp(
  r'\b(responda|responder|responde|contesta|contestar|conteste)\b',
);

/// Pergunta sobre responder não envia nada: “quem respondeu?”, “como respondo?”.
final _perguntaSobreResposta = RegExp(
  r'^(como|por que|porque|quando|quem|onde|qual|o que)\b',
);

/// Onde começa o texto que sai na notificação.
final _marcadorDeTexto = RegExp(
  r'\b(?:dizendo(?:\s+que)?|falando(?:\s+que)?|escrevendo(?:\s+que)?|'
  r'com\s+o\s+texto|que)\b|:',
  caseSensitive: false,
);

PedidoDeNotificacao? _pedidoDeResposta(String original, String limpo) {
  final verbo = _verboDeResposta.firstMatch(limpo);
  if (verbo == null) return null;
  if (_perguntaSobreResposta.hasMatch(limpo)) return null;
  // “não responda para ela” é proibição, não pedido.
  if (RegExp(r'\bnao\s+(responda|responder|responde|contesta)\b')
      .hasMatch(limpo)) {
    return null;
  }
  final achadoVerbo = _verboDeResposta.firstMatch(original.toLowerCase()) ??
      RegExp(
        _verboDeResposta.pattern,
        caseSensitive: false,
      ).firstMatch(original);
  final inicioTexto = achadoVerbo == null ? 0 : achadoVerbo.end;
  final resto = original.substring(
    inicioTexto > original.length ? original.length : inicioTexto,
  );
  final marcador = _marcadorDeTexto.firstMatch(resto);
  if (marcador == null) return null;
  var corpo = resto.substring(marcador.end).trim();
  corpo = corpo
      .replaceFirst(RegExp(r'^[:,]\s*'), '')
      .replaceFirst(RegExp(r'^que\s+', caseSensitive: false), '')
      .replaceFirst(RegExp(r'^[:\-–—,]\s*'), '')
      .replaceAll(RegExp(r'^["“”]\s*|\s*["“”]$'), '')
      .trim();
  if (corpo.isEmpty) return null;

  final app = appMensagemCitado(original);
  final trecho = resto.substring(0, marcador.start);
  final destino = _destinoDoTrecho(trecho, app);
  final alvo = _simples(destino);
  final pedeUltima = alvo.isEmpty ||
      RegExp(
        r'^(a |as )?(ultima|ultimas)( mensagem| mensagens| notificacao| '
        r'notificacoes)?$|^(essa|esta|isso|ela|ele|aquela)( mensagem)?$|'
        r'^mensagem$|^notificacao$',
      ).hasMatch(alvo);
  return ResponderNotificacao(
    texto: corpo,
    destino: pedeUltima ? '' : destino,
    app: app?.nome ?? '',
    pacote: app?.pacote ?? '',
    ultima: pedeUltima,
  );
}

/// Nome do destinatário dito antes do texto, sem verbos nem conectores.
String _destinoDoTrecho(String trecho, AppMensagem? app) {
  var t = trecho
      .replaceAll(RegExp(r'[:"“”]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (app != null) {
    for (final apelido in _apelidosDo(app)) {
      t = t.replaceAll(
        RegExp('\\b${RegExp.escape(apelido)}\\b', caseSensitive: false),
        ' ',
      );
    }
  }
  final conectores = RegExp(
    r'^(a|o|as|os|ao|aos|para|pra|pro|para o|para a|no|na|nos|nas|pelo|'
    r'pela|via|dessa|desta|desse|deste|da|do|de|mensagem|msg|'
    r'notificacao|agora|ja|rapidinho|la)\b\s*',
    caseSensitive: false,
  );
  var anterior = '';
  while (t != anterior) {
    anterior = t;
    t = t.replaceFirst(conectores, '').trim();
  }
  return t.replaceAll(RegExp(r'\s+'), ' ').trim();
}

List<String> _apelidosDo(AppMensagem app) => switch (app.id) {
      'whatsapp' => const ['whatsapp', 'whats', 'zap', 'wpp'],
      'whatsapp_business' => const ['whatsapp business', 'wpp business'],
      'sms' => const ['sms', 'mensagem de texto', 'torpedo'],
      'gmail' => const ['gmail', 'google mail'],
      'instagram' => const ['instagram', 'insta', 'direct'],
      'telegram' => const ['telegram'],
      'messenger' => const ['messenger', 'facebook messenger'],
      'signal' => const ['signal'],
      'email' => const ['e-mail', 'email', 'correio'],
      'discord' => const ['discord'],
      _ => [app.id],
    };

/// Notificações daquele app, das mais recentes para as antigas.
List<NotificacaoAparelho> notificacoesDoApp(
  List<NotificacaoAparelho> lista, {
  String app = '',
  String pacote = '',
}) {
  final nome = _simples(app);
  final alvo = _simples(pacote);
  if (nome.isEmpty && alvo.isEmpty) return lista;
  return [
    for (final n in lista)
      if ((alvo.isNotEmpty && _simples(n.pacote) == alvo) ||
          (nome.isNotEmpty && _simples(n.app).contains(nome)))
        n,
  ];
}

/// As notificações que o Android deixa responder direto (RemoteInput).
List<NotificacaoAparelho> respondiveisDe(
  List<NotificacaoAparelho> lista, {
  String app = '',
  String pacote = '',
}) =>
    [
      for (final n in notificacoesDoApp(lista, app: app, pacote: pacote))
        if (n.respondivel && n.chave.isNotEmpty) n,
    ];

/// Escolhe a notificação a responder: a da pessoa citada, ou a mais recente.
///
/// Só entra notificação com campo de resposta e cuja conversa menciona a
/// pessoa — responder no chat errado seria pior do que não responder.
NotificacaoAparelho? escolherParaResposta(
  List<NotificacaoAparelho> lista, {
  String destino = '',
  String app = '',
  String pacote = '',
}) {
  final candidatas = respondiveisDe(lista, app: app, pacote: pacote);
  if (candidatas.isEmpty) return null;
  final nome = primeiroNome(destino);
  if (nome.isEmpty) return candidatas.first;
  final numero = destino.replaceAll(RegExp(r'[^0-9]'), '');
  for (final n in candidatas) {
    final conversa = _simples('${n.titulo} ${n.texto}');
    if (numero.length >= 8 &&
        conversa.replaceAll(RegExp(r'[^0-9]'), '').contains(numero)) {
      return n;
    }
    if (conversa.split(' ').contains(nome)) return n;
  }
  return null;
}

/// Frase falada da leitura: só o que existe, com a conta certa.
String falaDeLeitura(List<NotificacaoAparelho> lista, {int limite = 5}) {
  final quantas = limite < 1 ? 1 : limite;
  if (lista.isEmpty) {
    return 'Não há notificação nenhuma na barra agora.';
  }
  if (lista.length == 1) {
    return 'Uma notificação. ${lista.first.fraseLeitura}';
  }
  final mostradas = lista.take(quantas).toList();
  final partes = <String>[
    for (var i = 0; i < mostradas.length; i++)
      '${i + 1}. ${mostradas[i].fraseLeitura}',
  ];
  final resto = lista.length - mostradas.length;
  return '${lista.length} notificações. ${partes.join(' ')}'
      '${resto > 0 ? ' E mais $resto não lidas.' : ''}';
}

/// Sem acesso autorizado, a resposta explica o caminho em vez de fingir.
const semAcessoAsNotificacoes =
    'Ainda não tenho acesso às notificações deste aparelho. Abra o JARVIS, '
    'entre em Aparelho, na parte de notificações, e autorize o acesso a '
    'notificações nas configurações do Android. Aí eu leio, resumo e respondo.';

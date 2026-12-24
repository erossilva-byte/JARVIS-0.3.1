/// Ferramentas da Fase 4 no roteador e comandos de voz.
///
/// Registra Gmail, Agenda/Tarefas e Notícias como ferramentas com risco e
/// confirmação, e transforma a fala em um comando estruturado. Nada aqui
/// executa rede nem toca em token.
library;

import 'conta_google.dart';
import 'gmail.dart';

/// Ferramenta única da Fase 4.
enum FerramentaFase4 {
  emailListar('gmail.listar', 0, 'listar e-mails importantes'),
  emailLer('gmail.ler', 0, 'ler um e-mail'),
  emailResponder('gmail.responder', 1, 'criar resposta em rascunho'),
  emailEnviar('gmail.enviar', 2, 'enviar e-mail'),
  agendaListar('agenda.listar', 0, 'listar a agenda'),
  tarefasListar('tarefas.listar', 0, 'listar tarefas'),
  agendaCriar('agenda.criar', 1, 'criar evento'),
  noticiasManchetes('noticias.manchetes', 0, 'ler 3 manchetes');

  const FerramentaFase4(this.id, this.risco, this.rotulo);
  final String id;
  final int risco;
  final String rotulo;

  /// Envio pede confirmação; rascunho de resposta também confirma antes de
  /// sair da caixa.
  bool get exigeConfirmacao =>
      risco >= 2 || this == FerramentaFase4.emailResponder;

  List<EscopoGoogle> get escopos {
    return switch (this) {
      FerramentaFase4.emailListar || FerramentaFase4.emailLer =>
        const [EscopoGoogle.gmailLeitura],
      FerramentaFase4.emailResponder || FerramentaFase4.emailEnviar =>
        const [EscopoGoogle.gmailLeitura, EscopoGoogle.gmailEnviar],
      FerramentaFase4.agendaListar || FerramentaFase4.agendaCriar =>
        const [EscopoGoogle.agendaLeitura],
      FerramentaFase4.tarefasListar => const [EscopoGoogle.tarefasLeitura],
      FerramentaFase4.noticiasManchetes => const [],
    };
  }
}

/// Comando de voz já interpretado.
class ComandoFase4 {
  const ComandoFase4({
    required this.ferramenta,
    this.parametros = const {},
    this.textoOriginal = '',
  });

  final FerramentaFase4 ferramenta;
  final Map<String, Object?> parametros;
  final String textoOriginal;

  bool get exigeConfirmacao => ferramenta.exigeConfirmacao;

  String get descricao => ferramenta.rotulo;

  @override
  String toString() => 'ComandoFase4(${ferramenta.id}: $parametros)';
}

/// Lista fechada das ferramentas da Fase 4 (ordem estável).
const List<FerramentaFase4> ferramentasFase4 = FerramentaFase4.values;

/// Risco da ferramenta (0 leitura, 1 muda a caixa, 2 envia).
int riscoDaFerramenta(FerramentaFase4 ferramenta) => ferramenta.risco;

/// Texto de confirmação antes de executar a ferramenta.
String confirmacaoDaFerramenta(ComandoFase4 comando) {
  final p = comando.parametros;
  switch (comando.ferramenta) {
    case FerramentaFase4.emailEnviar:
      final para = (p['destinatario'] ?? '').toString();
      final corpo = (p['corpo'] ?? '').toString();
      return 'Enviar e-mail para $para com o texto: “$corpo”?';
    case FerramentaFase4.emailResponder:
      final para = (p['destinatario'] ?? '').toString();
      final corpo = (p['corpo'] ?? '').toString();
      return 'Criar resposta para $para dizendo: “$corpo”?';
    case FerramentaFase4.agendaCriar:
      return 'Criar o evento “${p['titulo'] ?? ''}” na agenda?';
    default:
      return 'Confirmar ${comando.ferramenta.rotulo}?';
  }
}

const _de = 'áàâãäéèêëíìîïóòôõöúùûüç';
const _para = 'aaaaaeeeeiiiiooooouuuuc';

String _simples(String texto) {
  final s = StringBuffer();
  for (final rune in texto.toLowerCase().runes) {
    final c = String.fromCharCode(rune);
    final i = _de.indexOf(c);
    s.write(i < 0 ? c : _para[i]);
  }
  return s.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Sem acento, mas mantendo o mesmo comprimento: permite achar o trecho no
/// texto original e preservar acento e caixa do destinatário e do corpo.
String _semAcentoMantendo(String texto) {
  final s = StringBuffer();
  for (final rune in texto.toLowerCase().runes) {
    final c = String.fromCharCode(rune);
    final i = _de.indexOf(c);
    s.write(i < 0 ? c : _para[i]);
  }
  return s.toString();
}

final _email = RegExp(r'\b(e-?mail|emails?|correio|caixa de entrada)\b');
final _responde = RegExp(
    r'^(?:por favor[, ]*)?(?:me )?(responde|responder|responda)\s+'
    r'(?:pro|pra|para o|para a|para|ao|a)\s+(.+?)\s+'
    r'(?:que|dizendo que|falando que|:)\s*(.+)$');
final _mandaEmail = RegExp(
    r'^(?:por favor[, ]*)?(?:me )?(manda|mande|envia|envie|escreve|escreva)\s+'
    r'(?:um\s+)?(?:e-?mail|email|correio)\s+'
    r'(?:pro|pra|para o|para a|para|ao|a)\s+(.+?)\s+'
    r'(?:dizendo que|falando que|que|:)\s*(.+)$');
final _leEmail = RegExp(
    r'^(?:por favor[, ]*)?(?:me )?(leia|le|abre|abrir|mostra|mostre)\s+'
    r'(?:o\s+)?(?:e-?mail|email|correio)\s+'
    r'(?:de|do|da|para|pro|pra)?\s*(.+)$');
final _noticias = RegExp(r'\b(noticias?|manchetes?|titulares?)\b');
final _agenda = RegExp(r'\b(agenda|compromissos?|eventos?|calendario)\b');
final _tarefas = RegExp(r'\b(tarefas?|pendencias?|afazeres)\b');
final _criarEvento = RegExp(
    r'^(?:por favor[, ]*)?(?:me )?(cria|crie|criar|marca|marque|agenda|agende)\s+'
    r'(?:um\s+|uma\s+)?(?:evento|compromisso|reuniao|consulta)?\s*(?:com\s+)?(.+)$');

/// Interpreta a fala e devolve o comando da Fase 4 ou `null`.
ComandoFase4? interpretarComandoFase4(String texto, {DateTime? agora}) {
  final limpo = texto.trim();
  if (limpo.length < 4) return null;
  final s = _semAcentoMantendo(limpo);
  final original = limpo.toLowerCase();
  final base = agora ?? DateTime.now();

  String trecho(Match m, int grupo) {
    final g = m.group(grupo) ?? '';
    if (g.isEmpty) return '';
    final inicio = s.indexOf(g, m.start);
    if (inicio < 0 || inicio + g.length > original.length) return g;
    return original.substring(inicio, inicio + g.length).trim();
  }

  // "responde pro João que chego às 14h"
  final resp = _responde.firstMatch(s);
  if (resp != null) {
    final para = trecho(resp, 2);
    final corpo = trecho(resp, 3);
    if (para.isNotEmpty && corpo.isNotEmpty) {
      return ComandoFase4(
        ferramenta: FerramentaFase4.emailResponder,
        parametros: {'destinatario': _titulo(para), 'corpo': corpo},
        textoOriginal: limpo,
      );
    }
  }

  // "manda um e-mail pro João dizendo que chego às 14h"
  final env = _mandaEmail.firstMatch(s);
  if (env != null) {
    final para = trecho(env, 2);
    final corpo = trecho(env, 3);
    if (para.isNotEmpty && corpo.isNotEmpty) {
      return ComandoFase4(
        ferramenta: FerramentaFase4.emailEnviar,
        parametros: {'destinatario': _titulo(para), 'corpo': corpo},
        textoOriginal: limpo,
      );
    }
  }

  // "últimas notícias" / "quais as manchetes de hoje?"
  if (_noticias.hasMatch(s)) {
    if (s.contains('ultima') ||
        s.contains('hoje') ||
        s.contains('agora') ||
        s.contains('quais') ||
        s.contains('me da') ||
        s.contains('mostra') ||
        s.contains('resumo')) {
      return ComandoFase4(
        ferramenta: FerramentaFase4.noticiasManchetes,
        parametros: const {'limite': 3, 'consulta': ''},
        textoOriginal: limpo,
      );
    }
  }

  // "quais minhas tarefas?" / "o que tenho de tarefa?"
  if (_tarefas.hasMatch(s) &&
      (s.contains('quais') ||
          s.contains('tenho') ||
          s.contains('minhas') ||
          s.contains('pendente') ||
          s.contains('lista'))) {
    return ComandoFase4(
      ferramenta: FerramentaFase4.tarefasListar,
      textoOriginal: limpo,
    );
  }

  // "cria um evento reunião com João amanhã às 10h"
  if (_criarEvento.hasMatch(s) && _agenda.hasMatch(s)) {
    final m = _criarEvento.firstMatch(s)!;
    final bruto = trecho(m, 2);
    final quando = _dataHora(_semAcentoMantendo(bruto), base);
    final titulo = _tituloDoEvento(bruto);
    if (titulo.isNotEmpty && quando != null) {
      return ComandoFase4(
        ferramenta: FerramentaFase4.agendaCriar,
        parametros: {
          'titulo': _titulo(titulo),
          'inicioMs': quando.millisecondsSinceEpoch,
        },
        textoOriginal: limpo,
      );
    }
  }

  // "o que tenho na agenda hoje?" / "próximos compromissos"
  if (_agenda.hasMatch(s) &&
      (s.contains('tenho') ||
          s.contains('quais') ||
          s.contains('proximo') ||
          s.contains('hoje') ||
          s.contains('amanha') ||
          s.contains('minha'))) {
    final dias = s.contains('hoje') ? 1 : 7;
    return ComandoFase4(
      ferramenta: FerramentaFase4.agendaListar,
      parametros: {'dias': dias},
      textoOriginal: limpo,
    );
  }

  // "o que tenho de importante no e-mail?"
  if (_email.hasMatch(s) &&
      (s.contains('tenho') ||
          s.contains('importante') ||
          s.contains('novo') ||
          s.contains('novos') ||
          s.contains('nao lida') ||
          s.contains('nao lido') ||
          s.contains('chegou') ||
          s.contains('quais'))) {
    final importantes = s.contains('importante');
    final naoLidas = s.contains('nao lida') ||
        s.contains('nao lido') ||
        s.contains('novo') ||
        s.contains('novos') ||
        s.contains('chegou') ||
        s.contains('tenho');
    return ComandoFase4(
      ferramenta: FerramentaFase4.emailListar,
      parametros: {
        'consulta': ConsultaGmail.montar(
          naoLidas: naoLidas,
          importantes: importantes,
        ),
        'importantes': importantes,
        'naoLidas': naoLidas,
        'limite': 5,
      },
      textoOriginal: limpo,
    );
  }

  // "leia o e-mail do João"
  final ler = _leEmail.firstMatch(s);
  if (ler != null) {
    final alvo = _simples(trecho(ler, 2));
    return ComandoFase4(
      ferramenta: FerramentaFase4.emailLer,
      parametros: {'consulta': alvo, 'texto': alvo},
      textoOriginal: limpo,
    );
  }

  return null;
}

String _primeiraMaiuscula(String texto) {
  final limpo = texto.trim();
  if (limpo.isEmpty) return limpo;
  return '${limpo[0].toUpperCase()}${limpo.substring(1)}';
}

String _titulo(String texto) {
  final limpo = texto.trim();
  if (limpo.isEmpty) return limpo;
  const conectores = {'com', 'de', 'da', 'do', 'e', 'para', 'pra', 'no', 'na'};
  final partes = limpo.split(RegExp(r'\s+'));
  final saida = <String>[];
  for (var i = 0; i < partes.length; i++) {
    final p = partes[i];
    if (p.isEmpty) {
      saida.add(p);
    } else if (i > 0 && conectores.contains(p)) {
      saida.add(p);
    } else {
      saida.add('${p[0].toUpperCase()}${p.substring(1)}');
    }
  }
  return saida.join(' ');
}

DateTime? _dataHora(String texto, DateTime base) {
  final hora = RegExp(r'(?:as\s+)?(\d{1,2})(?:h|:)(\d{2})?').firstMatch(texto);
  if (hora == null) return null;
  final h = int.tryParse(hora.group(1)!) ?? 0;
  final min = int.tryParse(hora.group(2) ?? '') ?? 0;
  if (h < 0 || h > 23 || min < 0 || min > 59) return null;
  var dia = base;
  if (texto.contains('amanha')) {
    dia = base.add(const Duration(days: 1));
  } else if (texto.contains('depois de amanha')) {
    dia = base.add(const Duration(days: 2));
  }
  return DateTime(dia.year, dia.month, dia.day, h, min);
}

String _tituloDoEvento(String texto) {
  var t = texto;
  t = t.replaceAll(
      RegExp(r'(depois de amanhã|depois de amanha|hoje|amanhã|amanha)',
          caseSensitive: false),
      ' ');
  t = t.replaceAll(
      RegExp(r'(?:as|às)\s+\d{1,2}(?:h|:)\d{0,2}', caseSensitive: false), ' ');
  t = t.replaceAll(RegExp(r'\ba\s+partir\s+das?\b.*$'), ' ');
  t = t.replaceAll(RegExp(r'\s+'), ' ').trim();
  t = t.replaceAll(RegExp(r'^(de|do|da|com|para|pra)\s+'), '').trim();
  return t;
}

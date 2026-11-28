/// Memória do que foi conversado, não só do que foi executado.
///
/// O histórico de voz guarda **comandos** (abrir app, mandar mensagem). O que
/// ficava faltando era a conversa em si: “o que você me disse sobre o
/// condensador ontem?”. Aqui a troca (pergunta + resposta) vira registro com
/// data, é podada por idade e limite, e pode ser buscada por assunto sem
/// provedor de IA.
///
/// Tudo neste arquivo é Dart puro: sem Flutter, sem banco, sem rede. Quem grava
/// é `services/memoria_conversa_store.dart`; quem pergunta é a conversa.
library;

import 'dart:convert';

/// Quanto tempo uma troca fica guardada, se ninguém apagar.
const diasDeMemoria = 90;

/// Teto de trocas guardadas; a mais antiga sai primeiro.
const limiteTrocas = 300;

class TrocaDeConversa {
  const TrocaDeConversa({
    required this.em,
    required this.pergunta,
    required this.resposta,
  });

  final DateTime em;
  final String pergunta;
  final String resposta;

  /// Chave estável: mesma pergunta no mesmo minuto não entra duas vezes.
  String get id =>
      '${em.millisecondsSinceEpoch ~/ 60000}-${_assinatura(pergunta)}';

  String get resumo {
    final p = pergunta.trim();
    final r = resposta.trim();
    if (p.isEmpty) return r;
    if (r.isEmpty) return p;
    return '$p → $r';
  }

  Map<String, Object?> paraJson() => {
        'em': em.millisecondsSinceEpoch,
        'pergunta': pergunta,
        'resposta': resposta,
      };

  static TrocaDeConversa? deJson(Object? bruto) {
    if (bruto is! Map) return null;
    final em = bruto['em'];
    if (em is! int || em <= 0) return null;
    final pergunta = (bruto['pergunta'] ?? '').toString().trim();
    final resposta = (bruto['resposta'] ?? '').toString().trim();
    if (pergunta.isEmpty && resposta.isEmpty) return null;
    return TrocaDeConversa(
      em: DateTime.fromMillisecondsSinceEpoch(em),
      pergunta: pergunta,
      resposta: resposta,
    );
  }
}

String _semAcento(String texto) {
  const de = 'áàâãäéèêëíìîïóòôõöúùûüç';
  const para = 'aaaaaeeeeiiiiooooouuuuc';
  final saida = StringBuffer();
  for (final rune in texto.toLowerCase().runes) {
    final caractere = String.fromCharCode(rune);
    final indice = de.indexOf(caractere);
    saida.write(indice < 0 ? caractere : para[indice]);
  }
  return saida.toString();
}

String _limpo(String texto) =>
    _semAcento(texto).replaceAll(RegExp(r'[^\w\s]'), ' ').replaceAll(
        RegExp(r'\s+'), ' ').trim();

int _assinatura(String texto) => _limpo(texto).hashCode;

/// Palavras que não dizem assunto: ficam fora da busca.
const _vazias = {
  'o', 'a', 'os', 'as', 'de', 'da', 'do', 'que', 'e', 'em', 'no', 'na',
  'um', 'uma', 'para', 'pra', 'pro', 'com', 'sobre', 'voce', 'eu', 'me',
  'ja', 'foi', 'era', 'lembra', 'falamos', 'conversamos', 'disse', 'falei',
  'qual', 'quais', 'como', 'quando', 'onde', 'porque', 'tem', 'ter',
};

List<String> palavrasChave(String texto) => _limpo(texto)
    .split(' ')
    .where((p) => p.length >= 3 && !_vazias.contains(p))
    .toList();

/// Quantos pontos de assunto a troca tem em comum com a consulta.
int relevancia(TrocaDeConversa troca, String consulta) {
  final procuradas = palavrasChave(consulta);
  if (procuradas.isEmpty) return 0;
  final corpo = _limpo('${troca.pergunta} ${troca.resposta}');
  var pontos = 0;
  for (final palavra in procuradas) {
    if (corpo.contains(palavra)) pontos += 1;
  }
  return pontos;
}

/// Troca mais antiga sai primeiro quando passa do limite.
List<TrocaDeConversa> podarTrocas(
  List<TrocaDeConversa> trocas, {
  DateTime? agora,
  int limite = limiteTrocas,
  int dias = diasDeMemoria,
}) {
  final tempo = agora ?? DateTime.now();
  final corte = tempo.subtract(Duration(days: dias));
  final vivas = trocas.where((t) => t.em.isAfter(corte)).toList()
    ..sort((a, b) => b.em.compareTo(a.em));
  if (vivas.length <= limite) return vivas;
  return vivas.sublist(0, limite);
}

/// Trocas que falam do assunto pedido, da mais recente para a mais antiga.
List<TrocaDeConversa> buscarTrocas(
  List<TrocaDeConversa> trocas,
  String consulta, {
  int limite = 5,
}) {
  final palavras = palavrasChave(consulta);
  if (palavras.isEmpty) return const [];
  final achadas = <({TrocaDeConversa troca, int pontos})>[];
  for (final troca in trocas) {
    final pontos = relevancia(troca, consulta);
    if (pontos > 0) achadas.add((troca: troca, pontos: pontos));
  }
  achadas.sort((a, b) {
    final porPonto = b.pontos.compareTo(a.pontos);
    if (porPonto != 0) return porPonto;
    return b.troca.em.compareTo(a.troca.em);
  });
  return achadas.take(limite).map((a) => a.troca).toList();
}

/// Bloco para o modelo, cortado por caracteres — memória não pode engolir a
/// janela da conversa atual.
String contextoDeConversa(
  List<TrocaDeConversa> trocas,
  String consulta, {
  int orcamento = 1200,
}) {
  final achadas = buscarTrocas(trocas, consulta);
  if (achadas.isEmpty) return '';
  final partes = <String>[];
  var usado = 0;
  for (final troca in achadas) {
    final linha = '- ${_dataCurta(troca.em)}: ${troca.resumo}';
    if (usado + linha.length > orcamento) break;
    partes.add(linha);
    usado += linha.length;
  }
  if (partes.isEmpty) return '';
  return 'O que vocês já conversaram sobre isso (memória local, sem nuvem; '
      'use se ajudar, não repita como se fosse novidade):\n'
      '${partes.join('\n')}';
}

String _dataCurta(DateTime quando) =>
    '${quando.day.toString().padLeft(2, '0')}/'
    '${quando.month.toString().padLeft(2, '0')} '
    '${quando.hour.toString().padLeft(2, '0')}:'
    '${quando.minute.toString().padLeft(2, '0')}';

String _horaCurta(DateTime quando) =>
    '${quando.hour.toString().padLeft(2, '0')}:'
    '${quando.minute.toString().padLeft(2, '0')}';

/// “Fala do que a gente conversou sobre X” / “o que você me disse ontem”.
bool ehPerguntaDeMemoria(String texto) {
  final limpo = _limpo(texto);
  if (limpo.isEmpty) return false;
  final pede = RegExp(
      r'\b(lembra|lembras|recorda|o que (a gente |nos )?(conversamos|falamos)|'
      r'ja (te )?(falei|disse)|o que voce me disse|'
      r'qual (foi|era) (a |o )?(nossa|minha) (conversa|pergunta))\b')
      .hasMatch(limpo);
  return pede;
}

/// Resposta local para pergunta de memória; `null` quando não há o que lembrar
/// ou quando o pedido é de esquecer.
String? respostaDeMemoria(
  List<TrocaDeConversa> trocas,
  String texto, {
  DateTime? agora,
}) {
  final tempo = agora ?? DateTime.now();
  final limpo = _limpo(texto);
  if (ehPedidoDeEsquecimento(texto)) return null;
  if (trocas.isEmpty) {
    return 'Ainda não guardei nenhuma conversa. O que falarmos fica aqui no '
        'aparelho, por $diasDeMemoria dias, e some quando você pedir.';
  }
  if (RegExp(r'\b(quantas|quantos)\b').hasMatch(limpo)) {
    return 'Lembro de ${trocas.length} conversas desde '
        '${_dataCurta(trocas.last.em)}.';
  }
  final ontem = DateTime(tempo.year, tempo.month, tempo.day)
      .subtract(const Duration(days: 1));
  final deOntem = trocas
      .where((t) =>
          t.em.year == ontem.year &&
          t.em.month == ontem.month &&
          t.em.day == ontem.day)
      .toList();
  if (RegExp(r'\bontem\b').hasMatch(limpo) && deOntem.isNotEmpty) {
    final primeira = deOntem.first;
    return 'Ontem, às ${_horaCurta(primeira.em)}, você falou: '
        '“${primeira.pergunta}”. Eu respondi: “${_respostaCurta(primeira)}”. '
        'Foram ${deOntem.length} conversas ontem.';
  }
  final sobre = buscarTrocas(trocas, texto);
  if (sobre.isEmpty) {
    return 'Procurei aqui e não achei nada sobre isso nas últimas conversas.';
  }
  final primeira = sobre.first;
  final varias = sobre.length > 1 ? ' (e mais ${sobre.length - 1})' : '';
  return 'Sobre isso, em ${_dataCurta(primeira.em)}$varias: '
      '“${primeira.pergunta}” — e eu respondi que '
      '“${_respostaCurta(primeira)}”.';
}

String _respostaCurta(TrocaDeConversa troca) {
  final texto = troca.resposta.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (texto.length <= 180) return texto;
  final corte = texto.lastIndexOf(RegExp(r'[.!?] '), 180);
  return corte > 40 ? texto.substring(0, corte + 1) : '${texto.substring(0, 180)}…';
}

/// “Esquece o que a gente falou hoje” — apagar é do usuário, nunca automático.
bool ehPedidoDeEsquecimento(String texto) {
  final limpo = _limpo(texto);
  return RegExp(r'\b(esquece|esqueca|apaga|limpa|apague|limpe)\b')
          .hasMatch(limpo) &&
      // "o que a gente conversou", "nossa conversa", "a memória inteira":
      // a mesma ideia dita de jeitos diferentes precisa cair aqui, senão o
      // pedido é aceito pela conversa e nada é apagado.
      RegExp(r'\b(convers\w*|memori\w*|historic\w*|falamos)\b')
          .hasMatch(limpo);
}

/// Trocas que o pedido de esquecimento atinge.
List<TrocaDeConversa> trocasAEsquecer(
  List<TrocaDeConversa> trocas,
  String texto, {
  DateTime? agora,
}) {
  final tempo = agora ?? DateTime.now();
  final limpo = _limpo(texto);
  if (!ehPedidoDeEsquecimento(texto)) return const [];
  if (RegExp(r'\b(tudo|todo|toda|todos|todas|inteira|inteiro)\b')
      .hasMatch(limpo)) {
    return List.of(trocas);
  }
  if (RegExp(r'\bhoje\b').hasMatch(limpo)) {
    return trocas
        .where((t) =>
            t.em.year == tempo.year &&
            t.em.month == tempo.month &&
            t.em.day == tempo.day)
        .toList();
  }
  if (RegExp(r'\bontem\b').hasMatch(limpo)) {
    final ontem = DateTime(tempo.year, tempo.month, tempo.day)
        .subtract(const Duration(days: 1));
    return trocas
        .where((t) =>
            t.em.year == ontem.year &&
            t.em.month == ontem.month &&
            t.em.day == ontem.day)
        .toList();
  }
  // “esquece o que falamos sobre X”: tira só as trocas do assunto.
  final sobre = buscarTrocas(trocas, texto, limite: trocas.length);
  return sobre;
}

String confirmacaoDeEsquecimento(int quantas) => quantas == 0
    ? 'Não achei nada para esquecer nesse período.'
    : 'Apaguei $quantas ${quantas == 1 ? 'conversa' : 'conversas'} da memória '
        'local.';

/// JSON de ida e volta para o armazenamento.
String jsonDeTrocas(List<TrocaDeConversa> trocas) =>
    jsonEncode(trocas.map((t) => t.paraJson()).toList());

List<TrocaDeConversa> trocasDeJson(String? bruto) {
  if (bruto == null || bruto.trim().isEmpty) return const [];
  try {
    final dados = jsonDecode(bruto);
    if (dados is! List) return const [];
    return dados
        .map(TrocaDeConversa.deJson)
        .whereType<TrocaDeConversa>()
        .toList();
  } catch (_) {
    // JSON corrompido não derruba a conversa: a memória começa vazia.
    return const [];
  }
}

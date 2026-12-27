/// Modo de estudo — Dart puro.
///
/// Espelho do `estudo.js` da raiz: classifica pedidos de estudo, resume texto,
/// gera flashcards e quiz, explica conceitos, monta plano de estudo e acompanha
/// o progresso no aparelho. Sem DOM, rede ou IA.
library;

import 'dart:convert';
import 'dart:math' as math;

String _norm(String t) => t
    .toLowerCase()
    .replaceAll(RegExp(r'[àáâãä]'), 'a')
    .replaceAll(RegExp(r'[èéêë]'), 'e')
    .replaceAll(RegExp(r'[ìíîï]'), 'i')
    .replaceAll(RegExp(r'[òóôõö]'), 'o')
    .replaceAll(RegExp(r'[ùúûü]'), 'u')
    .replaceAll(RegExp(r'[^a-z0-9? ]'), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

String _limpar(String t, int max) {
  final s = t.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (s.length <= max) return s;
  return s.substring(0, max);
}

List<String> _dividirSentencas(String texto) {
  final t = texto.trim();
  if (t.isEmpty) return const [];
  return t
      .split(RegExp(r'(?<=[.!?;])\s+|\n+'))
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();
}

const _vazias = <String>{
  'de', 'da', 'do', 'das', 'dos', 'e', 'ou', 'a', 'o', 'as', 'os', 'um', 'uma',
  'para', 'por', 'com', 'que', 'em', 'no', 'na', 'nos', 'nas', 'se', 'ao', 'aos',
};

List<String> palavrasChaveEstudo(String texto) {
  return _norm(texto)
      .split(' ')
      .where((w) => w.length > 3 && !_vazias.contains(w))
      .toSet()
      .take(12)
      .toList();
}

// ---------- Classificação ----------
const tiposEstudo = <String>[
  'explicar', 'resumir', 'flashcards', 'quiz', 'plano', 'progresso', 'duvida',
];

final _rxEstudo = <MapEntry<String, RegExp>>[
  MapEntry('explicar', RegExp(r'\b(explica|explicar|explicacao|explicação|o que e|o que é|como funciona|me ensina|ensina|defina|definir|conceito)s?\b')),
  MapEntry('resumir', RegExp(r'\b(resuma|resumir|resumo|sintetize|sintetizar|condense)s?\b')),
  MapEntry('flashcards', RegExp(r'\b(flashcard|flash card|flashcards|cartao|cartão|cartoes|cartões|frente e verso)s?\b')),
  MapEntry('quiz', RegExp(r'\b(quiz|questionario|questionário|perguntas?|teste|prova|avaliacao|avaliação)s?\b')),
  MapEntry('plano', RegExp(r'\b(plano de estudo|cronograma|roteiro de estudo|estudar em|dias de estudo|plano)s?\b')),
  MapEntry('progresso', RegExp(r'\b(progresso|acompanhamento|como estou|meu desempenho|estatistica|estatística)s?\b')),
  MapEntry('duvida', RegExp(r'\b(duvida|dúvida|duvidas|dúvidas|nao entendi|não entendi|tenho duvida|explica melhor)s?\b')),
];

Map<String, Object?> classificarPedidoEstudo(String texto) {
  final n = _norm(texto);
  if (n.isEmpty) {
    return <String, Object?>{'tipo': 'explicar', 'confianca': 0.0, 'motivo': 'texto vazio', 'scores': <String, int>{}};
  }
  final scores = <String, int>{for (final t in tiposEstudo) t: 0};
  for (final re in _rxEstudo) {
    if (re.value.hasMatch(n)) scores[re.key] = (scores[re.key] ?? 0) + 2;
  }
  if (RegExp(r'\b(estud|estudo|aprender|aprendizado|revisar|revisao|revisão)\b').hasMatch(n)) {
    final tem = tiposEstudo.any((t) => (scores[t] ?? 0) > 0);
    if (!tem) scores['explicar'] = (scores['explicar'] ?? 0) + 1;
  }
  var max = 0;
  var tipo = 'explicar';
  for (final t in tiposEstudo) {
    if ((scores[t] ?? 0) > max) {
      max = scores[t] ?? 0;
      tipo = t;
    }
  }
  if (max == 0) tipo = 'explicar';
  final total = scores.values.fold<int>(0, (a, b) => a + b);
  var confianca = total == 0 ? 0.4 : (max / (total == 0 ? 1 : total));
  if (max == 0) confianca = 0.4;
  confianca = confianca.clamp(0.0, 1.0);
  return <String, Object?>{
    'tipo': tipo,
    'confianca': (confianca * 100).round() / 100.0,
    'motivo': 'padrão de estudo',
    'scores': scores,
  };
}

// ---------- Resumo ----------
Map<String, Object?> resumirEstudo(String texto, {int maxSentencas = 3, int maxChars = 1200}) {
  final sentencas = _dividirSentencas(texto);
  if (sentencas.isEmpty) {
    return <String, Object?>{'ok': false, 'erro': 'Texto vazio.', 'resumo': '', 'pontos': <String>[]};
  }
  final ms = maxSentencas.clamp(1, 10);
  final freq = <String, int>{};
  for (final s in sentencas) {
    for (final w in palavrasChaveEstudo(s)) {
      freq[w] = (freq[w] ?? 0) + 1;
    }
  }
  final pontuadas = sentencas
      .map((s) => MapEntry(s, palavrasChaveEstudo(s).fold<int>(0, (a, w) => a + (freq[w] ?? 0))))
      .toList();
  pontuadas.sort((a, b) => b.value.compareTo(a.value));
  final escolhidas = pontuadas.take(ms).map((e) => e.key).toSet();
  final ordenadas = sentencas.where((s) => escolhidas.contains(s)).toList();
  var resumo = ordenadas.join(' ');
  if (resumo.length > maxChars) resumo = '${resumo.substring(0, maxChars).trim()}…';
  return <String, Object?>{
    'ok': true,
    'resumo': resumo,
    'pontos': ordenadas,
    'totalSentencas': sentencas.length,
  };
}

// ---------- Flashcards ----------
Map<String, Object?> gerarFlashcardsEstudo(String texto, {int max = 8}) {
  final m = max.clamp(1, 30);
  final sentencas = _dividirSentencas(texto);
  final cartoes = <Map<String, Object?>>[];
  for (final s in sentencas) {
    if (cartoes.length >= m) break;
    final kw = palavrasChaveEstudo(s);
    if (kw.isEmpty) continue;
    cartoes.add(<String, Object?>{
      'frente': 'O que é / explique: ${kw.take(3).join(', ')}?',
      'verso': _limpar(s, 400),
      'tags': kw.take(4).toList(),
    });
  }
  if (cartoes.isEmpty && texto.trim().isNotEmpty) {
    cartoes.add(<String, Object?>{
      'frente': 'Resuma o texto estudado.',
      'verso': _limpar(texto, 400),
      'tags': palavrasChaveEstudo(texto).take(4).toList(),
    });
  }
  return <String, Object?>{'ok': true, 'cartoes': cartoes.take(m).toList(), 'total': cartoes.length};
}

// ---------- Quiz ----------
Map<String, Object?> gerarQuizEstudo(String texto, {int max = 5}) {
  final m = max.clamp(1, 20);
  final sentencas = _dividirSentencas(texto);
  final perguntas = <Map<String, Object?>>[];
  final rng = math.Random();
  final todas = sentencas.expand((s) => palavrasChaveEstudo(s)).toSet().toList();
  for (final s in sentencas) {
    if (perguntas.length >= m) break;
    final kw = palavrasChaveEstudo(s);
    if (kw.length < 2) continue;
    final correta = kw.first;
    final distratores = todas.where((w) => w != correta).take(3).toList();
    while (distratores.length < 3) {
      distratores.add('nenhum');
    }
    final opcoes = <String>[correta, ...distratores]..shuffle(rng);
    perguntas.add(<String, Object?>{
      'pergunta': 'Qual termo está mais relacionado a: "${_limpar(s, 120)}"?',
      'opcoes': opcoes,
      'resposta': correta,
    });
  }
  if (perguntas.isEmpty && texto.trim().isNotEmpty) {
    final k = palavrasChaveEstudo(texto);
    perguntas.add(<String, Object?>{
      'pergunta': 'O texto estudado trata principalmente de qual tema?',
      'opcoes': <String>[k.isNotEmpty ? k.first : 'geral', 'outro', 'nenhum', 'indefinido'],
      'resposta': k.isNotEmpty ? k.first : 'geral',
    });
  }
  return <String, Object?>{'ok': true, 'perguntas': perguntas.take(m).toList(), 'total': perguntas.length};
}

// ---------- Explicar ----------
Map<String, Object?> explicarEstudo(String conceito, {String nivel = 'basico'}) {
  final c = _limpar(conceito, 200);
  if (c.isEmpty) return <String, Object?>{'ok': false, 'erro': 'Conceito vazio.'};
  final passos = <String>[
    'Definição: o que é $c.',
    'Como funciona: partes principais e relação entre elas.',
    'Exemplo simples aplicado ao dia a dia.',
    'Erros comuns e o que evitar.',
    'Resumo em uma frase.',
  ];
  if (nivel == 'avancado') {
    passos.insert(2, 'Detalhes técnicos e limites do conceito.');
  }
  return <String, Object?>{
    'ok': true,
    'conceito': c,
    'nivel': nivel,
    'passos': passos,
    'promptSugerido': 'Explique o conceito "$c" de forma ${nivel == 'avancado' ? 'técnica e detalhada' : 'simples e didática'}, '
        'com exemplo prático e resumo final em uma frase.',
  };
}

// ---------- Plano ----------
Map<String, Object?> gerarPlanoEstudo(String topico, {int dias = 7, int minutosPorDia = 30}) {
  final d = dias.clamp(1, 60);
  final mpd = minutosPorDia.clamp(10, 240);
  final t = _limpar(topico, 120).isEmpty ? 'o tema' : _limpar(topico, 120);
  const etapas = <String>[
    'Ler/ouvir a explicação inicial',
    'Resumir com suas palavras',
    'Criar flashcards',
    'Responder quiz',
    'Revisar pontos fracos',
    'Aplicar em um exemplo prático',
  ];
  final diasPlano = <Map<String, Object?>>[];
  for (var i = 0; i < d; i++) {
    final tarefas = <Map<String, Object?>>[];
    final etapa = etapas[i % etapas.length];
    tarefas.add(<String, Object?>{'tipo': 'estudo', 'descricao': '$etapa sobre $t', 'minutos': (mpd * 0.6).round()});
    if (i.isOdd) {
      tarefas.add(<String, Object?>{'tipo': 'revisao', 'descricao': 'Revisar flashcards anteriores', 'minutos': (mpd * 0.4).round()});
    }
    diasPlano.add(<String, Object?>{'dia': i + 1, 'tarefas': tarefas, 'totalMinutos': mpd});
  }
  return <String, Object?>{
    'ok': true,
    'topico': t,
    'dias': d,
    'minutosPorDia': mpd,
    'totalMinutos': d * mpd,
    'plano': diasPlano,
    'objetivo': 'Dominar $t em $d dias, $mpd min/dia.',
  };
}

// ---------- Progresso ----------
class ProgressoEstudo {
  ProgressoEstudo({Map<String, String>? store}) : _store = store ?? <String, String>{};

  final Map<String, String> _store;
  static const chave = 'jv_estudo_progresso';

  List<Map<String, Object?>> _ler() {
    final bruto = _store[chave] ?? '';
    if (bruto.isEmpty) return <Map<String, Object?>>[];
    try {
      final dec = jsonDecode(bruto);
      if (dec is List) {
        return dec.whereType<Map>().map((e) => Map<String, Object?>.from(e)).toList();
      }
    } catch (_) {}
    return <Map<String, Object?>>[];
  }

  Map<String, Object?> registrar(String topico, Map<String, Object?> resultado) {
    final lista = _ler();
    lista.add(<String, Object?>{'topico': _limpar(topico, 120), 'resultado': resultado, 'quando': DateTime.now().millisecondsSinceEpoch});
    if (lista.length > 200) {
      lista.removeRange(0, lista.length - 200);
    }
    _store[chave] = jsonEncode(lista);
    return <String, Object?>{'ok': true, 'total': lista.length};
  }

  List<Map<String, Object?>> listar() {
    final lista = _ler();
    return lista.reversed.toList();
  }

  Map<String, Object?> resumo() {
    final lista = _ler();
    final topicos = <String, int>{};
    for (final e in lista) {
      final t = (e['topico'] ?? '').toString();
      topicos[t] = (topicos[t] ?? 0) + 1;
    }
    return <String, Object?>{'total': lista.length, 'topicos': topicos.length, 'porTopico': topicos};
  }

  Map<String, Object?> limpar() {
    _store[chave] = '[]';
    return <String, Object?>{'ok': true};
  }
}

// ---------- Nota de estudo ----------
Map<String, Object?> notaDeEstudo(String topico, String conteudo) {
  return <String, Object?>{
    'tema': 'estudos',
    'titulo': _limpar(topico, 120).isEmpty ? 'Estudo' : _limpar(topico, 120),
    'texto': _limpar(conteudo, 4000),
    'tags': <String>['estudo', ...palavrasChaveEstudo(topico)].take(8).toList(),
  };
}

// ---------- Estilo ----------
String estiloAprendizado(String contextoAprendizado) {
  final c = contextoAprendizado;
  if (RegExp(r'curt|diret|curto', caseSensitive: false).hasMatch(c)) return 'curto';
  if (RegExp(r'detalh|completo|profundo', caseSensitive: false).hasMatch(c)) return 'detalhado';
  if (RegExp(r'exemplo|pratico|prático', caseSensitive: false).hasMatch(c)) return 'pratico';
  return 'padrao';
}

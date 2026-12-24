/// Índice de busca da memória no estilo FTS5 e busca híbrida opcional
/// (bloco 7F da Fase 7).
///
/// O roteiro pede “SQLite + FTS5 com migração do formato atual; extração
/// automática de fatos; resumo de sessão; resolução de conflito; busca híbrida
/// opcional”. O APK não tem driver SQLite e este projeto não adiciona plugin
/// que não possa ser verificado sem aparelho. O que este arquivo entrega de
/// verdade, em Dart puro:
///
/// - **formato v2 versionado** (`jarvis.memoria.v2`) e **migração** do JSON
///   atual (`jarvis.memoria.v1`, lista de notas) sem perder campo nenhum;
/// - **índice invertido com BM25** — o mesmo cálculo do FTS5 — com lista
///   fechada de colunas e pesos (título, tags, texto, tema), consulta com
///   termos (E), prefixo (`motor*`) e frase entre aspas (`"motor trifásico"`);
///   se o E não achar nada, cai para OU e diz isso no motivo;
/// - **busca híbrida opcional**: desligada por padrão (só FTS); ligada, mistura
///   o escore lexical com a similaridade de `memoria_busca.dart`;
/// - **esquema SQLite + FTS5 pronto** em [esquemaSqliteFts5]. Ele **não é
///   executado** aqui — fica para quando houver driver SQLite; o índice em
///   Dart cumpre o mesmo papel hoje.
///
/// Sempre `ok` com prova: resultado só sai quando há termo em comum (ou
/// similaridade alta, na busca híbrida); nunca inventa nota.
library;

import 'dart:convert';
import 'dart:math' as math;

import 'memoria.dart';
import 'memoria_busca.dart' show ContextoMemoria, buscarNotas, normalizar;

/// Versão do formato de armazenamento da memória (bloco 7F).
const versaoFormatoMemoria = 2;

/// Marca do formato v2 — outra coisa não é lida como memória.
const formatoMemoriaV2 = 'jarvis-memoria-fts';

/// Chave nova do formato v2 nas preferências do aparelho.
const chaveMemoriaV2 = 'jarvis.memoria.v2';

/// Chave antiga (lista JSON de notas) — lida só para migrar.
const chaveMemoriaLegada = 'jarvis.memoria.v1';

/// Preferência que liga a busca híbrida (opcional; padrão desligada).
const chaveBuscaHibrida = 'jarvis.memoria.hibrida';

/// Esquema SQLite + FTS5 da memória (formato v2).
///
/// **Não é executado no aparelho**: o APK não tem driver SQLite. Fica aqui
/// como o esquema exato para quando houver banco nativo; o índice em Dart
/// deste arquivo faz o mesmo trabalho hoje.
const esquemaSqliteFts5 = '''
PRAGMA user_version = 2;
CREATE TABLE IF NOT EXISTS memoria_notas (
  id TEXT PRIMARY KEY,
  titulo TEXT NOT NULL,
  texto TEXT NOT NULL,
  tema TEXT NOT NULL DEFAULT 'contextos',
  tags TEXT NOT NULL DEFAULT '',
  importancia INTEGER NOT NULL DEFAULT 1,
  criada_em INTEGER NOT NULL,
  atualizada_em INTEGER NOT NULL,
  usos INTEGER NOT NULL DEFAULT 0,
  extras TEXT NOT NULL DEFAULT '{}'
);
CREATE VIRTUAL TABLE IF NOT EXISTS memoria_fts USING fts5(
  titulo, texto, tema, tags,
  content='memoria_notas', content_rowid='rowid',
  tokenize='unicode61 remove_diacritics 2'
);
CREATE TRIGGER IF NOT EXISTS memoria_ai AFTER INSERT ON memoria_notas BEGIN
  INSERT INTO memoria_fts(rowid, titulo, texto, tema, tags)
  VALUES (new.rowid, new.titulo, new.texto, new.tema, new.tags);
END;
CREATE TRIGGER IF NOT EXISTS memoria_ad AFTER DELETE ON memoria_notas BEGIN
  INSERT INTO memoria_fts(memoria_fts, rowid, titulo, texto, tema, tags)
  VALUES ('delete', old.rowid, old.titulo, old.texto, old.tema, old.tags);
END;
CREATE TRIGGER IF NOT EXISTS memoria_au AFTER UPDATE ON memoria_notas BEGIN
  INSERT INTO memoria_fts(memoria_fts, rowid, titulo, texto, tema, tags)
  VALUES ('delete', old.rowid, old.titulo, old.texto, old.tema, old.tags);
  INSERT INTO memoria_fts(rowid, titulo, texto, tema, tags)
  VALUES (new.rowid, new.titulo, new.texto, new.tema, new.tags);
END;
''';

// ------------------------------------------------------------------ Formato v2

/// JSON do formato v2: objeto com versão, marca e a lista de notas.
String memoriaParaJsonV2(List<NotaMemoria> notas) => jsonEncode({
      'versao': versaoFormatoMemoria,
      'formato': formatoMemoriaV2,
      'notas': notas.map((n) => n.paraJson()).toList(),
    });

/// O que foi lido do armazenamento: notas, versão de origem e o que houve.
class MemoriaLida {
  const MemoriaLida({
    required this.notas,
    this.versao = 0,
    this.migrouDaV1 = false,
    this.corrompido = false,
  });

  final List<NotaMemoria> notas;

  /// 0 (vazio), 1 (lista antiga) ou 2 (formato novo).
  final int versao;

  /// `true` quando as notas vieram do formato antigo e ainda podem ser
  /// gravadas no formato novo.
  final bool migrouDaV1;

  /// `true` quando o texto gravado não pôde ser lido (JSON quebrado, versão
  /// futura ou marca errada). Nada é inventado.
  final bool corrompido;
}

List<NotaMemoria> _notasDeLista(Object? bruto) {
  if (bruto is! List) return const [];
  return bruto.map(NotaMemoria.deJson).whereType<NotaMemoria>().toList();
}

/// Lê o armazenamento com migração do formato atual para o v2.
///
/// Se existir o v2 válido, ele é a fonte da verdade — o v1 antigo não é lido.
/// Sem v2, o JSON do v1 (lista de notas) é lido e marcado para migração, sem
/// perder campo nenhum. JSON quebrado ou versão futura viram lista vazia com
/// `corrompido: true`; nunca sobrescrevem o que existe.
MemoriaLida lerMemoriaArmazenada({String? v2, String? v1}) {
  if (v2 != null && v2.trim().isNotEmpty) {
    try {
      final dados = jsonDecode(v2);
      if (dados is! Map) {
        return const MemoriaLida(notas: [], corrompido: true);
      }
      final versao = dados['versao'];
      if (versao is! int || versao <= 0) {
        return const MemoriaLida(notas: [], corrompido: true);
      }
      if (versao > versaoFormatoMemoria) {
        // Formato futuro: recusar é melhor do que ler pela metade.
        return MemoriaLida(
            notas: const [], versao: versao, corrompido: true);
      }
      if (dados['formato'] != formatoMemoriaV2) {
        return const MemoriaLida(notas: [], corrompido: true);
      }
      return MemoriaLida(
        notas: _notasDeLista(dados['notas']),
        versao: versao,
      );
    } catch (_) {
      return const MemoriaLida(notas: [], corrompido: true);
    }
  }
  if (v1 != null && v1.trim().isNotEmpty) {
    try {
      final dados = jsonDecode(v1);
      if (dados is! List) {
        return const MemoriaLida(notas: [], versao: 1, corrompido: true);
      }
      return MemoriaLida(
        notas: _notasDeLista(dados),
        versao: 1,
        migrouDaV1: true,
      );
    } catch (_) {
      return const MemoriaLida(notas: [], versao: 1, corrompido: true);
    }
  }
  return const MemoriaLida(notas: []);
}

// ------------------------------------------------------------------ Tokenização

/// Tokens indexados: minúsculos, sem acento, só letras e números.
List<String> tokensFts(String texto) => normalizar(texto)
    .split(' ')
    .where((t) => t.isNotEmpty)
    .toList(growable: false);

/// Consulta já interpretada: termos (E), prefixos (`motor*`) e frases.
class ConsultaFts {
  const ConsultaFts({
    this.termos = const [],
    this.prefixos = const [],
    this.frases = const [],
  });

  final List<String> termos;
  final List<String> prefixos;
  final List<List<String>> frases;

  bool get vazia => termos.isEmpty && prefixos.isEmpty && frases.isEmpty;
}

final _fraseEntreAspas = RegExp(r'"([^"]+)"');

/// Interpreta a consulta no estilo FTS5: `"frase"`, `prefixo*` e termos.
///
/// Símbolo solto (`*`, aspas sem par) é ignorado; não vira curinga aberto.
ConsultaFts interpretarConsultaFts(String consulta) {
  final frases = <List<String>>[];
  final resto = consulta.replaceAllMapped(_fraseEntreAspas, (achado) {
    final tokens = tokensFts(achado.group(1) ?? '');
    if (tokens.isNotEmpty) frases.add(tokens);
    return ' ';
  });
  final termos = <String>{};
  final prefixos = <String>{};
  for (final bruto in resto.split(RegExp(r'\s+'))) {
    final parte = bruto.trim();
    if (parte.isEmpty || parte == '*') continue;
    if (parte.endsWith('*')) {
      final tokens = tokensFts(parte.substring(0, parte.length - 1));
      if (tokens.isNotEmpty) prefixos.add(tokens.last);
    } else {
      for (final token in tokensFts(parte)) {
        termos.add(token);
      }
    }
  }
  return ConsultaFts(
    termos: termos.toList(growable: false),
    prefixos: prefixos.toList(growable: false),
    frases: frases,
  );
}

// ------------------------------------------------------------------- Índice FTS

/// Pesos do BM25 por coluna (título vale mais do que o corpo).
const _pesosColuna = <double>[3.0, 2.0, 1.0, 0.5];
const _nomesColuna = <String>['título', 'tags', 'texto', 'tema'];

class _Ocorrencia {
  const _Ocorrencia(this.doc, this.coluna, this.posicao);
  final int doc;
  final int coluna;
  final int posicao;
}

/// Um acerto da busca lexical: nota, escore BM25 e motivo legível.
class ResultadoFts {
  const ResultadoFts({
    required this.nota,
    required this.pontuacao,
    required this.motivo,
    this.termos = const [],
  });

  final NotaMemoria nota;
  final double pontuacao;
  final String motivo;
  final List<String> termos;
}

/// Índice invertido da memória com ordenação BM25, como o FTS5 faz.
///
/// Feito para caber no uso real do cofre (dezenas a centenas de notas):
/// construir o índice é linear no total de tokens e buscar é proporcional aos
/// candidatos dos termos, não ao tamanho do texto.
class IndiceFts {
  IndiceFts._(
    this.notas,
    this._colunas,
    this._postings,
    this._medios,
  );

  factory IndiceFts.deNotas(Iterable<NotaMemoria> notas) {
    final lista = List<NotaMemoria>.unmodifiable(notas);
    final colunas = <List<List<String>>>[];
    final postings = <String, List<_Ocorrencia>>{};
    final somas = List<int>.filled(4, 0);
    for (var d = 0; d < lista.length; d++) {
      final nota = lista[d];
      final tokens = <List<String>>[
        tokensFts(nota.titulo),
        tokensFts(nota.tags.join(' ')),
        tokensFts(nota.texto),
        tokensFts('${nota.tema} ${temasMemoria[nota.tema] ?? ''}'),
      ];
      colunas.add(tokens);
      for (var c = 0; c < 4; c++) {
        somas[c] += tokens[c].length;
        for (var p = 0; p < tokens[c].length; p++) {
          postings
              .putIfAbsent(tokens[c][p], () => <_Ocorrencia>[])
              .add(_Ocorrencia(d, c, p));
        }
      }
    }
    final medios = [
      for (var c = 0; c < 4; c++)
        lista.isEmpty ? 1.0 : math.max(1.0, somas[c] / lista.length),
    ];
    return IndiceFts._(lista, colunas, postings, medios);
  }

  final List<NotaMemoria> notas;
  final List<List<List<String>>> _colunas;
  final Map<String, List<_Ocorrencia>> _postings;
  final List<double> _medios;

  int get total => notas.length;

  Set<int> _docsDoToken(String token) =>
      (_postings[token] ?? const <_Ocorrencia>[]).map((o) => o.doc).toSet();

  Set<int> _docsDoPrefixo(String prefixo) {
    if (prefixo.isEmpty) return const {};
    final achados = <int>{};
    for (final entrada in _postings.entries) {
      if (entrada.key.startsWith(prefixo)) {
        for (final o in entrada.value) {
          achados.add(o.doc);
        }
      }
    }
    return achados;
  }

  Set<int> _docsDaFrase(List<String> frase) {
    if (frase.isEmpty) return const {};
    // Começa pelos candidatos do primeiro token e confere a sequência no doc.
    final candidatos = _docsDoToken(frase.first);
    final achados = <int>{};
    for (final doc in candidatos) {
      for (var c = 0; c < 4; c++) {
        final tokens = _colunas[doc][c];
        for (var i = 0; i + frase.length <= tokens.length; i++) {
          var bate = true;
          for (var j = 0; j < frase.length; j++) {
            if (tokens[i + j] != frase[j]) {
              bate = false;
              break;
            }
          }
          if (bate) achados.add(doc);
        }
      }
    }
    return achados;
  }

  /// Termos reais do documento que casam com a consulta (para o escore).
  List<String> _termosCasados(Set<int> docs, ConsultaFts consulta) {
    final tokens = <String>{};
    for (final entrada in _postings.entries) {
      final token = entrada.key;
      final bate = consulta.termos.contains(token) ||
          consulta.prefixos.any(token.startsWith) ||
          consulta.frases.any((f) => f.contains(token));
      if (!bate) continue;
      if (entrada.value.any((o) => docs.contains(o.doc))) tokens.add(token);
    }
    return tokens.toList()..sort();
  }

  double _bm25(int doc, Set<String> tokens) {
    const k1 = 1.2;
    const b = 0.75;
    var escore = 0.0;
    for (final token in tokens) {
      final ocorrencias = _postings[token];
      if (ocorrencias == null) continue;
      final df = ocorrencias.map((o) => o.doc).toSet().length;
      if (df == 0) continue;
      final idf = math.log(1 + (total - df + 0.5) / (df + 0.5));
      for (var c = 0; c < 4; c++) {
        var tf = 0;
        for (final o in ocorrencias) {
          if (o.doc == doc && o.coluna == c) tf++;
        }
        if (tf == 0) continue;
        final dl = _colunas[doc][c].length;
        final denominador = tf + k1 * (1 - b + b * dl / _medios[c]);
        escore += _pesosColuna[c] * idf * (tf * (k1 + 1)) / denominador;
      }
    }
    return escore;
  }

  String _motivo(int doc, Set<String> tokens, ConsultaFts consulta,
      {required bool parcial}) {
    final partes = <String>[];
    for (final token in tokens) {
      final onde = <String>[];
      for (var c = 0; c < 4; c++) {
        if (_colunas[doc][c].contains(token)) onde.add(_nomesColuna[c]);
      }
      if (onde.contains('título')) {
        partes.add('título contém o termo ($token)');
      } else if (onde.contains('tags')) {
        partes.add('tag correspondente ($token)');
      } else if (onde.contains('texto')) {
        partes.add('texto contém o termo ($token)');
      } else if (onde.isNotEmpty) {
        partes.add('tema contém o termo ($token)');
      }
    }
    for (final prefixo in consulta.prefixos) {
      partes.add('prefixo ($prefixo*)');
    }
    for (final frase in consulta.frases) {
      partes.add('frase "${frase.join(' ')}"');
    }
    if (parcial) partes.add('busca parcial (nem todos os termos)');
    final unicos = <String>[];
    for (final parte in partes) {
      if (!unicos.contains(parte)) unicos.add(parte);
    }
    return unicos.isEmpty ? 'sem detalhe' : unicos.join(' · ');
  }

  /// Busca [consulta] e devolve até [limite] acertos, do maior escore para o
  /// menor. Empate desempata pela nota mais recente.
  List<ResultadoFts> buscar(String consulta, {int limite = 20}) {
    if (limite <= 0) return const [];
    final lida = interpretarConsultaFts(consulta);
    if (lida.vazia) return const [];

    final conjuntos = <Set<int>>[];
    for (final termo in lida.termos) {
      conjuntos.add(_docsDoToken(termo));
    }
    for (final prefixo in lida.prefixos) {
      conjuntos.add(_docsDoPrefixo(prefixo));
    }
    for (final frase in lida.frases) {
      conjuntos.add(_docsDaFrase(frase));
    }
    if (conjuntos.isEmpty) return const [];

    var candidatos = Set<int>.from(conjuntos.first);
    for (final conjunto in conjuntos.skip(1)) {
      candidatos = candidatos.intersection(conjunto);
    }
    var parcial = false;
    if (candidatos.isEmpty && conjuntos.length > 1) {
      // Como numa busca comum: se todos os termos juntos não acham nada, tenta
      // qualquer um e diz no motivo que foi parcial.
      candidatos = <int>{};
      for (final conjunto in conjuntos) {
        candidatos.addAll(conjunto);
      }
      parcial = candidatos.isNotEmpty;
    }
    if (candidatos.isEmpty) return const [];

    final casados = _termosCasados(candidatos, lida);
    final achados = <ResultadoFts>[];
    for (final doc in candidatos) {
      final escore = _bm25(doc, casados.toSet());
      if (escore <= 0) continue;
      achados.add(ResultadoFts(
        nota: notas[doc],
        pontuacao: escore,
        motivo: _motivo(doc, casados.toSet(), lida, parcial: parcial),
        termos: casados,
      ));
    }
    achados.sort((a, b) {
      final porEscore = b.pontuacao.compareTo(a.pontuacao);
      if (porEscore != 0) return porEscore;
      return b.nota.atualizadaEm.compareTo(a.nota.atualizadaEm);
    });
    return achados.take(limite).toList(growable: false);
  }
}

/// Atalho: monta o índice e busca na mesma chamada.
List<ResultadoFts> buscarNotasFts(
  List<NotaMemoria> notas,
  String consulta, {
  int limite = 20,
}) =>
    IndiceFts.deNotas(notas).buscar(consulta, limite: limite);

// ------------------------------------------------------------- Busca híbrida

/// Modo em que os resultados foram buscados.
enum ModoBusca { fts, hibrida }

/// Acerto da busca híbrida (ou só FTS): escores separados e motivo claro.
class ResultadoHibrido {
  const ResultadoHibrido({
    required this.nota,
    required this.pontuacao,
    required this.lexical,
    required this.semantica,
    required this.motivo,
    required this.modo,
  });

  final NotaMemoria nota;
  final double pontuacao;

  /// Escore lexical normalizado (0 a 1).
  final double lexical;

  /// Similaridade do vetor de hash de `memoria_busca.dart` (0 a 1).
  final double semantica;

  final String motivo;
  final ModoBusca modo;
}

/// Busca na memória: só FTS por padrão; híbrida quando [hibrida] é `true`.
///
/// Ligada, a híbrida mistura 60% do escore lexical normalizado e 40% da
/// similaridade de `buscarNotas`. Nota sem palavra em comum só entra se a
/// similaridade for alta (>= 0.35), e o motivo sempre diz o modo usado — a
/// busca não finge entender paráfrase.
List<ResultadoHibrido> buscarNotasHibridas(
  List<NotaMemoria> notas,
  String consulta, {
  bool hibrida = false,
  int limite = 20,
  DateTime? agora,
}) {
  if (limite <= 0 || consulta.trim().isEmpty || notas.isEmpty) return const [];
  final fts = buscarNotasFts(notas, consulta, limite: notas.length);
  if (!hibrida) {
    return fts
        .take(limite)
        .map((r) => ResultadoHibrido(
              nota: r.nota,
              pontuacao: r.pontuacao,
              lexical: r.pontuacao,
              semantica: 0,
              motivo: 'FTS · ${r.motivo}',
              modo: ModoBusca.fts,
            ))
        .toList(growable: false);
  }

  final semanticos = buscarNotas(notas, consulta,
      limite: notas.length, agora: agora);
  final maxLex = fts.isEmpty ? 1.0 : fts.first.pontuacao;
  final maxSem = semanticos.isEmpty ? 1.0 : semanticos.first.pontuacao;
  final porId = <String, ({double lex, double sem, String motivoFts})>{};
  for (final r in fts) {
    final normalizado = maxLex <= 0 ? 0.0 : (r.pontuacao / maxLex).clamp(0, 1);
    porId[r.nota.id] = (lex: normalizado.toDouble(), sem: 0, motivoFts: r.motivo);
  }
  for (final r in semanticos) {
    final anterior = porId[r.nota.id];
    final normalizado =
        maxSem <= 0 ? 0.0 : (r.pontuacao / maxSem).clamp(0, 1).toDouble();
    final sem = normalizado > r.cosseno ? normalizado : r.cosseno;
    porId[r.nota.id] = (
      lex: anterior?.lex ?? 0,
      sem: sem.clamp(0, 1).toDouble(),
      motivoFts: anterior?.motivoFts ?? '',
    );
  }
  final porNota = {for (final n in notas) n.id: n};
  final achados = <ResultadoHibrido>[];
  for (final entrada in porId.entries) {
    final nota = porNota[entrada.key];
    if (nota == null) continue;
    final dados = entrada.value;
    if (dados.lex <= 0 && dados.sem < 0.35) continue;
    final pontuacao = 0.6 * dados.lex + 0.4 * dados.sem;
    final motivo = StringBuffer('busca híbrida (FTS + similaridade)');
    if (dados.motivoFts.isNotEmpty) motivo.write(' · ${dados.motivoFts}');
    if (dados.lex <= 0 && dados.sem >= 0.35) motivo.write(' · termos parecidos');
    achados.add(ResultadoHibrido(
      nota: nota,
      pontuacao: pontuacao,
      lexical: dados.lex,
      semantica: dados.sem,
      motivo: motivo.toString(),
      modo: ModoBusca.hibrida,
    ));
  }
  achados.sort((a, b) => b.pontuacao.compareTo(a.pontuacao));
  return achados.take(limite).toList(growable: false);
}

/// Monta o bloco de contexto a partir dos resultados (FTS ou híbrido),
/// respeitando o mesmo orçamento de caracteres de `contextoRelevante`.
ContextoMemoria contextoHibrido(
  List<NotaMemoria> notas,
  String consulta, {
  int orcamento = 1800,
  int limite = 3,
  bool hibrida = false,
  DateTime? agora,
}) {
  if (consulta.trim().isEmpty || notas.isEmpty) {
    return const ContextoMemoria(texto: '', usados: [], caracteres: 0);
  }
  final achados = buscarNotasHibridas(
    notas,
    consulta,
    hibrida: hibrida,
    limite: limite,
    agora: agora,
  );
  if (achados.isEmpty) {
    return const ContextoMemoria(texto: '', usados: [], caracteres: 0);
  }
  final partes = <String>[];
  final usados = <NotaMemoria>[];
  var total = 0;
  for (final achado in achados) {
    final tema = temasMemoria[achado.nota.tema] ?? achado.nota.tema;
    final corpo =
        achado.nota.texto.trim().replaceAll(RegExp(r'\n{3,}'), '\n\n');
    final trecho = corpo.length > 500 ? '${corpo.substring(0, 500)}…' : corpo;
    final bloco = '### ${achado.nota.titulo} ($tema)\n$trecho';
    if (total + bloco.length > orcamento && usados.isNotEmpty) break;
    if (bloco.length > orcamento) {
      partes.add(
          '### ${achado.nota.titulo} ($tema)\n${trecho.substring(0, math.max(0, orcamento - 60))}…');
      usados.add(achado.nota);
      total = orcamento;
      break;
    }
    partes.add(bloco);
    usados.add(achado.nota);
    total += bloco.length + 2;
  }
  final texto = partes.join('\n\n');
  return ContextoMemoria(
      texto: texto, usados: usados, caracteres: texto.length);
}

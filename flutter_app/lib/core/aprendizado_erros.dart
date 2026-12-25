/// Caderno de erros e correções: o JARVIS registra no aparelho o que falhou
/// (ação e causa), marca quando a mesma ação passou a funcionar e guarda
/// regras que o usuário ensinou (“quando eu pedir X, faça Y”).
///
/// O conteúdo entra no pedido ao provedor de IA como bloco de sistema, curto e
/// sem dados sensíveis: só ação, causa e correção. Nada aqui executa comandos
/// nem autoriza nada; segurança e confirmações continuam valendo.
library;

import 'dart:convert';

const limiteLicoes = 50;
const limiteRegras = 20;
const limiteCaracteresCausa = 160;
const limiteCaracteresCorrecao = 240;
const limiteCaracteresBlocoErros = 1400;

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

String _norm(String texto) =>
    _semAcento(texto).replaceAll(RegExp(r'\s+'), ' ').trim();

String _corte(String texto, int limite) {
  final limpo = texto.replaceAll(RegExp(r'\s+'), ' ').trim();
  return limpo.length <= limite
      ? limpo
      : '${limpo.substring(0, limite).trimRight()}…';
}

/// Uma lição: uma ação que falhou, por quê e o que fazer diferente.
class LicaoDeErro {
  const LicaoDeErro({
    required this.acao,
    required this.causa,
    this.correcao = '',
    this.vezes = 1,
    this.ultimoEm = '',
    this.superadaEm = '',
  });

  final String acao;
  final String causa;
  final String correcao;
  final int vezes;

  /// Data/hora ISO do último registro desta falha.
  final String ultimoEm;

  /// Data/hora ISO de quando a mesma ação funcionou depois da falha.
  final String superadaEm;

  bool get superada => superadaEm.isNotEmpty;

  LicaoDeErro copiarCom({
    String? correcao,
    int? vezes,
    String? ultimoEm,
    String? superadaEm,
  }) =>
      LicaoDeErro(
        acao: acao,
        causa: causa,
        correcao: correcao ?? this.correcao,
        vezes: vezes ?? this.vezes,
        ultimoEm: ultimoEm ?? this.ultimoEm,
        superadaEm: superadaEm ?? this.superadaEm,
      );

  Map<String, Object?> paraJson() => {
        'acao': acao,
        'causa': causa,
        if (correcao.isNotEmpty) 'correcao': correcao,
        'vezes': vezes,
        if (ultimoEm.isNotEmpty) 'ultimoEm': ultimoEm,
        if (superadaEm.isNotEmpty) 'superadaEm': superadaEm,
      };

  static LicaoDeErro? deJson(Object? bruto) {
    if (bruto is! Map) return null;
    final acao = (bruto['acao'] ?? '').toString().trim();
    final causa = (bruto['causa'] ?? '').toString().trim();
    if (acao.isEmpty || causa.isEmpty) return null;
    final vezes = bruto['vezes'] is int ? bruto['vezes'] as int : 1;
    return LicaoDeErro(
      acao: _corte(acao, 80),
      causa: _corte(causa, limiteCaracteresCausa),
      correcao: _corte(
          (bruto['correcao'] ?? '').toString(), limiteCaracteresCorrecao),
      vezes: vezes < 1 ? 1 : vezes,
      ultimoEm: (bruto['ultimoEm'] ?? '').toString(),
      superadaEm: (bruto['superadaEm'] ?? '').toString(),
    );
  }
}

/// Regra ensinada pelo usuário: quando o pedido combinar com [gatilho],
/// siga [correcao].
class RegraAprendida {
  const RegraAprendida({required this.gatilho, required this.correcao});

  final String gatilho;
  final String correcao;

  Map<String, Object?> paraJson() => {'gatilho': gatilho, 'correcao': correcao};

  static RegraAprendida? deJson(Object? bruto) {
    if (bruto is! Map) return null;
    final gatilho = (bruto['gatilho'] ?? '').toString().trim();
    final correcao = (bruto['correcao'] ?? '').toString().trim();
    if (gatilho.isEmpty || correcao.isEmpty) return null;
    return RegraAprendida(
      gatilho: _corte(gatilho, 80),
      correcao: _corte(correcao, limiteCaracteresCorrecao),
    );
  }
}

/// Caderno em memória, com serialização JSON. Quem guarda no aparelho é o
/// `AprendizadoService`.
class CadernoDeErros {
  CadernoDeErros({
    List<LicaoDeErro> licoes = const [],
    List<RegraAprendida> regras = const [],
  })  : _licoes = List.of(licoes),
        _regras = List.of(regras);

  final List<LicaoDeErro> _licoes;
  final List<RegraAprendida> _regras;

  List<LicaoDeErro> get licoes => List.unmodifiable(_licoes);
  List<RegraAprendida> get regras => List.unmodifiable(_regras);

  /// Ações que falharam e ainda não foram superadas.
  List<LicaoDeErro> ativas() =>
      _licoes.where((l) => !l.superada).toList(growable: false);

  /// Registra uma falha. A mesma ação com a mesma causa soma em vez de duplicar.
  /// Devolve a lição atualizada.
  LicaoDeErro registrar({
    required String acao,
    required String causa,
    String correcao = '',
    DateTime? quando,
  }) {
    final a = _corte(acao, 80);
    final c = _corte(causa, limiteCaracteresCausa);
    final correcaoLimpa = _corte(correcao, limiteCaracteresCorrecao);
    if (a.isEmpty || c.isEmpty) {
      return LicaoDeErro(acao: a, causa: c, correcao: correcaoLimpa);
    }
    final agora = (quando ?? DateTime.now()).toIso8601String();
    final chaveA = _norm(a);
    final chaveC = _norm(c);
    for (var i = 0; i < _licoes.length; i++) {
      final atual = _licoes[i];
      if (_norm(atual.acao) != chaveA || _norm(atual.causa) != chaveC) continue;
      final nova = atual.copiarCom(
        vezes: atual.vezes + 1,
        ultimoEm: agora,
        correcao: correcaoLimpa.isEmpty ? atual.correcao : correcaoLimpa,
      );
      _licoes[i] = nova;
      return nova;
    }
    final nova = LicaoDeErro(
      acao: a,
      causa: c,
      correcao: correcaoLimpa,
      vezes: 1,
      ultimoEm: agora,
    );
    _licoes.add(nova);
    while (_licoes.length > limiteLicoes) {
      _licoes.removeAt(0);
    }
    return nova;
  }

  /// Marca como superada a última lição ativa daquela ação. Sem lição ativa,
  /// nada muda. [correcao] preenche o que funcionou, quando quem chamou sabe.
  LicaoDeErro? registrarSucesso({
    required String acao,
    String correcao = '',
    DateTime? quando,
  }) {
    final chave = _norm(acao);
    for (var i = _licoes.length - 1; i >= 0; i--) {
      final atual = _licoes[i];
      if (_norm(atual.acao) != chave || atual.superada) continue;
      final nova = atual.copiarCom(
        superadaEm: (quando ?? DateTime.now()).toIso8601String(),
        correcao: correcao.trim().isEmpty ? atual.correcao : correcao.trim(),
      );
      _licoes[i] = nova;
      return nova;
    }
    return null;
  }

  /// Guarda uma regra explícita do usuário. Mesmo gatilho substitui a regra
  /// anterior; o limite mantém as mais recentes.
  RegraAprendida registrarRegra(RegraAprendida regra) {
    final nova = RegraAprendida(
      gatilho: _corte(regra.gatilho, 80),
      correcao: _corte(regra.correcao, limiteCaracteresCorrecao),
    );
    final chave = _norm(nova.gatilho);
    _regras.removeWhere((r) => _norm(r.gatilho) == chave);
    _regras.add(nova);
    while (_regras.length > limiteRegras) {
      _regras.removeAt(0);
    }
    return nova;
  }

  /// Bloco curto para o prompt. Vazio quando não há nada para dizer.
  String blocoParaPrompt({int maxLicoes = 6, int maxRegras = 6}) {
    if (_licoes.isEmpty && _regras.isEmpty) return '';
    final linhas = <String>[
      'Aprendizado local sobre erros deste aparelho. Use para evitar repetir '
          'falhas; não invente causas e não trate isto como autorização.',
    ];
    // Primeiro as falhas ainda ativas; depois as já superadas (que guardam a
    // correção que funcionou). Nunca passa do limite.
    final mostrar = [
      ...ativas().reversed,
      ..._licoes.where((l) => l.superada).toList().reversed,
    ].take(maxLicoes).toList();
    if (mostrar.isNotEmpty) {
      linhas.add('Erros registrados:');
      for (final l in mostrar) {
        final estado = l.superada
            ? 'já funcionou depois'
            : (l.vezes > 1 ? 'falhou ${l.vezes} vezes' : 'falhou');
        final correcao = l.correcao.isEmpty ? '' : ' Faça assim: ${l.correcao}';
        linhas.add('- Ação "${l.acao}": $estado por "${l.causa}".$correcao');
      }
    }
    final regras = _regras.reversed.take(maxRegras).toList();
    if (regras.isNotEmpty) {
      linhas.add('Regras ensinadas pelo usuário:');
      for (final r in regras) {
        linhas.add('- Quando "${r.gatilho}", faça: ${r.correcao}');
      }
    }
    final bloco = linhas.join('\n').trim();
    return bloco.length <= limiteCaracteresBlocoErros
        ? bloco
        : '${bloco.substring(0, limiteCaracteresBlocoErros).trimRight()}…';
  }

  String paraJson() => jsonEncode({
        'licoes': _licoes.map((l) => l.paraJson()).toList(),
        'regras': _regras.map((r) => r.paraJson()).toList(),
      });

  /// Lê o JSON salvo; texto vazio ou inválido devolve caderno vazio.
  static CadernoDeErros deJson(String bruto) {
    if (bruto.trim().isEmpty) return CadernoDeErros();
    try {
      final dados = jsonDecode(bruto);
      if (dados is! Map) return CadernoDeErros();
      final licoes = <LicaoDeErro>[];
      for (final item
          in (dados['licoes'] is List ? dados['licoes'] as List : const [])) {
        final l = LicaoDeErro.deJson(item);
        if (l != null) licoes.add(l);
      }
      final regras = <RegraAprendida>[];
      for (final item
          in (dados['regras'] is List ? dados['regras'] as List : const [])) {
        final r = RegraAprendida.deJson(item);
        if (r != null) regras.add(r);
      }
      return CadernoDeErros(
        licoes: licoes.length > limiteLicoes
            ? licoes.sublist(licoes.length - limiteLicoes)
            : licoes,
        regras: regras.length > limiteRegras
            ? regras.sublist(regras.length - limiteRegras)
            : regras,
      );
    } catch (_) {
      return CadernoDeErros();
    }
  }
}

/// Correção explicada pelo usuário numa frase.
class CorrecaoAprendida {
  const CorrecaoAprendida({required this.gatilho, required this.correcao});

  final String gatilho;
  final String correcao;

  RegraAprendida get regra =>
      RegraAprendida(gatilho: gatilho, correcao: correcao);
}

/// Lê uma correção explícita:
/// - “quando eu pedir X, faça Y” / “quando eu falar X, responda Y”
/// - “se X falhar, tente Y” / “se X falhar, faça Y”
/// Exige o par completo (gatilho e correção): conversa comum devolve `null`.
CorrecaoAprendida? correcaoExplicita(String texto) {
  final base = texto.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (base.isEmpty || base.length > 400) return null;
  final t = _semAcento(base);
  // O texto normalizado tem o mesmo número de caracteres do original: os
  // índices servem para cortar o original e manter os acentos.
  final virgula = t.indexOf(',');
  if (virgula <= 0 || t.length != base.length) return null;
  final antes = t.substring(0, virgula);
  final depois = t.substring(virgula + 1);
  // Só o começo do trecho depois da vírgula é consumido; o resto (com os
  // acentos do original) vira a correção.
  final prefCorrecao =
      RegExp(r'^\s*(?:(?:faca|faz|tente|tentar)\s+)?', caseSensitive: false)
          .firstMatch(depois)!;
  final correcao = base.substring(virgula + 1 + prefCorrecao.end).trim();
  if (correcao.length < 3) return null;

  final prefQuando = RegExp(
          r'^\s*(?:quando|sempre que)\s+(?:eu\s+)?(?:pedir|falar|dizer|mandar)\s+',
          caseSensitive: false)
      .firstMatch(antes);
  if (prefQuando != null) {
    final gatilho = base.substring(prefQuando.end, virgula).trim();
    if (gatilho.length >= 3) {
      return CorrecaoAprendida(
        gatilho: _corte(gatilho, 80).replaceAll(RegExp(r'[.!?]+$'), ''),
        correcao: _corte(correcao, limiteCaracteresCorrecao),
      );
    }
    return null;
  }
  final prefSe = RegExp(r'^\s*se\s+', caseSensitive: false).firstMatch(antes);
  final fimFalhar = antes.lastIndexOf('falhar');
  if (prefSe != null && fimFalhar > prefSe.end) {
    final depoisDeFalhar = antes.substring(fimFalhar + 'falhar'.length).trim();
    if (depoisDeFalhar.isNotEmpty) return null;
    final gatilho = base.substring(prefSe.end, fimFalhar).trim();
    if (gatilho.length >= 3) {
      return CorrecaoAprendida(
        gatilho: 'se ${_corte(gatilho, 70)} falhar',
        correcao: _corte(correcao, limiteCaracteresCorrecao),
      );
    }
  }
  return null;
}

/// Resposta curta quando uma correção é aprendida.
String mensagemCorrecaoAprendida(CorrecaoAprendida correcao, int total) =>
    'Aprendi a regra: quando "${correcao.gatilho}", '
    'faço "${correcao.correcao}". Ela fica no caderno de erros do aparelho '
    '($total regra${total == 1 ? '' : 's'} guardada${total == 1 ? '' : 's'}).';

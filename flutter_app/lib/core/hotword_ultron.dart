/// Palavras que acordam o ULTRON em português do Brasil.
///
/// O detector acústico é o mesmo do JARVIS (sherpa-onnx KWS, treinado em
/// inglês). O conjunto do ULTRON existe separado: só é usado quando a persona
/// ativa é o ULTRON, e “JARVIS” continua acordando o assistente no modo JARVIS.
/// Os tokens precisam existir no `tokens.txt` do modelo, como no JARVIS.
library;

import 'hotword_portugues.dart';

/// Conjunto de ativação do ULTRON, no mesmo padrão do JARVIS.
class HotwordUltron {
  const HotwordUltron._();

  static const grupoNome = HotwordPortugues.grupoNome;
  static const grupoTratamento = HotwordPortugues.grupoTratamento;
  static const grupoApelido = HotwordPortugues.grupoApelido;

  static const Map<String, String> grupos = HotwordPortugues.grupos;

  /// Variantes que acordam o ULTRON. Mesma estrutura do JARVIS.
  static const List<VarianteHotword> variantes = <VarianteHotword>[
    // O vocabulário do modelo não tem “▁UL”: a palavra começa com o token de
    // início “▁” seguido de “UL”. Sem isto a linha era descartada pelo motor
    // (token inexistente) e “Ultron” nunca acordava o detector.
    VarianteHotword(
      id: 'ultron',
      frase: 'Ultron',
      tokens: '▁ UL T RO N',
      dica: '“UL-tron”, com o U puxado',
      grupo: HotwordPortugues.grupoNome,
      padrao: true,
    ),
    // No português do Brasil o L quase não se ouve: “Ultron” sai como
    // “AU-tron” ou “OU-tron”. O vocabulário do modelo não tem “▁UL”, então os
    // tokens abaixo aproximam esses sons com peças que existem no modelo.
    VarianteHotword(
      id: 'aultron',
      frase: 'Aultron',
      tokens: '▁A UL T RO N',
      dica: '“AU-tron”, com o L quase mudo',
      grupo: HotwordPortugues.grupoNome,
      padrao: true,
    ),
    VarianteHotword(
      id: 'oultron',
      frase: 'Oultron',
      tokens: '▁O UL T RO N',
      dica: '“OU-tron”, com som de “ou” no começo',
      grupo: HotwordPortugues.grupoNome,
      padrao: true,
    ),
    // No Brasil o L antes de consoante vira som de U (“AU-tron”): estas
    // variantes tiram o L de propósito, para o modelo não cobrar um L que
    // quase não se ouve.
    VarianteHotword(
      id: 'autron',
      frase: 'Autron',
      tokens: '▁A U T RO N',
      dica: '“AU-tron”, sem o L — o jeito mais comum no Brasil',
      grupo: HotwordPortugues.grupoNome,
      padrao: true,
    ),
    VarianteHotword(
      id: 'outron',
      frase: 'Outron',
      tokens: '▁OUT RO N',
      dica: '“OU-tron”, sem o L',
      grupo: HotwordPortugues.grupoNome,
      padrao: true,
    ),
    VarianteHotword(
      id: 'ultr',
      frase: 'Ultr',
      tokens: '▁ UL T R',
      dica: '“UL-tr”, curto',
      grupo: HotwordPortugues.grupoNome,
    ),
    VarianteHotword(
      id: 'ultro',
      frase: 'Ultro',
      tokens: '▁ UL T RO',
      dica: '“UL-tro”, sem o N final',
      grupo: HotwordPortugues.grupoNome,
    ),
    VarianteHotword(
      id: 'ultrom',
      frase: 'Ultrom',
      tokens: '▁ UL T RO M',
      dica: '“UL-trom”, com M no fim',
      grupo: HotwordPortugues.grupoNome,
    ),
    VarianteHotword(
      id: 'ei-aultron',
      frase: 'Ei Aultron',
      tokens: '▁E I ▁A UL T RO N',
      dica: '“ei AU-tron”, as duas palavras seguidas',
      grupo: HotwordPortugues.grupoTratamento,
      padrao: true,
    ),
    VarianteHotword(
      id: 'ei-ultron',
      frase: 'Ei Ultron',
      tokens: '▁E I ▁ UL T RO N',
      dica: '“ei UL-tron”, as duas palavras seguidas',
      grupo: HotwordPortugues.grupoTratamento,
      padrao: true,
    ),
    VarianteHotword(
      id: 'oi-ultron',
      frase: 'Oi Ultron',
      tokens: '▁O I ▁ UL T RO N',
      dica: '“oi UL-tron”',
      grupo: HotwordPortugues.grupoTratamento,
      padrao: true,
    ),
    VarianteHotword(
      id: 'alo-ultron',
      frase: 'Alô Ultron',
      tokens: '▁A LO ▁ UL T RO N',
      dica: '“a-lô UL-tron”',
      grupo: HotwordPortugues.grupoTratamento,
      padrao: true,
    ),
    VarianteHotword(
      id: 'ola-ultron',
      frase: 'Olá Ultron',
      tokens: '▁O LA ▁ UL T RO N',
      dica: '“o-lá UL-tron”',
      grupo: HotwordPortugues.grupoTratamento,
      padrao: true,
    ),
    VarianteHotword(
      id: 'ei-autron',
      frase: 'Ei Autron',
      tokens: '▁E I ▁A U T RO N',
      dica: '“ei AU-tron”, sem o L',
      grupo: HotwordPortugues.grupoTratamento,
      padrao: true,
    ),
    VarianteHotword(
      id: 'ola-autron',
      frase: 'Olá Autron',
      tokens: '▁O LA ▁A U T RO N',
      dica: '“o-lá AU-tron”, sem o L',
      grupo: HotwordPortugues.grupoTratamento,
      padrao: true,
    ),
  ];

  static const int limite = HotwordPortugues.limite;

  /// Linhas curtas do JARVIS que continuam valendo no modo ULTRON: é por elas
  /// que o dono chama “JARVIS” três vezes para o JARVIS retomar o controle.
  /// Vão na frente na hora de montar a lista do detector, dentro do limite.
  static const List<String> linhasRecuperacaoJarvis = <String>[
    '▁JA R VI S',
    '▁JA VI S',
    '▁JA R VI',
    '▁JA R VE',
  ];

  static VarianteHotword? porId(String id) {
    for (final variante in variantes) {
      if (variante.id == id) return variante;
    }
    return null;
  }

  static Set<String> get idsPadrao => {
    for (final variante in variantes)
      if (variante.padrao) variante.id,
  };

  static Set<String> seguras(Iterable<String> ids) {
    final validos = <String>{};
    for (final id in ids) {
      if (porId(id) != null) validos.add(id);
      if (validos.length >= limite) break;
    }
    return validos;
  }

  static List<VarianteHotword> ativas(Set<String> ids) => [
    for (final variante in variantes)
      if (ids.contains(variante.id)) variante,
  ];

  static List<String> linhas(Set<String> ids) {
    final vistas = <String>{};
    final saida = <String>[];
    // A recuperação pelo nome JARVIS precisa existir mesmo com a pessoa
    // tendo escolhido só frases do ULTRON; as do ULTRON entram em seguida.
    for (final tokens in linhasRecuperacaoJarvis) {
      if (saida.length >= limite) break;
      if (vistas.add(tokens)) saida.add(tokens);
    }
    for (final variante in ativas(ids)) {
      if (saida.length >= limite) break;
      if (vistas.add(variante.tokens)) saida.add(variante.tokens);
    }
    return saida;
  }

  static String letras(String tokens) => HotwordPortugues.letras(tokens);
  static String semAcento(String texto) => HotwordPortugues.semAcento(texto);

  /// Nome legível do que o detector devolveu.
  ///
  /// Antes isto delegava só para a tabela do JARVIS, então “▁ UL T RO N”
  /// aparecia como “UL T R O N” em vez de “Ultron”. Agora a tabela do ULTRON
  /// é conferida primeiro; frase do JARVIS continua sendo reconhecida.
  static String nomeAmigavel(String ouvido) {
    final bruto = ouvido.trim();
    if (bruto.isEmpty) return '';
    final chave = letras(
      semAcento(bruto).replaceAll(RegExp(r'[^A-Za-z▁\s]'), ''),
    );
    for (final variante in variantes) {
      if (letras(variante.tokens) == chave) return variante.frase;
    }
    return HotwordPortugues.nomeAmigavel(ouvido);
  }

  static String resumo(Set<String> ids) {
    final lista = ativas(ids).map((v) => v.frase).toList();
    if (lista.isEmpty) return 'nenhuma frase ligada';
    return lista.join(', ');
  }
}

/// Alias para quem chama pelo nome do JARVIS (conjunto por modo).
const hotwordPortuguesUltron = HotwordUltron;

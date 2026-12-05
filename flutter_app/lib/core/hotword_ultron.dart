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
    VarianteHotword(
      id: 'ultron',
      frase: 'Ultron',
      tokens: '▁UL T R O N',
      dica: '“UL-tron”, com o U puxado',
      grupo: HotwordPortugues.grupoNome,
      padrao: true,
    ),
    VarianteHotword(
      id: 'ultr',
      frase: 'Ultr',
      tokens: '▁UL T R',
      dica: '“UL-tr”, curto',
      grupo: HotwordPortugues.grupoNome,
    ),
    VarianteHotword(
      id: 'ei-ultron',
      frase: 'Ei Ultron',
      tokens: '▁E I ▁UL T R O N',
      dica: '“ei UL-tron”, as duas palavras seguidas',
      grupo: HotwordPortugues.grupoTratamento,
    ),
    VarianteHotword(
      id: 'ola-ultron',
      frase: 'Olá Ultron',
      tokens: '▁O LA ▁UL T R O N',
      dica: '“o-lá UL-tron”',
      grupo: HotwordPortugues.grupoTratamento,
    ),
  ];

  static const int limite = HotwordPortugues.limite;

  static VarianteHotword? porId(String id) {
    for (final variante in variantes) {
      if (variante.id == id) return variante;
    }
    return null;
  }

  static Set<String> get idsPadrao =>
      {for (final variante in variantes) if (variante.padrao) variante.id};

  static Set<String> seguras(Iterable<String> ids) {
    final validos = <String>{};
    for (final id in ids) {
      if (porId(id) != null) validos.add(id);
      if (validos.length >= limite) break;
    }
    return validos;
  }

  static List<VarianteHotword> ativas(Set<String> ids) =>
      [for (final variante in variantes) if (ids.contains(variante.id)) variante];

  static List<String> linhas(Set<String> ids) {
    final vistas = <String>{};
    final saida = <String>[];
    for (final variante in ativas(ids)) {
      if (vistas.add(variante.tokens)) saida.add(variante.tokens);
    }
    return saida;
  }

  static String letras(String tokens) => HotwordPortugues.letras(tokens);
  static String semAcento(String texto) => HotwordPortugues.semAcento(texto);
  static String nomeAmigavel(String ouvido) => HotwordPortugues.nomeAmigavel(ouvido);
  static String resumo(Set<String> ids) {
    final lista = ativas(ids).map((v) => v.frase).toList();
    if (lista.isEmpty) return 'nenhuma frase ligada';
    return lista.join(', ');
  }
}

/// Alias para quem chama pelo nome do JARVIS (conjunto por modo).
const HotwordPortuguesUltron = HotwordUltron;

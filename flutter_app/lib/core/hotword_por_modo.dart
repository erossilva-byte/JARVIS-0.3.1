/// A palavra de ativação por modo — Fase 6 do roteiro.
///
/// O detector acústico aceita um conjunto de linhas por vez. Até aqui era só o
/// conjunto do JARVIS. A Fase 6 pede:
/// - um conjunto próprio do ULTRON, curto e com as variantes que o pt-BR erra;
/// - **um conjunto armado por vez**: no ULTRON, "Jarvis" não acorda; no JARVIS,
///   "Ultron" não acorda;
/// - limiar próprio (o ULTRON é palavra curta e confunde, então exige mais);
/// - rearme ao trocar de modo, sem deixar o detector surdo.
///
/// As linhas do ULTRON usam só tokens que existem no vocabulário do modelo:
/// `▁ UL T RO N`, `▁ U T RO N` e `▁ AL T RO N`. Token inventado faria o
/// KeywordSpotter falhar na criação do stream.
///
/// Dart puro: o Android lê as mesmas chaves de preferência.
library;

import 'hotword_portugues.dart';
import 'persona.dart';

/// Um conjunto de ativação, pronto para armar.
class ConjuntoDeAtivacao {
  const ConjuntoDeAtivacao({
    required this.persona,
    required this.nome,
    required this.variantes,
    required this.ajusteDeSensibilidade,
  });

  final Persona persona;
  final String nome;
  final List<VarianteHotword> variantes;

  /// Quanto o limiar sobe neste conjunto (0–100). Palavra curta pede mais.
  final int ajusteDeSensibilidade;

  List<String> get linhas {
    final vistas = <String>{};
    final saida = <String>[];
    for (final variante in variantes) {
      if (vistas.add(variante.tokens)) saida.add(variante.tokens);
    }
    return saida;
  }

  Set<String> get ids => {for (final v in variantes) v.id};

  /// O ouvido é uma linha deste conjunto?
  bool aceita(String ouvido) {
    final chave = HotwordPortugues.letras(
        HotwordPortugues.semAcento(ouvido.trim()));
    if (chave.isEmpty) return false;
    for (final variante in variantes) {
      if (HotwordPortugues.letras(variante.tokens) == chave) return true;
    }
    return false;
  }
}

/// As variantes do ULTRON.
///
/// São curtas de propósito: o roteiro pede `UL T RO N` e `U T RO N` e mais as
/// variantes que o português erra. Cada linha precisa fechar a palavra letra a
/// letra, senão o detector nunca a reconhece.
const List<VarianteHotword> variantesUltron = <VarianteHotword>[
  VarianteHotword(
    id: 'ultron',
    frase: 'Ultron',
    tokens: '▁ UL T RO N',
    dica: '“ul-TRON”, com o U puxado',
    grupo: 'ultron',
    padrao: true,
  ),
  VarianteHotword(
    id: 'utron',
    frase: 'Utron',
    tokens: '▁ U T RO N',
    dica: '“u-TRON”, sem o L',
    grupo: 'ultron',
    padrao: true,
  ),
  VarianteHotword(
    id: 'altron',
    frase: 'Altron',
    tokens: '▁ AL T RO N',
    dica: '“al-TRON”, com A no começo',
    grupo: 'ultron',
    padrao: true,
  ),
];

/// Regras dos dois conjuntos e do rearme.
class HotwordDoModo {
  const HotwordDoModo._();

  /// Chave das linhas do JARVIS (já usada pela tela de ativação).
  static const String chaveLinhasJarvis = 'jarvis.hotword.linhas';

  /// Chave das linhas do ULTRON, separada para não sobrescrever a do JARVIS.
  static const String chaveLinhasUltron = 'jarvis.hotword.linhas.ultron';

  /// A persona em vigor; o Android lê a mesma chave (prefixo `flutter.`).
  static const String chaveDaPersona = 'jarvis.persona.modo';

  /// Palavra curta confunde: o ULTRON exige dez pontos a mais de confiança.
  static const int ajusteDeSensibilidadeUltron = 10;

  /// Quantas variantes um conjunto aceita ao mesmo tempo.
  static const int limite = 16;

  /// Conjunto de uma persona.
  static ConjuntoDeAtivacao conjunto(Persona persona) {
    if (persona == Persona.ultron) {
      return const ConjuntoDeAtivacao(
        persona: Persona.ultron,
        nome: 'palavra de ativação do ULTRON',
        variantes: variantesUltron,
        ajusteDeSensibilidade: ajusteDeSensibilidadeUltron,
      );
    }
    final ids = HotwordPortugues.idsPadrao;
    return ConjuntoDeAtivacao(
      persona: Persona.jarvis,
      nome: 'palavra de ativação do JARVIS',
      variantes: HotwordPortugues.ativas(ids),
      ajusteDeSensibilidade: 0,
    );
  }

  /// Chave de preferência onde as linhas desta persona ficam.
  static String chaveLinhasDe(Persona persona) => persona == Persona.ultron
      ? chaveLinhasUltron
      : chaveLinhasJarvis;

  /// Linhas armadas agora.
  ///
  /// No ULTRON, sem conjunto próprio gravado, o detector continua com o do
  /// JARVIS em vez de ficar surdo — e o relatório diz que o conjunto falta.
  static List<String> linhasArmadas(
    Persona persona, {
    Set<String>? idsJarvis,
    bool temConjuntoUltron = true,
  }) {
    if (persona == Persona.ultron && temConjuntoUltron) {
      return conjunto(Persona.ultron).linhas;
    }
    final ids = idsJarvis ?? HotwordPortugues.idsPadrao;
    return HotwordPortugues.linhas(HotwordPortugues.seguras(ids));
  }

  /// O conjunto armado aceita esta palavra?
  ///
  /// É a guarda contra disparo cruzado: no ULTRON, "Jarvis" é recusado; no
  /// JARVIS, "Ultron" é recusado. Na queda para o conjunto do JARVIS (ULTRON
  /// sem linhas próprias) a guarda segue o conjunto realmente armado.
  static bool aceita(
    Persona persona,
    String ouvido, {
    Set<String>? idsJarvis,
    bool temConjuntoUltron = true,
  }) {
    final linhas = linhasArmadas(
      persona,
      idsJarvis: idsJarvis,
      temConjuntoUltron: temConjuntoUltron,
    );
    final chave = HotwordPortugues.letras(
        HotwordPortugues.semAcento(ouvido.trim()));
    if (chave.isEmpty) return false;
    for (final linha in linhas) {
      if (HotwordPortugues.letras(linha) == chave) return true;
    }
    return false;
  }

  /// Sensibilidade efetiva do conjunto, presa em 0–100.
  static int sensibilidadeDe(Persona persona, int base) {
    final ajuste =
        persona == Persona.ultron ? ajusteDeSensibilidadeUltron : 0;
    return (base + ajuste).clamp(0, 100);
  }

  /// Nome legível de uma linha ouvida, nos dois conjuntos.
  ///
  /// A tabela do JARVIS não conhece "Ultron"; sem isto o registro gravaria a
  /// linha de tokens em vez da palavra.
  static String nomeAmigavel(String ouvido) {
    final chave = HotwordPortugues.letras(
        HotwordPortugues.semAcento(ouvido.trim()));
    if (chave.isNotEmpty) {
      for (final variante in variantesUltron) {
        if (HotwordPortugues.letras(variante.tokens) == chave) {
          return variante.frase;
        }
      }
    }
    return HotwordPortugues.nomeAmigavel(ouvido);
  }

  /// Frase curta para a notificação e a tela depois do rearme.
  static String avisoDeRearme(Persona persona) => persona == Persona.ultron
      ? 'Conjunto do ULTRON armado. “Jarvis” fica dormindo até a volta.'
      : 'Conjunto do JARVIS armado. “Ultron” fica dormindo até a troca.';

  /// Este conjunto está armado agora?
  ///
  /// Só um conjunto fica armado por vez: o da persona em vigor. O outro
  /// aparece na tela como "em espera", não como "ligado".
  static bool armadoAgora(Persona emVigor, Persona conjunto) =>
      emVigor == conjunto;

  /// Estado curto do conjunto, para a tela de ativação.
  static String estadoDoConjunto(Persona emVigor, Persona conjunto) =>
      armadoAgora(emVigor, conjunto) ? 'armado agora' : 'em espera';

  /// Por que o conjunto está nesse estado.
  static String motivoDoEstado(Persona emVigor, Persona conjunto) {
    if (armadoAgora(emVigor, conjunto)) {
      return conjunto == Persona.ultron
          ? 'O detector aceita estas três linhas e recusa "Jarvis".'
          : 'O detector aceita o conjunto do JARVIS e recusa "Ultron".';
    }
    return '${emVigor.curto} está no comando; este conjunto fica dormindo '
        'até a troca de modo.';
  }

  /// O detector caiu para o conjunto do JARVIS?
  ///
  /// Acontece quando o modo é ULTRON mas as linhas dele nunca foram gravadas no
  /// aparelho. Nesse estado, "Jarvis" ainda acorda — e a tela precisa dizer
  /// isso, em vez de mostrar "armado" e deixar a pessoa achar que trocou.
  static bool quedaParaJarvis(
    Persona emVigor, {
    required bool conjuntoUltronGravado,
  }) =>
      emVigor == Persona.ultron && !conjuntoUltronGravado;

  /// Aviso da queda, ou texto vazio quando o conjunto certo está armado.
  static String avisoDeQueda(
    Persona emVigor, {
    required bool conjuntoUltronGravado,
  }) {
    if (!quedaParaJarvis(emVigor,
        conjuntoUltronGravado: conjuntoUltronGravado)) {
      return '';
    }
    return 'O conjunto do ULTRON não está gravado neste aparelho. O detector ' 'caiu para o conjunto do JARVIS: "Jarvis" ainda acorda até a próxima ' 'gravação do modo.';
  }

  /// Nome do conjunto que o detector está ouvindo de fato.
  static String conjuntoArmado(
    Persona emVigor, {
    required bool conjuntoUltronGravado,
  }) =>
      quedaParaJarvis(emVigor, conjuntoUltronGravado: conjuntoUltronGravado)
          ? 'conjunto do JARVIS'
          : 'conjunto do ${emVigor.curto}';

  /// Estado curto já considerando a queda.
  static String estadoComQueda(
    Persona emVigor, {
    required bool conjuntoUltronGravado,
  }) {
    if (quedaParaJarvis(emVigor,
        conjuntoUltronGravado: conjuntoUltronGravado)) {
      return 'caiu para o JARVIS';
    }
    return estadoDoConjunto(emVigor, Persona.ultron);
  }

  /// Resumo de uma linha do conjunto do ULTRON, para a tela.
  static String resumoDoConjunto(Persona persona) {
    final conjuntoDele = conjunto(persona);
    return '${conjuntoDele.linhas.length} linha(s) · '
        'limiar ${sensibilidadeDe(persona, 75)}% com a sensibilidade padrão.';
  }

  /// O conjunto desta persona está completo no aparelho?
  static bool completo(Persona persona, {bool temConjuntoUltron = true}) =>
      persona != Persona.ultron || temConjuntoUltron;
}

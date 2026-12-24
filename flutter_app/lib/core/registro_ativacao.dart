/// O registro dos últimos disparos da palavra de ativação — Fase 6.
///
/// O roteiro pede um log local de 20 disparos com hora, palavra, confiança e
/// conjunto armado, para calibrar de verdade: quantas vezes o ULTRON acordou por
/// engano, com qual palavra e em qual modo.
///
/// Honestidade sobre a confiança: o sherpa-onnx entrega a palavra detectada, não
/// uma nota de certeza. O campo existe e é mostrado como "não informada" quando
/// o motor não manda número — o registro não inventa 0,99.
///
/// Dart puro, com mapa para as preferências.
library;

import 'persona.dart';

/// Um disparo da palavra de ativação.
class DisparoDaAtivacao {
  const DisparoDaAtivacao({
    required this.momento,
    required this.palavra,
    required this.conjunto,
    this.confianca,
    this.locutor = '',
    this.margem,
  });

  final DateTime momento;

  /// Palavra legível ("Jarvis", "Ultron"), nunca a linha de tokens.
  final String palavra;

  /// Persona cujo conjunto estava armado no disparo.
  final Persona conjunto;

  /// Nota do motor, de 0 a 1; `null` quando ele não informou.
  final double? confianca;

  /// Fase 2 (2C): nome de quem falou, quando a identificação entre pessoas
  /// estava ligada e reconheceu alguém. Vazio quando não há nome.
  final String locutor;

  /// Margem entre a melhor e a segunda voz na identificação; `null` sem nome.
  final double? margem;

  /// Texto curto de "quem falou" para o cartão e o contrato.
  String get quemFalouTexto {
    final nome = locutor.trim();
    if (nome.isEmpty) return 'quem falou não informado';
    final m = margem;
    final sufixo = m == null || m.isNaN ? '' : ' (margem ${m.toStringAsFixed(2)})';
    return 'quem falou: $nome$sufixo';
  }

  /// `87%` ou "não informada" — sem nota, não há número para mostrar.
  String get confiancaTexto {
    final valor = confianca;
    if (valor == null) return 'não informada';
    final presa = valor.clamp(0.0, 1.0);
    return '${(presa * 100).round()}%';
  }

  /// `14:32:07`, no fuso do aparelho.
  String get horaTexto {
    String dois(int v) => v.toString().padLeft(2, '0');
    return '${dois(momento.hour)}:${dois(momento.minute)}:'
        '${dois(momento.second)}';
  }

  /// `conjunto do JARVIS` / `conjunto do ULTRON`.
  String get conjuntoTexto => 'conjunto do ${conjunto.curto}';

  /// Linha curta para a tela e o contrato.
  String get descricao =>
      '$horaTexto · $palavra · $conjuntoTexto · confiança $confiancaTexto'
      '${locutor.trim().isEmpty ? '' : ' · $quemFalouTexto'}';

  Map<String, Object?> paraMapa() => {
        'momento': momento.toIso8601String(),
        'palavra': palavra,
        'conjunto': conjunto.name,
        'confianca': confianca,
        'locutor': locutor,
        'margem': margem,
      };

  /// Lê um mapa gravado; `null` quando falta o essencial.
  static DisparoDaAtivacao? deMapa(Object? dados) {
    if (dados is! Map) return null;
    final momento = DateTime.tryParse('${dados['momento'] ?? ''}');
    final palavra = '${dados['palavra'] ?? ''}'.trim();
    if (momento == null || palavra.isEmpty) return null;
    final confianca = dados['confianca'];
    final locutorBruto = dados['locutor'];
    final locutor =
        locutorBruto is String ? locutorBruto.trim() : '';
    final margemBruta = dados['margem'];
    return DisparoDaAtivacao(
      momento: momento,
      palavra: palavra,
      conjunto: Persona.porNome('${dados['conjunto'] ?? ''}') ?? Persona.jarvis,
      confianca: confianca is num ? confianca.toDouble().clamp(0.0, 1.0) : null,
      // Registros antigos não têm locutor/margem: ficam vazios, sem inventar.
      locutor: locutor,
      margem: locutor.isEmpty || margemBruta is! num
          ? null
          : margemBruta.toDouble().clamp(0.0, 2.0).toDouble(),
    );
  }
}

/// Contrato de leitura e escrita do registro.
abstract interface class RegistroDaAtivacao {
  Future<List<DisparoDaAtivacao>> carregar();
  Future<bool> registrar(DisparoDaAtivacao disparo);
  Future<bool> limpar();
}

/// As regras do registro, sem armazenamento.
class RegistroDeDisparos {
  const RegistroDeDisparos._();

  /// O roteiro pede os últimos 20. Mais que isso vira histórico, não calibração.
  static const int limite = 20;

  /// Lista nova: o disparo entra na frente e a lista fica presa em [limite].
  static List<DisparoDaAtivacao> comNovo(
    List<DisparoDaAtivacao> atuais,
    DisparoDaAtivacao novo,
  ) =>
      [novo, ...atuais].take(limite).toList(growable: false);

  /// Lista já gravada, saneada e presa no limite (mais novo primeiro).
  static List<DisparoDaAtivacao> sanear(Iterable<Object?> dados) {
    final saida = <DisparoDaAtivacao>[];
    for (final item in dados) {
      final disparo = DisparoDaAtivacao.deMapa(item);
      if (disparo != null) saida.add(disparo);
      if (saida.length >= limite) break;
    }
    return List.unmodifiable(saida);
  }

  /// Resumo para a tela quando há disparos.
  static String resumo(List<DisparoDaAtivacao> disparos) {
    if (disparos.isEmpty) {
      return 'Nenhum disparo registrado ainda. Chame o assistente para começar.';
    }
    final porConjunto = <String, int>{};
    for (final d in disparos) {
      porConjunto[d.conjunto.curto] = (porConjunto[d.conjunto.curto] ?? 0) + 1;
    }
    final partes = [
      for (final entrada in porConjunto.entries) '${entrada.key}: ${entrada.value}',
    ].join(' · ');
    return '${disparos.length} disparo(s) no registro — $partes.';
  }
}

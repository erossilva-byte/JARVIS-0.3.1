/// Métricas e diagnóstico da escuta — Fase 2, bloco 2F.
///
/// O objetivo é calibrar limiares e boosting com números, não com chute. O que
/// entra aqui são **só números e horários**: persona, motor, duração até a
/// transcrição, resultado, código de erro, sensibilidade/limiar/pontuação em
/// uso, reciclagens do detector, resultado do locutor e a marcação manual de
/// "foi engano". Nenhum áudio e nenhum texto falado são guardados.
///
/// Dart puro, testável sem emulador.
library;

import 'persona.dart';

/// Uma ativação ou tentativa de comando observada pelo app.
class AmostraDaEscuta {
  const AmostraDaEscuta({
    required this.momento,
    required this.persona,
    this.motor = 'androidOffline',
    this.duracaoMs,
    this.resultado = 'ok',
    this.erroCodigo,
    this.sensibilidade = 0,
    this.limiar = 0,
    this.pontuacao = 0,
    this.reciclagens = 0,
    this.locutor = 'desligado',
    this.engano = false,
  });

  final DateTime momento;
  final Persona persona;

  /// Motor de escuta que atendeu: `androidOffline`, `local` ou `nuvem`.
  final String motor;

  /// Tempo do acordar até a transcrição (ou falha), em ms; `null` sem comando.
  final int? duracaoMs;

  /// `ok`, `erro` ou `sem_comando`.
  final String resultado;

  /// Código de erro do motor, quando houver.
  final int? erroCodigo;

  final int sensibilidade;
  final double limiar;
  final double pontuacao;
  final int reciclagens;

  /// Resultado do locutor: `desligado`, `compativel`, `diferente` ou
  /// `inconclusivo`.
  final String locutor;

  /// A pessoa marcou este disparo como engano (falso disparo).
  final bool engano;

  static const List<String> resultados = ['ok', 'erro', 'sem_comando'];
  static const List<String> locutores = [
    'desligado',
    'compativel',
    'diferente',
    'inconclusivo',
  ];

  AmostraDaEscuta comEngano(bool valor) => AmostraDaEscuta(
        momento: momento,
        persona: persona,
        motor: motor,
        duracaoMs: duracaoMs,
        resultado: resultado,
        erroCodigo: erroCodigo,
        sensibilidade: sensibilidade,
        limiar: limiar,
        pontuacao: pontuacao,
        reciclagens: reciclagens,
        locutor: locutor,
        engano: valor,
      );

  Map<String, Object?> paraJson() => {
        'momento': momento.toIso8601String(),
        'persona': persona.name,
        'motor': motor,
        'duracaoMs': duracaoMs,
        'resultado': resultado,
        'erroCodigo': erroCodigo,
        'sensibilidade': sensibilidade,
        'limiar': limiar,
        'pontuacao': pontuacao,
        'reciclagens': reciclagens,
        'locutor': locutor,
        'engano': engano,
      };

  /// Lê um mapa gravado; `null` quando falta o essencial.
  static AmostraDaEscuta? deJson(Map<String, Object?> dados) {
    final momento = DateTime.tryParse('${dados['momento'] ?? ''}');
    final personaNome = dados['persona'];
    if (momento == null || personaNome is! String) return null;
    final persona =
        Persona.values.where((p) => p.name == personaNome).firstOrNull;
    if (persona == null) return null;
    final motor = '${dados['motor'] ?? 'androidOffline'}'.trim();
    final resultado = '${dados['resultado'] ?? 'ok'}'.trim();
    final locutor = '${dados['locutor'] ?? 'desligado'}'.trim();
    return AmostraDaEscuta(
      momento: momento,
      persona: persona,
      motor: motor.isEmpty ? 'androidOffline' : motor,
      duracaoMs: dados['duracaoMs'] is num
          ? (dados['duracaoMs'] as num).toInt().clamp(0, 86400000).toInt()
          : null,
      resultado: resultados.contains(resultado) ? resultado : 'ok',
      erroCodigo: dados['erroCodigo'] is num
          ? (dados['erroCodigo'] as num).toInt()
          : null,
      sensibilidade: dados['sensibilidade'] is num
          ? (dados['sensibilidade'] as num).toInt().clamp(0, 100).toInt()
          : 0,
      limiar: dados['limiar'] is num ? (dados['limiar'] as num).toDouble() : 0,
      pontuacao:
          dados['pontuacao'] is num ? (dados['pontuacao'] as num).toDouble() : 0,
      reciclagens: dados['reciclagens'] is num
          ? (dados['reciclagens'] as num).toInt().clamp(0, 1000000).toInt()
          : 0,
      locutor: locutores.contains(locutor) ? locutor : 'desligado',
      engano: dados['engano'] == true,
    );
  }
}

/// Resumo legível calculado a partir das amostras da janela.
class ResumoDaEscuta {
  const ResumoDaEscuta({
    required this.total,
    required this.porPersona,
    required this.porMotor,
    required this.porResultado,
    required this.p50Ms,
    required this.p95Ms,
    required this.aceitasLocutor,
    required this.recusadasLocutor,
    required this.reciclagens,
    required this.enganos,
  });

  final int total;
  final Map<String, int> porPersona;
  final Map<String, int> porMotor;
  final Map<String, int> porResultado;
  final int? p50Ms;
  final int? p95Ms;
  final int aceitasLocutor;
  final int recusadasLocutor;
  final int reciclagens;
  final int enganos;

  /// Recusas do locutor divididas pelas decisões que o locutor tomou.
  /// `null` quando o locutor não decidiu nada na janela.
  double? get taxaDeRecusa {
    final decisoes = aceitasLocutor + recusadasLocutor;
    if (decisoes == 0) return null;
    return recusadasLocutor / decisoes;
  }

  String get taxaDeRecusaTexto {
    final taxa = taxaDeRecusa;
    if (taxa == null) return '—';
    return '${(taxa * 100).toStringAsFixed(1)}%';
  }

  String get p50Texto => p50Ms == null ? '—' : '${p50Ms} ms';
  String get p95Texto => p95Ms == null ? '—' : '${p95Ms} ms';

  /// Frase curta para o cartão de diagnóstico.
  String get resumoTexto {
    if (total == 0) {
      return 'Sem medição nos últimos 7 dias. Ative o assistente e fale um comando.';
    }
    final motores = porMotor.entries
        .map((e) => '${e.key}: ${e.value}')
        .join(' · ');
    return '$total ativação(ões) em 7 dias ($motores) · tempo até a '
        'transcrição p50 $p50Texto, p95 $p95Texto · recusa do locutor '
        '$taxaDeRecusaTexto · reciclagens do detector $reciclagens · '
        'engano marcado $enganos.';
  }
}

/// As amostras guardadas e as regras de resumo.
class MedicaoDaEscuta {
  const MedicaoDaEscuta(this.amostras);

  static const MedicaoDaEscuta vazia = MedicaoDaEscuta([]);

  /// Janela do resumo: 7 dias.
  static const Duration janela = Duration(days: 7);

  /// Teto de amostras para o armazenamento não crescer sem limite.
  static const int limite = 500;

  final List<AmostraDaEscuta> amostras;

  int get total => amostras.length;

  /// Nova medição com a amostra no fim; descarta o que saiu da janela e
  /// respeita o teto.
  MedicaoDaEscuta comAmostra(AmostraDaEscuta nova) {
    final corte = nova.momento.subtract(janela);
    final validas = [
      for (final a in amostras)
        if (!a.momento.isBefore(corte)) a,
      nova,
    ];
    final inicio = validas.length > limite ? validas.length - limite : 0;
    return MedicaoDaEscuta(validas.sublist(inicio));
  }

  /// Lista já gravada, saneada e presa no teto.
  static MedicaoDaEscuta sanear(Iterable<Object?> dados) {
    final saida = <AmostraDaEscuta>[];
    for (final item in dados) {
      if (item is! Map) continue;
      final amostra = AmostraDaEscuta.deJson(Map<String, Object?>.from(item));
      if (amostra != null) saida.add(amostra);
      if (saida.length >= limite) break;
    }
    return MedicaoDaEscuta(saida);
  }

  Map<String, Object?> paraJson() =>
      {'amostras': [for (final a in amostras) a.paraJson()]};

  /// Resumo da janela de 7 dias terminada em [agora].
  ResumoDaEscuta resumo({DateTime? agora}) {
    final fim = agora ?? DateTime.now();
    final corte = fim.subtract(janela);
    final dentro = [
      for (final a in amostras)
        if (!a.momento.isBefore(corte) && !a.momento.isAfter(fim)) a,
    ];
    final porPersona = <String, int>{};
    final porMotor = <String, int>{};
    final porResultado = <String, int>{};
    final duracoes = <int>[];
    var aceitas = 0;
    var recusadas = 0;
    var reciclagens = 0;
    var enganos = 0;
    for (final a in dentro) {
      porPersona[a.persona.name] = (porPersona[a.persona.name] ?? 0) + 1;
      porMotor[a.motor] = (porMotor[a.motor] ?? 0) + 1;
      porResultado[a.resultado] = (porResultado[a.resultado] ?? 0) + 1;
      if (a.duracaoMs != null && a.resultado == 'ok') {
        duracoes.add(a.duracaoMs!);
      }
      if (a.locutor == 'compativel') aceitas++;
      if (a.locutor == 'diferente' || a.locutor == 'inconclusivo') recusadas++;
      if (a.reciclagens > reciclagens) reciclagens = a.reciclagens;
      if (a.engano) enganos++;
    }
    duracoes.sort();
    return ResumoDaEscuta(
      total: dentro.length,
      porPersona: Map.unmodifiable(porPersona),
      porMotor: Map.unmodifiable(porMotor),
      porResultado: Map.unmodifiable(porResultado),
      p50Ms: _percentil(duracoes, 50),
      p95Ms: _percentil(duracoes, 95),
      aceitasLocutor: aceitas,
      recusadasLocutor: recusadas,
      reciclagens: reciclagens,
      enganos: enganos,
    );
  }

  /// Percentil por posto mais próximo: o menor valor que deixa pelo menos `p`
  /// por cento das amostras abaixo ou iguais a ele.
  static int? _percentil(List<int> ordenadas, int p) {
    if (ordenadas.isEmpty) return null;
    final posto = ((p / 100) * ordenadas.length).ceil() - 1;
    final indice = posto.clamp(0, ordenadas.length - 1).toInt();
    return ordenadas[indice];
  }
}

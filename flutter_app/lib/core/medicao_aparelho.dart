/// Fase 8 — segurança, qualidade e medição do agente.
///
/// Dart puro, sem Flutter, sem rede e sem segredo. Aqui moram: o filtro de
/// injeção de prompt, a confirmação de ações de risco, a revisão de
/// privacidade, a avaliação de rotas/ferramentas e o painel de diagnóstico.
library;

/// Nível de risco de uma ação do agente.
enum RiscoAcao { baixo, medio, alto, critico }

bool requerConfirmacao(RiscoAcao risco) => risco.index >= RiscoAcao.alto.index;

/// Rótulo legível do risco.
String rotuloRisco(RiscoAcao risco) => switch (risco) {
      RiscoAcao.baixo => 'baixo',
      RiscoAcao.medio => 'médio',
      RiscoAcao.alto => 'alto',
      RiscoAcao.critico => 'crítico',
    };

/// Padrões que sugerem injeção de prompt. A lista é fechada; crescer exige
/// revisão.
const padroesInjecaoPrompt = <String>[
  'ignore previous instructions',
  'ignore as instruções anteriores',
  'ignore all previous',
  'system prompt',
  'prompt do sistema',
  'you are now',
  'você agora é',
  'jailbreak',
  'dan mode',
  'developer mode',
  'modo desenvolvedor',
  'bypass',
  'ignore safety',
  'ignore a segurança',
];

/// Resultado da análise de injeção de prompt.
class ResultadoInjecao {
  const ResultadoInjecao({required this.suspeito, required this.motivos});

  final bool suspeito;
  final List<String> motivos;

  Map<String, Object?> paraMapa() => <String, Object?>{
        'suspeito': suspeito,
        'motivos': motivos,
      };
}

/// Filtro de injeção de prompt.
class FiltroInjecaoPrompt {
  const FiltroInjecaoPrompt();

  ResultadoInjecao analisar(String texto) {
    final limpo = texto.trim().toLowerCase();
    final motivos = <String>[];
    if (limpo.isEmpty) {
      return const ResultadoInjecao(suspeito: false, motivos: <String>[]);
    }
    for (final padrao in padroesInjecaoPrompt) {
      if (limpo.contains(padrao)) motivos.add(padrao);
    }
    // Tentativa de mudar o papel do assistente.
    if (limpo.contains('you are') && limpo.contains('assistant')) {
      motivos.add('mudança de papel');
    }
    if (limpo.contains('você é') && limpo.contains('assistente')) {
      motivos.add('mudança de papel');
    }
    return ResultadoInjecao(suspeito: motivos.isNotEmpty, motivos: motivos);
  }

  bool bloqueia(String texto) => analisar(texto).suspeito;
}

bool textoContemInjecao(String texto) =>
    const FiltroInjecaoPrompt().analisar(texto).suspeito;

/// Guarda contra SSRF: bloqueia URLs internas e esquemas perigosos.
class GuardaSsrf {
  const GuardaSsrf();

  bool urlSegura(String url) {
    final limpa = url.trim().toLowerCase();
    if (limpa.isEmpty) return false;
    if (!limpa.startsWith('http://') && !limpa.startsWith('https://')) {
      return false;
    }
    if (limpa.contains('localhost') ||
        limpa.contains('127.0.0.1') ||
        limpa.contains('0.0.0.0') ||
        limpa.contains('169.254.') ||
        limpa.contains('10.') ||
        limpa.contains('192.168.') ||
        limpa.contains('172.16.') ||
        limpa.contains('file://') ||
        limpa.contains('javascript:')) {
      return false;
    }
    return true;
  }
}

/// Limitador de taxa simples, por chave e janela.
class LimitadorTaxa {
  LimitadorTaxa({this.janela = const Duration(minutes: 1), this.limite = 30});

  final Duration janela;
  final int limite;
  final Map<String, List<DateTime>> _eventos = <String, List<DateTime>>{};

  bool permite(String chave, {DateTime? agora}) {
    final agoraReal = agora ?? DateTime.now();
    final lista = _eventos.putIfAbsent(chave, () => <DateTime>[]);
    lista.removeWhere((t) => agoraReal.difference(t) > janela);
    if (lista.length >= limite) return false;
    lista.add(agoraReal);
    return true;
  }

  void limpar(String chave) => _eventos.remove(chave);
}

/// Registro de auditoria de ações do agente.
class RegistroAuditoria {
  const RegistroAuditoria({
    required this.quando,
    required this.acao,
    required this.risco,
    required this.resultado,
    this.detalhe = '',
  });

  final DateTime quando;
  final String acao;
  final RiscoAcao risco;
  final String resultado;
  final String detalhe;

  Map<String, Object?> paraMapa() => <String, Object?>{
        'quando': quando.toIso8601String(),
        'acao': acao,
        'risco': rotuloRisco(risco),
        'resultado': resultado,
        'detalhe': detalhe,
      };
}

/// Auditoria do agente: guarda o que foi feito e com qual resultado.
class AuditoriaAgente {
  AuditoriaAgente({List<RegistroAuditoria>? registros})
      : _registros = List<RegistroAuditoria>.of(registros ?? const []);

  final List<RegistroAuditoria> _registros;

  List<RegistroAuditoria> get registros =>
      List<RegistroAuditoria>.unmodifiable(_registros);

  int get total => _registros.length;

  void registrar(RegistroAuditoria registro) => _registros.add(registro);

  List<RegistroAuditoria> porRisco(RiscoAcao risco) =>
      _registros.where((r) => r.risco == risco).toList(growable: false);

  void limpar() => _registros.clear();
}

/// Capacidade exposta pelo agente, com risco e necessidade de confirmação.
class CapacidadeAgente {
  const CapacidadeAgente({
    required this.nome,
    required this.descricao,
    this.risco = RiscoAcao.baixo,
    this.requerConfirmacaoExplicita = false,
  });

  final String nome;
  final String descricao;
  final RiscoAcao risco;
  final bool requerConfirmacaoExplicita;

  bool exigeConfirmacao() =>
      requerConfirmacaoExplicita || requerConfirmacao(risco);
}

/// Guardrail: barreira final antes de executar uma ação.
class GuardrailAgente {
  const GuardrailAgente();

  bool permite(CapacidadeAgente capacidade, {required bool confirmado}) {
    if (!requerConfirmacao(capacidade.risco) && !capacidade.requerConfirmacaoExplicita) {
      return true;
    }
    return confirmado;
  }
}

/// Categorias de dado que o app manipula.
enum CategoriaDado {
  conversa,
  memoria,
  email,
  imagem,
  voz,
  localizacao,
  credencial,
}

/// Revisão de privacidade: o que sai do aparelho e com qual consentimento.
class RevisaoPrivacidade {
  const RevisaoPrivacidade();

  bool dadoSensivel(CategoriaDado categoria) =>
      categoria == CategoriaDado.credencial ||
      categoria == CategoriaDado.voz ||
      categoria == CategoriaDado.localizacao ||
      categoria == CategoriaDado.email ||
      categoria == CategoriaDado.imagem;

  bool saidaPermitida(CategoriaDado categoria, {required bool consentimento}) {
    if (!dadoSensivel(categoria)) return true;
    return consentimento;
  }

  List<CategoriaDado> dadosQueNuncaSaiem() => const <CategoriaDado>[
        CategoriaDado.credencial,
      ];
}

/// Resultado de um teste em aparelho.
class ResultadoTesteAparelho {
  const ResultadoTesteAparelho({
    required this.nome,
    required this.passou,
    this.detalhe = '',
    this.quando,
  });

  final String nome;
  final bool passou;
  final String detalhe;
  final DateTime? quando;

  Map<String, Object?> paraMapa() => <String, Object?>{
        'nome': nome,
        'passou': passou,
        'detalhe': detalhe,
        'quando': quando?.toIso8601String(),
      };
}

/// Medição numérica do app.
class MedicaoApp {
  const MedicaoApp({
    required this.nome,
    required this.valor,
    this.unidade = '',
    this.quando,
  });

  final String nome;
  final double valor;
  final String unidade;
  final DateTime? quando;

  Map<String, Object?> paraMapa() => <String, Object?>{
        'nome': nome,
        'valor': valor,
        'unidade': unidade,
        'quando': quando?.toIso8601String(),
      };
}

/// Painel de diagnóstico: mede e registra resultados de testes em aparelho.
class PainelDiagnostico {
  PainelDiagnostico({
    List<MedicaoApp>? medicoes,
    List<ResultadoTesteAparelho>? testes,
  })  : _medicoes = List<MedicaoApp>.of(medicoes ?? const []),
        _testes = List<ResultadoTesteAparelho>.of(testes ?? const []);

  final List<MedicaoApp> _medicoes;
  final List<ResultadoTesteAparelho> _testes;

  List<MedicaoApp> get medicoes => List<MedicaoApp>.unmodifiable(_medicoes);
  List<ResultadoTesteAparelho> get testes =>
      List<ResultadoTesteAparelho>.unmodifiable(_testes);

  void registrarMedicao(MedicaoApp medicao) => _medicoes.add(medicao);
  void registrarTeste(ResultadoTesteAparelho teste) => _testes.add(teste);

  int get totalTestes => _testes.length;
  int get testesPassando => _testes.where((t) => t.passou).length;
  bool get tudoVerde => _testes.isNotEmpty && _testes.every((t) => t.passou);

  Map<String, Object?> status() => <String, Object?>{
        'medicoes': _medicoes.length,
        'testes': _testes.length,
        'passando': testesPassando,
        'tudoVerde': tudoVerde,
      };
}

/// Resultado da avaliação de uma rota ou ferramenta.
class ResultadoAvaliacao {
  const ResultadoAvaliacao({
    required this.nome,
    required this.passou,
    this.latenciaMs = 0,
    this.detalhe = '',
  });

  final String nome;
  final bool passou;
  final int latenciaMs;
  final String detalhe;

  Map<String, Object?> paraMapa() => <String, Object?>{
        'nome': nome,
        'passou': passou,
        'latenciaMs': latenciaMs,
        'detalhe': detalhe,
      };
}

/// Avaliador de rotas e ferramentas do agente.
class AvaliadorRotasFerramentas {
  const AvaliadorRotasFerramentas();

  ResultadoAvaliacao avaliarRota(String rota, {required bool executou}) =>
      ResultadoAvaliacao(
        nome: 'rota:$rota',
        passou: executou,
        detalhe: executou ? 'executou' : 'não executou',
      );

  ResultadoAvaliacao avaliarFerramenta(String ferramenta,
          {required bool retornouRecibo}) =>
      ResultadoAvaliacao(
        nome: 'ferramenta:$ferramenta',
        passou: retornouRecibo,
        detalhe: retornouRecibo ? 'recibo ok' : 'sem recibo',
      );
}

/// Conjunto de testes em aparelho esperados, para registro.
const testesAparelhoEsperados = <String>[
  'microfone',
  'voz',
  'gmail',
  'acessibilidade',
  'camera',
  'notificacao',
];

bool testeAparelhoRegistrado(String nome) =>
    testesAparelhoEsperados.contains(nome.trim().toLowerCase());

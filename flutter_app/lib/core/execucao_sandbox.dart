/// Execução de código em sandbox, em Dart puro.
///
/// Sem Flutter, sem rede e sem executar nada: este arquivo modela o pedido e o
/// resultado da execução, detecta a linguagem, extrai o snippet da mensagem e
/// aplica limites de segurança. A execução real fica no serviço (ponte nativa).
library;

/// Linguagem suportada pelo sandbox.
enum LinguagemSandbox { python, javascript }

/// Pedido de execução.
class PedidoSandbox {
  const PedidoSandbox({
    required this.linguagem,
    required this.codigo,
    this.timeoutMs = 5000,
  });

  final LinguagemSandbox linguagem;
  final String codigo;
  final int timeoutMs;

  Map<String, Object?> paraMapa() => <String, Object?>{
        'linguagem': linguagem.name,
        'codigo': codigo,
        'timeoutMs': timeoutMs,
      };

  static PedidoSandbox? deMapa(Object? bruto) {
    if (bruto is! Map) return null;
    final langTexto = bruto['linguagem']?.toString().trim().toLowerCase() ?? '';
    final linguagem = switch (langTexto) {
      'python' || 'py' => LinguagemSandbox.python,
      'javascript' || 'js' => LinguagemSandbox.javascript,
      _ => null,
    };
    if (linguagem == null) return null;
    final codigo = bruto['codigo']?.toString() ?? '';
    if (codigo.trim().isEmpty) return null;
    return PedidoSandbox(
      linguagem: linguagem,
      codigo: codigo,
      timeoutMs: bruto['timeoutMs'] is num
          ? (bruto['timeoutMs'] as num).toInt()
          : 5000,
    );
  }
}

/// Resultado da execução.
class ResultadoSandbox {
  const ResultadoSandbox({
    this.stdout = '',
    this.stderr = '',
    this.codigoSaida = 0,
    this.duracaoMs = 0,
    this.bloqueado = false,
    this.motivoBloqueio = '',
  });

  final String stdout;
  final String stderr;
  final int codigoSaida;
  final int duracaoMs;
  final bool bloqueado;
  final String motivoBloqueio;

  bool get ok => !bloqueado && codigoSaida == 0 && stderr.trim().isEmpty;

  Map<String, Object?> paraMapa() => <String, Object?>{
        'stdout': stdout,
        'stderr': stderr,
        'codigoSaida': codigoSaida,
        'duracaoMs': duracaoMs,
        'bloqueado': bloqueado,
        'motivoBloqueio': motivoBloqueio,
      };

  static ResultadoSandbox? deMapa(Object? bruto) {
    if (bruto is! Map) return null;
    return ResultadoSandbox(
      stdout: bruto['stdout']?.toString() ?? '',
      stderr: bruto['stderr']?.toString() ?? '',
      codigoSaida: bruto['codigoSaida'] is num
          ? (bruto['codigoSaida'] as num).toInt()
          : 0,
      duracaoMs: bruto['duracaoMs'] is num
          ? (bruto['duracaoMs'] as num).toInt()
          : 0,
      bloqueado: bruto['bloqueado'] == true,
      motivoBloqueio: bruto['motivoBloqueio']?.toString() ?? '',
    );
  }
}

/// Limites de segurança.
const limiteCodigoSandbox = 4000;
const timeoutPadraoSandboxMs = 5000;
const timeoutMaximoSandboxMs = 15000;

/// Detecta a linguagem a partir do texto.
LinguagemSandbox? detectarLinguagem(String texto) {
  final limpo = texto.trim().toLowerCase();
  if (RegExp(r'\b(python|py)\b').hasMatch(limpo)) {
    return LinguagemSandbox.python;
  }
  if (RegExp(r'\b(javascript|js)\b').hasMatch(limpo)) {
    return LinguagemSandbox.javascript;
  }
  return null;
}

/// Detecta pedido de execução de código.
bool pedidoDeExecucaoSandbox(String texto) {
  final limpo = texto.trim().toLowerCase();
  if (limpo.isEmpty) return false;
  final falaExecutar = RegExp(r'\b(executar|rodar|run|exec)\b').hasMatch(limpo);
  final falaCodigo = RegExp(r'\b(c[oó]digo|snippet|script|python|javascript|js)\b')
      .hasMatch(limpo);
  return falaExecutar && falaCodigo;
}

/// Extrai o snippet de código de uma mensagem. Suporta bloco ```...```.
String? extrairSnippetSandbox(String texto) {
  final bloco = RegExp(r'```(?:[a-zA-Z]+)?\s*\n([\s\S]*?)```').firstMatch(texto);
  if (bloco != null) {
    final conteudo = bloco.group(1)?.trim();
    if (conteudo != null && conteudo.isNotEmpty) return conteudo;
  }
  // Sem bloco: tenta pegar após "código:" ou "snippet:".
  final idx = texto.toLowerCase().indexOf('código:');
  if (idx >= 0) {
    final resto = texto.substring(idx + 'código:'.length).trim();
    if (resto.isNotEmpty) return resto;
  }
  return null;
}

/// Valida o código: tamanho e padrões perigosos básicos.
/// Devolve (ok, motivo).
({bool ok, String motivo}) validarCodigoSandbox(String codigo) {
  if (codigo.trim().isEmpty) {
    return (ok: false, motivo: 'Código vazio.');
  }
  if (codigo.length > limiteCodigoSandbox) {
    return (ok: false, motivo: 'Código maior que o limite de $limiteCodigoSandbox caracteres.');
  }
  // Bloqueia padrões perigosos óbvios.
  final perigosos = <RegExp>[
    RegExp(r'\b(os\.system|subprocess|exec\s*\(|eval\s*\()'),
    RegExp(r'\b(require\s*\(\s*["\x27]child_process)'),
    RegExp(r'\b(process\.exit|rm\s+-rf)\b'),
  ];
  for (final r in perigosos) {
    if (r.hasMatch(codigo)) {
      return (ok: false, motivo: 'Código contém operação não permitida no sandbox.');
    }
  }
  return (ok: true, motivo: '');
}

/// Normaliza o timeout para o intervalo permitido.
int normalizarTimeoutSandbox(int ms) {
  if (ms <= 0) return timeoutPadraoSandboxMs;
  if (ms > timeoutMaximoSandboxMs) return timeoutMaximoSandboxMs;
  return ms;
}

/// Resumo legível do resultado.
String resumoResultadoSandbox(ResultadoSandbox r) {
  if (r.bloqueado) {
    return 'Bloqueado: ${r.motivoBloqueio}';
  }
  final partes = <String>[];
  if (r.stdout.trim().isNotEmpty) {
    partes.add('Saída:\n${r.stdout.trim()}');
  }
  if (r.stderr.trim().isNotEmpty) {
    partes.add('Erro:\n${r.stderr.trim()}');
  }
  if (partes.isEmpty) {
    partes.add('Execução concluída sem saída (código ${r.codigoSaida}).');
  }
  return partes.join('\n\n');
}

/// Monta o pedido a partir da mensagem, ou null.
PedidoSandbox? pedidoDeSandbox(String texto) {
  if (!pedidoDeExecucaoSandbox(texto)) return null;
  final lang = detectarLinguagem(texto);
  if (lang == null) return null;
  final snippet = extrairSnippetSandbox(texto);
  if (snippet == null) return null;
  final validacao = validarCodigoSandbox(snippet);
  if (!validacao.ok) return null;
  return PedidoSandbox(linguagem: lang, codigo: snippet);
}

// Aliases.
LinguagemSandbox? detectarLang(String t) => detectarLinguagem(t);
bool pedido(String t) => pedidoDeExecucaoSandbox(t);
String? snippet(String t) => extrairSnippetSandbox(t);
({bool ok, String motivo}) validar(String c) => validarCodigoSandbox(c);
PedidoSandbox? deTexto(String t) => pedidoDeSandbox(t);
String resumo(ResultadoSandbox r) => resumoResultadoSandbox(r);
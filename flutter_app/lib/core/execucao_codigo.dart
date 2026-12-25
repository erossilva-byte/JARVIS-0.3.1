/// Execução de código — núcleo puro.
///
/// O app não roda código no aparelho: ele envia o trecho a um serviço público
/// de compilação/execução e recebe stdout/stderr. Este arquivo descreve o
/// resultado e as regras de limite; a rede fica no serviço.
library;

/// Resultado de uma execução remota.
class ResultadoExecucaoCodigo {
  const ResultadoExecucaoCodigo({
    required this.ok,
    this.saida = '',
    this.erro = '',
    this.codigoSaida = 0,
    this.mensagem = '',
    this.compilador = '',
  });

  final bool ok;
  final String saida;
  final String erro;
  final int codigoSaida;
  final String mensagem;
  final String compilador;

  bool get temSaida => saida.trim().isNotEmpty;
  bool get temErro => erro.trim().isNotEmpty;

  String get textoCompleto {
    final partes = <String>[];
    if (saida.trim().isNotEmpty) partes.add('Saída:\n${saida.trim()}');
    if (erro.trim().isNotEmpty) partes.add('Erro:\n${erro.trim()}');
    if (partes.isEmpty) partes.add('(sem saída)');
    if (codigoSaida != 0) partes.add('Código de saída: $codigoSaida');
    return partes.join('\n\n');
  }
}

/// Limite de código enviado à execução, em caracteres.
const limiteExecucaoCaracteres = 10000;

/// Valida o código antes de enviar.
String? validarCodigoParaExecucao(String codigo) {
  if (codigo.trim().isEmpty) return 'Cole o código antes de executar.';
  if (codigo.length > limiteExecucaoCaracteres) {
    return 'O código tem ${codigo.length} caracteres; o limite é $limiteExecucaoCaracteres.';
  }
  return null;
}

/// Mapeia o id da linguagem do app para o compilador do Wandbox.
/// Devolve null quando a linguagem não é suportada remotamente.
String? compiladorWandbox(String linguagemId) {
  switch (linguagemId) {
    case 'python':
      return 'cpython-head';
    case 'javascript':
      return 'nodejs-20.17.0';
    case 'typescript':
      return 'typescript-5.6.2';
    case 'c':
      return 'gcc-head-c';
    case 'cpp':
      return 'gcc-head';
    case 'go':
      return 'go-1.27.4';
    case 'rust':
      return 'rust-1.100.0';
    case 'php':
      return 'php-8.3.12';
    case 'ruby':
      return 'ruby-4.0.2';
    case 'bash':
      return 'bash';
    case 'sql':
      return 'sqlite-3.46.1';
    case 'java':
      return 'openjdk-jdk-22+36';
    case 'csharp':
      return 'dotnetcore-8.0.402';
    default:
      return null;
  }
}

/// Indica se a linguagem pode ser executada remotamente.
bool linguagemExecutavel(String linguagemId) =>
    compiladorWandbox(linguagemId) != null;
/// Regras puras de validação do pacote de atualização (ADENDO B).
///
/// Espelham a validação de `JarvisAtualizacao.kt`: além do SHA-256 publicado,
/// o APK precisa ter o mesmo certificado de assinatura do app instalado e um
/// `versionCode` maior que o atual. Sem isso, não pode ser oferecido para
/// instalar.
library;

/// Resultado da validação: `null` quando o pacote pode ser instalado;
/// caso contrário, a explicação em pt-BR do motivo da recusa.
String? problemaDoPacoteDeAtualizacao({
  required int versionCodeNovo,
  required int versionCodeInstalado,
  required String assinaturaNova,
  required String assinaturaInstalada,
  required String sha256Calculado,
  required String sha256Publicado,
}) {
  final novo = versionCodeNovo;
  if (novo <= 0) return 'O arquivo baixado não é um APK válido.';
  if (versionCodeInstalado > 0 && novo <= versionCodeInstalado) {
    return 'O APK baixado tem versionCode $novo, menor ou igual ao instalado '
        '($versionCodeInstalado). Instalação recusada para não descer de versão.';
  }
  final nova = assinaturaNova.trim().toLowerCase();
  final atual = assinaturaInstalada.trim().toLowerCase();
  if (nova.isEmpty || atual.isEmpty || nova != atual) {
    return 'O APK baixado não tem a mesma assinatura do app instalado. '
        'Ele foi recusado; baixe de novo pelo release oficial.';
  }
  final esperado = sha256Publicado.trim().toLowerCase();
  final obtido = sha256Calculado.trim().toLowerCase();
  if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(esperado) ||
      esperado != obtido) {
    return 'O SHA-256 do arquivo baixado não confere com o publicado; '
        'o download foi descartado.';
  }
  return null;
}

/// Lê o primeiro SHA-256 de um arquivo `.sha256` no formato `hash  arquivo`.
String? hashPublicadoDoArquivo(String texto) {
  final achado = RegExp(r'[0-9a-fA-F]{64}').firstMatch(texto);
  return achado?.group(0)?.toLowerCase();
}

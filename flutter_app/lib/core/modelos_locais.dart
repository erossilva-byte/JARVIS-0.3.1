/// Modelos locais (GGUF) — núcleo puro.
///
/// Sem Flutter, sem rede e sem motor de inferência. Este arquivo descreve o
/// modelo local e as regras de validação (extensão, tamanho mínimo, nome).
library;

import 'dart:io';

/// Descritor de um modelo local instalado.
class ModeloLocal {
  const ModeloLocal({
    required this.id,
    required this.nome,
    required this.caminho,
    required this.bytes,
    required this.importadoEm,
    this.urlOrigem,
  });

  final String id;
  final String nome;
  final String caminho;
  final int bytes;
  final DateTime importadoEm;
  final String? urlOrigem;

  String get tamanhoLegivel {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  Map<String, Object?> paraMapa() => <String, Object?>{
        'id': id,
        'nome': nome,
        'caminho': caminho,
        'bytes': bytes,
        'importadoEm': importadoEm.toIso8601String(),
        'urlOrigem': urlOrigem,
      };

  static ModeloLocal? deMapa(Object? bruto) {
    if (bruto is! Map) return null;
    final id = bruto['id']?.toString().trim() ?? '';
    final nome = bruto['nome']?.toString().trim() ?? '';
    final caminho = bruto['caminho']?.toString().trim() ?? '';
    final bytes = bruto['bytes'];
    final data = bruto['importadoEm']?.toString().trim() ?? '';
    if (id.isEmpty || caminho.isEmpty) return null;
    return ModeloLocal(
      id: id,
      nome: nome.isEmpty ? id : nome,
      caminho: caminho,
      bytes: bytes is int ? bytes : int.tryParse(bytes?.toString() ?? '') ?? 0,
      importadoEm: DateTime.tryParse(data) ?? DateTime.now(),
      urlOrigem: bruto['urlOrigem']?.toString().trim(),
    );
  }
}

/// Extensão esperada de um modelo GGUF.
const extensaoModeloLocal = '.gguf';

/// Tamanho mínimo aceitável para um arquivo GGUF (evita lixo/cabeçalho).
const tamanhoMinimoModeloLocal = 1024 * 1024; // 1 MB

/// Verifica se o caminho aponta para um GGUF.
bool ehArquivoGguf(String caminho) =>
    caminho.trim().toLowerCase().endsWith(extensaoModeloLocal);

/// Nome amigável a partir do arquivo (sem extensão).
String nomeAmigavelModelo(String caminho) {
  final base = caminho.split(Platform.pathSeparator).last;
  final semExt = base.endsWith(extensaoModeloLocal)
      ? base.substring(0, base.length - extensaoModeloLocal.length)
      : base;
  return semExt.replaceAll('_', ' ').trim();
}

/// Valida um arquivo candidato a modelo. Devolve null se válido.
String? validarModeloLocal(String caminho, {int? bytes}) {
  if (caminho.trim().isEmpty) return 'Informe o caminho do arquivo.';
  if (!ehArquivoGguf(caminho)) {
    return 'O arquivo deve ter extensão $extensaoModeloLocal.';
  }
  if (bytes != null && bytes < tamanhoMinimoModeloLocal) {
    return 'Arquivo muito pequeno para ser um modelo GGUF.';
  }
  return null;
}

/// Valida uma URL de download de modelo.
String? validarUrlModelo(String url) {
  final u = url.trim();
  if (u.isEmpty) return 'Informe a URL do modelo.';
  final uri = Uri.tryParse(u);
  if (uri == null || !uri.hasScheme || (uri.scheme != 'http' && uri.scheme != 'https')) {
    return 'URL inválida. Use http:// ou https://.';
  }
  return null;
}

/// Prompt de teste padrão para verificar se o modelo responde.
const promptTesteModeloLocal = 'Responda em uma frase: você está funcionando?';
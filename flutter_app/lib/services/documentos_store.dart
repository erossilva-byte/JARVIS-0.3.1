import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/documentos.dart';
import 'documentos_extrator.dart';

/// Guarda o arquivo original de cada documento lido, só neste aparelho.
///
/// O texto extraído continua no cache de preferências; aqui fica uma cópia do
/// arquivo para anexar a um rascunho de e-mail. Injetável para teste.
abstract interface class ArquivoDocumentoStore {
  Future<bool> guardar(String id, List<int> bytes);
  Future<List<int>?> ler(String id);
  Future<void> apagar(String id);
  Future<void> apagarTudo();
}

/// Cópia do arquivo original na pasta privada de suporte do app.
class ArquivoDocumentoDispositivo implements ArquivoDocumentoStore {
  const ArquivoDocumentoDispositivo();

  Future<Directory> _pasta() async {
    final base = await getApplicationSupportDirectory();
    final pasta = Directory('${base.path}/documentos_originais');
    await pasta.create(recursive: true);
    return pasta;
  }

  String _caminho(Directory pasta, String id) {
    final seguro = id.replaceAll(RegExp(r'[^A-Za-z0-9_-]+'), '_');
    return '${pasta.path}/$seguro.bin';
  }

  @override
  Future<bool> guardar(String id, List<int> bytes) async {
    if (id.trim().isEmpty || bytes.isEmpty) return false;
    try {
      final pasta = await _pasta();
      await File(_caminho(pasta, id)).writeAsBytes(bytes, flush: true);
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<List<int>?> ler(String id) async {
    if (id.trim().isEmpty) return null;
    try {
      final pasta = await _pasta();
      final arquivo = File(_caminho(pasta, id));
      if (!await arquivo.exists()) return null;
      final bytes = await arquivo.readAsBytes();
      return bytes.isEmpty ? null : bytes;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> apagar(String id) async {
    if (id.trim().isEmpty) return;
    try {
      final pasta = await _pasta();
      final arquivo = File(_caminho(pasta, id));
      if (await arquivo.exists()) await arquivo.delete();
    } catch (_) {
      // Sem arquivo original: nada a apagar.
    }
  }

  @override
  Future<void> apagarTudo() async {
    try {
      final pasta = await _pasta();
      if (await pasta.exists()) await pasta.delete(recursive: true);
    } catch (_) {
      // Nada guardado: segue em frente.
    }
  }
}

/// Cache local dos documentos lidos: textos extraídos e metadados, só neste
/// aparelho, mais uma cópia local do arquivo original para anexar depois.
class DocumentosStore {
  DocumentosStore(this._prefs, {ArquivoDocumentoStore? arquivos})
      : _arquivos = arquivos ?? const ArquivoDocumentoDispositivo();

  static const chave = 'jarvis.documentos.v1';

  final SharedPreferences _prefs;
  final ArquivoDocumentoStore _arquivos;

  static Future<DocumentosStore> abrir() async =>
      DocumentosStore(await SharedPreferences.getInstance());

  List<DocumentoLocal> listar() {
    final docs = List<DocumentoLocal>.of(documentosDeJson(_prefs.getString(chave)));
    docs.sort((a, b) => b.criadoEm.compareTo(a.criadoEm));
    return docs;
  }

  DocumentoLocal? porId(String id) {
    for (final doc in listar()) {
      if (doc.id == id) return doc;
    }
    return null;
  }

  int get totalCaracteres =>
      listar().fold<int>(0, (soma, doc) => soma + doc.caracteres);

  /// Bytes do arquivo original guardado, ou nulo quando ele não está aqui
  /// (documento lido antes de o anexo existir, ou arquivo apagado).
  Future<List<int>?> lerBytesAnexo(String id) async {
    if (id.trim().isEmpty) return null;
    try {
      return await _arquivos.ler(id);
    } catch (_) {
      return null;
    }
  }

  Future<void> salvar(DocumentoLocal doc) async {
    final docs =
        List<DocumentoLocal>.of(documentosDeJson(_prefs.getString(chave)));
    final indice = docs.indexWhere((d) => d.id == doc.id);
    final outros = docs.where((d) => d.id != doc.id).toList();
    if (indice < 0 && outros.length >= limiteDocumentos) {
      throw StateError(
          'Limite de $limiteDocumentos documentos guardados atingido. '
          'Apague um documento antes de importar outro.');
    }
    final caracteres = outros.fold<int>(0, (soma, d) => soma + d.caracteres) +
        doc.caracteres;
    if (caracteres > limiteCaracteresCache) {
      throw StateError(
          'Os documentos guardados passariam do limite de '
          '${limiteCaracteresCache ~/ 1000} mil caracteres. Apague algum antes.');
    }
    if (indice >= 0) {
      docs[indice] = doc;
    } else {
      docs.insert(0, doc);
    }
    await _gravar(docs);
  }

  /// Lê o arquivo e guarda no cache local; devolve o motivo quando recusa.
  Future<ResultadoLeituraDocumento> importar({
    required String nome,
    required List<int> bytes,
    DateTime? agora,
  }) async {
    final resultado = lerDocumento(nome: nome, bytes: bytes, agora: agora);
    if (!resultado.ok) return resultado;
    try {
      await salvar(resultado.documento!);
      try {
        await _arquivos.guardar(resultado.documento!.id, bytes);
      } catch (_) {
        // Sem a cópia local o documento continua legível; não fica anexável.
      }
      return resultado;
    } on StateError catch (erro) {
      return ResultadoLeituraDocumento.falha(erro.message);
    }
  }

  Future<void> apagar(String id) async {
    final docs = List<DocumentoLocal>.of(documentosDeJson(_prefs.getString(chave)))
      ..removeWhere((d) => d.id == id);
    await _gravar(docs);
    try {
      await _arquivos.apagar(id);
    } catch (_) {
      // Nada guardado: só o texto saiu do cache.
    }
  }

  Future<void> apagarTudo() async {
    await _prefs.remove(chave);
    try {
      await _arquivos.apagarTudo();
    } catch (_) {
      // Nada guardado: só o texto saiu do cache.
    }
  }

  Future<void> _gravar(List<DocumentoLocal> docs) async {
    await _prefs.setString(chave, jsonDeDocumentos(docs));
  }
}

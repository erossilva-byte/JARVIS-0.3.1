import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:llamadart/llamadart.dart';

import '../core/modelos_locais.dart';

/// Serviço de modelos locais (GGUF).
class ModelosLocaisService {
  ModelosLocaisService({
    Directory? pastaModelos,
    http.Client? client,
  })  : _pastaModelos = pastaModelos,
        _client = client ?? http.Client();

  final Directory? _pastaModelos;
  final http.Client _client;
  LlamaEngine? _engine;
  String? _modeloCarregado;

  Future<Directory> _pasta() async {
    if (_pastaModelos != null) {
      await _pastaModelos.create(recursive: true);
      return _pastaModelos;
    }
    final docs = await getApplicationDocumentsDirectory();
    final pasta = Directory(p.join(docs.path, 'modelos_locais'));
    await pasta.create(recursive: true);
    return pasta;
  }

  Future<String> _caminhoIndice() async {
    final pasta = await _pasta();
    return p.join(pasta.path, 'indice.json');
  }

  Future<List<ModeloLocal>> listar() async {
    final pasta = await _pasta();
    final indice = await _lerIndice();
    // Reconcilia com arquivos presentes.
    final arquivos = pasta
        .listSync()
        .whereType<File>()
        .where((f) => ehArquivoGguf(f.path))
        .toList();
    final porId = {for (final m in indice) m.id: m};
    final resultado = <ModeloLocal>[];
    for (final arquivo in arquivos) {
      final id = p.basename(arquivo.path);
      final stat = await arquivo.stat();
      final existente = porId[id];
      resultado.add(ModeloLocal(
        id: id,
        nome: existente?.nome ?? nomeAmigavelModelo(arquivo.path),
        caminho: arquivo.path,
        bytes: stat.size,
        importadoEm: existente?.importadoEm ?? stat.modified,
        urlOrigem: existente?.urlOrigem,
      ));
    }
    // Salva índice atualizado.
    await _salvarIndice(resultado);
    return resultado;
  }

  Future<ModeloLocal> importar(String caminhoOrigem) async {
    final erro = validarModeloLocal(caminhoOrigem);
    if (erro != null) throw ArgumentError(erro);
    final origem = File(caminhoOrigem);
    if (!await origem.exists()) {
      throw StateError('Arquivo não encontrado.');
    }
    final stat = await origem.stat();
    final erro2 = validarModeloLocal(caminhoOrigem, bytes: stat.size);
    if (erro2 != null) throw ArgumentError(erro2);

    final pasta = await _pasta();
    final id = p.basename(caminhoOrigem);
    final destino = File(p.join(pasta.path, id));
    if (await destino.exists()) {
      throw StateError('Já existe um modelo com esse nome.');
    }
    await origem.copy(destino.path);
    final modelo = ModeloLocal(
      id: id,
      nome: nomeAmigavelModelo(caminhoOrigem),
      caminho: destino.path,
      bytes: stat.size,
      importadoEm: DateTime.now(),
    );
    await _adicionarIndice(modelo);
    return modelo;
  }

  Future<ModeloLocal> baixar({
    required String url,
    String? nome,
    void Function(int recebido, int total)? onProgress,
  }) async {
    final erro = validarUrlModelo(url);
    if (erro != null) throw ArgumentError(erro);

    final uri = Uri.parse(url.trim());
    final nomeArquivo = (nome != null && nome.trim().isNotEmpty)
        ? (nome.trim().endsWith(extensaoModeloLocal)
            ? nome.trim()
            : '${nome.trim()}$extensaoModeloLocal')
        : _nomeArquivoDeUrl(uri);
    final pasta = await _pasta();
    final destino = File(p.join(pasta.path, nomeArquivo));
    if (await destino.exists()) {
      throw StateError('Já existe um modelo com esse nome.');
    }

    final req = http.Request('GET', uri);
    final resp = await _client.send(req).timeout(const Duration(minutes: 30));
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw StateError('Falha no download (HTTP ${resp.statusCode}).');
    }
    final total = resp.contentLength ?? 0;
    var recebido = 0;
    final sink = destino.openWrite();
    await for (final chunk in resp.stream) {
      sink.add(chunk);
      recebido += chunk.length;
      onProgress?.call(recebido, total);
    }
    await sink.close();

    final stat = await destino.stat();
    if (stat.size < tamanhoMinimoModeloLocal) {
      await destino.delete();
      throw StateError('Arquivo baixado muito pequeno para ser um modelo GGUF.');
    }
    final modelo = ModeloLocal(
      id: nomeArquivo,
      nome: nomeAmigavelModelo(nomeArquivo),
      caminho: destino.path,
      bytes: stat.size,
      importadoEm: DateTime.now(),
      urlOrigem: url.trim(),
    );
    await _adicionarIndice(modelo);
    return modelo;
  }

  Future<void> apagar(String id) async {
    final pasta = await _pasta();
    final arquivo = File(p.join(pasta.path, id));
    if (await arquivo.exists()) await arquivo.delete();
    await _removerIndice(id);
    if (_modeloCarregado == id) {
      await descarregar();
    }
  }

  Future<void> descarregar() async {
    try {
      await _engine?.unloadModel();
    } catch (_) {}
    _engine = null;
    _modeloCarregado = null;
  }

  /// Gera texto usando o modelo local. Pode falhar em ambientes sem suporte nativo.
  Future<String> gerar({
    required String prompt,
    String? modeloId,
    int maxTokens = 256,
  }) async {
    final modelos = await listar();
    if (modelos.isEmpty) {
      throw StateError('Nenhum modelo local instalado.');
    }
    final alvo = modeloId == null
        ? modelos.first
        : modelos.firstWhere((m) => m.id == modeloId,
            orElse: () => modelos.first);
    if (_modeloCarregado != alvo.id || _engine == null) {
      await descarregar();
      final engine = LlamaEngine(LlamaBackend());
      await engine.loadModel(alvo.caminho);
      _engine = engine;
      _modeloCarregado = alvo.id;
    }
    final buffer = StringBuffer();
    await for (final token in _engine!.generate(prompt)) {
      buffer.write(token);
      if (buffer.length > maxTokens * 4) break;
    }
    return buffer.toString().trim();
  }

  Future<List<ModeloLocal>> _lerIndice() async {
    try {
      final arquivo = File(await _caminhoIndice());
      if (!await arquivo.exists()) return const [];
      final bruto = jsonDecode(await arquivo.readAsString());
      if (bruto is! List) return const [];
      return bruto
          .map(ModeloLocal.deMapa)
          .whereType<ModeloLocal>()
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> _salvarIndice(List<ModeloLocal> modelos) async {
    try {
      final arquivo = File(await _caminhoIndice());
      await arquivo.writeAsString(
        jsonEncode(modelos.map((m) => m.paraMapa()).toList()),
        encoding: utf8,
        flush: true,
      );
    } catch (_) {}
  }

  Future<void> _adicionarIndice(ModeloLocal modelo) async {
    final atuais = await _lerIndice();
    atuais.removeWhere((m) => m.id == modelo.id);
    atuais.add(modelo);
    await _salvarIndice(atuais);
  }

  Future<void> _removerIndice(String id) async {
    final atuais = await _lerIndice();
    atuais.removeWhere((m) => m.id == id);
    await _salvarIndice(atuais);
  }

  String _nomeArquivoDeUrl(Uri uri) {
    final segmento = uri.pathSegments.isNotEmpty
        ? uri.pathSegments.last
        : 'modelo';
    if (segmento.toLowerCase().endsWith(extensaoModeloLocal)) return segmento;
    return '$segmento$extensaoModeloLocal';
  }
}
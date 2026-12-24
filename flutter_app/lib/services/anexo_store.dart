import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import '../core/anexo.dart';

/// Miniaturas de imagens da conversa guardadas no aparelho (Fase 6).
///
/// Ficam numa pasta própria em `getApplicationSupportDirectory()/conversa_anexos`,
/// fora do backup e fora do `SharedPreferences`. Guarda-se só a miniatura
/// (lado máximo 512 px); o arquivo original que foi para a visão não é
/// guardado. Quem apaga a conversa chama [limparOrfas] para remover o que
/// sobrou.
class AnexoStore {
  AnexoStore(this._pasta);

  final Directory _pasta;

  static Future<AnexoStore> abrir({Directory? pasta}) async {
    final base = pasta ??
        Directory(
            '${(await getApplicationSupportDirectory()).path}/conversa_anexos');
    if (!await base.exists()) {
      await base.create(recursive: true);
    }
    return AnexoStore(base);
  }

  String get pasta => _pasta.path;

  /// Caminho onde a miniatura de [id] fica guardada.
  String caminhoDe(String id, String mime) =>
      '${_pasta.path}/${nomeArquivoSeguro(id, mime)}';

  /// Grava a miniatura e devolve o caminho; lança erro explicado se falhar.
  Future<String> salvarMiniatura(
      String id, String mime, Uint8List bytes) async {
    if (!await _pasta.exists()) {
      await _pasta.create(recursive: true);
    }
    final arquivo = File(caminhoDe(id, mime));
    await arquivo.writeAsBytes(bytes, flush: true);
    return arquivo.path;
  }

  Future<Uint8List?> lerMiniatura(String id, String mime) async {
    final arquivo = File(caminhoDe(id, mime));
    if (!await arquivo.exists()) return null;
    return arquivo.readAsBytes();
  }

  /// Lê a miniatura pelo caminho guardado no bloco da conversa.
  Future<Uint8List?> lerArquivo(String caminho) async {
    if (caminho.trim().isEmpty) return null;
    final arquivo = File(caminho);
    if (!await arquivo.exists()) return null;
    return arquivo.readAsBytes();
  }

  Future<bool> existe(String id, String mime) =>
      File(caminhoDe(id, mime)).exists();

  Future<bool> apagar(String id, String mime) async {
    final arquivo = File(caminhoDe(id, mime));
    if (!await arquivo.exists()) return false;
    await arquivo.delete();
    return true;
  }

  Future<bool> apagarCaminho(String caminho) async {
    if (caminho.trim().isEmpty) return false;
    final arquivo = File(caminho);
    if (!await arquivo.exists()) return false;
    await arquivo.delete();
    return true;
  }

  /// Ids presentes no disco (nome do arquivo sem a extensão).
  Future<Set<String>> idsNoDisco() async {
    if (!await _pasta.exists()) return const {};
    final ids = <String>{};
    await for (final entidade in _pasta.list()) {
      if (entidade is! File) continue;
      final nome = entidade.path.split(Platform.pathSeparator).last;
      final ponto = nome.lastIndexOf('.');
      ids.add(ponto > 0 ? nome.substring(0, ponto) : nome);
    }
    return ids;
  }

  /// Apaga as miniaturas que não pertencem a nenhuma conversa salva.
  /// Devolve quantos arquivos foram removidos.
  Future<int> limparOrfas(Set<String> idsUsados) async {
    if (!await _pasta.exists()) return 0;
    var removidos = 0;
    await for (final entidade in _pasta.list()) {
      if (entidade is! File) continue;
      final nome = entidade.path.split(Platform.pathSeparator).last;
      final ponto = nome.lastIndexOf('.');
      final id = ponto > 0 ? nome.substring(0, ponto) : nome;
      if (idsUsados.contains(id)) continue;
      try {
        await entidade.delete();
        removidos += 1;
      } catch (_) {
        // Arquivo preso por outro processo: fica para a próxima limpeza.
      }
    }
    return removidos;
  }

  /// Apaga todas as miniaturas (apagar dados / modo visita).
  Future<void> apagarTudo() async {
    if (!await _pasta.exists()) return;
    await for (final entidade in _pasta.list()) {
      if (entidade is File) {
        try {
          await entidade.delete();
        } catch (_) {}
      }
    }
  }

  Future<int> tamanhoTotalBytes() async {
    if (!await _pasta.exists()) return 0;
    var total = 0;
    await for (final entidade in _pasta.list()) {
      if (entidade is File) {
        total += await entidade.length();
      }
    }
    return total;
  }
}

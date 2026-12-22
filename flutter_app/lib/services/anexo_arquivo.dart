import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../core/agenda.dart';
import '../core/anexo_email.dart';

/// Escreve o anexo temporário que o app de e-mail do aparelho vai abrir.
/// Injetável para teste; a cópia some na próxima chamada ou em [limpar].
abstract interface class AnexoArquivo {
  /// Grava os bytes em `<cache>/anexos/<nome>` e devolve o caminho; nulo em
  /// caso de erro, arquivo vazio ou acima do limite.
  Future<String?> preparar({required String nome, required List<int> bytes});

  Future<void> limpar();
}

/// Implementação real: pasta temporária (cache) do app, a mesma que o
/// FileProvider do Android entrega ao app de e-mail escolhido pela pessoa.
class AnexoArquivoDispositivo implements AnexoArquivo {
  const AnexoArquivoDispositivo();

  @override
  Future<String?> preparar({
    required String nome,
    required List<int> bytes,
  }) async {
    if (bytes.isEmpty || bytes.length > limiteAnexoEmailBytes) return null;
    try {
      final base = await getTemporaryDirectory();
      final pasta = Directory('${base.path}/anexos');
      if (await pasta.exists()) {
        await for (final item in pasta.list()) {
          try {
            await item.delete(recursive: true);
          } catch (_) {
            // Item que não dá para apagar não impede gravar o novo anexo.
          }
        }
      } else {
        await pasta.create(recursive: true);
      }
      final arquivo = File('${pasta.path}/${nomeSeguroDeArquivo(nome)}');
      await arquivo.writeAsBytes(bytes, flush: true);
      return arquivo.path;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> limpar() async {
    try {
      final base = await getTemporaryDirectory();
      final pasta = Directory('${base.path}/anexos');
      if (await pasta.exists()) await pasta.delete(recursive: true);
    } catch (_) {
      // Nada temporário para limpar.
    }
  }
}

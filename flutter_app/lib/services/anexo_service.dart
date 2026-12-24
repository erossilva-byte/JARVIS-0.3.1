import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../core/anexo.dart';
import '../core/conversa.dart';
import '../core/mensagem_blocos.dart';
import 'anexo_store.dart';

/// Falha de anexo já explicada para a tela.
class AnexoException implements Exception {
  const AnexoException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Prepara e guarda anexos de imagem da conversa (Fase 6).
///
/// Mesmo desenho do `prepararImagemParaEnvio` da visão, com dois tamanhos:
/// - a **miniatura** (lado máximo 512 px, JPEG 78%) vai para o `AnexoStore` e
///   é o que fica no histórico;
/// - os **bytes de envio** (lado máximo 1024 px, JPEG 80%) só ficam em memória
///   para a análise da vez; não são gravados.
///
/// Nada aqui envia imagem para a rede: quem decide enviar é a conversa, com o
/// consentimento do modo visão.
class AnexoService {
  AnexoService({AnexoStore? store, DateTime Function()? relogio})
      : _store = store,
        _agora = relogio ?? DateTime.now;

  AnexoStore? _store;
  final DateTime Function() _agora;

  Future<AnexoStore> get store async => _store ??= await AnexoStore.abrir();

  /// Valida, gera miniatura e bytes de envio, guarda a miniatura e devolve o
  /// bloco da conversa. Lança [AnexoException] quando não dá para seguir.
  Future<({BlocoImagem bloco, Uint8List bytesEnvio})> prepararAnexo(
    Uint8List bytes, {
    String nome = 'foto.jpg',
    String? mime,
    OrigemImagem origem = OrigemImagem.anexo,
    DateTime? agora,
  }) async {
    final tipo = (mime ?? mimePorNomeDeArquivo(nome)).toLowerCase().trim();
    final recusa = validarAnexoBytes(bytes, tipo);
    if (recusa != null) throw AnexoException(recusa);

    final original = img.decodeImage(bytes);
    if (original == null) {
      throw const AnexoException(
          'A imagem não pôde ser lida. Escolha outra foto.');
    }

    final lado = calcularMiniatura(original.width, original.height);
    final paraMiniatura = lado.largura == original.width &&
            lado.altura == original.height
        ? original
        : img.copyResize(
            original,
            width: lado.largura,
            height: lado.altura,
            interpolation: img.Interpolation.average,
          );
    final miniaturaBytes =
        Uint8List.fromList(img.encodeJpg(paraMiniatura, quality: 78));

    // Bytes de envio para a visão: até 1024 px no maior lado, JPEG 80%.
    final maior = math.max(original.width, original.height);
    final paraEnvio = maior > 1024
        ? img.copyResize(
            original,
            width: original.width >= original.height ? 1024 : null,
            height: original.height > original.width ? 1024 : null,
            interpolation: img.Interpolation.average,
          )
        : original;
    final bytesEnvio =
        Uint8List.fromList(img.encodeJpg(paraEnvio, quality: 80));

    final tempo = agora ?? _agora();
    final id = idLocalDeAnexo(bytes, tempo);
    String caminho = '';
    try {
      caminho = await (await store).salvarMiniatura(id, 'image/jpeg', miniaturaBytes);
    } catch (_) {
      // Sem disco disponível a imagem ainda entra em memória nesta sessão;
      // o bloco avisa que a miniatura não foi guardada.
      caminho = '';
    }

    final bloco = BlocoImagem(
      idLocal: id,
      mime: tipo,
      textoAlternativo: textoAlternativoDeImagem(origem: origem.name),
      origem: origem,
      caminhoMiniatura: caminho,
      largura: original.width,
      altura: original.height,
      dataMs: tempo.millisecondsSinceEpoch,
    );
    return (bloco: bloco, bytesEnvio: bytesEnvio);
  }

  /// Apaga a miniatura de um bloco de imagem.
  Future<bool> removerMiniatura(BlocoImagem bloco) async {
    if (bloco.caminhoMiniatura.trim().isNotEmpty) {
      try {
        return await (await store).apagarCaminho(bloco.caminhoMiniatura);
      } catch (_) {
        return false;
      }
    }
    if (bloco.idLocal.trim().isEmpty) return false;
    try {
      return await (await store).apagar(bloco.idLocal, 'image/jpeg');
    } catch (_) {
      return false;
    }
  }

  /// Remove miniaturas que não pertencem a nenhuma das conversas informadas.
  Future<int> limparOrfasDasConversas(List<Conversa> conversas) async {
    final usados = <String>{};
    for (final conversa in conversas) {
      usados.addAll(conversa.idsDeImagem);
    }
    try {
      // Miniaturas do palco usam prefixo `palco-` e têm vida própria no
      // cache do palco: não entram na limpeza de conversas.
      final todos = await (await store).idsNoDisco();
      final orfaos = [
        for (final id in todos)
          if (!id.startsWith('palco-') && !usados.contains(id)) id,
      ];
      var removidos = 0;
      for (final id in orfaos) {
        if (await (await store).apagar(id, 'image/jpeg')) removidos += 1;
      }
      return removidos;
    } catch (_) {
      return 0;
    }
  }

  /// Apaga todas as miniaturas da conversa (mantém o cache do palco).
  Future<int> apagarMiniaturasDaConversa() async {
    try {
      final loja = await store;
      final todos = await loja.idsNoDisco();
      var removidos = 0;
      for (final id in todos) {
        if (id.startsWith('palco-')) continue;
        if (await loja.apagar(id, 'image/jpeg')) removidos += 1;
      }
      return removidos;
    } catch (_) {
      return 0;
    }
  }
}

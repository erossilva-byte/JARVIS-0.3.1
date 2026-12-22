import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Arquivo escolhido no aparelho, ainda em bytes para a extração local.
class ArquivoEscolhido {
  const ArquivoEscolhido({required this.nome, required this.bytes});

  final String nome;
  final List<int> bytes;
}

/// Resultado do seletor de documentos: arquivo, cancelamento ou motivo.
class ResultadoEscolhaDocumento {
  const ResultadoEscolhaDocumento.ok(this.arquivo)
      : erro = null,
        cancelado = false;
  const ResultadoEscolhaDocumento.cancelado()
      : arquivo = null,
        erro = null,
        cancelado = true;
  const ResultadoEscolhaDocumento.falha(this.erro)
      : arquivo = null,
        cancelado = false;

  final ArquivoEscolhido? arquivo;
  final String? erro;
  final bool cancelado;

  bool get ok => arquivo != null;
}

/// Seletor de documentos do Android (SAF/ACTION_OPEN_DOCUMENT).
///
/// Fora do Android o canal não existe: a tela diz que o seletor é do aparelho
/// em vez de fingir que abriu.
class DocumentosAndroid {
  DocumentosAndroid._();

  static const canal = MethodChannel('com.jarvis.nova/documentos');

  static bool get disponivel => defaultTargetPlatform == TargetPlatform.android;

  static Future<ResultadoEscolhaDocumento> escolher() async {
    if (!disponivel) {
      return const ResultadoEscolhaDocumento.falha(
          'O seletor de documentos só existe no app Android. Nesta plataforma, '
          'use o compartilhamento de um arquivo para o JARVIS.');
    }
    try {
      final resposta = await canal.invokeMethod<Object?>('escolherDocumento');
      if (resposta == null) return const ResultadoEscolhaDocumento.cancelado();
      if (resposta is! Map) {
        return const ResultadoEscolhaDocumento.falha(
            'O seletor respondeu em formato inesperado; nada foi importado.');
      }
      final nome = resposta['nome'];
      final bytes = resposta['bytes'];
      if (nome is! String || nome.trim().isEmpty || bytes is! List) {
        return const ResultadoEscolhaDocumento.falha(
            'O seletor não informou o arquivo; nada foi importado.');
      }
      return ResultadoEscolhaDocumento.ok(ArquivoEscolhido(
        nome: nome.trim(),
        bytes: bytes.whereType<int>().toList(),
      ));
    } on MissingPluginException {
      return const ResultadoEscolhaDocumento.falha(
          'O seletor de documentos só existe no app Android instalado.');
    } on PlatformException catch (erro) {
      return ResultadoEscolhaDocumento.falha(
          erro.message ?? 'O seletor de documentos não concluiu a escolha.');
    }
  }
}

import 'package:flutter/services.dart';

import '../core/execucao_sandbox.dart';

class ExecucaoSandboxService {
  ExecucaoSandboxService({MethodChannel? canal})
      : _canal = canal ?? const MethodChannel('com.jarvis.nova/sandbox');

  final MethodChannel _canal;

  static const indisponivel =
      'A execução de código em sandbox não está disponível neste aparelho.';

  Future<ResultadoSandbox> executar(PedidoSandbox pedido) async {
    final validacao = validarCodigoSandbox(pedido.codigo);
    if (!validacao.ok) {
      return ResultadoSandbox(
        bloqueado: true,
        motivoBloqueio: validacao.motivo,
      );
    }
    try {
      final resposta = await _canal.invokeMapMethod<Object?, Object?>(
        'executar',
        <String, Object?>{
          'linguagem': pedido.linguagem.name,
          'codigo': pedido.codigo,
          'timeoutMs': normalizarTimeoutSandbox(pedido.timeoutMs),
        },
      );
      final r = ResultadoSandbox.deMapa(resposta);
      return r ?? const ResultadoSandbox();
    } on MissingPluginException {
      throw ExecucaoSandboxIndisponivel(indisponivel);
    } on PlatformException catch (e) {
      throw ExecucaoSandboxIndisponivel(
          e.message?.trim().isNotEmpty == true ? e.message! : indisponivel);
    } catch (_) {
      throw ExecucaoSandboxIndisponivel(indisponivel);
    }
  }
}

class ExecucaoSandboxIndisponivel implements Exception {
  const ExecucaoSandboxIndisponivel(this.mensagem);
  final String mensagem;
  @override
  String toString() => mensagem;
}
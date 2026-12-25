import 'dart:convert';

import 'package:http/http.dart' as http;

import '../core/execucao_codigo.dart';

/// Serviço de execução de código (Wandbox, rede).
class ExecucaoCodigoService {
  ExecucaoCodigoService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const String endpoint = 'https://wandbox.org/api/compile.json';

  Future<ResultadoExecucaoCodigo> executar({
    required String linguagemId,
    required String codigo,
    String entrada = '',
  }) async {
    final compilador = compiladorWandbox(linguagemId);
    if (compilador == null) {
      return const ResultadoExecucaoCodigo(
        ok: false,
        mensagem: 'Linguagem não suportada para execução remota.',
      );
    }
    final erroValidacao = validarCodigoParaExecucao(codigo);
    if (erroValidacao != null) {
      return ResultadoExecucaoCodigo(ok: false, mensagem: erroValidacao);
    }
    try {
      final resp = await _client
          .post(
            Uri.parse(endpoint),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'code': codigo,
              'compiler': compilador,
              'stdin': entrada,
            }),
          )
          .timeout(const Duration(seconds: 30));
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        return ResultadoExecucaoCodigo(
          ok: false,
          mensagem: 'Falha ao executar (HTTP ${resp.statusCode}).',
          compilador: compilador,
        );
      }
      final dados = jsonDecode(resp.body);
      if (dados is! Map) {
        return ResultadoExecucaoCodigo(
          ok: false,
          mensagem: 'Resposta inválida do serviço.',
          compilador: compilador,
        );
      }
      final status = dados['status']?.toString() ?? '';
      final saida = dados['program_output']?.toString() ?? '';
      final erro = dados['program_error']?.toString() ?? '';
      final saidaCompilador = dados['compiler_error']?.toString() ?? '';
      final codigoSaida = int.tryParse(status) ?? 0;
      final erroFinal = erro.isNotEmpty ? erro : saidaCompilador;
      return ResultadoExecucaoCodigo(
        ok: codigoSaida == 0 && erroFinal.trim().isEmpty,
        saida: saida,
        erro: erroFinal,
        codigoSaida: codigoSaida,
        compilador: compilador,
        mensagem: codigoSaida == 0
            ? 'Execução concluída.'
            : 'Execução terminou com código $codigoSaida.',
      );
    } catch (e) {
      return ResultadoExecucaoCodigo(
        ok: false,
        mensagem: 'Erro de rede: $e',
        compilador: compilador,
      );
    }
  }
}
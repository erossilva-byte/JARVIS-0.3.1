import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../core/execucao_codigo.dart';

/// Sandbox local: executa código usando interpretadores/compiladores presentes
/// no aparelho (Python, Node, GCC, Bash, Perl...). Sem rede.
class SandboxLocalService {
  SandboxLocalService({Directory? pastaTemp}) : _pastaTemp = pastaTemp;

  final Directory? _pastaTemp;

  Directory get _pasta =>
      _pastaTemp ?? Directory.systemTemp.createTempSync('jarvis_sandbox_');

  /// Verifica se a linguagem pode rodar localmente.
  bool suportado(String linguagemId) => _comando(linguagemId) != null;

  /// Lista de linguagens suportadas localmente.
  List<String> linguagensSuportadas() =>
      ['python', 'javascript', 'c', 'cpp', 'bash', 'perl']
          .where(suportado)
          .toList();

  List<String>? _comando(String linguagemId) {
    switch (linguagemId) {
      case 'python':
        return ['python3'];
      case 'javascript':
        return ['node'];
      case 'c':
      case 'cpp':
        return ['gcc']; // gcc/g++ decidido depois
      case 'bash':
        return ['bash'];
      case 'perl':
        return ['perl'];
      default:
        return null;
    }
  }

  String _extensao(String linguagemId) {
    switch (linguagemId) {
      case 'python':
        return '.py';
      case 'javascript':
        return '.js';
      case 'c':
        return '.c';
      case 'cpp':
        return '.cpp';
      case 'bash':
        return '.sh';
      case 'perl':
        return '.pl';
      default:
        return '.txt';
    }
  }

  Future<ResultadoExecucaoCodigo> executar({
    required String linguagemId,
    required String codigo,
    String entrada = '',
    Duration timeout = const Duration(seconds: 10),
  }) async {
    final erroValidacao = validarCodigoParaExecucao(codigo);
    if (erroValidacao != null) {
      return ResultadoExecucaoCodigo(ok: false, mensagem: erroValidacao);
    }
    final base = _comando(linguagemId);
    if (base == null) {
      return const ResultadoExecucaoCodigo(
        ok: false,
        mensagem:
            'Esta linguagem não tem interpretador/compilador local disponível.',
      );
    }

    final pasta = _pasta;
    await pasta.create(recursive: true);
    final arquivo = File('${pasta.path}/main${_extensao(linguagemId)}');
    await arquivo.writeAsString(codigo, encoding: utf8, flush: true);

    try {
      if (linguagemId == 'c' || linguagemId == 'cpp') {
        final compilador = linguagemId == 'cpp' ? 'g++' : 'gcc';
        final binario = '${pasta.path}/prog';
        final comp = await Process.run(
          compilador,
          [arquivo.path, '-o', binario],
          workingDirectory: pasta.path,
        ).timeout(timeout);
        if (comp.exitCode != 0) {
          return ResultadoExecucaoCodigo(
            ok: false,
            erro: (comp.stderr.toString().isNotEmpty
                    ? comp.stderr.toString()
                    : comp.stdout.toString())
                .trim(),
            codigoSaida: comp.exitCode,
            mensagem: 'Falha na compilação.',
          );
        }
        final run = await _rodar(binario, [], pasta.path, entrada, timeout);
        return ResultadoExecucaoCodigo(
          ok: run.exitCode == 0,
          saida: run.stdout,
          erro: run.stderr,
          codigoSaida: run.exitCode,
          mensagem: run.exitCode == 0
              ? 'Execução local concluída.'
              : 'Execução local terminou com código ${run.exitCode}.',
        );
      }

      final interpretador = base.first;
      final args = <String>[...base.skip(1), arquivo.path];
      final proc = await _rodar(interpretador, args, pasta.path, entrada, timeout);
      return ResultadoExecucaoCodigo(
        ok: proc.exitCode == 0,
        saida: proc.stdout,
        erro: proc.stderr,
        codigoSaida: proc.exitCode,
        mensagem: proc.exitCode == 0
            ? 'Execução local concluída.'
            : 'Execução local terminou com código ${proc.exitCode}.',
      );
    } on TimeoutException {
      return const ResultadoExecucaoCodigo(
        ok: false,
        mensagem: 'Tempo limite excedido (10 s).',
      );
    } catch (e) {
      return ResultadoExecucaoCodigo(
        ok: false,
        mensagem: 'Não foi possível executar localmente: $e',
      );
    } finally {
      try {
        await pasta.delete(recursive: true);
      } catch (_) {}
    }
  }

  Future<_ResultadoProcesso> _rodar(
    String executavel,
    List<String> args,
    String pasta,
    String entrada,
    Duration timeout,
  ) async {
    final proc = await Process.start(
      executavel,
      args,
      workingDirectory: pasta,
    ).timeout(timeout);
    if (entrada.isNotEmpty) {
      proc.stdin.write(entrada);
    }
    await proc.stdin.close();
    final stdoutBuf = StringBuffer();
    final stderrBuf = StringBuffer();
    final outFut = proc.stdout
        .transform(systemEncoding.decoder)
        .listen(stdoutBuf.write)
        .asFuture();
    final errFut = proc.stderr
        .transform(systemEncoding.decoder)
        .listen(stderrBuf.write)
        .asFuture();
    final code = await proc.exitCode.timeout(timeout);
    await outFut;
    await errFut;
    return _ResultadoProcesso(
      exitCode: code,
      stdout: stdoutBuf.toString(),
      stderr: stderrBuf.toString(),
    );
  }
}

class _ResultadoProcesso {
  const _ResultadoProcesso({
    required this.exitCode,
    required this.stdout,
    required this.stderr,
  });
  final int exitCode;
  final String stdout;
  final String stderr;
}
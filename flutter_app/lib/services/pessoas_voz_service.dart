import 'package:flutter/services.dart';

import 'locutor_service.dart' show CapturaDeFrase;
import '../core/locutor.dart';

/// Retrato local das vozes de pessoas cadastradas no aparelho.
///
/// Só nomes/ids de perfil: o vetor em si nunca passa por este canal.
class EstadoVozDasPessoas {
  const EstadoVozDasPessoas({
    required this.disponivel,
    this.pessoasComVoz = const <String>{},
    this.frasesCadastro = RegraLocutor.frasesCadastro,
    this.motivo = '',
  });

  final bool disponivel;
  final Set<String> pessoasComVoz;
  final int frasesCadastro;
  final String motivo;

  bool temVoz(String pessoaId) => pessoasComVoz.contains(pessoaId);

  factory EstadoVozDasPessoas.fromMap(Map<Object?, Object?> map) {
    final bruto = map['pessoasComVoz'];
    final ids = <String>{};
    if (bruto is List) {
      for (final item in bruto) {
        final id = '${item ?? ''}'.trim();
        if (id.isNotEmpty) ids.add(id);
      }
    }
    return EstadoVozDasPessoas(
      disponivel: map['disponivel'] == true,
      pessoasComVoz: ids,
      frasesCadastro: map['frasesCadastro'] is num
          ? (map['frasesCadastro'] as num).toInt().clamp(1, 10).toInt()
          : RegraLocutor.frasesCadastro,
      motivo: '${map['motivo'] ?? ''}',
    );
  }
}

class ResultadoVozPessoa {
  const ResultadoVozPessoa({required this.ok, this.motivo = '', this.estado});

  final bool ok;
  final String motivo;
  final EstadoVozDasPessoas? estado;
}

/// Contrato para a tela de voz da pessoa rodar com duplo de teste.
abstract interface class PessoasVozGateway {
  Future<EstadoVozDasPessoas> ler();
  Future<CapturaDeFrase> capturarFrase();
  Future<void> cancelarCadastro();
  Future<ResultadoVozPessoa> cadastrar(String pessoaId);
  Future<ResultadoVozPessoa> remover(String pessoaId);
}

/// Canal `com.jarvis.nova/locutor` para a voz opcional de cada pessoa (2C).
///
/// O vetor fica cifrado no lado Kotlin, junto ao do dono; aqui só circulam
/// ids de pessoas e a qualidade da gravação. Canal ausente devolve estado
/// honesto (`disponivel: false`), sem fingir voz cadastrada.
class PessoasVozService implements PessoasVozGateway {
  PessoasVozService({MethodChannel? methods})
      : _methods = methods ?? const MethodChannel('com.jarvis.nova/locutor');

  static const String canal = 'com.jarvis.nova/locutor';

  final MethodChannel _methods;

  EstadoVozDasPessoas _indisponivel(String motivo) => EstadoVozDasPessoas(
        disponivel: false,
        motivo: motivo,
      );

  @override
  Future<EstadoVozDasPessoas> ler() async {
    try {
      final resposta =
          await _methods.invokeMapMethod<Object?, Object?>('estado');
      if (resposta == null) {
        return _indisponivel(
            'O Android não devolveu o estado das vozes das pessoas.');
      }
      return EstadoVozDasPessoas.fromMap(resposta);
    } on MissingPluginException {
      return _indisponivel('Canal de voz indisponível neste aparelho.');
    } on PlatformException catch (erro) {
      return _indisponivel(
          erro.message ?? 'Falha ao ler as vozes das pessoas.');
    }
  }

  @override
  Future<CapturaDeFrase> capturarFrase() async {
    try {
      final resposta =
          await _methods.invokeMapMethod<Object?, Object?>('capturar');
      return CapturaDeFrase.fromMap(resposta);
    } on MissingPluginException {
      return const CapturaDeFrase(
          ok: false, motivo: 'Canal de voz indisponível neste aparelho.');
    } on PlatformException catch (erro) {
      return CapturaDeFrase(
          ok: false, motivo: erro.message ?? 'Falha ao gravar a voz.');
    }
  }

  @override
  Future<void> cancelarCadastro() async {
    try {
      await _methods.invokeMethod<void>('cancelarCadastro');
    } on MissingPluginException {
      // Nada a limpar sem canal.
    } on PlatformException {
      // Nada a limpar.
    }
  }

  @override
  Future<ResultadoVozPessoa> cadastrar(String pessoaId) async {
    final id = pessoaId.trim();
    if (id.isEmpty) {
      return const ResultadoVozPessoa(
          ok: false, motivo: 'Salve a ficha da pessoa antes de cadastrar a voz.');
    }
    try {
      final resposta = await _methods.invokeMapMethod<Object?, Object?>(
          'cadastrarPessoa', {'pessoaId': id});
      if (resposta == null) {
        return const ResultadoVozPessoa(
            ok: false, motivo: 'O Android não devolveu o resultado do cadastro.');
      }
      final estado = EstadoVozDasPessoas.fromMap(resposta);
      return ResultadoVozPessoa(
        ok: resposta['cadastrou'] == true && estado.temVoz(id),
        motivo: '${resposta['motivo'] ?? ''}',
        estado: estado,
      );
    } on MissingPluginException {
      return const ResultadoVozPessoa(
          ok: false, motivo: 'Canal de voz indisponível neste aparelho.');
    } on PlatformException catch (erro) {
      return ResultadoVozPessoa(
          ok: false, motivo: erro.message ?? 'Falha ao cadastrar a voz.');
    }
  }

  @override
  Future<ResultadoVozPessoa> remover(String pessoaId) async {
    final id = pessoaId.trim();
    if (id.isEmpty) {
      return const ResultadoVozPessoa(ok: false, motivo: 'Ficha sem id.');
    }
    try {
      final resposta = await _methods.invokeMapMethod<Object?, Object?>(
          'removerVozPessoa', {'pessoaId': id});
      if (resposta == null) {
        return const ResultadoVozPessoa(
            ok: false, motivo: 'O Android não confirmou a remoção da voz.');
      }
      final estado = EstadoVozDasPessoas.fromMap(resposta);
      return ResultadoVozPessoa(
        ok: resposta['removeu'] == true && !estado.temVoz(id),
        motivo: '',
        estado: estado,
      );
    } on MissingPluginException {
      return const ResultadoVozPessoa(
          ok: false, motivo: 'Canal de voz indisponível neste aparelho.');
    } on PlatformException catch (erro) {
      return ResultadoVozPessoa(
          ok: false, motivo: erro.message ?? 'Falha ao remover a voz.');
    }
  }
}

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/locutor.dart';

/// Retrato do locutor devolvido pelo Android (ou o padrão honesto quando o
/// canal não existe).
class LocutorEstado {
  const LocutorEstado({
    required this.disponivel,
    required this.temPerfil,
    this.ligado = false,
    this.limiar = RegraLocutor.limiarPadrao,
    this.limiarMinimo = RegraLocutor.limiarMinimo,
    this.limiarMaximo = RegraLocutor.limiarMaximo,
    this.margemMinima = RegraLocutor.margemMinima,
    this.frasesCadastro = RegraLocutor.frasesCadastro,
    this.frasesCapturadas = 0,
    this.modelo = RegraLocutor.modeloNome,
    this.modeloSha256 = RegraLocutor.modeloSha256,
    this.motivo = '',
    this.ultimoResultado,
    this.ultimaSimilaridade,
  });

  final bool disponivel;
  final bool temPerfil;
  final bool ligado;
  final double limiar;
  final double limiarMinimo;
  final double limiarMaximo;
  final double margemMinima;
  final int frasesCadastro;
  final int frasesCapturadas;
  final String modelo;
  final String modeloSha256;
  final String motivo;
  final ResultadoLocutor? ultimoResultado;
  final double? ultimaSimilaridade;

  bool get pronto => disponivel && temPerfil;

  factory LocutorEstado.fromMap(Map<Object?, Object?> map) {
    double numero(Object? valor, double padrao) =>
        valor is num && !valor.isNaN ? valor.toDouble() : padrao;
    return LocutorEstado(
      disponivel: map['disponivel'] == true,
      temPerfil: map['temPerfil'] == true,
      ligado: map['ligado'] == true,
      limiar: RegraLocutor.seguroLimiar(
          numero(map['limiar'], RegraLocutor.limiarPadrao)),
      limiarMinimo:
          numero(map['limiarMinimo'], RegraLocutor.limiarMinimo),
      limiarMaximo:
          numero(map['limiarMaximo'], RegraLocutor.limiarMaximo),
      margemMinima:
          numero(map['margemMinima'], RegraLocutor.margemMinima),
      frasesCadastro: map['frasesCadastro'] is num
          ? (map['frasesCadastro'] as num).toInt()
          : RegraLocutor.frasesCadastro,
      frasesCapturadas: map['frasesCapturadas'] is num
          ? (map['frasesCapturadas'] as num).toInt()
          : 0,
      modelo: '${map['modelo'] ?? RegraLocutor.modeloNome}',
      modeloSha256: '${map['modeloSha256'] ?? RegraLocutor.modeloSha256}',
      motivo: '${map['motivo'] ?? ''}',
      ultimoResultado: resultadoDeNome('${map['resultado'] ?? ''}'),
      ultimaSimilaridade: map['similaridade'] is num
          ? (map['similaridade'] as num).toDouble()
          : null,
    );
  }

  LocutorEstado copiarCom({
    bool? ligado,
    double? limiar,
    bool? temPerfil,
    String? motivo,
    ResultadoLocutor? ultimoResultado,
    double? ultimaSimilaridade,
  }) =>
      LocutorEstado(
        disponivel: disponivel,
        temPerfil: temPerfil ?? this.temPerfil,
        ligado: ligado ?? this.ligado,
        limiar: limiar ?? this.limiar,
        limiarMinimo: limiarMinimo,
        limiarMaximo: limiarMaximo,
        margemMinima: margemMinima,
        frasesCadastro: frasesCadastro,
        frasesCapturadas: frasesCapturadas,
        modelo: modelo,
        modeloSha256: modeloSha256,
        motivo: motivo ?? this.motivo,
        ultimoResultado: ultimoResultado ?? this.ultimoResultado,
        ultimaSimilaridade: ultimaSimilaridade ?? this.ultimaSimilaridade,
      );
}

ResultadoLocutor? resultadoDeNome(String nome) {
  switch (nome.trim().toLowerCase()) {
    case 'compativel':
    case 'compatível':
      return ResultadoLocutor.compativel;
    case 'diferente':
      return ResultadoLocutor.diferente;
    case 'inconclusivo':
      return ResultadoLocutor.inconclusivo;
    case 'desligado':
      return ResultadoLocutor.desligado;
    default:
      return null;
  }
}

class CapturaDeFrase {
  const CapturaDeFrase({
    required this.ok,
    this.rms = 0,
    this.duracaoMs = 0,
    this.frases = 0,
    this.motivo = '',
  });

  final bool ok;
  final double rms;
  final int duracaoMs;
  final int frases;
  final String motivo;

  factory CapturaDeFrase.fromMap(Object? dados) {
    if (dados is! Map) {
      return const CapturaDeFrase(
          ok: false, motivo: 'O Android não devolveu a qualidade da gravação.');
    }
    return CapturaDeFrase(
      ok: dados['ok'] == true,
      rms: dados['rms'] is num ? (dados['rms'] as num).toDouble() : 0,
      duracaoMs:
          dados['duracaoMs'] is num ? (dados['duracaoMs'] as num).toInt() : 0,
      frases: dados['frases'] is num ? (dados['frases'] as num).toInt() : 0,
      motivo: '${dados['motivo'] ?? ''}',
    );
  }
}

class TesteDeLocutor {
  const TesteDeLocutor({
    required this.resultado,
    required this.estado,
    this.similaridade,
    this.motivo = '',
  });

  final ResultadoLocutor resultado;
  final LocutorEstado estado;
  final double? similaridade;
  final String motivo;
}

/// Contrato para a tela "Minha voz" rodar com duplo de teste.
abstract interface class LocutorGateway {
  Future<LocutorEstado> ler();
  Future<LocutorEstado> definirLigado(bool ligado);
  Future<LocutorEstado> definirLimiar(double limiar);
  Future<CapturaDeFrase> capturarFrase();
  Future<void> cancelarCadastro();
  Future<LocutorEstado> cadastrar();
  Future<LocutorEstado> esquecer();
  Future<TesteDeLocutor> testar();
}

/// Canal `com.jarvis.nova/locutor` e preferências locais do locutor.
///
/// As preferências `jarvis.locutor.ligado` e `jarvis.locutor.limiar` ficam no
/// Flutter; o Android lê o interruptor em `flutter.jarvis.locutor.ligado` e
/// guarda o limiar no próprio arquivo nativo. O vetor **não** passa por aqui:
/// ele fica cifrado no lado Kotlin, fora do backup do Flutter.
class LocutorService implements LocutorGateway {
  LocutorService({MethodChannel? methods, Future<SharedPreferences> Function()? prefs})
      : _methods = methods ?? const MethodChannel('com.jarvis.nova/locutor'),
        _prefs = prefs ?? SharedPreferences.getInstance;

  static const String chaveLigado = 'jarvis.locutor.ligado';
  static const String chaveLimiar = 'jarvis.locutor.limiar';
  static const String canal = 'com.jarvis.nova/locutor';

  final MethodChannel _methods;
  final Future<SharedPreferences> Function() _prefs;

  Future<bool> _ligadoSalvo() async {
    try {
      final prefs = await _prefs();
      return prefs.getBool(chaveLigado) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<double> _limiarSalvo() async {
    try {
      final prefs = await _prefs();
      final valor = prefs.getDouble(chaveLimiar);
      return valor == null
          ? RegraLocutor.limiarPadrao
          : RegraLocutor.seguroLimiar(valor);
    } catch (_) {
      return RegraLocutor.limiarPadrao;
    }
  }

  LocutorEstado _indisponivel({required bool ligado, required double limiar}) =>
      LocutorEstado(
        disponivel: false,
        temPerfil: false,
        ligado: ligado,
        limiar: limiar,
        motivo: 'Reconhecimento de locutor indisponível neste aparelho: o '
            'canal nativo não respondeu.',
      );

  @override
  Future<LocutorEstado> ler() async {
    final ligado = await _ligadoSalvo();
    final limiarSalvo = await _limiarSalvo();
    try {
      final resposta = await _methods.invokeMapMethod<Object?, Object?>('estado');
      if (resposta == null) {
        return _indisponivel(ligado: ligado, limiar: limiarSalvo);
      }
      final estado = LocutorEstado.fromMap(resposta);
      return estado.copiarCom(ligado: ligado);
    } on MissingPluginException {
      return _indisponivel(ligado: ligado, limiar: limiarSalvo);
    } on PlatformException catch (erro) {
      return _indisponivel(ligado: ligado, limiar: limiarSalvo).copiarCom(
          motivo: erro.message ??
              'O Android não respondeu sobre o reconhecimento de locutor.');
    }
  }

  @override
  Future<LocutorEstado> definirLigado(bool ligado) async {
    try {
      final prefs = await _prefs();
      await prefs.setBool(chaveLigado, ligado);
    } catch (_) {
      // Sem preferência, a tela ainda mostra o estado que veio do Android.
    }
    final estado = await ler();
    return estado.copiarCom(ligado: ligado);
  }

  @override
  Future<LocutorEstado> definirLimiar(double limiar) async {
    final alvo = limiar.isNaN
        ? RegraLocutor.limiarPadrao
        : RegraLocutor.seguroLimiar(limiar);
    try {
      final prefs = await _prefs();
      await prefs.setDouble(chaveLimiar, alvo);
    } catch (_) {
      // O valor também vai pelo canal; o Android é a fonte do limiar em uso.
    }
    try {
      final resposta = await _methods
          .invokeMapMethod<Object?, Object?>('definirLimiar', {'valor': alvo});
      if (resposta != null) {
        final estado = LocutorEstado.fromMap(resposta);
        return estado.copiarCom(ligado: await _ligadoSalvo());
      }
    } on MissingPluginException {
      // Canal ausente: fica só a preferência local, sem fingir canal ativo.
    } on PlatformException {
      // Mantém o estado anterior abaixo.
    }
    final atual = await ler();
    return atual.copiarCom(limiar: alvo);
  }

  @override
  Future<CapturaDeFrase> capturarFrase() async {
    try {
      final resposta =
          await _methods.invokeMapMethod<Object?, Object?>('capturar');
      return CapturaDeFrase.fromMap(resposta);
    } on MissingPluginException {
      return const CapturaDeFrase(
          ok: false, motivo: 'Canal do locutor indisponível neste aparelho.');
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
  Future<LocutorEstado> cadastrar() async {
    try {
      final resposta =
          await _methods.invokeMapMethod<Object?, Object?>('cadastrar');
      if (resposta == null) {
        return (await ler()).copiarCom(
            temPerfil: false, motivo: 'O Android não devolveu o estado do cadastro.');
      }
      final estado = LocutorEstado.fromMap(resposta);
      return estado.copiarCom(ligado: await _ligadoSalvo());
    } on MissingPluginException {
      return (await ler()).copiarCom(
          temPerfil: false, motivo: 'Canal do locutor indisponível neste aparelho.');
    } on PlatformException catch (erro) {
      return (await ler()).copiarCom(
          motivo: erro.message ?? 'Não foi possível cadastrar a voz.');
    }
  }

  @override
  Future<LocutorEstado> esquecer() async {
    try {
      final resposta =
          await _methods.invokeMapMethod<Object?, Object?>('esquecer');
      if (resposta != null) {
        final estado = LocutorEstado.fromMap(resposta);
        return estado.copiarCom(temPerfil: false, ligado: await _ligadoSalvo());
      }
    } on MissingPluginException {
      // Sem canal, o perfil nativo não existe.
    } on PlatformException {
      // Trata como não esquecido abaixo.
    }
    final atual = await ler();
    return atual.copiarCom(temPerfil: false, motivo: 'Vetor apagado do aparelho.');
  }

  @override
  Future<TesteDeLocutor> testar() async {
    try {
      final resposta =
          await _methods.invokeMapMethod<Object?, Object?>('testar');
      if (resposta != null) {
        final estado = LocutorEstado.fromMap(resposta);
        final resultado = resultadoDeNome('${resposta['resultado'] ?? ''}') ??
            ResultadoLocutor.inconclusivo;
        return TesteDeLocutor(
          resultado: resultado,
          estado: estado.copiarCom(ligado: await _ligadoSalvo()),
          similaridade: resposta['similaridade'] is num
              ? (resposta['similaridade'] as num).toDouble()
              : null,
          motivo: '${resposta['motivo'] ?? ''}',
        );
      }
    } on MissingPluginException {
      return TesteDeLocutor(
        resultado: ResultadoLocutor.inconclusivo,
        estado: await ler(),
        motivo: 'Canal do locutor indisponível neste aparelho.',
      );
    } on PlatformException catch (erro) {
      return TesteDeLocutor(
        resultado: ResultadoLocutor.inconclusivo,
        estado: await ler(),
        motivo: erro.message ?? 'Falha no teste de locutor.',
      );
    }
    return TesteDeLocutor(
      resultado: ResultadoLocutor.inconclusivo,
      estado: await ler(),
      motivo: 'O Android não devolveu o resultado do teste.',
    );
  }
}

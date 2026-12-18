import 'package:flutter/services.dart';

import '../core/entrada_audio.dart';

/// O que o Android respondeu sobre as entradas de áudio.
class MapaEntradaAudio {
  const MapaEntradaAudio({
    required this.preferida,
    required this.disponiveis,
    this.detalhe = '',
  });

  /// `auto` ou o nome de uma entrada (`aparelho`, `fone`, `bluetooth`).
  final String preferida;

  final List<EntradaDisponivel> disponiveis;

  /// Explicação quando a leitura falhou; vazia quando deu certo.
  final String detalhe;

  /// A entrada em uso agora, pela regra do núcleo.
  EntradaDeAudio? get emUso =>
      RoteadorDeEntrada.resolver(preferida: preferida, disponiveis: disponiveis);

  static MapaEntradaAudio? deMapa(Object? dados) {
    if (dados is! Map) return null;
    return MapaEntradaAudio(
      preferida: '${dados['preferida'] ?? RoteadorDeEntrada.automatico}',
      disponiveis: RoteadorDeEntrada.lerDispositivos(dados['disponiveis']),
      detalhe: '${dados['detalhe'] ?? ''}',
    );
  }
}

/// Contrato para a tela poder testar sem a ponte Android.
abstract interface class EntradaAudioGateway {
  Future<MapaEntradaAudio?> ler();

  /// Grava a escolha e devolve o estado já com o detector religado.
  Future<MapaEntradaAudio?> escolher(String tipo);
}

/// Lê e troca o microfone pelo canal do detector (o mesmo serviço que escuta).
class EntradaAudioService implements EntradaAudioGateway {
  EntradaAudioService({MethodChannel? methods})
      : _methods = methods ?? const MethodChannel('com.jarvis.nova/kws');

  final MethodChannel _methods;

  @override
  Future<MapaEntradaAudio?> ler() => _chamar('entradaAudio');

  @override
  Future<MapaEntradaAudio?> escolher(String tipo) {
    final valor = tipo.trim().isEmpty ? RoteadorDeEntrada.automatico : tipo.trim();
    return _chamar('escolherEntrada', {'tipo': valor});
  }

  Future<MapaEntradaAudio?> _chamar(String metodo,
      [Map<String, Object?>? argumentos]) async {
    try {
      final resposta =
          await _methods.invokeMapMethod<Object?, Object?>(metodo, argumentos);
      return MapaEntradaAudio.deMapa(resposta);
    } on MissingPluginException {
      return null;
    } on PlatformException catch (erro) {
      return MapaEntradaAudio(
        preferida: RoteadorDeEntrada.automatico,
        disponiveis: const [],
        detalhe: erro.message ?? 'O Android não respondeu sobre as entradas de áudio.',
      );
    }
  }
}

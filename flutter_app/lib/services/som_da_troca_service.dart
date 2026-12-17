import 'package:flutter/services.dart';

import '../core/sons_da_troca.dart';
import '../core/troca_persona.dart';

/// Toca os sons do takeover no Android.
///
/// Os arquivos ficam em `assets/sons/` e são empacotados no APK; o Android
/// copia para o cache e toca um depois do outro. Fora do Android (teste,
/// desktop) devolve 0 e nada toca: o takeover segue sem som, sem erro.
class SomDaTrocaService {
  const SomDaTrocaService({MethodChannel? channel})
      : _canal = channel ?? const MethodChannel('com.jarvis.nova/som');

  final MethodChannel _canal;

  /// Toca os sons disponíveis do plano; devolve quantos foram enfileirados.
  Future<int> tocar(PlanoDeTroca plano) async {
    final arquivos = SonsDaTroca.emOrdem(plano);
    if (arquivos.isEmpty) return 0;
    try {
      return await _canal.invokeMethod<int>(
              'tocarTroca', {'arquivos': arquivos}) ??
          0;
    } on MissingPluginException {
      return 0;
    } on PlatformException {
      return 0;
    }
  }

  /// Para o som em andamento (botão pular ou tela fechada).
  Future<void> parar() async {
    try {
      await _canal.invokeMethod<void>('pararTroca');
    } on MissingPluginException {
      // Sem canal Android: nada tocando.
    } on PlatformException {
      // O Android já parou ou nunca começou.
    }
  }
}

import 'package:flutter/services.dart';

import '../core/ocr_local.dart';

/// Ponte com o Android para OCR local (ML Kit ou equivalente).
class OcrService {
  OcrService({MethodChannel? canal}) : _canal = canal ?? const MethodChannel('com.jarvis.nova/ocr');

  final MethodChannel _canal;

  static const indisponivel =
      'O OCR local não está disponível neste aparelho.';

  Future<ResultadoOcr> lerImagem(String caminho) async {
    try {
      final resposta = await _canal.invokeMapMethod<Object?, Object?>(
          'lerImagem', <String, Object?>{'caminho': caminho});
      final r = ResultadoOcr.deMapa(resposta);
      return r ?? const ResultadoOcr();
    } on MissingPluginException {
      throw OcrIndisponivel(indisponivel);
    } on PlatformException catch (e) {
      throw OcrIndisponivel(e.message?.trim().isNotEmpty == true ? e.message! : indisponivel);
    } catch (_) {
      throw OcrIndisponivel(indisponivel);
    }
  }

  Future<ResultadoOcr> lerTela() async {
    try {
      final resposta = await _canal.invokeMapMethod<Object?, Object?>('lerTela', const {});
      final r = ResultadoOcr.deMapa(resposta);
      return r ?? const ResultadoOcr();
    } on MissingPluginException {
      throw OcrIndisponivel(indisponivel);
    } on PlatformException catch (e) {
      throw OcrIndisponivel(e.message?.trim().isNotEmpty == true ? e.message! : indisponivel);
    } catch (_) {
      throw OcrIndisponivel(indisponivel);
    }
  }
}

class OcrIndisponivel implements Exception {
  const OcrIndisponivel(this.mensagem);
  final String mensagem;
  @override
  String toString() => mensagem;
}
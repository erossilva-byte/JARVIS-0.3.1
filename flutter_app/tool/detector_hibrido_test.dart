// Teste puro do detector híbrido (Fase 3).
// Rodar: /tmp/dart-sdk/bin/dart --packages=/tmp/dartpkg/package_config.json --enable-asserts tool/detector_hibrido_test.dart
import '../lib/core/detector_hibrido.dart';
import '../lib/core/grafias_ultron.dart';

void main() {
  var erros = 0;
  void check(bool cond, String msg) {
    if (!cond) {
      erros++;
      print('FALHA: $msg');
    }
  }

  // KWS forte sozinho acorda.
  check(DetectorHibrido.porKws(0.9) == ResultadoDetector.acordar,
      'KWS forte acorda');
  check(DetectorHibrido.porKws(0.3) == ResultadoDetector.ignorar,
      'KWS fraco ignora');
  check(DetectorHibrido.porKws(0.6) == ResultadoDetector.confirmarComAsr,
      'KWS médio pede ASR');

  // NaN/infinito ignoram.
  check(DetectorHibrido.porKws(double.nan) == ResultadoDetector.ignorar,
      'NaN ignora');
  check(DetectorHibrido.porKws(double.infinity) == ResultadoDetector.ignorar,
      'infinito ignora');

  // Combinação: ASR confirma grafia → acorda.
  check(
      DetectorHibrido.combinar(
              confiancaKws: 0.6, grafiaAsr: 'ultron') ==
          ResultadoDetector.acordar,
      'ASR confirma grafia → acorda');
  check(
      DetectorHibrido.combinar(
              confiancaKws: 0.6, grafiaAsr: 'jarvis') ==
          ResultadoDetector.ignorar,
      'ASR diz jarvis → ignora');
  check(
      DetectorHibrido.combinar(
              confiancaKws: 0.6, grafiaAsr: null) ==
          ResultadoDetector.ignorar,
      'ASR nulo → ignora');

  // KWS forte ignora ASR.
  check(
      DetectorHibrido.combinar(
              confiancaKws: 0.9, grafiaAsr: 'jarvis') ==
          ResultadoDetector.acordar,
      'KWS forte acorda mesmo com ASR discordante');

  // Resumo não vazio.
  check(DetectorHibrido.resumo(ResultadoDetector.acordar).isNotEmpty,
      'resumo não vazio');

  if (erros == 0) {
    print('OK: detector_hibrido — KWS, ASR, combinação (Fase 3).');
  } else {
    print('FALHOU: $erros problema(s).');
  }
}

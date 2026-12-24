// Teste puro do locutor Fase 3 (qualidade, piso, fallback PIN).
// Rodar: /tmp/dart-sdk/bin/dart --packages=/tmp/dartpkg/package_config.json --enable-asserts tool/locutor_fase3_test.dart
import '../lib/core/locutor_fase3.dart';

void main() {
  var erros = 0;
  void check(bool cond, String msg) {
    if (!cond) {
      erros++;
      print('FALHA: $msg');
    }
  }

  // Qualidade de áudio.
  check(LocutorFase3.audioQualidadeOk(duracaoMs: 1000, energiaRms: 0.05),
      'áudio bom aceito');
  check(!LocutorFase3.audioQualidadeOk(duracaoMs: 500, energiaRms: 0.05),
      'duração curta rejeitada');
  check(!LocutorFase3.audioQualidadeOk(duracaoMs: 1000, energiaRms: 0.001),
      'energia baixa rejeitada');
  check(!LocutorFase3.audioQualidadeOk(duracaoMs: 1000, energiaRms: double.nan),
      'NaN rejeitado');

  // Piso do limiar.
  check(LocutorFase3.limiarFinal(0.30) >= LocutorFase3.limiarPiso,
      'piso respeitado');
  check(LocutorFase3.limiarFinal(0.70) >= 0.70,
      'limiar alto preservado');

  // Decisão final.
  check(
      LocutorFase3.decidir(audioOk: true, similaridade: 0.9) ==
          ResultadoLocutorFinal.compativel,
      'voz compatível acorda');
  check(
      LocutorFase3.decidir(audioOk: false, similaridade: 0.9) ==
          ResultadoLocutorFinal.inconclusivoPedirPin,
      'áudio ruim pede PIN');
  check(
      LocutorFase3.decidir(audioOk: true, similaridade: 0.1) ==
          ResultadoLocutorFinal.inconclusivoPedirPin,
      'voz diferente pede PIN');
  check(
      LocutorFase3.decidir(audioOk: true, similaridade: null) ==
          ResultadoLocutorFinal.inconclusivoPedirPin,
      'sem similaridade pede PIN');

  // Texto de fallback.
  check(LocutorFase3.textoFallbackPin.contains('PIN'),
      'fallback menciona PIN');

  if (erros == 0) {
    print('OK: locutor_fase3 — qualidade, piso e fallback PIN (Fase 3).');
  } else {
    print('FALHOU: $erros problema(s).');
  }
}

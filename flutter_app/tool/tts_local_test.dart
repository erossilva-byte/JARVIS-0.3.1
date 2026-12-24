// Teste puro do TTS local (Fase 3).
// Rodar: /tmp/dart-sdk/bin/dart --packages=/tmp/dartpkg/package_config.json --enable-asserts tool/tts_local_test.dart
import '../lib/core/tts_local.dart';

void main() {
  var erros = 0;
  void check(bool cond, String msg) {
    if (!cond) {
      erros++;
      print('FALHA: $msg');
    }
  }

  // Catálogo: modelo pendente (honesto).
  check(CatalogoTtsLocal.modelo.idioma == 'pt-BR', 'modelo é pt-BR');
  check(CatalogoTtsLocal.modelo.disponivel == false,
      'modelo pendente (disponível false)');
  check(CatalogoTtsLocal.chaveDisponivel == 'jarvis.tts.local.disponivel',
      'chave disponível');
  check(CatalogoTtsLocal.chaveModelo == 'jarvis.tts.local.modelo',
      'chave modelo');

  // Perfis: JARVIS mais grave/lento, ULTRON seco/rápido.
  check(CatalogoTtsLocal.taxaDe(PerfilTts.jarvis) <
          CatalogoTtsLocal.taxaDe(PerfilTts.ultron),
      'JARVIS mais lento que ULTRON');
  check(CatalogoTtsLocal.pitchDe(PerfilTts.jarvis) <
          CatalogoTtsLocal.pitchDe(PerfilTts.ultron),
      'JARVIS mais grave que ULTRON');

  // Ordem de fala.
  final comTudo = OrdemFala.ordem(
      cacheExternoDisponivel: true, ttsLocalDisponivel: true);
  check(comTudo.length == 3, 'três fontes com tudo disponível');
  check(comTudo.first == FonteFala.cacheExterno,
      'cache externo primeiro');
  check(comTudo[1] == FonteFala.ttsLocal, 'TTS local segundo');
  check(comTudo.last == FonteFala.ttsAparelho, 'TTS aparelho último');

  final soLocal = OrdemFala.ordem(
      cacheExternoDisponivel: false, ttsLocalDisponivel: true);
  check(soLocal.length == 2, 'duas fontes sem cache externo');
  check(soLocal.first == FonteFala.ttsLocal, 'TTS local primeiro sem cache');

  final soAparelho = OrdemFala.ordem(
      cacheExternoDisponivel: false, ttsLocalDisponivel: false);
  check(soAparelho.length == 1, 'só TTS aparelho');
  check(soAparelho.first == FonteFala.ttsAparelho,
      'TTS aparelho quando nada mais');

  // Nunca troca no meio.
  check(OrdemFala.podeTrocarNoMeio(FonteFala.ttsLocal, FonteFala.ttsAparelho) ==
          false,
      'não troca no meio da resposta');
  check(OrdemFala.avisoTtsAparelho().isNotEmpty,
      'aviso TTS aparelho não vazio');

  if (erros == 0) {
    print('OK: tts_local — perfis, ordem de fala, cache e fallback (Fase 3).');
  } else {
    print('FALHOU: $erros problema(s).');
  }
}

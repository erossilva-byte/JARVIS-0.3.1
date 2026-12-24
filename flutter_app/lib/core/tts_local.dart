/// TTS neural local — Fase 3 do roteiro (voz sempre igual, mesmo offline).
///
/// Até a Fase 2 a voz dependia do motor do aparelho ou de nuvem (Fish Audio).
/// A Fase 3 adiciona um motor de síntese neural embutido (sherpa-onnx TTS +
/// modelo pt-BR) como voz oficial, com ordem de fallback clara e cache de
/// frases. Dart puro: o Kotlin implementa a síntese real.
library;

/// Perfis de voz fixos por persona.
enum PerfilTts { jarvis, ultron }

/// Ordem de tentativa de fala (um canal só, nunca troca no meio da resposta).
enum FonteFala {
  /// MP3 da voz externa (Fish Audio), só com internet e escolha do usuário.
  cacheExterno,
  /// Síntese neural embutida (sherpa-onnx TTS pt-BR).
  ttsLocal,
  /// Motor de TTS do aparelho (último recurso, com aviso de mudança).
  ttsAparelho,
}

class TtsLocalInfo {
  const TtsLocalInfo({
    required this.disponivel,
    required this.nomeArquivo,
    required this.sha256Esperado,
    required this.tamanhoEsperado,
    required this.idioma,
  });

  final bool disponivel;
  final String nomeArquivo;
  final String sha256Esperado;
  final int tamanhoEsperado;
  final String idioma;

  bool get temSha256 => sha256Esperado.length == 64;
}

class CatalogoTtsLocal {
  const CatalogoTtsLocal._();

  static const TtsLocalInfo modelo = TtsLocalInfo(
    disponivel: false, // pendente de publicação do modelo
    nomeArquivo: 'tts-ptbr-v1',
    sha256Esperado: '',
    tamanhoEsperado: 0,
    idioma: 'pt-BR',
  );

  static const String chaveDisponivel = 'jarvis.tts.local.disponivel';
  static const String chaveModelo = 'jarvis.tts.local.modelo';

  /// Taxa de fala por perfil (0.0–2.0). JARVIS mais grave/lento, ULTRON seco/rápido.
  static double taxaDe(PerfilTts perfil) =>
      perfil == PerfilTts.jarvis ? 0.95 : 1.15;

  /// Pitch por perfil.
  static double pitchDe(PerfilTts perfil) =>
      perfil == PerfilTts.jarvis ? 0.9 : 1.05;
}

/// Regra pura da ordem de fala.
class OrdemFala {
  const OrdemFala._();

  /// Ordem de tentativa, da mais preferida à menos.
  static List<FonteFala> ordem({
    required bool cacheExternoDisponivel,
    required bool ttsLocalDisponivel,
  }) {
    final saida = <FonteFala>[];
    if (cacheExternoDisponivel) saida.add(FonteFala.cacheExterno);
    if (ttsLocalDisponivel) saida.add(FonteFala.ttsLocal);
    saida.add(FonteFala.ttsAparelho);
    return saida;
  }

  /// Aviso quando cai para o TTS do aparelho.
  static String avisoTtsAparelho() =>
      'A voz local não está disponível neste aparelho. Usando a voz do sistema; '
      'o timbre pode mudar. Baixe o modelo de voz em Ajustes ▸ Voz.';

  /// Nunca troca de voz no meio da mesma resposta.
  static bool podeTrocarNoMeio(FonteFala atual, FonteFala proxima) => false;
}

/// Reconhecimento de locutor — Fase 2, bloco 2B.
///
/// Espelha a regra do Kotlin (`JarvisLocutor`): limiar, faixa segura, margem,
/// cosseno normalizado e os textos de consentimento e "esquecer". A verificação
/// **não é autenticação**: devolve compatível, diferente ou inconclusivo.
/// Erro, vetor vazio ou margem curta nunca acordam o assistente.
///
/// O modelo de impressão de voz fica no aparelho e o vetor é cifrado no próprio
/// Android. Nada sai do aparelho. Dart puro, testável sem emulador.
library;

enum ResultadoLocutor { compativel, diferente, inconclusivo, desligado }

class RegraLocutor {
  const RegraLocutor._();

  /// Modelo ONNX empacotado no APK (Apache-2.0). O mesmo nome e SHA-256 ficam
  /// em `JarvisLocutor.kt` e em `tools/baixar_modelo_locutor.py`.
  static const String modeloNome =
      '3dspeaker_speech_campplus_sv_zh_en_16k-common_advanced.onnx';
  static const String modeloSha256 =
      '53cab20ba8f2eb2f6e2d89ecc18e88ef3222169b61b4419cbc13666744a4574b';
  static const String modeloLicenca = 'Apache-2.0';

  /// Limiar padrão do cosseno entre a voz e o perfil guardado.
  static const double limiarPadrao = 0.62;
  static const double limiarMinimo = 0.35;
  static const double limiarMaximo = 0.90;
  static const double passoLimiar = 0.02;

  /// Banda de dúvida ao redor do limiar: dentro dela o resultado é
  /// inconclusivo e o assistente não acorda.
  static const double margemMinima = 0.08;

  /// Frases gravadas no cadastro.
  static const int frasesCadastro = 3;
  static const int duracaoFraseMs = 2500;
  static const int taxa = 16000;

  static const String consentimento =
      'Autorizo o JARVIS a guardar no aparelho uma impressão numérica da minha '
      'voz, cifrada, para tentar reconhecer quando sou eu falando. Posso '
      'apagar isso quando quiser em “Esquecer minha voz”.';

  static const String avisoNaoAutenticacao =
      'Reconhecimento de locutor não é autenticação: é uma comparação de voz '
      'com margem de dúvida. Em dúvida, o JARVIS não acorda.';

  static const String textoEsquecer =
      'Esquecer minha voz apaga o vetor guardado no aparelho. O detector volta '
      'a aceitar qualquer voz.';

  static const String textoLigado =
      'Com o locutor ligado e uma voz cadastrada, o JARVIS só acorda quando o '
      'trecho do disparo combina com a voz guardada.';

  static const String textoDesligado =
      'Locutor desligado: o JARVIS aceita a palavra de ativação falada por '
      'qualquer voz, como antes.';

  /// Limiar dentro da faixa segura; valor ausente ou inválido vai ao padrão.
  static double seguroLimiar(double valor) {
    if (valor.isNaN) return limiarPadrao;
    if (valor < limiarMinimo) return limiarMinimo;
    if (valor > limiarMaximo) return limiarMaximo;
    return valor;
  }

  /// Arredonda para o passo do controle (0,02), dentro da faixa.
  static double limiarComPasso(double valor) {
    final s = seguroLimiar(valor);
    final passos = ((s - limiarMinimo) / passoLimiar).round();
    return seguroLimiar(limiarMinimo + passos * passoLimiar);
  }

  /// Cosseno normalizado entre dois vetores. Vetor nulo, vazio, com norma zero
  /// ou de tamanhos diferentes devolve `null` (sem prova para decidir).
  static double? cosseno(List<double> a, List<double> b) {
    if (a.isEmpty || a.length != b.length) return null;
    var produto = 0.0;
    var normaA = 0.0;
    var normaB = 0.0;
    for (var i = 0; i < a.length; i++) {
      final x = a[i];
      final y = b[i];
      if (x.isNaN || y.isNaN || x.isInfinite || y.isInfinite) return null;
      produto += x * y;
      normaA += x * x;
      normaB += y * y;
    }
    if (normaA <= 1e-12 || normaB <= 1e-12) return null;
    final valor = produto / (_raiz(normaA) * _raiz(normaB));
    if (valor.isNaN) return null;
    if (valor > 1.0) return 1.0;
    if (valor < -1.0) return -1.0;
    return valor;
  }

  static double _raiz(double valor) {
    // sqrt por Newton: evita importar dart:math só por uma raiz.
    if (valor <= 0) return 0;
    var x = valor;
    for (var i = 0; i < 60; i++) {
      final proximo = 0.5 * (x + valor / x);
      if ((proximo - x).abs() < 1e-15) return proximo;
      x = proximo;
    }
    return x;
  }

  /// Decisão pela margem:
  /// - similaridade ≥ limiar → compatível;
  /// - similaridade ≤ limiar − margem → diferente;
  /// - entre os dois → inconclusivo.
  /// Sem similaridade válida → inconclusivo (fechado por padrão).
  static ResultadoLocutor decidir(
    double? similaridade, {
    double limiar = limiarPadrao,
    double margem = margemMinima,
  }) {
    if (similaridade == null || similaridade.isNaN) {
      return ResultadoLocutor.inconclusivo;
    }
    final seguro = seguroLimiar(limiar);
    final banda = margem.isNaN || margem < 0 ? margemMinima : margem;
    if (similaridade >= seguro) return ResultadoLocutor.compativel;
    if (similaridade <= seguro - banda) return ResultadoLocutor.diferente;
    return ResultadoLocutor.inconclusivo;
  }

  static String nome(ResultadoLocutor resultado) {
    switch (resultado) {
      case ResultadoLocutor.compativel:
        return 'compatível';
      case ResultadoLocutor.diferente:
        return 'diferente';
      case ResultadoLocutor.inconclusivo:
        return 'inconclusivo';
      case ResultadoLocutor.desligado:
        return 'desligado';
    }
  }

  /// Frase para a tela com o resultado e, quando houver, a similaridade.
  static String descricaoResultado(
    ResultadoLocutor resultado, {
    double? similaridade,
    double limiar = limiarPadrao,
  }) {
    final valor = similaridade == null || similaridade.isNaN
        ? ''
        : ' Similaridade ${similaridade.toStringAsFixed(2)} '
            '(limiar ${seguroLimiar(limiar).toStringAsFixed(2)}).';
    switch (resultado) {
      case ResultadoLocutor.compativel:
        return 'Voz compatível com a cadastrada. O JARVIS pode acordar.$valor';
      case ResultadoLocutor.diferente:
        return 'Voz diferente da cadastrada; o disparo não acorda.$valor';
      case ResultadoLocutor.inconclusivo:
        return 'Margem curta: não deu para confirmar a voz; o disparo não '
            'acorda.$valor';
      case ResultadoLocutor.desligado:
        return 'Locutor desligado ou sem voz cadastrada; nada foi filtrado.$valor';
    }
  }

  static String textoEstado({
    required bool disponivel,
    required bool temPerfil,
    required bool ligado,
    String motivo = '',
  }) {
    if (!disponivel) {
      return motivo.trim().isEmpty
          ? 'Reconhecimento de locutor indisponível neste aparelho.'
          : 'Reconhecimento de locutor indisponível: $motivo';
    }
    if (!ligado) return textoDesligado;
    if (!temPerfil) {
      return 'Locutor ligado, mas ainda sem voz cadastrada. O detector aceita '
          'qualquer voz até você cadastrar “Minha voz”.';
    }
    return textoLigado;
  }
}

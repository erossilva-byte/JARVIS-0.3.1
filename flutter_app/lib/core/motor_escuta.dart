/// Motor de transcrição do comando falado — Fase 2, bloco 2E.
///
/// O motor é uma escolha explícita do usuário, não um fallback:
/// - `android_offline` (padrão): reconhecimento offline pt-BR do Android;
/// - `local`: modelo Whisper quantizado dentro do APK, via sherpa-onnx;
/// - `nuvem`: transcrição na nuvem (Groq), só com aviso aceito e chave
///   configurada. Sem caminho de nuvem, fica indisponível com motivo.
///
/// Nada aqui faz rede nem lê preferências: é só a regra e os avisos, para
/// testar sem Flutter. A gravação fica em [MotorEscutaGuardado].
enum MotorEscuta { androidOffline, local, nuvem }

class MotoresDeEscuta {
  static const String chave = 'jarvis.escuta.motor';
  static const String chaveNativa = 'flutter.jarvis.escuta.motor';
  static const String chaveNuvemAceita = 'jarvis.escuta.nuvem.aceita';

  static const String androidOffline = 'android_offline';
  static const String local = 'local';
  static const String nuvem = 'nuvem';
  static const String padrao = androidOffline;
  static const String aceito = 'aceito';

  static const List<String> ids = <String>[androidOffline, local, nuvem];

  static const String avisoAndroidOffline =
      'Nada sai do aparelho: o comando é transcrito pelo reconhecimento '
      'offline pt-BR do Android. Se o pacote offline não existir, o erro é '
      'explícito e nenhum áudio vai para a nuvem.';
  static const String avisoLocal =
      'Nada sai do aparelho: o trecho de fala é transcrito pelo modelo local '
      '(Whisper quantizado) instalado no APK, via sherpa-onnx. Funciona em '
      'modo avião e consome mais CPU e bateria que o pacote do Android.';
  static const String avisoNuvem =
      'Atenção: o áudio sai do aparelho e vai para a nuvem (Groq) para ser '
      'transcrito. Só é permitido com o aviso aceito e uma chave configurada.';

  /// Motivo mostrado quando o app não tem caminho de transcrição na nuvem.
  static const String semCaminhoNuvem =
      'Nuvem indisponível: este app não tem caminho de transcrição de voz na '
      'nuvem. Nenhum áudio sai do aparelho.';

  /// Motivos explícitos da nuvem quando falta o aceite ou a chave da Groq.
  static const String avisoNuvemNaoAceito =
      'aviso de envio do áudio à nuvem não aceito';
  static const String semChaveGroq = 'chave da Groq não configurada';

  static const String pacoteOfflineAusente = 'pacote offline pt-BR ausente';
  static const String modeloLocalAusente = 'modelo local não baixado';

  static bool valido(String? id) => id != null && ids.contains(id);

  static String seguro(String? id) => valido(id) ? id! : padrao;

  /// Converte um id persistido; id inválido devolve `null` (não vira nuvem).
  static MotorEscuta? deId(String? id) {
    switch (id) {
      case androidOffline:
        return MotorEscuta.androidOffline;
      case local:
        return MotorEscuta.local;
      case nuvem:
        return MotorEscuta.nuvem;
      default:
        return null;
    }
  }

  static String idDe(MotorEscuta motor) {
    switch (motor) {
      case MotorEscuta.androidOffline:
        return androidOffline;
      case MotorEscuta.local:
        return local;
      case MotorEscuta.nuvem:
        return nuvem;
    }
  }

  static String rotulo(String? id) {
    switch (seguro(id)) {
      case local:
        return 'Modelo local (Whisper)';
      case nuvem:
        return 'Nuvem (Groq)';
      default:
        return 'Android offline (pt-BR)';
    }
  }

  static String descricao(String? id) {
    switch (seguro(id)) {
      case local:
        return 'Transcreve no aparelho com o modelo Whisper quantizado '
            'instalado no APK. Funciona sem internet.';
      case nuvem:
        return 'Transcreve fora do aparelho pela Groq Whisper. Exige aviso '
            'aceito e chave da Groq configurada; sem isso, fica indisponível.';
      default:
        return 'Usa o reconhecimento offline pt-BR do Android, como antes. '
            'Se o pacote não existir, mostra o erro sem enviar áudio.';
    }
  }

  /// Aviso que o usuário precisa ver antes de usar este motor.
  static String aviso(String? id) {
    switch (seguro(id)) {
      case local:
        return avisoLocal;
      case nuvem:
        return avisoNuvem;
      default:
        return avisoAndroidOffline;
    }
  }

  static bool exigeAvisoDeNuvem(String? id) => seguro(id) == nuvem;

  /// Nuvem só é permitida com aviso aceito e chave do provedor configurada.
  static bool podeNuvem({
    required bool avisoAceito,
    required bool chaveGroq,
  }) =>
      avisoAceito && chaveGroq;
}

/// Leitura e gravação mínimas de preferências; o serviço Flutter usa
/// `SharedPreferences`, o teste puro usa um mapa em memória.
abstract interface class ArmazenamentoDeMotor {
  Future<String?> ler(String chave);
  Future<void> gravar(String chave, String valor);
}

/// Escolha persistida do motor e o aceite do aviso de nuvem.
///
/// Regras: id inválido vira o padrão (`android_offline`); nuvem não é gravada
/// sem [avisoNuvemAceito]; nunca há troca silenciosa de motor.
class MotorEscutaGuardado {
  MotorEscutaGuardado(this._armazenamento);

  final ArmazenamentoDeMotor _armazenamento;

  Future<String> carregar() async {
    try {
      final bruto = await _armazenamento.ler(MotoresDeEscuta.chave);
      return MotoresDeEscuta.seguro(bruto);
    } catch (_) {
      return MotoresDeEscuta.padrao;
    }
  }

  Future<bool> nuvemAceita() async {
    try {
      return await _armazenamento.ler(MotoresDeEscuta.chaveNuvemAceita) ==
          MotoresDeEscuta.aceito;
    } catch (_) {
      return false;
    }
  }

  Future<bool> aceitarNuvem(bool aceito) async {
    try {
      await _armazenamento.gravar(
          MotoresDeEscuta.chaveNuvemAceita, aceito ? MotoresDeEscuta.aceito : '');
      return aceito;
    } catch (_) {
      return false;
    }
  }

  /// Grava a escolha. Id inválido vira o padrão. Nuvem sem aviso aceito não é
  /// gravada: devolve a escolha atual (ou o padrão), sem trocar de motor.
  Future<String> definir(String? id, {bool avisoNuvemAceito = false}) async {
    if (id == MotoresDeEscuta.nuvem) {
      final aceito = avisoNuvemAceito || await nuvemAceita();
      if (!aceito) return carregar();
    }
    final seguro = MotoresDeEscuta.seguro(id);
    try {
      await _armazenamento.gravar(MotoresDeEscuta.chave, seguro);
    } catch (_) {
      // Sem preferência, a escolha não persiste; a tela mostra o valor lido.
    }
    return seguro;
  }
}

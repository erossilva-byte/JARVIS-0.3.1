/// Canal único de fala — quem fala em cada turno (Fase 3 do roteiro).
///
/// O JARVIS tem duas vozes: o MP3 da voz externa (Fish Audio) e a voz do
/// aparelho. Antes, cada uma falava por conta própria: o app não pedia foco de
/// áudio em lugar nenhum, então a música do celular não abaixava e as duas
/// vozes podiam sair juntas quando a nuvem falhava no meio de uma resposta.
///
/// Este arquivo guarda **a regra**, não o áudio: Dart puro, sem Flutter e sem
/// Android, para poder ser testado sem emulador. Quem pede e solta o foco de
/// áudio é a camada nativa (`JarvisFocoAudio.kt`); quem toca é `JarvisVoz.kt`.
///
/// Regras:
/// 1. **uma voz por turno**: externa OU aparelho, nunca as duas;
/// 2. **a externa tem prazo**: passou do prazo, o resto da resposta fica no
///    aparelho para não trocar de voz no meio da mesma resposta;
/// 3. **a próxima resposta tenta a externa de novo** (e o gesto de parar
///    também devolve a vez a ela).
library;

/// Quem está falando — ou o silêncio.
enum DonoDaVoz {
  /// MP3 gerado pela voz externa.
  externa,

  /// Síntese do aparelho.
  aparelho,

  /// Ninguém falando.
  silencio,
}

class CanalDeFala {
  CanalDeFala({this.prazoExterna = const Duration(seconds: 4)});

  /// Quanto a voz externa pode segurar o turno antes de o aparelho assumir.
  ///
  /// Quatro segundos é o teto do aceite: acima disso a resposta parece travada,
  /// abaixo disso a nuvem perde pedidos que chegariam.
  final Duration prazoExterna;

  bool _desistiu = false;
  DonoDaVoz _ultimo = DonoDaVoz.silencio;

  /// A voz externa foi abandonada nesta resposta.
  bool get externaDesistiu => _desistiu;

  /// Quem falou por último (a tela mostra isso).
  DonoDaVoz get ultimoDono => _ultimo;

  /// Quem deve falar agora: a externa quando está pronta e não desistiu;
  /// o aparelho em qualquer outro caso.
  DonoDaVoz escolher({required bool externaPronta}) {
    if (externaPronta && !_desistiu) return DonoDaVoz.externa;
    return DonoDaVoz.aparelho;
  }

  /// A externa não falou: erro, cota, prazo ou áudio que o aparelho não tocou.
  ///
  /// A decisão vale para o resto **desta** resposta: a próxima frase não tenta
  /// a nuvem de novo, senão a voz muda no meio da fala.
  void externaFalhou() {
    _desistiu = true;
  }

  /// Registra quem falou de fato.
  void registrou(DonoDaVoz dono) {
    _ultimo = dono;
  }

  /// Nova resposta ou gesto de parar: a externa volta a ter a vez.
  void reiniciar() {
    _desistiu = false;
    _ultimo = DonoDaVoz.silencio;
  }

  /// Frase para a tela quando o prazo estourou.
  String avisoDePrazo(Duration limite, {String? motivo}) {
    if (motivo != null && motivo.isNotEmpty) return motivo;
    return 'A voz externa passou do prazo de ${limite.inMilliseconds} ms. '
        'Falei com a voz do aparelho para não atrasar a resposta.';
  }

  /// Só o aparelho fala se a voz externa não está pronta ou já desistiu:
  /// é esta a regra que impede as duas vozes no mesmo turno.
  bool podeSilenciarLocal({required bool externaPronta}) =>
      escolher(externaPronta: externaPronta) == DonoDaVoz.externa;
}

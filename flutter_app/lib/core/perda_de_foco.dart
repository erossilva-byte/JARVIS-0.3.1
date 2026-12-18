/// Perda de foco de áudio — quando outra coisa assume o som do aparelho.
///
/// O roteiro (Fase 3) pede: `AUDIOFOCUS_LOSS` para pausar a própria fala
/// quando outra coisa assume. Antes, o aviso do Android só contava a perda
/// (`perdas`) e a fala do JARVIS continuava por cima de ligação, assistente
/// ou player que tomou o foco.
///
/// Esta é a regra, espelhada em `JarvisFocoAudio.kt` e em `JarvisVoz.kt`:
/// - perda definitiva (`AUDIOFOCUS_LOSS`) e perda temporária
///   (`AUDIOFOCUS_LOSS_TRANSIENT`) pausam a fala na hora;
/// - perda para abaixar (`AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK`) não pausa:
///   o outro app só pediu para o JARVIS falar mais baixo;
/// - ganho de foco ou mudança desconhecida não mexem na fala.
library;

/// Mudança de foco de áudio informada pelo Android.
enum MudancaDeFoco {
  /// `AUDIOFOCUS_GAIN`: o foco voltou para o JARVIS.
  ganho,

  /// `AUDIOFOCUS_LOSS`: outro app tomou o foco de vez.
  perda,

  /// `AUDIOFOCUS_LOSS_TRANSIENT`: outro app tomou o foco por um tempo.
  perdaTemporaria,

  /// `AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK`: o outro app aceita o JARVIS baixo.
  perdaParaAbaixar,

  /// Qualquer outra mudança que o Android mandar.
  outra,
}

/// O que a fala do JARVIS faz quando o foco muda.
enum AcaoNaMudancaDeFoco {
  /// Nada muda.
  nada,

  /// A fala para na hora e o foco é solto.
  pausar,
}

/// Regra única: perda definitiva ou temporária pausa; o resto não.
AcaoNaMudancaDeFoco acaoNaMudancaDeFoco(MudancaDeFoco mudanca) {
  switch (mudanca) {
    case MudancaDeFoco.perda:
    case MudancaDeFoco.perdaTemporaria:
      return AcaoNaMudancaDeFoco.pausar;
    case MudancaDeFoco.ganho:
    case MudancaDeFoco.perdaParaAbaixar:
    case MudancaDeFoco.outra:
      return AcaoNaMudancaDeFoco.nada;
  }
}

/// Atalho: verdadeiro quando a fala do JARVIS deve parar.
bool pausaAFalaNaMudancaDeFoco(MudancaDeFoco mudanca) =>
    acaoNaMudancaDeFoco(mudanca) == AcaoNaMudancaDeFoco.pausar;

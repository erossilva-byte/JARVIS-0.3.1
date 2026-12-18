/// A voz do aparelho como reserva — Fase 3 do roteiro.
///
/// Com a voz externa ligada e funcionando, o `TextToSpeech` do aparelho não
/// precisa ficar iniciado: ele só volta quando a nuvem falha, quando a voz
/// externa está desligada ou quando o microfone reabre. Isso evita dois motores
/// disputando o alto-falante e economiza memória no celular.
///
/// Dart puro: nada aqui depende de Flutter, de som ou de rede.
library;

/// Papel da voz do aparelho neste turno.
enum PapelDaVozDoAparelho {
  /// A voz externa não está disponível: o aparelho fala.
  principal,

  /// A voz externa está no comando: o aparelho só fala se ela falhar.
  reserva,
}

/// Decisão de manter ou desligar o motor de síntese do aparelho.
class DecisaoDaReserva {
  const DecisaoDaReserva({
    required this.liberar,
    required this.papel,
    required this.motivo,
  });

  /// `true` quando o motor do aparelho pode ser desligado agora.
  final bool liberar;

  final PapelDaVozDoAparelho papel;

  /// Por que a decisão foi tomada; a tela pode mostrar sem inventar.
  final String motivo;
}

/// Decide se o motor de síntese do aparelho deve ser desligado.
///
/// Regras, na ordem:
/// 1. voz externa desligada → o aparelho é a voz principal e fica iniciado;
/// 2. voz externa passou do prazo → o aparelho assume o resto e fica iniciado;
/// 3. microfone aberto → o aparelho fica pronto para o próximo turno;
/// 4. voz externa falou → o aparelho pode ser desligado até precisar;
/// 5. voz externa ainda não falou → o aparelho fica pronto.
DecisaoDaReserva decidirReservaDaVoz({
  required bool externaPronta,
  required bool externaFalou,
  required bool externaDesistiu,
  required bool microfoneAberto,
}) {
  if (!externaPronta) {
    return const DecisaoDaReserva(
      liberar: false,
      papel: PapelDaVozDoAparelho.principal,
      motivo: 'A voz externa está desligada: a voz do aparelho é a principal.',
    );
  }
  if (externaDesistiu) {
    return const DecisaoDaReserva(
      liberar: false,
      papel: PapelDaVozDoAparelho.principal,
      motivo: 'A voz externa passou do prazo: a voz do aparelho assume o '
          'resto da resposta.',
    );
  }
  if (microfoneAberto) {
    return const DecisaoDaReserva(
      liberar: false,
      papel: PapelDaVozDoAparelho.reserva,
      motivo: 'O microfone está aberto: a voz do aparelho fica pronta para o '
          'próximo turno.',
    );
  }
  if (externaFalou) {
    return const DecisaoDaReserva(
      liberar: true,
      papel: PapelDaVozDoAparelho.reserva,
      motivo: 'A voz externa falou: a voz do aparelho fica desligada até '
          'precisar.',
    );
  }
  return const DecisaoDaReserva(
    liberar: false,
    papel: PapelDaVozDoAparelho.reserva,
    motivo: 'A voz externa ainda não falou: a voz do aparelho fica pronta.',
  );
}

/// Frase curta para a tela, sem prometer o que o motor não fez.
String resumoDaReserva(DecisaoDaReserva decisao) {
  if (decisao.liberar) return 'Voz do aparelho desligada (reserva).';
  final papel = decisao.papel == PapelDaVozDoAparelho.principal
      ? 'principal'
      : 'reserva';
  return 'Voz do aparelho pronta ($papel).';
}

// Teste puro do Bloco 185 — a voz do aparelho só fica iniciada quando precisa.
//
// Roda sem Flutter: `dart run --enable-asserts tool/voz_de_reserva_test.dart`.
library;

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/voz_de_reserva.dart';

int verificacoes = 0;
int falhas = 0;

void exigir(bool condicao, String motivo) {
  verificacoes++;
  if (!condicao) {
    falhas++;
    print('FALHA: $motivo');
  }
}

void main() {
  // Voz externa desligada: o aparelho é a voz principal.
  final semExterna = decidirReservaDaVoz(
    externaPronta: false,
    externaFalou: false,
    externaDesistiu: false,
    microfoneAberto: false,
  );
  exigir(!semExterna.liberar, 'sem voz externa o motor não é desligado');
  exigir(semExterna.papel == PapelDaVozDoAparelho.principal,
      'sem voz externa o aparelho é a voz principal');
  exigir(semExterna.motivo.contains('desligada'),
      'o motivo diz que a voz externa está desligada');
  exigir(resumoDaReserva(semExterna) == 'Voz do aparelho pronta (principal).',
      'resumo sem voz externa é honesto');

  // Voz externa falou: o motor do aparelho pode ser desligado.
  final externaFalou = decidirReservaDaVoz(
    externaPronta: true,
    externaFalou: true,
    externaDesistiu: false,
    microfoneAberto: false,
  );
  exigir(externaFalou.liberar, 'com a voz externa falando o motor é liberado');
  exigir(externaFalou.papel == PapelDaVozDoAparelho.reserva,
      'com a voz externa no comando o aparelho é reserva');
  exigir(externaFalou.motivo.contains('desligada até precisar'),
      'o motivo explica que o motor volta quando precisar');
  exigir(resumoDaReserva(externaFalou) == 'Voz do aparelho desligada (reserva).',
      'resumo da reserva é curto e honesto');

  // Voz externa ainda não falou: o motor fica pronto, não é desligado.
  final aindaNaoFalou = decidirReservaDaVoz(
    externaPronta: true,
    externaFalou: false,
    externaDesistiu: false,
    microfoneAberto: false,
  );
  exigir(!aindaNaoFalou.liberar, 'sem confirmação da externa o motor fica');
  exigir(aindaNaoFalou.papel == PapelDaVozDoAparelho.reserva,
      'a externa pronta deixa o aparelho como reserva');
  exigir(aindaNaoFalou.motivo.contains('ainda não falou'),
      'o motivo diz que a externa ainda não falou');

  // Voz externa passou do prazo: o aparelho assume e não pode ser desligado.
  final desistiu = decidirReservaDaVoz(
    externaPronta: true,
    externaFalou: false,
    externaDesistiu: true,
    microfoneAberto: false,
  );
  exigir(!desistiu.liberar, 'depois do prazo o motor do aparelho fica');
  exigir(desistiu.papel == PapelDaVozDoAparelho.principal,
      'depois do prazo o aparelho é a voz principal');
  exigir(desistiu.motivo.contains('passou do prazo'),
      'o motivo diz que a externa passou do prazo');

  // Microfone aberto: nada de desligar o motor no meio da escuta.
  final microfone = decidirReservaDaVoz(
    externaPronta: true,
    externaFalou: true,
    externaDesistiu: false,
    microfoneAberto: true,
  );
  exigir(!microfone.liberar, 'com o microfone aberto o motor não é desligado');
  exigir(microfone.papel == PapelDaVozDoAparelho.reserva,
      'com o microfone aberto o aparelho continua reserva');
  exigir(microfone.motivo.contains('microfone'),
      'o motivo cita o microfone aberto');

  // A ordem das regras: prazo vencido vence o microfone aberto.
  final prazoEMicrofone = decidirReservaDaVoz(
    externaPronta: true,
    externaFalou: false,
    externaDesistiu: true,
    microfoneAberto: true,
  );
  exigir(prazoEMicrofone.papel == PapelDaVozDoAparelho.principal,
      'prazo vencido manda mais que microfone aberto');
  exigir(!prazoEMicrofone.liberar,
      'prazo vencido nunca desliga o motor do aparelho');

  // Voz externa desligada vence tudo: o aparelho é a voz principal.
  final tudoLigado = decidirReservaDaVoz(
    externaPronta: false,
    externaFalou: true,
    externaDesistiu: true,
    microfoneAberto: true,
  );
  exigir(tudoLigado.papel == PapelDaVozDoAparelho.principal,
      'sem voz externa o aparelho é principal mesmo com o resto ligado');
  exigir(!tudoLigado.liberar, 'sem voz externa o motor nunca é desligado');

  print('$verificacoes verificações, $falhas falha(s).');
  if (falhas > 0) throw StateError('$falhas falha(s) no teste puro');
}

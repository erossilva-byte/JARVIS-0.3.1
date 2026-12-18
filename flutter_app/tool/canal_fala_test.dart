/// Teste do canal único de fala (Fase 3 do roteiro).
///
/// Roda com `dart run tool/canal_fala_test.dart` — Dart puro, sem emulador.
/// O que se prende aqui é a regra, não o áudio: uma voz por turno, prazo da
/// externa e volta da externa na resposta seguinte.
library;

// ignore_for_file: avoid_print

import 'dart:io';

import 'package:jarvis_nova/core/canal_fala.dart';

int falhas = 0;

void exigir(bool condicao, String mensagem) {
  if (condicao) return;
  falhas++;
  print('FALHA: $mensagem');
}

void main() {
  // Voz externa pronta e sem desistência: ela fala.
  final canal = CanalDeFala();
  exigir(canal.escolher(externaPronta: true) == DonoDaVoz.externa,
      'a voz externa pronta deveria ter a vez');
  exigir(canal.escolher(externaPronta: false) == DonoDaVoz.aparelho,
      'sem chave ou desligada, quem fala é o aparelho');
  exigir(canal.ultimoDono == DonoDaVoz.silencio,
      'ninguém falou ainda, então não há último dono');

  // Falhou uma vez: o resto desta resposta fica no aparelho. É o que impede
  // trocar de voz no meio da mesma resposta (e as duas falando juntas).
  canal.externaFalhou();
  exigir(canal.externaDesistiu, 'a desistência não foi registrada');
  exigir(canal.escolher(externaPronta: true) == DonoDaVoz.aparelho,
      'depois da falha, o aparelho assume mesmo com a externa pronta');
  exigir(!canal.podeSilenciarLocal(externaPronta: true),
      'o aparelho não pode ser calado enquanto for ele quem fala');

  // Quem falou de fato fica registrado para a tela.
  canal.registrou(DonoDaVoz.aparelho);
  exigir(canal.ultimoDono == DonoDaVoz.aparelho,
      'o último dono deveria ser o aparelho');

  // Nova resposta (ou gesto de parar) devolve a vez à externa.
  canal.reiniciar();
  exigir(!canal.externaDesistiu, 'reiniciar deveria limpar a desistência');
  exigir(canal.escolher(externaPronta: true) == DonoDaVoz.externa,
      'a resposta seguinte precisa tentar a voz externa de novo');
  exigir(canal.podeSilenciarLocal(externaPronta: true),
      'com a externa falando, a voz local tem de ficar calada');
  exigir(canal.ultimoDono == DonoDaVoz.silencio,
      'reiniciar limpa o último dono');

  // Prazo declarado e a frase de aviso que a tela mostra.
  final prazo = CanalDeFala(prazoExterna: const Duration(milliseconds: 4000));
  exigir(prazo.prazoExterna.inSeconds == 4, 'o prazo padrão do aceite é 4 s');
  final aviso = prazo.avisoDePrazo(const Duration(milliseconds: 4000));
  exigir(aviso.contains('4000'), 'o aviso deveria citar o prazo: $aviso');
  exigir(aviso.contains('aparelho'),
      'o aviso deveria dizer quem falou no lugar: $aviso');
  exigir(
      prazo.avisoDePrazo(const Duration(seconds: 1), motivo: 'sem rede') ==
          'sem rede',
      'o motivo da falha tem prioridade sobre a frase de prazo');

  // Dois canais não compartilham estado: o estado é por conversa, não global.
  final outro = CanalDeFala();
  exigir(!outro.externaDesistiu,
      'um canal novo não pode nascer com a desistência do outro');

  if (falhas > 0) {
    print('\n$falhas falha(s) no canal de fala.');
    exit(1);
  }
  print('OK: canal de fala — uma voz por turno, prazo e volta da externa.');
}

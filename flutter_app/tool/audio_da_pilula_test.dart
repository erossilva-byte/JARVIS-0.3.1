/// Teste do estado de áudio da pílula — bloco 205.
///
/// Roda com `dart run --enable-asserts tool/audio_da_pilula_test.dart`; Dart
/// puro, sem emulador. Prende a ordem de prioridade (falando > ouvindo >
/// tocando > silêncio), a leitura das fontes e o retrato/mapa da pílula.
library;

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/audio_da_pilula.dart';
import 'package:jarvis_nova/core/ilha.dart';
import 'package:jarvis_nova/core/leitura_da_pilula.dart';
import 'package:jarvis_nova/core/pilula_viva.dart';

int verificacoes = 0;
int falhas = 0;

void exigir(bool condicao, String mensagem) {
  verificacoes++;
  if (condicao) return;
  falhas++;
  print('FALHA: $mensagem');
}

void iguais(Object? esperado, Object? obtido, String mensagem) {
  verificacoes++;
  if (esperado == obtido) return;
  falhas++;
  print('FALHA: $mensagem (esperado: $esperado; obtido: $obtido)');
}

void main() {
  // --------------------------------------------------------- prioridade
  iguais(
    EstadoDeAudio.falando,
    audioDaPilula(falando: true, ouvindo: true, tocando: true),
    'falando vence ouvindo e música',
  );
  iguais(
    EstadoDeAudio.falando,
    audioDaPilula(falando: true, ouvindo: false, tocando: true),
    'falando vence a música tocando',
  );
  iguais(
    EstadoDeAudio.ouvindo,
    audioDaPilula(falando: false, ouvindo: true, tocando: true),
    'ouvindo vence a música tocando',
  );
  iguais(
    EstadoDeAudio.ouvindo,
    audioDaPilula(falando: false, ouvindo: true, tocando: false),
    'ouvindo sem música',
  );
  iguais(
    EstadoDeAudio.tocando,
    audioDaPilula(falando: false, ouvindo: false, tocando: true),
    'tocando quando só há música',
  );
  iguais(
    EstadoDeAudio.silencio,
    audioDaPilula(falando: false, ouvindo: false, tocando: false),
    'silêncio quando nada acontece',
  );

  // ----------------------------------------------------- leitura das fontes
  final falando = LeituraDaPilula.deFontes(
    midia: const {'tocando': true, 'titulo': 'Faixa'},
    falando: true,
    ouvindo: true,
  );
  iguais(EstadoDeAudio.falando, falando.audio,
      'a leitura passa falando mesmo com música');
  exigir(falando.faixa != null, 'a faixa continua lida mesmo falando');

  final ouvindo = LeituraDaPilula.deFontes(
    midia: const {'tocando': true, 'titulo': 'Faixa'},
    ouvindo: true,
  );
  iguais(EstadoDeAudio.ouvindo, ouvindo.audio,
      'a leitura passa ouvindo com microfone aberto');

  final parada = LeituraDaPilula.deFontes(
    midia: const {'tocando': true, 'titulo': 'Faixa'},
  );
  iguais(EstadoDeAudio.tocando, parada.audio,
      'sem fala nem captura, a música continua tocando');

  final vazia = LeituraDaPilula.deFontes();
  iguais(EstadoDeAudio.silencio, vazia.audio,
      'fontes ausentes continuam em silêncio');

  // --------------------------------------------------------------- retrato
  final retratoFalando = PilulaViva.montar(
    agora: DateTime(2026, 12, 16, 10),
    audio: EstadoDeAudio.falando,
  );
  iguais('falando', retratoFalando.audioTexto, 'retrato escreve falando');
  iguais('falando', retratoFalando.paraMapa()['audio'], 'mapa leva falando');
  exigir(retratoFalando.linhasDoPainel.contains('falando'),
      'painel mostra falando');
  exigir(retratoFalando.audio != EstadoDeAudio.tocando,
      'falando não vira tocando');

  final retratoOuvindo = PilulaViva.montar(
    agora: DateTime(2026, 12, 16, 10),
    audio: EstadoDeAudio.ouvindo,
  );
  iguais('ouvindo', retratoOuvindo.audioTexto, 'retrato escreve ouvindo');
  iguais('ouvindo', retratoOuvindo.paraMapa()['audio'], 'mapa leva ouvindo');

  final retratoTocando = PilulaViva.montar(
    agora: DateTime(2026, 12, 16, 10),
    audio: EstadoDeAudio.tocando,
    faixa: const FaixaNaIlha(titulo: 'Tempo Perdido'),
  );
  iguais('Tempo Perdido', retratoTocando.audioTexto,
      'tocando continua mostrando a faixa');

  final anterior = PilulaViva.montar(
    agora: DateTime(2026, 12, 16, 10),
    audio: EstadoDeAudio.silencio,
  );
  final agora = PilulaViva.montar(
    agora: DateTime(2026, 12, 16, 10),
    audio: EstadoDeAudio.falando,
  );
  exigir(PilulaViva.mudou(anterior, agora),
      'mudar o áudio de silêncio para falando reenvia o retrato');

  if (falhas > 0) {
    print('\n$falhas falha(s) em $verificacoes verificações.');
    throw StateError('áudio da pílula com $falhas falha(s)');
  }
  print('OK: áudio da pílula — $verificacoes verificações (prioridade, '
      'leitura, retrato, mapa e reenvio).');
}

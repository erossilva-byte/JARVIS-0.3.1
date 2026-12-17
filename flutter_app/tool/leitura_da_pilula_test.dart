/// Teste da leitura real da pílula — bloco 194.
///
/// Roda com `dart run --enable-asserts tool/leitura_da_pilula_test.dart`; Dart
/// puro. Prende: bateria e carregamento do aparelho, sessão de mídia (tocando,
/// título, artista, posição), lanterna e mudo vindos dos comandos, e o que
/// acontece quando uma fonte falta — nada é inventado.
library;

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/aparelho.dart';
import 'package:jarvis_nova/core/ilha.dart';
import 'package:jarvis_nova/core/leitura_da_pilula.dart';
import 'package:jarvis_nova/core/pilula_viva.dart';

int falhas = 0;
int verificacoes = 0;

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
  // --------------------------------------------------------- só o aparelho
  final soAparelho = LeituraDaPilula.deFontes(
    aparelho: const EstadoAparelho(
      bateria: 73,
      carregando: true,
      volume: 40,
      mudo: false,
    ),
    lanternaAcesa: true,
  );
  iguais(73, soAparelho.bateria, 'bateria lida do aparelho');
  exigir(soAparelho.carregando, 'carregando vem do aparelho');
  exigir(soAparelho.lanternaAcesa, 'lanterna acesa vem dos comandos');
  exigir(!soAparelho.mudo, 'volume 40 não é mudo');
  iguais(EstadoDeAudio.silencio, soAparelho.audio,
      'sem sessão de mídia o áudio fica quieto');
  exigir(soAparelho.faixa == null, 'sem sessão não há faixa');
  exigir(!soAparelho.musicaTocando, 'sem sessão não está tocando música');

  final mudo = LeituraDaPilula.deFontes(
    aparelho: const EstadoAparelho(volume: 0),
  );
  exigir(mudo.mudo, 'volume 0 é mudo');
  exigir(mudo.bateria == null, 'bateria ausente continua nula');
  exigir(!mudo.carregando, 'carregando ausente é falso');

  // ------------------------------------------------------------- só mídia
  final tocando = LeituraDaPilula.deFontes(
    midia: const {
      'disponivel': true,
      'tocando': true,
      'titulo': 'Tempo Perdido',
      'artista': 'Legião Urbana',
      'posicao': 45000,
    },
  );
  iguais(EstadoDeAudio.tocando, tocando.audio, 'sessão tocando vira áudio tocando');
  exigir(tocando.musicaTocando, 'sessão tocando liga musicaTocando');
  iguais('Tempo Perdido', tocando.faixa?.titulo, 'título da faixa');
  iguais('Legião Urbana', tocando.faixa?.artista, 'artista da faixa');
  iguais(const Duration(milliseconds: 45000), tocando.faixa?.posicao,
      'posição da faixa em ms');
  iguais(Duration.zero, tocando.faixa?.duracao,
      'sem duração a barra fica em zero, sem inventar tempo');
  exigir(tocando.bateria == null, 'sem aparelho a bateria fica nula');
  exigir(!tocando.lanternaAcesa, 'sem comandos a lanterna fica apagada');

  final pausada = LeituraDaPilula.deFontes(
    midia: const {
      'disponivel': true,
      'tocando': false,
      'titulo': 'Tempo Perdido',
      'artista': 'Legião Urbana',
    },
  );
  iguais(EstadoDeAudio.silencio, pausada.audio, 'música pausada é silêncio');
  exigir(pausada.faixa == null, 'música pausada não mostra faixa tocando');
  exigir(!pausada.musicaTocando, 'música pausada não é tocando');

  final semTitulo = LeituraDaPilula.deFontes(
    midia: const {'tocando': true, 'titulo': '', 'artista': ''},
  );
  iguais(EstadoDeAudio.tocando, semTitulo.audio,
      'tocando sem título continua tocando');
  exigir(semTitulo.faixa == null, 'sem título não há faixa inventada');
  exigir(semTitulo.musicaTocando, 'tocando sem título ainda é música');

  // ----------------------------------------------------- fontes ausentes
  final vazio = LeituraDaPilula.deFontes();
  exigir(vazio.bateria == null, 'sem fonte a bateria é nula');
  iguais(EstadoDeAudio.silencio, vazio.audio, 'sem fonte o áudio é quieto');
  exigir(!vazio.musicaTocando && !vazio.mudo && !vazio.lanternaAcesa,
      'sem fonte nenhum botão muda de estado');

  // Bateria fora da faixa 0–100 não vira número inventado.
  final fora = LeituraDaPilula.deFontes(
    aparelho: const EstadoAparelho(bateria: 130),
  );
  exigir(fora.bateria == null, 'bateria acima de 100 fica nula');
  final negativa = LeituraDaPilula.deFontes(
    aparelho: const EstadoAparelho(bateria: -1),
  );
  exigir(negativa.bateria == null, 'bateria negativa fica nula');

  // -------------------------------------------------- retrato montado
  final retrato = PilulaViva.montar(
    agora: DateTime(2026, 12, 15, 14, 32),
    faseEscuta: 'listening',
    audio: tocando.audio,
    faixa: tocando.faixa,
    bateria: 73,
    carregando: true,
    lanternaAcesa: true,
    musicaTocando: true,
    mudo: true,
  );
  iguais(EstadoDoJarvis.ouvindo, retrato.jarvis, 'escuta ouvindo no retrato');
  iguais(EstadoDeAudio.tocando, retrato.audio, 'áudio tocando no retrato');
  iguais('Tempo Perdido — Legião Urbana', retrato.audioTexto,
      'faixa manda no texto do áudio');
  iguais('73% ⚡', retrato.bateriaTexto,
      'bateria com carregamento');
  iguais('apagar lanterna', retrato.botoes[0].rotulo,
      'botão da lanterna mostra apagar');
  iguais('pausar música', retrato.botoes[1].rotulo,
      'botão da música mostra pausar');
  iguais('desmutar', retrato.botoes[2].rotulo,
      'botão do silêncio mostra desmutar');

  // O retrato mudou quando o estado dos botões mudou?
  final base = PilulaViva.montar(
    agora: DateTime(2026, 12, 15, 14, 32),
    faseEscuta: 'listening',
  );
  exigir(PilulaViva.mudou(base, retrato),
      'mudar áudio, faixa, bateria e botões precisa reenviar o retrato');
  final soBotao = PilulaViva.montar(
    agora: DateTime(2026, 12, 15, 14, 32),
    faseEscuta: 'listening',
    lanternaAcesa: true,
  );
  exigir(PilulaViva.mudou(base, soBotao),
      'só a lanterna acesa já muda o rótulo do toque');
  final igual = PilulaViva.montar(
    agora: DateTime(2026, 12, 15, 14, 32),
    faseEscuta: 'listening',
  );
  exigir(!PilulaViva.mudou(base, igual),
      'retrato igual não gasta a ponte');

  if (falhas > 0) {
    print('\n$falhas falha(s) em $verificacoes verificações.');
    throw StateError('leitura da pílula com $falhas falha(s)');
  }
  print('OK: leitura da pílula — $verificacoes verificações (bateria, mídia, '
      'botões, fontes ausentes e retrato).');
}

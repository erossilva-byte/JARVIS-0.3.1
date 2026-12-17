/// Teste dos toques e gestos da pílula — bloco 193.
///
/// Roda com `dart run --enable-asserts tool/acoes_da_pilula_test.dart`; Dart
/// puro, sem emulador. Prende a tradução de cada id da pílula em ação: frase
/// certa conforme o estado dos botões, microfone, pausa da escuta, troca de
/// modo com origem própria e o que deve ser ignorado.
library;

// ignore_for_file: avoid_print

import 'package:jarvis_nova/core/acoes_da_pilula.dart';
import 'package:jarvis_nova/core/troca_ilha.dart';
import 'package:jarvis_nova/core/troca_persona.dart';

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

AcaoDaPilula acao(
  String id, {
  bool lanternaAcesa = false,
  bool musicaTocando = false,
  bool mudo = false,
}) =>
    AcaoDaPilula.de(
      id,
      lanternaAcesa: lanternaAcesa,
      musicaTocando: musicaTocando,
      mudo: mudo,
    );

void main() {
  // ---------------------------------------------------------------- botões
  final ligarLuz = acao('lanterna');
  iguais(TipoDeAcaoDaPilula.comando, ligarLuz.tipo, 'lanterna vira comando');
  iguais('liga a lanterna', ligarLuz.frase,
      'lanterna apagada pede para ligar');
  iguais('desliga a lanterna', acao('lanterna', lanternaAcesa: true).frase,
      'lanterna acesa pede para desligar');

  iguais('continua o som', acao('musica').frase,
      'música parada pede para tocar');
  iguais('pausa a música', acao('musica', musicaTocando: true).frase,
      'música tocando pede para pausar');

  iguais('silencia', acao('silencio').frase, 'som normal pede para silenciar');
  iguais('volume em 50', acao('silencio', mudo: true).frase,
      'mudo volta em 50%, porque o Android não devolve o volume anterior');

  // -------------------------------------------- atalho palco/visão (202)
  iguais('abrirPalco|abrirVisao', AcaoDaPilula.idsDosAtalhos.join('|'),
      'os dois atalhos de tela do painel');
  iguais(TipoDeAcaoDaPilula.abrirTela, acao('abrirPalco').tipo,
      'abrirPalco abre uma tela');
  iguais(TipoDeAcaoDaPilula.abrirTela, acao('abrirVisao').tipo,
      'abrirVisao abre uma tela');
  exigir(acao('abrirPalco').frase == null,
      'atalho de tela não vira frase de comando');

  // -------------------------------------------- troca de timbre (201)
  iguais(TipoDeAcaoDaPilula.trocarTimbre, acao('trocarTimbre').tipo,
      'trocarTimbre avança o perfil de timbre');
  exigir(acao('trocarTimbre').frase == null,
      'trocarTimbre não vira frase de comando');

  // -------------------------------------------- silêncio temporizado (198)
  iguais('silenciar15|silenciar30|silenciar60',
      AcaoDaPilula.idsDoSilencioTemporizado.join('|'),
      'os três botões de silêncio temporizado');
  iguais('silencia por 15 minutos', acao('silenciar15').frase,
      'botão 15 min vira a frase de 15 minutos');
  iguais('silencia por 30 minutos', acao('silenciar30').frase,
      'botão 30 min vira a frase de 30 minutos');
  iguais('silencia por 60 minutos', acao('silenciar60').frase,
      'botão 60 min vira a frase de 60 minutos');
  iguais(TipoDeAcaoDaPilula.comando, acao('silenciar15').tipo,
      'silêncio temporizado é comando');
  iguais(TipoDeAcaoDaPilula.comando, acao('silenciar30').tipo,
      'silêncio de 30 min é comando');
  iguais(TipoDeAcaoDaPilula.comando, acao('silenciar60').tipo,
      'silêncio de 60 min é comando');

  // --------------------------------------------------------------- gestos
  iguais('próxima música', acao('proximaFaixa').frase,
      'deslize vira a frase de próxima música');
  iguais(TipoDeAcaoDaPilula.comando, acao('proximaFaixa').tipo,
      'próxima faixa é comando');
  iguais(TipoDeAcaoDaPilula.pausarEscuta, acao('pausarEscuta').tipo,
      'arrastar para cima pausa a escuta');
  exigir(acao('pausarEscuta').frase == null,
      'pausar escuta não é frase de comando');
  iguais(TipoDeAcaoDaPilula.falarAgora, acao('falarAgora').tipo,
      'falar agora abre o microfone');
  exigir(acao('falarAgora').frase == null,
      'falar agora não é frase de comando');

  // ---------------------------------------------------------- parar tudo
  iguais(TipoDeAcaoDaPilula.comando, acao('pararTudo').tipo,
      'pararTudo vira comando');
  iguais('para tudo', acao('pararTudo').frase,
      'botão Parar tudo usa a frase que o executor entende');

  // -------------------------------------------------------- troca de modo
  for (final id in ['trocarModo', 'trocarModoAtalho', 'trocarModoTile']) {
    iguais(TipoDeAcaoDaPilula.trocaDeModo, acao(id).tipo,
        '$id é a troca de persona');
    exigir(acao(id).frase == null, '$id não vira frase');
  }

  // --------------------------------------------- ignorados e espaços
  for (final id in ['expandir', 'desconhecido', 'LANTERNA', 'tocar', '']) {
    iguais(TipoDeAcaoDaPilula.ignorar, acao(id).tipo,
        '«$id» não deve virar ação');
    exigir(acao(id).frase == null, '«$id» não tem frase');
  }
  iguais(TipoDeAcaoDaPilula.comando, acao(' lanterna ').tipo,
      'espaço nas pontas não atrapalha');
  iguais('liga a lanterna', acao(' lanterna ').frase,
      'espaço nas pontas mantém a frase');
  iguais(TipoDeAcaoDaPilula.falarAgora, acao(' falarAgora ').tipo,
      'falar agora com espaço continua falar agora');
  iguais(TipoDeAcaoDaPilula.trocaDeModo, acao(' trocarModoAtalho ').tipo,
      'troca com espaço continua troca');
  iguais('', acao('  ').id, 'id só com espaço fica vazio');

  // --------------------------------------------------------------- listas
  iguais('lanterna|musica|silencio|falarAgora',
      AcaoDaPilula.idsDosBotoes.join('|'), 'os quatro botões da pílula');
  iguais('pausarEscuta|proximaFaixa', AcaoDaPilula.idsDosGestos.join('|'),
      'os dois gestos com ação');

  // Os ids de fora continuam sendo só da troca; a origem não é confundida.
  iguais(OrigemDaTroca.pilula, TrocaPelaIlha.origemDe('trocarModo'),
      'trocarModo continua sendo a pílula');
  iguais(OrigemDaTroca.tileDeConfiguracoes,
      TrocaPelaIlha.origemDe('trocarModoTile'),
      'trocarModoTile continua sendo o tile');

  if (falhas > 0) {
    print('\n$falhas falha(s) em $verificacoes verificações.');
    throw StateError('ações da pílula com $falhas falha(s)');
  }
  print('OK: ações da pílula — $verificacoes verificações (botões, gestos, '
      'troca de modo e ignorados).');
}

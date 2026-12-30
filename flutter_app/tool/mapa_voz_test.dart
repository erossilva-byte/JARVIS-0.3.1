import 'package:jarvis_nova/core/cursor_mao.dart';
import 'package:jarvis_nova/core/gestos_mao.dart';
import 'package:jarvis_nova/core/mapa_voz.dart';
import 'package:jarvis_nova/core/pedido_abrir.dart';

void main() {
  // 1. A pergunta é respondida no aparelho.
  for (final texto in [
    'quais telas você abre',
    'que telas você tem',
    'me mostra as telas',
    'lista os comandos de voz',
    'quais são os comandos que você entende',
    'o que você faz por voz',
  ]) {
    final resposta = respostaMapaDaVoz(texto);
    assert(resposta != null, '“$texto” não foi respondida');
    assert(resposta!.contains('$totalDeTelasPorVoz telas'),
        '“$texto” não disse quantas telas: $resposta');
  }

  // 2. Não é pergunta de mapa.
  for (final texto in [
    'abre o mapa da voz',
    'abre a memória',
    'como abro a memória',
    'quais são as capitais da Europa',
    'bom dia',
    'manda mensagem para a Ana',
    'toca na tela para mim',
  ]) {
    assert(respostaMapaDaVoz(texto) == null, '“$texto” virou resposta de mapa');
  }

  // 3. O catálogo nasce da tabela de telas, sem lista paralela.
  final categorias = mapaDaVoz();
  assert(categorias.length == 2, 'categorias vieram ${categorias.length}');
  assert(totalDeTelasPorVoz == TelaJarvis.values.length,
      'o total de telas não bate com TelaJarvis');
  final telas = categorias.first;
  assert(telas.itens.length == TelaJarvis.values.length,
      'o mapa não lista todas as telas');
  for (final tela in TelaJarvis.values) {
    assert(telas.itens.contains('abre ${tela.rotulo}'),
        'a tela ${tela.chave} ficou fora do mapa');
  }
  for (final item in categorias.expand((c) => c.itens)) {
    assert(item.trim().isNotEmpty, 'item vazio no mapa da voz');
  }
  assert(categorias.last.itens.any((i) => i.contains('apelido')),
      'o mapa não ensina apelido');
  assert(categorias.last.itens.any((i) => i.contains('WhatsApp')),
      'o mapa não mostra mensagem por app');

  // 4. Chat visual por voz: as mesmas frases do PC pedem a visão.
  const FRASES_CHAT_VISUAL = [
    'o que você vê',
    'Jarvis, o que você vê?',
    'o que você está vendo',
    'o que você tá vendo',
    'me diz o que você vê',
    'fala o que você vê',
    'o que vc vê?',
    'abre a câmera e fala o que você vê',
  ];
  for (final frase in FRASES_CHAT_VISUAL) {
    assert(pedeChatVisual(frase), '“$frase” não abriu o chat visual');
  }
  for (final frase in [
    'como faço um bolo',
    'o que você acha do filme',
    'quem é você',
  ]) {
    assert(!pedeChatVisual(frase), '“$frase” virou chat visual');
  }

  // 5. Gestos de mão (P4): as frases do mapa são reconhecidas pelo núcleo puro.
  assert(frasesGestosMao.length == 8, 'frases de gestos de mão mudaram');
  for (final frase in frasesGestosMao) {
    assert(pedidoVozGestosMao(frase) != null, '“$frase” não foi reconhecida');
  }
  assert(pedidoVozGestosMao('Jarvis, modo gestos de mão') == 'ativar',
      'modo gestos de mão não ativa');
  assert(pedidoVozGestosMao('Jarvis, desativar gestos de mão') == 'desativar',
      'desativar gestos de mão não desliga');
  assert(categorias.last.itens.any((i) => i.contains('gestos de mão')),
      'o mapa da voz não cita os gestos de mão');

  // 6. Cursor de mão (P5/P6): as frases do mapa são reconhecidas pelo núcleo puro.
  assert(frasesCursorMao.length == 8, 'frases de cursor de mão mudaram');
  for (final frase in frasesCursorMao) {
    assert(pedidoVozCursorMao(frase) != null, '“$frase” não foi reconhecida');
  }
  assert(pedidoVozCursorMao('Jarvis, modo cursor de mão') == 'ativar',
      'modo cursor de mão não ativa');
  assert(pedidoVozCursorMao('Jarvis, desativar cursor de mão') == 'desativar',
      'desativar cursor de mão não desliga');
  assert(categorias.last.itens.any((i) => i.contains('cursor de mão')),
      'o mapa da voz não cita o cursor de mão');
}

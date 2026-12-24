import 'dart:convert';
import 'dart:io';

import 'package:jarvis_nova/core/palco.dart';
import 'package:jarvis_nova/core/palco_chat.dart';

/// Teste puro do palco no chat (Fase 6): `dart run tool/palco_chat_test.dart`.
void main() {
  _miniaturas();
  _cartoes();
  _frase();
  _pedido();
  _cache();
  _jsonDoItem();
  stdout.writeln('OK: palco no chat — cartões, frase, cache de 24 h e miniaturas locais');
}

ItemPalco _item(int n, {String miniatura = 'https://upload.wikimedia.org/mini.jpg'}) =>
    ItemPalco(
      tipo: TipoPalco.imagem,
      titulo: 'Motor trifásico $n',
      url: 'https://commons.wikimedia.org/wiki/File:Motor_$n.jpg',
      resumo: 'Resumo $n',
      miniatura: miniatura,
      fonte: 'Wikimedia Commons',
      detalhe: '640 × 480',
      largura: 640,
      altura: 480,
    );

void _miniaturas() {
  assert(miniaturaSegura('https://upload.wikimedia.org/a.jpg'));
  assert(!miniaturaSegura('http://exemplo.com/a.jpg'));
  assert(!miniaturaSegura('javascript:alert(1)'));
  assert(!miniaturaSegura('/arquivo/local.jpg'));
  assert(!miniaturaSegura('   '));
  final chave = chaveMiniaturaDoPalco('https://upload.wikimedia.org/a.jpg');
  assert(chave.startsWith('palco-'), chave);
  assert(chave == chaveMiniaturaDoPalco('https://upload.wikimedia.org/a.jpg'));
  assert(chave != chaveMiniaturaDoPalco('https://upload.wikimedia.org/b.jpg'));
  assert(chaveMiniaturaDoPalco('') == '');
}

void _cartoes() {
  final itens = [
    _item(1),
    _item(2, miniatura: 'http://inseguro.example/x.jpg'),
    _item(3),
    _item(4),
    _item(5),
  ];
  final cartoes = cartoesDoPalco(itens);
  assert(cartoes.length == 3, 'limite de 3: ${cartoes.length}');
  assert(cartoes.every((c) => c.tipoPalco == TipoPalco.imagem));
  assert(cartoes.every((c) => c.miniaturaUrl.startsWith('https://')));
  assert(cartoes.first.fonte == 'Wikimedia Commons');
  final comLocal = cartoesDoPalco([
    ItemPalco(
      tipo: TipoPalco.imagem,
      titulo: 'Foto',
      url: 'https://commons.wikimedia.org/x',
      miniatura: 'https://upload.wikimedia.org/x.jpg',
      miniaturaLocal: '/tmp/palco-abc.jpg',
    ),
  ]);
  assert(comLocal.single.caminhoMiniatura == '/tmp/palco-abc.jpg');
  final porMapa = cartoesDoPalco(
    [_item(1)],
    miniaturasLocais: {
      chaveMiniaturaDoPalco('https://upload.wikimedia.org/mini.jpg'):
          '/tmp/mini.jpg',
    },
  );
  assert(porMapa.single.caminhoMiniatura == '/tmp/mini.jpg');
  assert(cartoesDoPalco(itens, limite: 0).isEmpty);
  final ruins = cartoesDoPalco([
    ItemPalco(
        tipo: TipoPalco.imagem,
        titulo: '',
        url: 'https://commons.wikimedia.org/x'),
    ItemPalco(
        tipo: TipoPalco.imagem,
        titulo: 'Inseguro',
        url: 'javascript:alert(1)'),
  ]);
  assert(ruins.isEmpty, 'sem título ou sem link seguro fica fora');
}

void _frase() {
  final um = cartoesDoPalco([_item(1)]);
  final fraseUm = fraseDosCartoes(um);
  assert(fraseUm.startsWith('Achei esta imagem:'), fraseUm);
  assert(fraseUm.contains('Toque para abrir'), fraseUm);
  final tres = cartoesDoPalco([_item(1), _item(2), _item(3)]);
  final fraseTres = fraseDosCartoes(tres);
  assert(fraseTres.contains('Achei 3 imagens'), fraseTres);
  assert(fraseTres.endsWith('abrir.'), fraseTres);
  assert(!fraseTres.contains('..'), fraseTres);
  assert(fraseDosCartoes(const []).contains('Não encontrei'));
  final noticia = cartoesDoPalco([
    ItemPalco(
        tipo: TipoPalco.noticia,
        titulo: 'Manchete',
        url: 'https://news.google.com/x'),
  ]);
  assert(fraseDosCartoes(noticia, tipo: TipoPalco.noticia).contains('notícia'));
  final video = cartoesDoPalco([
    ItemPalco(
        tipo: TipoPalco.video,
        titulo: 'Vídeo',
        url: 'https://www.dailymotion.com/video/x'),
  ]);
  assert(fraseDosCartoes(video, tipo: TipoPalco.video).contains('vídeo'));
}

void _pedido() {
  final pedido = pedidoPalco('mostra fotos de motor trifásico')!;
  assert(pedidoEntraNoChat(pedido));
  assert(pedidoEntraNoChat(
      const PedidoPalco(consulta: 'qualquer coisa', tipo: TipoPalco.noticia)));
  assert(!pedidoEntraNoChat(
      const PedidoPalco(consulta: '  ', tipo: TipoPalco.imagem)));
  final chave = chaveCacheDoPalco(pedido);
  assert(chave == 'imagem:motor trifásico', chave);
  final outra = chaveCacheDoPalco(
      const PedidoPalco(consulta: '  MOTOR   TRIFÁSICO ', tipo: TipoPalco.imagem));
  assert(chave == outra, 'consulta normalizada');
  final noticia = chaveCacheDoPalco(
      const PedidoPalco(consulta: 'motor trifásico', tipo: TipoPalco.noticia));
  assert(noticia != chave, 'tipo entra na chave');
}

void _cache() {
  assert(validadeCacheDoPalco == const Duration(hours: 24));
  const agora = 1700000000000;
  assert(cacheDoPalcoValido(agora, agora));
  assert(cacheDoPalcoValido(agora - 23 * 3600 * 1000, agora));
  assert(!cacheDoPalcoValido(agora - 25 * 3600 * 1000, agora));
  assert(!cacheDoPalcoValido(agora + 1000, agora), 'futuro não vale');
  assert(!cacheDoPalcoValido(0, agora));
}

void _jsonDoItem() {
  final item = _item(7);
  final json = itemPalcoParaJson(item);
  final voltou = itemPalcoDeJson(jsonDecode(jsonEncode(json)))!;
  assert(voltou.titulo == item.titulo);
  assert(voltou.url == item.url);
  assert(voltou.miniatura == item.miniatura);
  assert(voltou.largura == 640 && voltou.altura == 480);
  assert(voltou.tipo == TipoPalco.imagem);
  assert(voltou.miniaturaLocal == '');
  final noticia = itemPalcoDeJson({
    'tipo': 'noticia',
    'titulo': 'Manchete',
    'url': 'https://news.google.com/x',
    'miniatura': 'http://insegura.example/x.jpg',
  })!;
  assert(noticia.tipo == TipoPalco.noticia);
  assert(noticia.miniatura == '', 'miniatura insegura fica fora');
  assert(itemPalcoDeJson({'titulo': '', 'url': 'https://x'}) == null);
  assert(itemPalcoDeJson({'titulo': 'X', 'url': 'javascript:alert(1)'}) == null);
  assert(itemPalcoDeJson('lixo') == null);
}

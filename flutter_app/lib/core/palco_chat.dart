/// Palco no chat (Fase 6) — regras puras da ponte entre a busca do palco e os
/// cartões guardados no histórico da conversa.
///
/// Nada aqui faz rede nem fala com o Android: converte `ItemPalco` em
/// `BlocoCartao`, monta a frase curta e calcula a chave do cache local.
library;

import 'mensagem_blocos.dart';
import 'palco.dart';

/// Endereço de imagem seguro para guardar: só https e sem caminho de arquivo.
bool miniaturaSegura(String url) {
  final limpa = url.trim().toLowerCase();
  if (limpa.isEmpty) return false;
  return linkSeguro(limpa) && limpa.startsWith('https://');
}

/// Converte os itens do palco em cartões do chat (até [limite], padrão 3).
///
/// Item sem título ou com link inseguro fica de fora; o palco nunca coloca no
/// histórico um cartão sem procedência.
List<BlocoCartao> cartoesDoPalco(
  List<ItemPalco> itens, {
  int limite = 3,
  Map<String, String> miniaturasLocais = const {},
}) {
  if (limite <= 0) return const [];
  final cartoes = <BlocoCartao>[];
  for (final item in itens) {
    final titulo = item.titulo.trim();
    if (titulo.isEmpty) continue;
    if (!linkSeguro(item.url)) continue;
    final miniatura = item.miniatura.trim();
    if (miniatura.isNotEmpty && !miniaturaSegura(miniatura)) continue;
    final local = item.miniaturaLocal.trim().isNotEmpty
        ? item.miniaturaLocal.trim()
        : (miniaturasLocais[chaveMiniaturaDoPalco(miniatura)] ?? '');
    cartoes.add(BlocoCartao(
      tipoPalco: item.tipo,
      titulo: titulo,
      url: item.url.trim(),
      fonte: item.fonte.trim(),
      resumo: item.resumo.trim(),
      detalhe: item.detalhe.trim(),
      miniaturaUrl: miniatura,
      caminhoMiniatura: local,
      textoAlternativo: item.fonte.trim().isEmpty
          ? titulo
          : '$titulo — ${item.fonte.trim()}',
    ));
    if (cartoes.length >= limite) break;
  }
  return cartoes;
}

/// Frase curta da resposta que acompanha os cartões no chat.
String fraseDosCartoes(List<BlocoCartao> cartoes, {TipoPalco? tipo}) {
  if (cartoes.isEmpty) {
    return 'Não encontrei nada para mostrar agora.';
  }
  final singular = cartoes.length == 1;
  final tipoEscolhido = tipo ?? cartoes.first.tipoPalco;
  final nome = switch (tipoEscolhido) {
    TipoPalco.imagem => singular ? 'imagem' : 'imagens',
    TipoPalco.video => singular ? 'vídeo' : 'vídeos',
    TipoPalco.noticia => singular ? 'notícia' : 'notícias',
  };
  final sobre = cartoes.first.titulo.trim();
  return singular
      ? 'Achei esta $nome: $sobre. Toque para abrir.'
      : 'Achei ${cartoes.length} $nome. Toque em um cartão para abrir.';
}

/// Pedido do palco que também entra no histórico do chat.
///
/// Todos entram: imagem, vídeo ou notícia pedidos por fala ganham cartões no
/// chat, além da tela do palco.
bool pedidoEntraNoChat(PedidoPalco pedido) => pedido.consulta.trim().isNotEmpty;

/// Chave estável do cache do palco: tipo + consulta normalizada.
String chaveCacheDoPalco(PedidoPalco pedido) {
  final consulta = pedido.consulta
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'\s+'), ' ');
  return '${pedido.tipo.name}:$consulta';
}

/// Chave da miniatura local de um cartão do palco (vazia quando não há URL).
String chaveMiniaturaDoPalco(String url) {
  final limpa = url.trim();
  if (limpa.isEmpty) return '';
  var hash = 0xcbf29ce484222325;
  for (final code in limpa.codeUnits) {
    hash ^= code;
    hash = (hash * 0x100000001b3) & 0xFFFFFFFFFFFFFFFF;
  }
  return 'palco-${hash.toUnsigned(64).toRadixString(16).padLeft(16, '0')}';
}

/// Item do palco para JSON (cache local do palco no aparelho).
Map<String, Object?> itemPalcoParaJson(ItemPalco item) => {
      'tipo': item.tipo.name,
      'titulo': item.titulo,
      'url': item.url,
      'resumo': item.resumo,
      'miniatura': item.miniatura,
      'fonte': item.fonte,
      'detalhe': item.detalhe,
      'largura': item.largura,
      'altura': item.altura,
      'miniaturaLocal': item.miniaturaLocal,
    };

/// Lê um item do palco do JSON do cache; nulo quando faltam título ou link.
ItemPalco? itemPalcoDeJson(Object? bruto) {
  if (bruto is! Map) return null;
  final titulo = (bruto['titulo'] ?? '').toString().trim();
  final url = (bruto['url'] ?? '').toString().trim();
  if (titulo.isEmpty || !linkSeguro(url)) return null;
  final tipo = switch ((bruto['tipo'] ?? '').toString()) {
    'video' => TipoPalco.video,
    'noticia' => TipoPalco.noticia,
    _ => TipoPalco.imagem,
  };
  final miniatura = (bruto['miniatura'] ?? '').toString().trim();
  return ItemPalco(
    tipo: tipo,
    titulo: titulo,
    url: url,
    resumo: (bruto['resumo'] ?? '').toString(),
    miniatura: miniaturaSegura(miniatura) ? miniatura : '',
    fonte: (bruto['fonte'] ?? '').toString(),
    detalhe: (bruto['detalhe'] ?? '').toString(),
    largura: (bruto['largura'] as num?)?.toInt() ?? 0,
    altura: (bruto['altura'] as num?)?.toInt() ?? 0,
    miniaturaLocal: (bruto['miniaturaLocal'] ?? '').toString(),
  );
}

/// Validade do cache do palco no aparelho: 24 horas.
const Duration validadeCacheDoPalco = Duration(hours: 24);

/// Cache ainda válido para a consulta pedida?
bool cacheDoPalcoValido(int quandoMs, int agoraMs) {
  if (quandoMs <= 0) return false;
  final idade = agoraMs - quandoMs;
  return idade >= 0 && idade <= validadeCacheDoPalco.inMilliseconds;
}

import 'dart:async';

import 'package:http/http.dart' as http;

import '../core/novidades.dart';
import '../core/palco.dart';

/// Falha da pesquisa do palco, já traduzida para a tela.
///
/// Nunca carrega corpo bruto da resposta: só a frase que o usuário pode usar.
class PalcoException implements Exception {
  const PalcoException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Busca imagens, vídeos e notícias nas fontes públicas que não pedem chave.
///
/// Nenhuma conta é necessária: Wikimedia Commons, RSS do Google Notícias e a
/// API pública do Dailymotion. Se a fonte não responder ou mudar o formato, a
/// tela recebe [PalcoException] e diz o motivo — o palco nunca inventa
/// resultado.
class PalcoService {
  PalcoService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Future<List<ItemPalco>> buscar(PedidoPalco pedido) async {
    final direto = itemDeLink(pedido.consulta);
    if (direto != null) return [direto];
    final consulta = pedido.consulta.trim();
    if (consulta.length < 2) {
      throw const PalcoException(
          'Diga o que pesquisar, por exemplo: “mostra fotos de motor trifásico”.');
    }

    late http.Response resposta;
    try {
      resposta = await _client.get(
        Uri.parse(urlDoPedido(pedido)),
        headers: const {
          'Accept': 'application/json, application/rss+xml, text/xml, */*',
          'User-Agent': 'JARVIS-Nova/1.88.5 (app Android)',
        },
      ).timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw PalcoException(
          'O ${pedido.tipo.fonte} demorou mais de 15 segundos para responder. '
          'Verifique a conexão e tente de novo.');
    } on http.ClientException {
      throw PalcoException(
          'Não foi possível alcançar o ${pedido.tipo.fonte}. Confira o '
          'Wi-Fi/5G e tente de novo.');
    } on ArgumentError {
      throw const PalcoException(
          'O endereço de pesquisa ficou inválido. Tente outras palavras.');
    }

    if (resposta.statusCode < 200 || resposta.statusCode >= 300) {
      throw PalcoException(_mensagemHttp(pedido.tipo, resposta.statusCode));
    }

    final itens = switch (pedido.tipo) {
      TipoPalco.imagem => lerImagensDaWikipedia(resposta.body),
      TipoPalco.video => lerVideosDoDailymotion(resposta.body),
      TipoPalco.noticia => lerNoticiasDoRss(resposta.body),
    };
    if (itens.isNotEmpty) return itens;
    // Nenhum artigo com imagem (termo técnico sem verbete): a busca de
    // arquivos da Commons ainda pode achar alguma foto.
    if (pedido.tipo == TipoPalco.imagem) {
      final reserva = await _buscarCommons(pedido);
      if (reserva.isNotEmpty) return reserva;
    }
    throw PalcoException('O ${pedido.tipo.fonte} respondeu, mas não devolveu '
        '${pedido.tipo.rotulo.toLowerCase()} para “$consulta”. Tente outras '
        'palavras.');
  }

  /// Manchetes recentes do Google Notícias, sem tema: o RSS público de
  /// manchetes. Usado na abertura do app e em “quais as notícias de hoje?”.
  Future<List<ItemPalco>> noticiasRecentes(
      {int maximo = limiteNoticiasAbertura}) async {
    late http.Response resposta;
    try {
      resposta = await _client.get(
        Uri.parse(urlNoticiasRecentes),
        headers: const {
          'Accept': 'application/rss+xml, text/xml, */*',
          'User-Agent': 'JARVIS-Nova/4.0.0 (app Android)',
        },
      ).timeout(const Duration(seconds: 12));
    } on TimeoutException {
      throw const PalcoException(
          'O Google Notícias demorou mais de 12 segundos para responder. '
          'Verifique a conexão e tente de novo.');
    } on http.ClientException {
      throw const PalcoException(
          'Não foi possível alcançar o Google Notícias. Confira o Wi-Fi/5G e '
          'tente de novo.');
    } on ArgumentError {
      throw const PalcoException(
          'O endereço de notícias ficou inválido. Tente de novo.');
    }
    if (resposta.statusCode < 200 || resposta.statusCode >= 300) {
      throw PalcoException(
          _mensagemHttp(TipoPalco.noticia, resposta.statusCode));
    }
    return lerNoticiasDoRss(resposta.body).take(maximo).toList(growable: false);
  }

  /// Reserva sem chave: arquivos da Wikimedia Commons.
  Future<List<ItemPalco>> _buscarCommons(PedidoPalco pedido) async {
    try {
      final resposta = await _client.get(
        Uri.parse(urlDeBuscaImagensCommons(pedido.consulta)),
        headers: const {
          'Accept': 'application/json',
          'User-Agent': 'JARVIS-Nova/2.1.0 (app Android)',
        },
      ).timeout(const Duration(seconds: 12));
      if (resposta.statusCode < 200 || resposta.statusCode >= 300) {
        return const [];
      }
      return lerImagensDoCommons(resposta.body);
    } on Object {
      return const [];
    }
  }

  String _mensagemHttp(TipoPalco tipo, int status) {
    if (status == 429) {
      return 'O ${tipo.fonte} recusou por excesso de pedidos. Aguarde um '
          'minuto e tente de novo.';
    }
    if (status == 403) {
      return 'O ${tipo.fonte} recusou a consulta anônima. Tente de novo em '
          'alguns minutos.';
    }
    if (status >= 500) {
      return 'O ${tipo.fonte} está instável agora (HTTP $status). Tente mais '
          'tarde.';
    }
    return 'O ${tipo.fonte} não concluiu a pesquisa (HTTP $status).';
  }
}

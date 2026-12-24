import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/anexo.dart';
import '../core/palco.dart';
import '../core/palco_chat.dart';
import 'anexo_store.dart';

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
///
/// Fase 6: guarda o último resultado por tipo+consulta em
/// `jarvis.palco.cache.v1` (24 h) e baixa as capas para o `AnexoStore`, para
/// os cartões do chat continuarem aparecendo offline com a miniatura local.
class PalcoService {
  PalcoService({
    http.Client? client,
    AnexoStore? anexos,
    DateTime Function()? relogio,
  })  : _client = client ?? http.Client(),
        _anexos = anexos,
        _agora = relogio ?? DateTime.now;

  final http.Client _client;
  AnexoStore? _anexos;
  final DateTime Function() _agora;

  /// Chave do cache local do palco no `SharedPreferences`.
  static const String chaveCache = 'jarvis.palco.cache.v1';

  /// Limite de bytes aceito para a miniatura baixada (1,5 MB).
  static const int limiteMiniaturaBytes = 1536 * 1024;

  /// `true` quando a última busca foi respondida pelo cache local.
  bool ultimoDoCache = false;

  /// `true` quando o cache usado já tinha passado das 24 h (rede fora).
  bool ultimoVencido = false;

  Future<AnexoStore> _lojaDeAnexos() async => _anexos ??= await AnexoStore.abrir();

  Future<Map<String, Object?>> _lerMapaCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final bruto = prefs.getString(chaveCache);
      if (bruto == null || bruto.isEmpty) return {};
      final dados = jsonDecode(bruto);
      if (dados is! Map) return {};
      return {
        for (final entrada in dados.entries)
          '${entrada.key}': entrada.value,
      };
    } catch (_) {
      return {};
    }
  }

  Future<void> _gravarCacheDoPedido(
    String chave,
    List<ItemPalco> itens,
    int quandoMs,
  ) async {
    try {
      final mapa = await _lerMapaCache();
      mapa[chave] = {
        'quandoMs': quandoMs,
        'itens': [for (final item in itens) itemPalcoParaJson(item)],
      };
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(chaveCache, jsonEncode(mapa));
    } catch (_) {
      // Sem armazenamento, o palco continua valendo para esta chamada.
    }
  }

  Future<({int quandoMs, List<ItemPalco> itens})?> _lerCacheDoPedido(
      String chave) async {
    final mapa = await _lerMapaCache();
    final entrada = mapa[chave];
    if (entrada is! Map) return null;
    final quando = (entrada['quandoMs'] as num?)?.toInt() ?? 0;
    final brutos = entrada['itens'];
    if (brutos is! List) return null;
    final itens = <ItemPalco>[];
    for (final bruto in brutos) {
      final item = itemPalcoDeJson(bruto);
      if (item != null) itens.add(item);
    }
    return (quandoMs: quando, itens: itens);
  }

  Future<List<ItemPalco>> buscar(PedidoPalco pedido, {bool forcar = false}) async {
    ultimoDoCache = false;
    ultimoVencido = false;
    final direto = itemDeLink(pedido.consulta);
    if (direto != null) return [direto];
    final consulta = pedido.consulta.trim();
    if (consulta.length < 2) {
      throw const PalcoException(
          'Diga o que pesquisar, por exemplo: “mostra fotos de motor trifásico”.');
    }
    final chave = chaveCacheDoPalco(pedido);
    final agora = _agora();
    final cache = await _lerCacheDoPedido(chave);
    if (!forcar &&
        cache != null &&
        cache.itens.isNotEmpty &&
        cacheDoPalcoValido(cache.quandoMs, agora.millisecondsSinceEpoch)) {
      ultimoDoCache = true;
      return cache.itens;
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
      final guardado = await _usarCacheVencido(cache);
      if (guardado != null) return guardado;
      throw PalcoException(
          'O ${pedido.tipo.fonte} demorou mais de 15 segundos para responder. '
          'Verifique a conexão e tente de novo.');
    } on http.ClientException {
      final guardado = await _usarCacheVencido(cache);
      if (guardado != null) return guardado;
      throw PalcoException(
          'Não foi possível alcançar o ${pedido.tipo.fonte}. Confira o '
          'Wi-Fi/5G e tente de novo.');
    } on ArgumentError {
      throw const PalcoException(
          'O endereço de pesquisa ficou inválido. Tente outras palavras.');
    }

    if (resposta.statusCode < 200 || resposta.statusCode >= 300) {
      final guardado = await _usarCacheVencido(cache);
      if (guardado != null) return guardado;
      throw PalcoException(_mensagemHttp(pedido.tipo, resposta.statusCode));
    }

    var itens = switch (pedido.tipo) {
      TipoPalco.imagem => lerImagensDaWikipedia(resposta.body),
      TipoPalco.video => lerVideosDoDailymotion(resposta.body),
      TipoPalco.noticia => lerNoticiasDoRss(resposta.body),
    };
    // Nenhum artigo com imagem (termo técnico sem verbete): a busca de
    // arquivos da Commons ainda pode achar alguma foto.
    if (itens.isEmpty && pedido.tipo == TipoPalco.imagem) {
      itens = await _buscarCommons(pedido);
    }
    if (itens.isEmpty) {
      throw PalcoException('O ${pedido.tipo.fonte} respondeu, mas não devolveu '
          '${pedido.tipo.rotulo.toLowerCase()} para “$consulta”. Tente outras '
          'palavras.');
    }
    itens = await _baixarMiniaturas(itens);
    await _gravarCacheDoPedido(chave, itens, agora.millisecondsSinceEpoch);
    return itens;
  }

  Future<List<ItemPalco>?> _usarCacheVencido(
      ({int quandoMs, List<ItemPalco> itens})? cache) async {
    if (cache == null || cache.itens.isEmpty) return null;
    ultimoDoCache = true;
    ultimoVencido = true;
    return cache.itens;
  }

  /// Baixa cada capa para o `AnexoStore` (best-effort). Falha de rede ou
  /// arquivo grande demais só deixa o cartão sem miniatura local.
  Future<List<ItemPalco>> _baixarMiniaturas(List<ItemPalco> itens) async {
    final saida = <ItemPalco>[];
    for (final item in itens) {
      final url = item.miniatura.trim();
      if (url.isEmpty || !miniaturaSegura(url)) {
        saida.add(item);
        continue;
      }
      final id = chaveMiniaturaDoPalco(url);
      var caminho = item.miniaturaLocal;
      if (caminho.isEmpty) {
        try {
          final loja = await _lojaDeAnexos();
          final existente = loja.caminhoDe(id, 'image/jpeg');
          if (await loja.existe(id, 'image/jpeg')) {
            caminho = existente;
          } else {
            final resposta = await _client
                .get(Uri.parse(url))
                .timeout(const Duration(seconds: 8));
            if (resposta.statusCode >= 200 && resposta.statusCode < 300) {
              final bytes = resposta.bodyBytes;
              if (bytes.isNotEmpty &&
                  bytes.length <= limiteMiniaturaBytes &&
                  validarAnexoBytes(bytes, 'image/jpeg') == null) {
                caminho = await loja.salvarMiniatura(
                    id, 'image/jpeg', Uint8List.fromList(bytes));
              }
            }
          }
        } catch (_) {
          caminho = '';
        }
      }
      saida.add(ItemPalco(
        tipo: item.tipo,
        titulo: item.titulo,
        url: item.url,
        resumo: item.resumo,
        miniatura: item.miniatura,
        fonte: item.fonte,
        detalhe: item.detalhe,
        largura: item.largura,
        altura: item.altura,
        miniaturaLocal: caminho,
      ));
    }
    return saida;
  }

  /// Reserva sem chave: arquivos da Wikimedia Commons.
  Future<List<ItemPalco>> _buscarCommons(PedidoPalco pedido) async {
    try {
      final resposta = await _client
          .get(
            Uri.parse(urlDeBuscaImagensCommons(pedido.consulta)),
            headers: const {
              'Accept': 'application/json',
              'User-Agent': 'JARVIS-Nova/2.1.0 (app Android)',
            },
          )
          .timeout(const Duration(seconds: 12));
      if (resposta.statusCode < 200 || resposta.statusCode >= 300) return const [];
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

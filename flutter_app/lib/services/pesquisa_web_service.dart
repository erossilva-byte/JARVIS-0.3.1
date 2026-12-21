import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../core/pesquisa_web.dart';
import 'provider_service.dart';

/// Falha da pesquisa já explicada para a pessoa.
class PesquisaWebException implements Exception {
  const PesquisaWebException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Resultado de uma pesquisa: resposta com citações e as fontes lidas.
class ResultadoPesquisaWeb {
  const ResultadoPesquisaWeb({
    required this.consulta,
    required this.texto,
    required this.fontes,
    required this.usouIa,
    this.aviso = '',
  });

  final String consulta;
  final String texto;
  final List<FonteWeb> fontes;
  final bool usouIa;
  final String aviso;

  String get textoComFontes => textoComFontesDe(texto, fontes);
}

/// Nome diferente do getter para não sombrear a função de mesmo nome.
String textoComFontesDe(String texto, List<FonteWeb> fontes) =>
    textoComFontes(texto, fontes);

/// Pesquisa na internet de verdade: busca resultados, abre as páginas, extrai
/// o texto legível e responde com citações e links.
///
/// A busca usa o RSS público do Bing e, se ele falhar, a Wikipédia em
/// português. Nenhuma das duas exige chave. A resposta é escrita pelo provedor
/// de IA configurado; sem provedor (ou se ele falhar), o serviço mostra os
/// trechos lidos e as fontes, sem inventar resumo.
class PesquisaWebService {
  PesquisaWebService({
    http.Client? client,
    Future<String> Function(List<Map<String, String>> mensagens)? responder,
    Duration timeout = const Duration(seconds: 12),
  })  : _client = client ?? http.Client(),
        _responder = responder,
        _timeout = timeout;

  final http.Client _client;
  final Future<String> Function(List<Map<String, String>> mensagens)? _responder;
  final Duration _timeout;

  static const _cabecalhos = <String, String>{
    'User-Agent':
        'Mozilla/5.0 (Linux; Android 14) JARVIS-Nova/3.0.6 (app Android)',
    'Accept':
        'text/html,application/xhtml+xml,application/rss+xml,application/xml,application/json;q=0.9,*/*;q=0.8',
    'Accept-Language': 'pt-BR,pt;q=0.9,en;q=0.6',
  };

  Future<ResultadoPesquisaWeb> responder(String texto) async {
    final pedido = pedidoDePesquisa(texto);
    if (pedido == null) {
      throw const PesquisaWebException(
          'Diga o que devo pesquisar. Exemplo: “pesquise sobre energia solar '
          'no Brasil”.');
    }
    return pesquisarPedido(pedido);
  }

  Future<ResultadoPesquisaWeb> pesquisarPedido(PedidoPesquisa pedido) async {
    final termo = pedido.noticias &&
            !RegExp(r'\b(?:noticias?|manchetes?)\b',
                    caseSensitive: false)
                .hasMatch(pedido.consulta)
        ? 'últimas notícias ${pedido.consulta}'
        : pedido.consulta;
    final resultados = await _buscar(termo, consultaOriginal: pedido.consulta);
    final paginas = await _lerPaginas(resultados);

    if (paginas.isEmpty) {
      final fontes = [
        for (final r in resultados.take(4))
          FonteWeb(titulo: r.titulo, url: r.url),
      ];
      final linhas = <String>[
        'Não consegui abrir o conteúdo das páginas, mas a busca encontrou '
            'estes resultados:',
      ];
      for (var i = 0; i < resultados.take(4).length; i++) {
        final r = resultados[i];
        linhas.add('[${i + 1}] ${r.titulo}'
            '${r.resumo.isEmpty ? '' : '\n${r.resumo}'}');
      }
      return ResultadoPesquisaWeb(
        consulta: pedido.consulta,
        texto: linhas.join('\n\n'),
        fontes: fontes,
        usouIa: false,
        aviso: 'As páginas não puderam ser lidas agora; mostro o que a busca '
            'encontrou.',
      );
    }

    final fontes = [for (final p in paginas) p.fonte];
    final mensagens = montarMensagensDePesquisa(pedido, paginas);
    try {
      final resposta = await _responderComIA(mensagens);
      final limpa = resposta.trim();
      if (limpa.isEmpty) {
        throw const PesquisaWebException('O provedor não devolveu resposta.');
      }
      return ResultadoPesquisaWeb(
        consulta: pedido.consulta,
        texto: limpa,
        fontes: fontes,
        usouIa: true,
      );
    } on PesquisaWebException catch (falha) {
      final semProvedor =
          falha.message.startsWith('Nenhum provedor de IA está configurado');
      return ResultadoPesquisaWeb(
        consulta: pedido.consulta,
        texto: respostaLocalDePesquisa(
          paginas,
          aviso: semProvedor
              ? 'Sem provedor de IA configurado; mostro os trechos que li das fontes.'
              : 'Não foi possível resumir com IA agora; mostro os trechos que li das fontes.',
        ),
        fontes: fontes,
        usouIa: false,
        aviso: semProvedor
            ? 'Sem provedor de IA configurado; mostro os trechos que li das fontes.'
            : 'Não foi possível resumir com IA agora; mostro os trechos que li das fontes.',
      );
    } catch (_) {
      const aviso =
          'Não foi possível resumir com IA agora; mostro os trechos que li das fontes.';
      return ResultadoPesquisaWeb(
        consulta: pedido.consulta,
        texto: respostaLocalDePesquisa(paginas, aviso: aviso),
        fontes: fontes,
        usouIa: false,
        aviso: aviso,
      );
    }
  }

  Future<String> _responderComIA(List<Map<String, String>> mensagens) async {
    final injetado = _responder;
    if (injetado != null) return injetado(mensagens);
    final provedor = ProviderService(secrets: PlatformSecretStore());
    try {
      return (await provedor.completeWithFallback(mensagens)).texto;
    } on ProviderException catch (erro) {
      throw PesquisaWebException(erro.message);
    }
  }

  Future<List<ResultadoBuscaWeb>> _buscar(
    String termo, {
    required String consultaOriginal,
  }) async {
    var houveResposta = false;
    try {
      final resposta = await _client
          .get(Uri.parse(urlDeBuscaWebBing(termo)), headers: _cabecalhos)
          .timeout(_timeout);
      houveResposta = true;
      if (resposta.statusCode >= 200 && resposta.statusCode < 300) {
        final itens = lerResultadosBingRss(resposta.body);
        if (itens.isNotEmpty) return itens;
      }
    } catch (_) {
      // Tenta a reserva sem chave antes de dizer que a rede falhou.
    }
    try {
      final resposta = await _client
          .get(Uri.parse(urlDeBuscaWikipedia(consultaOriginal)),
              headers: _cabecalhos)
          .timeout(_timeout);
      houveResposta = true;
      if (resposta.statusCode >= 200 && resposta.statusCode < 300) {
        final itens = lerResultadosWikipedia(resposta.body);
        if (itens.isNotEmpty) return itens;
      }
    } catch (_) {
      // Cai na mensagem de falha de rede abaixo.
    }
    if (!houveResposta) {
      throw const PesquisaWebException(
          'Não foi possível pesquisar na internet agora. Confira o Wi-Fi/5G e '
          'tente de novo.');
    }
    throw PesquisaWebException(
        'A busca não encontrou resultados para “$consultaOriginal”. Tente '
        'outras palavras.');
  }

  Future<List<PaginaLida>> _lerPaginas(List<ResultadoBuscaWeb> resultados) async {
    final candidatos = resultados.take(6).toList();
    final leituras = await Future.wait(candidatos.map(_lerPagina));
    return leituras.whereType<PaginaLida>().take(4).toList();
  }

  Future<PaginaLida?> _lerPagina(ResultadoBuscaWeb resultado) async {
    try {
      final resposta = await _client
          .get(Uri.parse(resultado.url), headers: _cabecalhos)
          .timeout(_timeout);
      if (resposta.statusCode < 200 || resposta.statusCode >= 300) return null;
      final tipo = (resposta.headers['content-type'] ?? '').toLowerCase();
      if (tipo.isNotEmpty &&
          !tipo.contains('text/html') &&
          !tipo.contains('application/xhtml') &&
          !tipo.contains('text/plain')) {
        return null;
      }
      final bytes = resposta.bodyBytes;
      if (bytes.isEmpty) return null;
      final texto = tipo.contains('text/plain')
          ? utf8
              .decode(bytes, allowMalformed: true)
              .replaceAll(RegExp(r'\r\n?'), '\n')
              .trim()
          : extrairTextoHtml(
              tipo.contains('iso-8859-1') || tipo.contains('latin1')
                  ? latin1.decode(bytes, allowInvalid: true)
                  : utf8.decode(bytes, allowMalformed: true),
              limite: 12000,
            );
      if (texto.length < 120) return null;
      return PaginaLida(
        titulo: resultado.titulo,
        url: resultado.url,
        texto: texto,
      );
    } catch (_) {
      return null;
    }
  }
}

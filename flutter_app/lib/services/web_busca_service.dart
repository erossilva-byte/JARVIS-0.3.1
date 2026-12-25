import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../core/web_busca.dart';
import '../core/web_segura.dart';

/// Falha da busca web, já traduzida para o usuário (sem corpo bruto).
class WebBuscaException implements Exception {
  const WebBuscaException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Busca web com citação e proteção SSRF (bloco 7D da Fase 7).
///
/// Fonte pública sem chave: a API de busca e de extratos da Wikipédia em
/// português. **Todo** `GET` passa antes por [motivoUrlBloqueada], sem
/// seguir redirecionamento automático: cada salto é conferido por
/// [redirecionamentoSeguro] e um destino interno (`192.168.x.x`, `localhost`,
/// `10.x`, `172.16–31.x`, `169.254.x`, IPv6 local, `.local`, `file:`, `data:`,
/// credenciais na URL) é recusado sem requisição. A página é lida até o teto
/// de 2 MB e o charset inválido não derruba a leitura.
///
/// Devolve [FonteCitada] com título, link público e trecho da página; nunca
/// inventa trecho. Falha de rede vira [WebBuscaException] com motivo.
class WebBuscaService {
  WebBuscaService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  /// Identificação do app enviada no cabeçalho.
  static const String agenteHttp = 'JARVIS-Nova/3.16.0 (app Android)';

  /// Prazo de cada requisição (e da leitura do corpo).
  static const Duration prazo = Duration(seconds: 15);

  /// Busca [consulta] e devolve até [limite] fontes citáveis.
  Future<List<FonteCitada>> buscar(String consulta, {int limite = 3}) async {
    final limpa = consulta.trim();
    if (limpa.length < 2) {
      throw const WebBuscaException(
          'Diga o que pesquisar na web, por exemplo: “pesquisa energia solar”.');
    }
    final quantos = limite.clamp(1, limiteTextos);
    final urlBusca = Uri.https('pt.wikipedia.org', '/w/api.php', {
      'action': 'query',
      'list': 'search',
      'srsearch': limpa,
      'format': 'json',
      'srlimit': '$quantos',
      'utf8': '1',
    });
    final corpoBusca = await _baixarSeguro(urlBusca);
    final achados = _titulosDaBusca(corpoBusca);
    if (achados.isEmpty) {
      throw WebBuscaException(
          'Nenhuma fonte pública encontrada para “$limpa”. Tente outras palavras.');
    }
    final titulos = [for (final a in achados) a['titulo']!];

    var extratos = <String, String>{};
    try {
      final urlExtratos = Uri.https('pt.wikipedia.org', '/w/api.php', {
        'action': 'query',
        'prop': 'extracts',
        'exintro': '1',
        'explaintext': '1',
        'format': 'json',
        'titles': titulos.join('|'),
        'utf8': '1',
      });
      extratos = _extratosDaResposta(await _baixarSeguro(urlExtratos));
    } catch (_) {
      // Sem extrato, o trecho curto da busca ainda serve de citação.
      extratos = {};
    }

    final fontes = <FonteCitada>[];
    for (final achado in achados) {
      if (fontes.length >= quantos) break;
      final titulo = achado['titulo']!;
      final bruto = extratos[titulo] ?? achado['trecho'] ?? '';
      final trecho = trechoParaCitacao(
        extrairTextoDaPagina(_tirarHtmlBasico(bruto)),
      );
      if (trecho.isEmpty) continue;
      final url = Uri.https(
        'pt.wikipedia.org',
        '/wiki/${Uri.encodeComponent(titulo.replaceAll(' ', '_'))}',
      ).toString();
      if (!urlPermitidaParaBusca(url)) continue;
      fontes.add(FonteCitada(
        titulo: titulo,
        url: url,
        trecho: trecho,
        fonte: 'Wikipédia',
      ));
    }
    if (fontes.isEmpty) {
      throw WebBuscaException(
          'As fontes responderam, mas não devolveram trecho para “$limpa”.');
    }
    return fontes;
  }

  List<Map<String, String>> _titulosDaBusca(String corpo) {
    try {
      final dados = jsonDecode(corpo);
      if (dados is! Map) return const [];
      final query = dados['query'];
      if (query is! Map) return const [];
      final lista = query['search'];
      if (lista is! List) return const [];
      final saida = <Map<String, String>>[];
      for (final item in lista) {
        if (item is! Map) continue;
        final titulo = (item['title'] ?? '').toString().trim();
        if (titulo.isEmpty) continue;
        saida.add({
          'titulo': titulo,
          'trecho': (item['snippet'] ?? '').toString(),
        });
      }
      return saida;
    } catch (_) {
      return const [];
    }
  }

  Map<String, String> _extratosDaResposta(String corpo) {
    try {
      final dados = jsonDecode(corpo);
      if (dados is! Map) return {};
      final query = dados['query'];
      if (query is! Map) return {};
      final paginas = query['pages'];
      if (paginas is! Map) return {};
      final saida = <String, String>{};
      for (final pagina in paginas.values) {
        if (pagina is! Map) continue;
        final titulo = (pagina['title'] ?? '').toString().trim();
        final extract = (pagina['extract'] ?? '').toString().trim();
        if (titulo.isNotEmpty && extract.isNotEmpty) saida[titulo] = extract;
      }
      return saida;
    } catch (_) {
      return {};
    }
  }

  String _tirarHtmlBasico(String texto) =>
      texto.replaceAll(RegExp(r'<[^>]*>'), ' ');

  /// Baixa [inicio] só se o endereço e cada redirecionamento forem públicos.
  Future<String> _baixarSeguro(Uri inicio, {int redirecionamentos = 0}) async {
    if (redirecionamentos > 3) {
      throw const WebBuscaException('A página redirecionou vezes demais.');
    }
    final bloqueio = motivoUrlBloqueada(inicio.toString());
    if (bloqueio != null) {
      throw WebBuscaException('Endereço recusado antes de buscar: $bloqueio.');
    }
    http.StreamedResponse resposta;
    try {
      final pedido = http.Request('GET', inicio)
        ..followRedirects = false
        ..headers.addAll({
          'Accept': 'application/json, text/html;q=0.9, */*',
          'User-Agent': agenteHttp,
        });
      resposta = await _client.send(pedido).timeout(prazo);
    } on TimeoutException {
      throw const WebBuscaException(
          'A fonte demorou mais de 15 segundos para responder. Tente de novo.');
    } on http.ClientException {
      throw const WebBuscaException(
          'Não foi possível alcançar a fonte. Confira a conexão e tente de novo.');
    } on ArgumentError {
      throw const WebBuscaException('O endereço da busca ficou inválido.');
    }
    if (resposta.isRedirect ||
        const [301, 302, 303, 307, 308].contains(resposta.statusCode)) {
      final local = resposta.headers['location'] ?? '';
      final destino = local.isEmpty ? null : inicio.resolve(local);
      if (destino == null ||
          !redirecionamentoSeguro(inicio.toString(), destino.toString())) {
        final motivo = destino == null
            ? 'sem destino'
            : motivoUrlBloqueada(destino.toString());
        throw WebBuscaException(
            'Redirecionamento recusado: ${motivo ?? 'endereço bloqueado'}.');
      }
      return _baixarSeguro(destino, redirecionamentos: redirecionamentos + 1);
    }
    if (resposta.statusCode < 200 || resposta.statusCode >= 300) {
      throw WebBuscaException('A fonte respondeu HTTP ${resposta.statusCode}.');
    }
    final bytes = <int>[];
    try {
      await for (final pedaco in resposta.stream.timeout(prazo)) {
        bytes.addAll(pedaco);
        if (bytes.length > limiteBytesPagina) {
          throw const WebBuscaException(
              'A página passa do limite de 2 MB e foi descartada.');
        }
      }
    } on TimeoutException {
      throw const WebBuscaException(
          'A fonte demorou mais de 15 segundos para enviar a página.');
    }
    return utf8.decode(bytes, allowMalformed: true);
  }
}

/// Pesquisa na internet — pedido, leitura de resultados e de páginas.
///
/// Este arquivo é Dart puro: não usa Flutter nem rede. Ele decide quando a
/// pessoa pediu uma pesquisa, lê o RSS da busca, extrai o texto legível das
/// páginas e monta as mensagens para o provedor de IA responder citando as
/// fontes. Quem baixa as páginas é `PesquisaWebService`.
library;

import 'dart:convert';

import 'palco.dart' show linkSeguro;
import 'texto_ptbr.dart';

class PedidoPesquisa {
  const PedidoPesquisa({
    required this.consulta,
    required this.textoOriginal,
    this.noticias = false,
  });

  final String consulta;
  final String textoOriginal;
  final bool noticias;
}

class ResultadoBuscaWeb {
  const ResultadoBuscaWeb({
    required this.titulo,
    required this.url,
    this.resumo = '',
  });

  final String titulo;
  final String url;
  final String resumo;
}

/// Página cujo conteúdo foi baixado e lido.
class PaginaLida {
  const PaginaLida({
    required this.titulo,
    required this.url,
    required this.texto,
  });

  final String titulo;
  final String url;
  final String texto;

  FonteWeb get fonte => FonteWeb(titulo: titulo, url: url);
}

/// Link mostrado como fonte da resposta.
class FonteWeb {
  const FonteWeb({required this.titulo, required this.url});

  final String titulo;
  final String url;

  Map<String, Object?> paraJson() => {'titulo': titulo, 'url': url};

  static FonteWeb? deJson(Object? bruto) {
    if (bruto is! Map) return null;
    final titulo = (bruto['titulo'] ?? '').toString().trim();
    final url = (bruto['url'] ?? '').toString().trim();
    if (titulo.isEmpty || !linkSeguro(url)) return null;
    return FonteWeb(titulo: titulo, url: url);
  }
}

String _semAcento(String texto) => semAcentoTexto(texto).toLowerCase();

String _limparEspacos(String texto) =>
    texto.replaceAll(RegExp(r'\s+'), ' ').trim();

String _semChamado(String texto) {
  var t = texto.trim();
  var mudou = true;
  while (mudou) {
    mudou = false;
    final antes = t;
    t = t
        .replaceFirst(
            RegExp(r'^(?:oi|ol[aá]|ei|jarvis|ultron)[,!:;\s]+',
                caseSensitive: false),
            '')
        .trim();
    t = t
        .replaceFirst(
            RegExp(r'^(?:por favor[, ]+|pode\s+|poderia\s+)', caseSensitive: false),
            '')
        .trim();
    t = t
        .replaceFirst(
            RegExp(
                r'^(?:quero que voc[eê]|preciso que voc[eê]|me ajuda a|me ajude a)\s+',
                caseSensitive: false),
            '')
        .trim();
    if (t != antes) mudou = true;
  }
  return t;
}

String _limparConsulta(String bruto) {
  var q = bruto.trim();
  q = q.replaceFirst(
      RegExp(r'^(?:sobre|por|a respeito de|acerca de|informa[cç][oõ]es sobre)\s+',
          caseSensitive: false),
      '');
  q = q.replaceAll(
      RegExp(
          r'\s+(?:e\s+)?(?:cite|mostre|mostra|traga|traz|diga|informe)\s+(?:as\s+|os\s+)?fontes.*$',
          caseSensitive: false),
      '');
  q = q.replaceAll(
      RegExp(r'\s+(?:na internet|na web|no google|online)\s*$',
          caseSensitive: false),
      '');
  q = q.replaceAll(RegExp(r'\s+(?:com fontes|com as fontes)\s*$', caseSensitive: false), '');
  q = q.replaceAll(RegExp(r'''^["“”'`]+|["“”'`]+$'''), '');
  q = q.replaceAll(RegExp(r'[?!.\s]+$'), '');
  return _limparEspacos(q);
}

const _verbosPesquisa = r'(?:pesquise|pesquisa|pesquisar|pesquisem|procure|procura|procurar|procurem|busque|busca|buscar|busquem|consulte|consulta|consultar|consultem|verifique|verifica|verificar|confira|conferir|conferem|olhe|olha|olhar)';
const _verbosSoPesquisa = r'(?:pesquise|pesquisa|pesquisar|pesquisem|verifique|verifica|verificar|consulte|consulta|consultar|confira|conferir|cheque|checar)';
const _naRede = r'(?:(?:na|no)\s+(?:internet|web|google)|online)';
const _preposicao = r'(?:(?:sobre|por|a\s+respeito\s+de|acerca\s+de)\s+)?';

/// Reconhece um pedido explícito de pesquisa na internet.
///
/// Devolve `null` para conversa comum, tarefas, e-mail e pedidos de mídia como
/// “mostra fotos de…”. “Pesquise sobre X”, “procure na internet X” e
/// “pesquise X na internet” viram pesquisa com resposta e fontes.
PedidoPesquisa? pedidoDePesquisa(String texto) {
  final original = texto.trim();
  if (original.length < 4) return null;
  final base = _semAcento(original);
  if (RegExp(r'\b(?:marcar|marca|criar|crie|adicionar|adiciona|anotar|anota|lembrar)\s+(?:uma\s+)?(?:tarefa|lembrete)\b')
      .hasMatch(base)) {
    return null;
  }
  if (RegExp(r'\b(?:enviar|envie|manda|mande|preparar|prepare|escrever|escreve|compor)\s+(?:um\s+)?(?:e-?mail|email|correio)\b')
      .hasMatch(base)) {
    return null;
  }
  final semChamado = _semChamado(original);
  String? bruto;

  final depoisDaRede = RegExp(
          '^$_verbosPesquisa' r'\s+' '$_naRede' r'\s+' '$_preposicao' r'(.+)$',
          caseSensitive: false)
      .firstMatch(semChamado);
  if (depoisDaRede != null) {
    bruto = depoisDaRede.group(1);
  }
  if (bruto == null) {
    final redeNoFim = RegExp(
            '^$_verbosPesquisa' r'\s+(.+?)\s+' '$_naRede' r'\s*$',
            caseSensitive: false)
        .firstMatch(semChamado);
    if (redeNoFim != null) {
      bruto = redeNoFim.group(1);
    }
  }
  if (bruto == null) {
    final soVerbo = RegExp(
            '^$_verbosSoPesquisa' r'\s+' '$_preposicao' r'(.+)$',
            caseSensitive: false)
        .firstMatch(semChamado);
    if (soVerbo != null) {
      bruto = soVerbo.group(1);
    }
  }
  if (bruto == null) return null;
  final consulta = _limparConsulta(bruto);
  if (consulta.length < 2) return null;
  return PedidoPesquisa(
    consulta: consulta,
    textoOriginal: original,
    noticias: RegExp(r'\b(?:noticias?|manchetes?|ultimas noticias|novidades)\b')
        .hasMatch(_semAcento(consulta)),
  );
}

/// Endereço da busca geral no Bing em RSS (sem chave, em português).
String urlDeBuscaWebBing(String consulta) {
  final termo = Uri.encodeQueryComponent(consulta.trim());
  return 'https://www.bing.com/search?format=rss&q=$termo'
      '&setlang=pt-BR&cc=BR&count=10';
}

/// Reserva sem chave: busca de artigos na Wikipédia em português.
String urlDeBuscaWikipedia(String consulta) {
  final termo = Uri.encodeQueryComponent(consulta.trim());
  return 'https://pt.wikipedia.org/w/api.php?action=query&format=json'
      '&formatversion=2&generator=search&gsrnamespace=0&gsrsearch=$termo'
      '&gsrlimit=4&prop=extracts&explaintext=1&exintro=1&exsentences=3'
      '&redirects=1';
}

String _conteudoTag(String bloco, String tag) {
  final achado = RegExp('<$tag\\b[^>]*>(.*?)</$tag>',
          caseSensitive: false, dotAll: true)
      .firstMatch(bloco);
  return achado?.group(1) ?? '';
}

String _textoXml(String bruto) {
  var s = bruto.replaceAllMapped(
      RegExp(r'<!\[CDATA\[(.*?)\]\]>', dotAll: true), (m) => m.group(1) ?? '');
  s = s.replaceAll(RegExp(r'<[^>]+>'), ' ');
  s = decodificarEntidadesHtml(s);
  return _limparEspacos(s);
}

bool _urlDeArquivo(Uri uri) {
  final caminho = uri.path.toLowerCase();
  const ruins = [
    '.pdf',
    '.zip',
    '.rar',
    '.7z',
    '.exe',
    '.apk',
    '.doc',
    '.docx',
    '.xls',
    '.xlsx',
    '.ppt',
    '.pptx',
    '.mp3',
    '.mp4',
    '.jpg',
    '.jpeg',
    '.png',
    '.gif',
    '.webp',
  ];
  return ruins.any(caminho.endsWith);
}

String _chaveUrl(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null) return url.toLowerCase();
  final host = uri.host.toLowerCase().replaceFirst(RegExp(r'^www\.'), '');
  final caminho = uri.path.replaceAll(RegExp(r'/+$'), '');
  return '$host$caminho';
}

/// Lê os itens do RSS de resultados do Bing.
List<ResultadoBuscaWeb> lerResultadosBingRss(String xml, {int limite = 8}) {
  final itens = <ResultadoBuscaWeb>[];
  final vistos = <String>{};
  final blocos = RegExp(r'<item\b[^>]*>(.*?)</item>',
          caseSensitive: false, dotAll: true)
      .allMatches(xml);
  for (final bloco in blocos) {
    final corpo = bloco.group(1) ?? '';
    final titulo = _textoXml(_conteudoTag(corpo, 'title'));
    final link = decodificarEntidadesHtml(_conteudoTag(corpo, 'link').trim());
    final resumo = _textoXml(_conteudoTag(corpo, 'description'));
    if (titulo.isEmpty || !linkSeguro(link)) continue;
    final uri = Uri.tryParse(link);
    if (uri == null || !uri.hasAuthority || _urlDeArquivo(uri)) continue;
    if (!vistos.add(_chaveUrl(link))) continue;
    itens.add(ResultadoBuscaWeb(titulo: titulo, url: link, resumo: resumo));
    if (itens.length >= limite) break;
  }
  return itens;
}

/// Lê a reserva da Wikipédia (busca + introdução dos artigos).
List<ResultadoBuscaWeb> lerResultadosWikipedia(String corpo, {int limite = 4}) {
  late final Object? dados;
  try {
    dados = jsonDecode(corpo);
  } catch (_) {
    return const [];
  }
  if (dados is! Map) return const [];
  final query = dados['query'];
  if (query is! Map) return const [];
  final pages = query['pages'];
  if (pages is! List) return const [];
  final itens = <ResultadoBuscaWeb>[];
  for (final page in pages) {
    if (page is! Map) continue;
    final titulo = (page['title'] ?? '').toString().trim();
    if (titulo.isEmpty) continue;
    final url =
        'https://pt.wikipedia.org/wiki/${Uri.encodeComponent(titulo.replaceAll(' ', '_'))}';
    if (!linkSeguro(url)) continue;
    final resumo = _limparEspacos((page['extract'] ?? '').toString());
    itens.add(ResultadoBuscaWeb(titulo: titulo, url: url, resumo: resumo));
    if (itens.length >= limite) break;
  }
  return itens;
}

/// Decodifica as entidades HTML mais comuns, inclusive numéricas.
String decodificarEntidadesHtml(String texto) {
  return texto.replaceAllMapped(
      RegExp(r'&(#x[0-9a-fA-F]+|#[0-9]+|[a-zA-Z]+);'), (m) {
    final entidade = m.group(1)!;
    final minuscula = entidade.toLowerCase();
    switch (minuscula) {
      case 'nbsp':
      case 'ensp':
      case 'emsp':
        return ' ';
      case 'amp':
        return '&';
      case 'quot':
        return '"';
      case 'apos':
        return "'";
      case 'lt':
        return '<';
      case 'gt':
        return '>';
      case 'hellip':
        return '…';
      case 'ndash':
      case 'mdash':
        return '–';
      case 'ordm':
        return 'º';
      case 'ordf':
        return 'ª';
      case 'ccedil':
        return 'ç';
      case 'atilde':
        return 'ã';
      case 'otilde':
        return 'õ';
      case 'acirc':
        return 'â';
      case 'ecirc':
        return 'ê';
      case 'ocirc':
        return 'ô';
      case 'aacute':
        return 'á';
      case 'eacute':
        return 'é';
      case 'iacute':
        return 'í';
      case 'oacute':
        return 'ó';
      case 'uacute':
        return 'ú';
      case 'agrave':
        return 'à';
    }
    int? codigo;
    if (minuscula.startsWith('#x')) {
      codigo = int.tryParse(minuscula.substring(2), radix: 16);
    } else if (minuscula.startsWith('#')) {
      codigo = int.tryParse(minuscula.substring(1));
    }
    if (codigo == null ||
        codigo <= 0 ||
        codigo > 0x10ffff ||
        (codigo >= 0xd800 && codigo <= 0xdfff)) {
      return m.group(0)!;
    }
    return String.fromCharCode(codigo);
  });
}

String _maiorBloco(String html, String tag) {
  var maior = '';
  for (final m in RegExp('<$tag\\b[^>]*>(.*?)</$tag>',
          caseSensitive: false, dotAll: true)
      .allMatches(html)) {
    final conteudo = m.group(1) ?? '';
    if (conteudo.length > maior.length) maior = conteudo;
  }
  return maior;
}

/// Extrai o texto legível de uma página HTML.
///
/// Remove scripts, estilos, menus e rodapés, usa o miolo (`article`, `main` ou
/// `body`) e decodifica entidades. Não executa JavaScript: páginas que só
/// mostram conteúdo depois de scripts podem voltar vazias ou curtas — o
/// serviço então tenta a próxima fonte em vez de inventar texto.
String extrairTextoHtml(String html, {int limite = 12000}) {
  if (html.trim().isEmpty) return '';
  var s = html;
  s = s.replaceAll(RegExp(r'<!--.*?-->', dotAll: true), ' ');
  s = s.replaceAll(
      RegExp(
          r'<(script|style|noscript|svg|template|iframe|canvas|nav|aside|form|footer|header)\b[^>]*>.*?</\1>',
          caseSensitive: false, dotAll: true),
      ' ');
  final artigo = _maiorBloco(s, 'article');
  final principal = _maiorBloco(s, 'main');
  final corpo = _maiorBloco(s, 'body');
  if (artigo.length >= 400) {
    s = artigo;
  } else if (principal.length >= 300) {
    s = principal;
  } else if (corpo.length >= 200) {
    s = corpo;
  }
  s = s.replaceAll(
      RegExp(r'<(?:br\s*/?|/(?:p|div|li|h[1-6]|section|article|tr|td|blockquote|pre))[^>]*>',
          caseSensitive: false),
      '\n');
  s = s.replaceAll(RegExp(r'<[^>]+>'), ' ');
  s = decodificarEntidadesHtml(s);
  final linhas = <String>[];
  for (final bruta in s.split('\n')) {
    final linha = _limparEspacos(bruta);
    if (linha.isEmpty) continue;
    // Linhas muito curtas são menus, botões ou migalhas: não viram conteúdo.
    if (linha.length < 25 && !RegExp(r'[.!?]$').hasMatch(linha)) continue;
    linhas.add(linha);
  }
  var texto = linhas.join('\n').trim();
  if (texto.length > limite) {
    texto = '${texto.substring(0, limite).trimRight()}…';
  }
  return texto;
}

const _vazias = <String>{
  'a', 'o', 'as', 'os', 'um', 'uma', 'de', 'do', 'da', 'dos', 'das', 'e',
  'em', 'no', 'na', 'nos', 'nas', 'para', 'por', 'com', 'sem', 'sobre',
  'que', 'qual', 'quais', 'como', 'quando', 'onde', 'porque', 'voce', 'seu',
  'sua', 'the', 'of', 'and', 'to', 'in', 'is', 'what', 'how',
  'mais', 'muito', 'pode', 'me', 'meu', 'minha', 'ser', 'sao', 'foi', 'tem',
};

List<String> _termosDaConsulta(String consulta) {
  final normal = _semAcento(consulta).replaceAll(RegExp(r'[^a-z0-9\s]'), ' ');
  return normal
      .split(RegExp(r'\s+'))
      .where((p) => p.length >= 3 && !_vazias.contains(p))
      .toSet()
      .toList();
}

/// Escolhe os parágrafos mais ligados à consulta, sem estourar o limite.
String trechosRelevantes(String texto, String consulta, {int limite = 1800}) {
  final linhas = texto
      .split(RegExp(r'\n+'))
      .map(_limparEspacos)
      .where((l) => l.length >= 40)
      .toList();
  if (linhas.isEmpty) {
    final unico = _limparEspacos(texto);
    if (unico.length <= limite) return unico;
    return '${unico.substring(0, limite).trimRight()}…';
  }
  final termos = _termosDaConsulta(consulta);
  final pontos = <int, int>{};
  for (var i = 0; i < linhas.length; i++) {
    final normal = _semAcento(linhas[i]);
    var p = 0;
    for (final termo in termos) {
      if (normal.contains(termo)) p += 1;
    }
    pontos[i] = p;
  }
  final ordenadas = List<int>.generate(linhas.length, (i) => i)
    ..sort((a, b) {
      final porPontos = (pontos[b] ?? 0).compareTo(pontos[a] ?? 0);
      return porPontos != 0 ? porPontos : a.compareTo(b);
    });
  final escolhidos = <int>{0};
  for (final i in ordenadas) {
    if ((pontos[i] ?? 0) > 0) escolhidos.add(i);
    if (escolhidos.length >= 4) break;
  }
  for (final i in ordenadas) {
    if (escolhidos.length >= 7) break;
    escolhidos.add(i);
  }
  final indices = escolhidos.toList()..sort();
  final saida = StringBuffer();
  for (final i in indices) {
    final linha = linhas[i];
    final restante = limite - saida.length;
    if (restante <= 40) break;
    if (saida.isNotEmpty) saida.write('\n\n');
    if (linha.length <= restante) {
      saida.write(linha);
    } else {
      saida.write('${linha.substring(0, restante - 1).trimRight()}…');
      break;
    }
  }
  return saida.toString().trim();
}

/// Mensagens enviadas ao provedor com o conteúdo lido e a ordem das fontes.
List<Map<String, String>> montarMensagensDePesquisa(
  PedidoPesquisa pedido,
  List<PaginaLida> paginas,
) {
  final fontes = StringBuffer();
  for (var i = 0; i < paginas.length; i++) {
    final pagina = paginas[i];
    final trecho = trechosRelevantes(pagina.texto, pedido.consulta);
    fontes.writeln('[${i + 1}] ${pagina.titulo}');
    fontes.writeln('URL: ${pagina.url}');
    fontes.writeln('Conteúdo lido da página:');
    fontes.writeln(trecho);
    fontes.writeln();
  }
  return [
    {
      'role': 'system',
      'content': 'Você é o JARVIS Nova, assistente em português do Brasil. '
          'Responda à pergunta usando SOMENTE o conteúdo das fontes numeradas '
          'abaixo. Sempre indique de onde veio cada informação com o número da '
          'fonte entre colchetes, como [1] ou [2]. Se as fontes não tiverem a '
          'resposta, diga com clareza o que não foi encontrado nelas; não '
          'invente fatos, números, datas nem endereços. Não escreva uma lista '
          'de links no fim da resposta: o aplicativo mostra as fontes '
          'clicáveis separadamente. Seja direto e útil.',
    },
    {
      'role': 'user',
      'content': 'Pergunta: ${pedido.textoOriginal}\n\n'
          'Fontes lidas na internet (use apenas elas):\n\n$fontes',
    },
  ];
}

/// Resposta local quando não há provedor de IA: mostra os trechos lidos.
String respostaLocalDePesquisa(
  List<PaginaLida> paginas, {
  String aviso = '',
  int limitePorFonte = 380,
}) {
  final partes = <String>[];
  if (aviso.trim().isNotEmpty) partes.add(aviso.trim());
  partes.add('Encontrei e li ${paginas.length} fonte(s) na internet:');
  for (var i = 0; i < paginas.length; i++) {
    final trecho = trechosRelevantes(paginas[i].texto, '',
            limite: limitePorFonte)
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    partes.add('[${i + 1}] ${paginas[i].titulo}\n$trecho');
  }
  return partes.join('\n\n');
}

/// Texto completo com os links das fontes, para copiar, compartilhar ou falar.
String textoComFontes(String texto, List<FonteWeb> fontes) {
  final limpo = texto.trim();
  if (fontes.isEmpty) return limpo;
  final linhas = <String>[limpo, '', 'Fontes:'];
  for (var i = 0; i < fontes.length; i++) {
    linhas.add('[${i + 1}] ${fontes[i].titulo} — ${fontes[i].url}');
  }
  return linhas.join('\n');
}

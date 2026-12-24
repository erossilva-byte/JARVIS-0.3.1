/// Busca web com extração e citação (bloco 7D da Fase 7).
///
/// Regras puras: limpar HTML bruto em texto legível, cortar trecho para
/// citação, reconhecer o pedido “pesquisa X” e montar o resumo **só** com o
/// trecho de cada fonte — sem fonte, o resumo diz que não encontrou; nunca
/// inventa conteúdo.
///
/// Dart puro: sem Flutter e sem rede. Quem baixa é
/// `services/web_busca_service.dart`, sempre depois da proteção SSRF de
/// `core/web_segura.dart`.
library;

import 'web_segura.dart';

/// Limite de caracteres guardados do texto extraído de uma página.
const limiteCaracteresTexto = 24000;

/// Limite de caracteres de um trecho de citação.
const limiteCaracteresCitacao = 240;

/// Resultado bruto de uma busca web.
class ResultadoBuscaWeb {
  const ResultadoBuscaWeb({
    required this.titulo,
    required this.url,
    required this.trecho,
    required this.fonte,
  });

  final String titulo;
  final String url;
  final String trecho;
  final String fonte;

  Map<String, Object?> paraJson() => {
        'titulo': titulo,
        'url': url,
        'trecho': trecho,
        'fonte': fonte,
      };

  static ResultadoBuscaWeb? deJson(Object? bruto) {
    if (bruto is! Map) return null;
    final titulo = (bruto['titulo'] ?? '').toString().trim();
    final url = (bruto['url'] ?? '').toString().trim();
    if (titulo.isEmpty || url.isEmpty) return null;
    return ResultadoBuscaWeb(
      titulo: titulo,
      url: url,
      trecho: (bruto['trecho'] ?? '').toString(),
      fonte: (bruto['fonte'] ?? '').toString(),
    );
  }
}

/// Fonte citada no chat: título, link e trecho da página.
class FonteCitada {
  const FonteCitada({
    required this.titulo,
    required this.url,
    required this.trecho,
    this.fonte = '',
  });

  final String titulo;
  final String url;
  final String trecho;
  final String fonte;

  Map<String, Object?> paraJson() => {
        'titulo': titulo,
        'url': url,
        'trecho': trecho,
        'fonte': fonte,
      };

  static FonteCitada? deJson(Object? bruto) {
    if (bruto is! Map) return null;
    final titulo = (bruto['titulo'] ?? '').toString().trim();
    final url = (bruto['url'] ?? '').toString().trim();
    if (titulo.isEmpty || !urlPermitidaParaBusca(url)) return null;
    return FonteCitada(
      titulo: titulo,
      url: url,
      trecho: (bruto['trecho'] ?? '').toString(),
      fonte: (bruto['fonte'] ?? '').toString(),
    );
  }

  ResultadoBuscaWeb get comoResultado => ResultadoBuscaWeb(
        titulo: titulo,
        url: url,
        trecho: trecho,
        fonte: fonte,
      );
}

final _blocoRemovido = RegExp(
  r'<(script|style|noscript|svg|template|head)\b[^>]*>[\s\S]*?</\1\s*>',
  caseSensitive: false,
);
final _comentario = RegExp(r'<!--[\s\S]*?-->');
final _tag = RegExp(r'<[^>]*>');
final _espacos = RegExp(r'\s+');

const _entidades = <String, String>{
  '&amp;': '&',
  '&lt;': '<',
  '&gt;': '>',
  '&quot;': '"',
  '&#39;': "'",
  '&apos;': "'",
  '&nbsp;': ' ',
  '&aacute;': 'á',
  '&eacute;': 'é',
  '&iacute;': 'í',
  '&oacute;': 'ó',
  '&uacute;': 'ú',
  '&atilde;': 'ã',
  '&otilde;': 'õ',
  '&acirc;': 'â',
  '&ecirc;': 'ê',
  '&ocirc;': 'ô',
  '&ccedil;': 'ç',
  '&ordm;': 'º',
  '&ordf;': 'ª',
};

String _decodificarEntidades(String texto) {
  var saida = texto;
  for (final e in _entidades.entries) {
    saida = saida.replaceAll(e.key, e.value);
    final maiuscula = e.key.toUpperCase();
    if (maiuscula != e.key) saida = saida.replaceAll(maiuscula, e.value);
  }
  saida = saida.replaceAllMapped(RegExp(r'&#(\d+);'), (m) {
    final codigo = int.tryParse(m.group(1) ?? '');
    if (codigo == null || codigo <= 0 || codigo > 0x10FFFF) return ' ';
    try {
      return String.fromCharCode(codigo);
    } catch (_) {
      return ' ';
    }
  });
  saida = saida.replaceAllMapped(RegExp(r'&#x([0-9a-fA-F]+);'), (m) {
    final codigo = int.tryParse(m.group(1) ?? '', radix: 16);
    if (codigo == null || codigo <= 0 || codigo > 0x10FFFF) return ' ';
    try {
      return String.fromCharCode(codigo);
    } catch (_) {
      return ' ';
    }
  });
  return saida;
}

/// Extrai o título `<title>` da página, ou vazio.
String tituloDaPagina(String html) {
  final achado = RegExp(r'<title[^>]*>([\s\S]*?)</title>',
          caseSensitive: false)
      .firstMatch(html);
  if (achado == null) return '';
  return _decodificarEntidades(achado.group(1) ?? '')
      .replaceAll(_espacos, ' ')
      .trim();
}

/// Converte HTML em texto legível: tira script/style/head, comentários e tags,
/// decodifica entidades, junta espaços e corta no limite. HTML quebrado não
/// lança: devolve o que foi possível extrair.
String extrairTextoDaPagina(
  String html, {
  int limite = limiteCaracteresTexto,
}) {
  if (html.trim().isEmpty || limite <= 0) return '';
  var texto = html
      .replaceAll(_comentario, ' ')
      .replaceAll(_blocoRemovido, ' ');
  // Bloco removido sem fechamento (HTML cortado): tira até o fim.
  texto = texto.replaceAll(
      RegExp(r'<(script|style|noscript)\b[^>]*>[\s\S]*$',
          caseSensitive: false),
      ' ');
  texto = texto.replaceAll(RegExp(r'<(br|/p|/div|/li|/tr|/h[1-6])\b[^>]*>',
          caseSensitive: false), ' ');
  texto = texto.replaceAll(_tag, ' ');
  texto = _decodificarEntidades(texto);
  texto = texto.replaceAll(_espacos, ' ').trim();
  if (texto.length <= limite) return texto;
  var corte = texto.substring(0, limite);
  final ultimoEspaco = corte.lastIndexOf(' ');
  if (ultimoEspaco > limite * 0.6) corte = corte.substring(0, ultimoEspaco);
  return corte.trim();
}

/// Trecho curto da página para citar: sem quebras, cortado em palavra inteira
/// com reticências quando passa do limite.
String trechoParaCitacao(
  String texto, {
  int maxCaracteres = limiteCaracteresCitacao,
}) {
  final limpo = texto.replaceAll(_espacos, ' ').trim();
  if (limpo.isEmpty || maxCaracteres <= 1) return '';
  if (limpo.length <= maxCaracteres) return limpo;
  var corte = limpo.substring(0, maxCaracteres - 1);
  final ultimoEspaco = corte.lastIndexOf(' ');
  if (ultimoEspaco > maxCaracteres * 0.5) {
    corte = corte.substring(0, ultimoEspaco);
  }
  return '${corte.trimRight()}…';
}

final _verboDeBusca = RegExp(
  r'^(?:(?:jarvis|por favor)[, ]+)?(?:pesquisa|pesquisar|pesquise|busca|buscar|'
  r'busque|procura|procurar|procure)\b\s*(.*)$',
  caseSensitive: false,
);
final _cortaResumo = RegExp(
  r'\s+e\s+(?:me\s+)?(?:resume|resuma|resumir|resumo|diga|dizer|fale|falar|'
  r'explique|explicar)\b.*$',
  caseSensitive: false,
);
final _comecaPergunta = RegExp(
  r'^(?:como|por que|porque|o que|qual|quais|quando|onde|quem)\b',
  caseSensitive: false,
);

/// Consulta de busca quando o pedido é “pesquisa X” (ou “busca X e me
/// resume”), ou `null` quando é outra coisa. Corta o pedido de resumo do fim.
String? consultaDeBuscaWeb(String texto) {
  final original = texto.trim();
  if (original.length < 4) return null;
  final achado = _verboDeBusca.firstMatch(original);
  if (achado == null) return null;
  var consulta = (achado.group(1) ?? '').trim();
  consulta = consulta.replaceAll(_cortaResumo, '').trim();
  consulta = consulta
      .replaceFirst(RegExp(r'^(?:na internet|na web|no google|a[ií])\s+',
          caseSensitive: false), '')
      .replaceFirst(RegExp(r'^(?:sobre|por)\s+', caseSensitive: false), '')
      .replaceAll(RegExp(r'''^["“”'`]+|["“”'`]+$'''), '')
      .replaceAll(RegExp(r'[?!.]+$'), '')
      .trim();
  if (consulta.length < 2) return null;
  if (_comecaPergunta.hasMatch(consulta)) return null;
  return consulta;
}

/// Monta o resumo com citação. Usa só os trechos recebidos: fonte sem trecho,
/// URL bloqueada ou repetida é descartada. Sem fonte válida, diz que não
/// encontrou — não inventa resumo.
String montarResumoComFontes(
  String consulta,
  List<FonteCitada> fontes, {
  int maxFontes = 3,
}) {
  final limpa = consulta.trim();
  final validas = <FonteCitada>[];
  final vistos = <String>{};
  for (final f in fontes) {
    if (validas.length >= maxFontes.clamp(1, limiteTextos)) break;
    final trecho = f.trecho.trim();
    if (trecho.isEmpty) continue;
    if (!urlPermitidaParaBusca(f.url)) continue;
    if (!vistos.add(f.url)) continue;
    validas.add(FonteCitada(
      titulo: f.titulo.trim().isEmpty ? f.url : f.titulo.trim(),
      url: f.url.trim(),
      trecho: trecho,
      fonte: f.fonte.trim(),
    ));
  }
  if (validas.isEmpty) {
    return limpa.isEmpty
        ? 'Não encontrei fontes para resumir.'
        : 'Não encontrei fontes para resumir “$limpa”.';
  }
  final paragrafos = <String>[
    for (final f in validas)
      '${f.trecho} — Fonte: ${f.titulo} (${f.url})',
  ];
  final total = validas.length;
  return 'Resumo de “$limpa” com $total '
      '${total == 1 ? 'fonte citada' : 'fontes citadas'}:\n\n'
      '${paragrafos.join('\n\n')}';
}

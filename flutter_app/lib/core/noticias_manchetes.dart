/// Notícias (Fase 4) — 3 manchetes com fonte, cache e deduplicação.
///
/// Reutiliza o RSS do Google Notícias que o palco já lê (`palco.dart`).
/// Nada aqui faz rede: o serviço busca o XML e passa para cá.
library;

import 'dart:convert';

import 'palco.dart';

/// Manchete curta mostrada por voz ou na tela.
class Manchete {
  const Manchete({
    required this.titulo,
    required this.fonte,
    required this.url,
    this.data = '',
  });

  final String titulo;
  final String fonte;
  final String url;
  final String data;

  Map<String, Object?> paraJson() =>
      {'titulo': titulo, 'fonte': fonte, 'url': url, 'data': data};

  static Manchete deJson(Object? bruto) {
    if (bruto is! Map) return const Manchete(titulo: '', fonte: '', url: '');
    return Manchete(
      titulo: (bruto['titulo'] ?? '').toString(),
      fonte: (bruto['fonte'] ?? '').toString(),
      url: (bruto['url'] ?? '').toString(),
      data: (bruto['data'] ?? '').toString(),
    );
  }
}

/// Cache de manchetes com validade.
class CacheManchetes {
  const CacheManchetes({
    this.consulta = '',
    this.quandoMs = 0,
    this.manchetes = const [],
  });

  static const Duration validade = Duration(minutes: 30);

  final String consulta;
  final int quandoMs;
  final List<Manchete> manchetes;

  bool valido({required int agoraMs}) =>
      quandoMs > 0 &&
      manchetes.isNotEmpty &&
      agoraMs - quandoMs >= 0 &&
      agoraMs - quandoMs <= validade.inMilliseconds;

  Map<String, Object?> paraJson() => {
        'consulta': consulta,
        'quandoMs': quandoMs,
        'manchetes': [for (final m in manchetes) m.paraJson()],
      };

  static CacheManchetes deJson(Object? bruto) {
    Object? dados = bruto;
    if (dados is String) {
      try {
        dados = jsonDecode(dados);
      } catch (_) {
        return const CacheManchetes();
      }
    }
    if (dados is! Map) return const CacheManchetes();
    final lista = <Manchete>[];
    final itens = dados['manchetes'];
    if (itens is List) {
      for (final item in itens) {
        final m = Manchete.deJson(item);
        if (m.titulo.isNotEmpty) lista.add(m);
      }
    }
    return CacheManchetes(
      consulta: (dados['consulta'] ?? '').toString(),
      quandoMs: dados['quandoMs'] is num
          ? (dados['quandoMs'] as num).toInt()
          : 0,
      manchetes: lista,
    );
  }
}

const _semAcentoDe = 'áàâãäéèêëíìîïóòôõöúùûüç';
const _semAcentoPara = 'aaaaaeeeeiiiiooooouuuuc';

/// Minúscula, sem acento e sem pontuação, para comparar títulos.
String normalizarTituloNoticia(String titulo) {
  final saida = StringBuffer();
  for (final rune in titulo.toLowerCase().runes) {
    final c = String.fromCharCode(rune);
    final i = _semAcentoDe.indexOf(c);
    saida.write(i < 0 ? c : _semAcentoPara[i]);
  }
  return saida
      .toString()
      .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

/// Extrai até [limite] manchetes (padrão 3), sem repetir título nem link.
List<Manchete> extrairManchetes(String xml, {int limite = 3}) {
  if (limite <= 0) return const [];
  final itens = lerNoticiasDoRss(xml);
  final vistosTitulo = <String>{};
  final vistosUrl = <String>{};
  final saida = <Manchete>[];
  for (final ItemPalco item in itens) {
    final titulo = item.titulo.trim();
    final url = item.url.trim();
    if (titulo.isEmpty || url.isEmpty) continue;
    final chave = normalizarTituloNoticia(titulo);
    if (chave.isEmpty || !vistosTitulo.add(chave)) continue;
    if (!vistosUrl.add(url)) continue;
    saida.add(Manchete(
      titulo: titulo,
      fonte: item.fonte.trim().isEmpty ? 'Google Notícias' : item.fonte.trim(),
      url: url,
      data: item.detalhe,
    ));
    if (saida.length >= limite) break;
  }
  return saida;
}

/// Frase falada com as manchetes e a fonte.
String resumoManchetes(List<Manchete> manchetes) {
  final validas = [for (final m in manchetes) if (m.titulo.isNotEmpty) m];
  if (validas.isEmpty) return 'Não encontrei manchetes agora.';
  final partes = <String>[];
  for (var i = 0; i < validas.length; i++) {
    final m = validas[i];
    final fonte = m.fonte.isEmpty ? '' : ' (${m.fonte})';
    partes.add('${i + 1}. ${m.titulo}$fonte');
  }
  return 'Manchetes de agora: ${partes.join('; ')}.';
}

/// Endereço do RSS do Google Notícias para a consulta pedida.
String urlManchetes([String consulta = '']) =>
    urlDeBuscaNoticias(consulta.trim().isEmpty ? 'brasil' : consulta.trim());

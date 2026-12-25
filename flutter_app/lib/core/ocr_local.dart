/// OCR local, em Dart puro.
///
/// Sem Flutter, sem rede e sem câmera: este arquivo modela o resultado do OCR,
/// limpa e resume o texto reconhecido, e detecta pedidos de leitura. A captura
/// da imagem e a execução nativa ficam no serviço.
library;

/// Um bloco de texto reconhecido, com sua posição na imagem.
class BlocoOcr {
  const BlocoOcr({
    required this.texto,
    this.x = 0,
    this.y = 0,
    this.largura = 0,
    this.altura = 0,
    this.confianca = 0.0,
  });

  final String texto;
  final int x;
  final int y;
  final int largura;
  final int altura;
  final double confianca;

  Map<String, Object?> paraMapa() => <String, Object?>{
        'texto': texto,
        'x': x,
        'y': y,
        'largura': largura,
        'altura': altura,
        'confianca': confianca,
      };

  static BlocoOcr? deMapa(Object? bruto) {
    if (bruto is! Map) return null;
    final texto = bruto['texto']?.toString().trim() ?? '';
    if (texto.isEmpty) return null;
    return BlocoOcr(
      texto: texto,
      x: bruto['x'] is num ? (bruto['x'] as num).toInt() : 0,
      y: bruto['y'] is num ? (bruto['y'] as num).toInt() : 0,
      largura: bruto['largura'] is num ? (bruto['largura'] as num).toInt() : 0,
      altura: bruto['altura'] is num ? (bruto['altura'] as num).toInt() : 0,
      confianca: bruto['confianca'] is num
          ? (bruto['confianca'] as num).toDouble()
          : 0.0,
    );
  }
}

/// Resultado completo do OCR.
class ResultadoOcr {
  const ResultadoOcr({
    this.texto = '',
    this.blocos = const [],
    this.fonte = '',
    this.confiancaMedia = 0.0,
  });

  final String texto;
  final List<BlocoOcr> blocos;
  final String fonte;
  final double confiancaMedia;

  bool get temTexto => texto.trim().isNotEmpty;

  int get totalBlocos => blocos.length;

  Map<String, Object?> paraMapa() => <String, Object?>{
        'texto': texto,
        'blocos': blocos.map((b) => b.paraMapa()).toList(),
        'fonte': fonte,
        'confiancaMedia': confiancaMedia,
      };

  static ResultadoOcr? deMapa(Object? bruto) {
    if (bruto is! Map) return null;
    final blocos = <BlocoOcr>[];
    final lista = bruto['blocos'];
    if (lista is List) {
      for (final item in lista) {
        final b = BlocoOcr.deMapa(item);
        if (b != null) blocos.add(b);
      }
    }
    return ResultadoOcr(
      texto: bruto['texto']?.toString() ?? '',
      blocos: List.unmodifiable(blocos),
      fonte: bruto['fonte']?.toString() ?? '',
      confiancaMedia: bruto['confiancaMedia'] is num
          ? (bruto['confiancaMedia'] as num).toDouble()
          : 0.0,
    );
  }
}

/// Limpa o texto do OCR (quebras múltiplas, espaços).
String limparTextoOcr(String bruto) {
  final linhas = bruto
      .split('\n')
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty)
      .toList();
  return linhas.join('\n');
}

/// Junta os blocos em um único texto, na ordem de leitura (de cima para baixo,
/// da esquerda para a direita).
String textoDosBlocos(List<BlocoOcr> blocos) {
  if (blocos.isEmpty) return '';
  final ordenados = [...blocos]
    ..sort((a, b) {
      if (a.y != b.y) return a.y.compareTo(b.y);
      return a.x.compareTo(b.x);
    });
  return limparTextoOcr(ordenados.map((b) => b.texto).join('\n'));
}

/// Resume o OCR para fala (limita tamanho).
String resumoOcr(ResultadoOcr r, {int limite = 400}) {
  if (!r.temTexto) return 'Nenhum texto reconhecido na imagem.';
  final texto = limparTextoOcr(r.texto);
  if (texto.length <= limite) return texto;
  return '${texto.substring(0, limite).trim()}…';
}

/// Confiança média dos blocos.
double confiancaMediaOcr(List<BlocoOcr> blocos) {
  if (blocos.isEmpty) return 0.0;
  var soma = 0.0;
  for (final b in blocos) {
    soma += b.confianca;
  }
  return soma / blocos.length;
}

/// Detecta pedido de OCR em texto.
bool pedidoDeOcr(String texto) {
  final limpo = texto.trim().toLowerCase();
  if (limpo.isEmpty) return false;
  return RegExp(r'\b(ocr|ler texto|ler a tela|o que está escrito|ler imagem|ler foto|ler o texto)\b')
      .hasMatch(limpo);
}

/// Detecta se o pedido é para a tela (e não para uma imagem).
bool pedidoDeOcrDeTela(String texto) {
  final limpo = texto.trim().toLowerCase();
  return RegExp(r'\b(tela|tela do aparelho|tela atual)\b').hasMatch(limpo);
}

// Aliases.
ResultadoOcr? deMapa(Object? b) => ResultadoOcr.deMapa(b);
String limpar(String t) => limparTextoOcr(t);
String resumo(ResultadoOcr r, {int limite = 400}) => resumoOcr(r, limite: limite);
bool pedido(String t) => pedidoDeOcr(t);
bool tela(String t) => pedidoDeOcrDeTela(t);
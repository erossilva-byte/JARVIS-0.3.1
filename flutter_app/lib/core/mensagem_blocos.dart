/// Blocos da conversa (Fase 6) — texto, imagem e cartão, com migração.
///
/// O modelo antigo era só `texto`. Aqui a mensagem ganha uma lista de blocos:
///
/// - [BlocoTexto] — o texto de sempre;
/// - [BlocoImagem] — imagem anexada, do palco ou gerada, guardando só o
///   caminho da miniatura local (os bytes ficam no `AnexoStore`);
/// - [BlocoCartao] — cartão do palco (imagem, notícia ou vídeo) com fonte,
///   link e miniatura.
///
/// Regra de migração: JSON antigo (só `texto`) continua válido e é lido como
/// `[BlocoTexto(texto)]`, sem regravar o arquivo nem perder dados.
///
/// Dart puro: sem Flutter, sem disco, sem rede.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'anexo.dart';
import 'palco.dart';

/// Tipo de bloco da conversa.
enum TipoBloco { texto, imagem, cartao }

/// De onde a imagem veio.
enum OrigemImagem { anexo, galeria, camera, palco, gerada }

OrigemImagem origemDeChave(String? chave) {
  for (final origem in OrigemImagem.values) {
    if (origem.name == chave) return origem;
  }
  return OrigemImagem.anexo;
}

/// Um pedaço da mensagem. Toda mensagem tem ao menos um bloco.
sealed class BlocoConversa {
  const BlocoConversa();

  TipoBloco get tipo;

  /// Texto curto que representa o bloco sem a mídia (histórico, leitor de tela,
  /// modelo que não recebe imagem).
  String get textoAlternativo;

  /// Texto para busca e título da conversa.
  String get resumoParaHistorico;

  Map<String, Object?> paraJson();

  static BlocoConversa? deJson(Object? bruto) {
    if (bruto is! Map) return null;
    switch ((bruto['tipo'] ?? '').toString()) {
      case 'texto':
        final texto = (bruto['texto'] ?? '').toString();
        return texto.trim().isEmpty ? null : BlocoTexto(texto);
      case 'imagem':
        return BlocoImagem.deJson(bruto);
      case 'cartao':
        return BlocoCartao.deJson(bruto);
      default:
        return null;
    }
  }
}

/// Texto puro.
final class BlocoTexto extends BlocoConversa {
  const BlocoTexto(this.texto);

  final String texto;

  @override
  TipoBloco get tipo => TipoBloco.texto;

  @override
  String get textoAlternativo => texto;

  @override
  String get resumoParaHistorico => texto;

  @override
  Map<String, Object?> paraJson() => {'tipo': 'texto', 'texto': texto};
}

/// Imagem da conversa. Os bytes não ficam aqui: só o caminho da miniatura e o
/// texto alternativo. O original enviado à visão não é guardado.
final class BlocoImagem extends BlocoConversa {
  const BlocoImagem({
    required this.idLocal,
    required this.mime,
    required this.textoAlternativo,
    this.origem = OrigemImagem.anexo,
    this.legenda = '',
    this.fonte = '',
    this.licenca = '',
    this.url = '',
    this.caminhoMiniatura = '',
    this.largura = 0,
    this.altura = 0,
    this.dataMs = 0,
  });

  final String idLocal;
  final String mime;

  /// Texto alternativo (leitor de tela e fallback do modelo).
  @override
  final String textoAlternativo;
  final OrigemImagem origem;
  final String legenda;

  /// Fonte e licença, quando a imagem vem de fora (palco, Commons).
  final String fonte;
  final String licenca;

  /// Endereço original (palco/gerada); vazio para anexo do aparelho.
  final String url;

  /// Caminho local da miniatura no aparelho (vazio se não foi gravada).
  final String caminhoMiniatura;
  final int largura;
  final int altura;
  final int dataMs;

  @override
  TipoBloco get tipo => TipoBloco.imagem;

  bool get temMiniatura => caminhoMiniatura.trim().isNotEmpty;

  bool get temUrl => url.trim().isNotEmpty;

  /// `true` quando a imagem veio do aparelho (galeria/câmera) e pode ser
  /// analisada pela visão com consentimento.
  bool get doAparelho =>
      origem == OrigemImagem.anexo ||
      origem == OrigemImagem.galeria ||
      origem == OrigemImagem.camera;

  String get rodapeFonte {
    final partes = <String>[];
    if (fonte.trim().isNotEmpty) partes.add('Fonte: ${fonte.trim()}');
    if (licenca.trim().isNotEmpty) partes.add(licenca.trim());
    return partes.join(' · ');
  }

  @override
  String get resumoParaHistorico {
    final limpa = legenda.trim();
    if (limpa.isNotEmpty) return limpa;
    return textoAlternativo.trim().isEmpty
        ? 'Imagem'
        : textoAlternativo.trim();
  }

  @override
  Map<String, Object?> paraJson() => {
        'tipo': 'imagem',
        'idLocal': idLocal,
        'mime': mime,
        'textoAlternativo': textoAlternativo,
        'origem': origem.name,
        'legenda': legenda,
        'fonte': fonte,
        'licenca': licenca,
        'url': url,
        'caminhoMiniatura': caminhoMiniatura,
        'largura': largura,
        'altura': altura,
        'dataMs': dataMs,
      };

  static BlocoImagem? deJson(Map bruto) {
    final id = (bruto['idLocal'] ?? '').toString().trim();
    if (id.isEmpty) return null;
    final mime = (bruto['mime'] ?? '').toString().trim();
    final alt = (bruto['textoAlternativo'] ?? '').toString().trim();
    return BlocoImagem(
      idLocal: id,
      mime: mime.isEmpty ? 'image/jpeg' : mime,
      textoAlternativo: alt.isEmpty ? 'Imagem anexada.' : alt,
      origem: origemDeChave(bruto['origem']?.toString()),
      legenda: (bruto['legenda'] ?? '').toString(),
      fonte: (bruto['fonte'] ?? '').toString(),
      licenca: (bruto['licenca'] ?? '').toString(),
      url: (bruto['url'] ?? '').toString(),
      caminhoMiniatura: (bruto['caminhoMiniatura'] ?? '').toString(),
      largura: (bruto['largura'] as num?)?.toInt() ?? 0,
      altura: (bruto['altura'] as num?)?.toInt() ?? 0,
      dataMs: (bruto['dataMs'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Cartão do palco dentro do chat (imagem, notícia ou vídeo).
final class BlocoCartao extends BlocoConversa {
  const BlocoCartao({
    required this.tipoPalco,
    required this.titulo,
    required this.url,
    this.fonte = '',
    this.resumo = '',
    this.detalhe = '',
    this.miniaturaUrl = '',
    this.caminhoMiniatura = '',
    this.textoAlternativo = '',
  });

  final TipoPalco tipoPalco;
  final String titulo;
  final String url;
  final String fonte;
  final String resumo;
  final String detalhe;
  final String miniaturaUrl;
  final String caminhoMiniatura;

  /// Texto alternativo; quando vazio, o título e a fonte resumem o cartão.
  @override
  final String textoAlternativo;

  @override
  TipoBloco get tipo => TipoBloco.cartao;

  String get rotuloTipo => switch (tipoPalco) {
        TipoPalco.imagem => 'Imagem',
        TipoPalco.noticia => 'Notícia',
        TipoPalco.video => 'Vídeo',
      };

  bool get temMiniatura =>
      caminhoMiniatura.trim().isNotEmpty || miniaturaUrl.trim().isNotEmpty;

  @override
  String get resumoParaHistorico => titulo.trim();

  @override
  Map<String, Object?> paraJson() => {
        'tipo': 'cartao',
        'tipoPalco': tipoPalco.name,
        'titulo': titulo,
        'url': url,
        'fonte': fonte,
        'resumo': resumo,
        'detalhe': detalhe,
        'miniaturaUrl': miniaturaUrl,
        'caminhoMiniatura': caminhoMiniatura,
        'textoAlternativo': textoAlternativo,
      };

  static BlocoCartao? deJson(Map bruto) {
    final titulo = (bruto['titulo'] ?? '').toString().trim();
    if (titulo.isEmpty) return null;
    final url = (bruto['url'] ?? '').toString().trim();
    if (!linkSeguro(url)) return null;
    final tipo = switch ((bruto['tipoPalco'] ?? '').toString()) {
      'noticia' => TipoPalco.noticia,
      'video' => TipoPalco.video,
      _ => TipoPalco.imagem,
    };
    final fonte = (bruto['fonte'] ?? '').toString();
    final alt = (bruto['textoAlternativo'] ?? '').toString().trim();
    return BlocoCartao(
      tipoPalco: tipo,
      titulo: titulo,
      url: url,
      fonte: fonte,
      resumo: (bruto['resumo'] ?? '').toString(),
      detalhe: (bruto['detalhe'] ?? '').toString(),
      miniaturaUrl: (bruto['miniaturaUrl'] ?? '').toString(),
      caminhoMiniatura: (bruto['caminhoMiniatura'] ?? '').toString(),
      textoAlternativo: alt.isEmpty
          ? (fonte.trim().isEmpty ? titulo : '$titulo — ${fonte.trim()}')
          : alt,
    );
  }
}

/// Lista de blocos para JSON.
List<Map<String, Object?>> blocosParaJson(List<BlocoConversa> blocos) =>
    [for (final bloco in blocos) bloco.paraJson()];

/// Lista de blocos a partir de JSON; ignora o que não reconhece.
List<BlocoConversa> blocosDeJson(Object? bruto) {
  if (bruto is! List) return const [];
  return [
    for (final item in bruto)
      if (BlocoConversa.deJson(item) case final bloco?) bloco,
  ];
}

/// Blocos de uma mensagem antiga, que só tinha texto.
List<BlocoConversa> mensagemDeBlocosLegado(String texto) =>
    texto.trim().isEmpty ? const [] : [BlocoTexto(texto)];

/// Migra uma mensagem do formato antigo (só texto) para blocos.
///
/// Não altera o mapa recebido. Quando já há `blocos`, devolve os blocos lidos;
/// quando não há, cria `[BlocoTexto(texto)]`.
List<BlocoConversa> migrarBlocosDaMensagem(Map bruto) {
  final blocos = blocosDeJson(bruto['blocos']);
  if (blocos.isNotEmpty) return blocos;
  return mensagemDeBlocosLegado((bruto['texto'] ?? '').toString());
}

/// Junta o texto dos blocos (legendas e cartões) para título e busca.
String textoDeBlocos(List<BlocoConversa> blocos) {
  final partes = <String>[];
  for (final bloco in blocos) {
    final resumo = bloco.resumoParaHistorico.trim();
    if (resumo.isNotEmpty && !partes.contains(resumo)) partes.add(resumo);
  }
  return partes.join(' ');
}

/// Descrição da imagem para um modelo que não recebe os bytes: texto
/// alternativo, legenda e fonte, sem inventar conteúdo.
String descricaoDaImagemParaModelo(BlocoImagem imagem) {
  final partes = <String>[];
  final alt = imagem.textoAlternativo.trim();
  if (alt.isNotEmpty) partes.add(alt);
  final legenda = imagem.legenda.trim();
  if (legenda.isNotEmpty && legenda != alt) partes.add('Legenda: $legenda');
  final rodape = imagem.rodapeFonte;
  if (rodape.isNotEmpty) partes.add(rodape);
  return partes.join(' · ');
}

/// Resumo curto de um cartão do palco.
String resumoDoCartao(BlocoCartao cartao) {
  final fonte = cartao.fonte.trim().isEmpty ? '' : ' (${cartao.fonte.trim()})';
  return '${cartao.rotuloTipo}: ${cartao.titulo}$fonte';
}

/// Conteúdo de uma mensagem para o provedor.
///
/// Só a mensagem do turno atual com imagem autorizada recebe o bloco
/// `image_url` (data URI em base64). Todas as outras — inclusive imagens
/// antigas — viram texto (`textoAlternativo`/legenda/fonte). Assim a imagem
/// não é reenviada a cada pergunta.
Map<String, Object?> conteudoParaProvedor(
  MensagemTipoParaProvedor mensagem, {
  bool permitirImagem = false,
  Uint8List? bytesDoTurno,
  String mime = 'image/jpeg',
}) {
  final blocos = mensagem.blocos;
  final texto = _textoDosBlocos(blocos);
  final imagens = [
    for (final bloco in blocos)
      if (bloco is BlocoImagem) bloco,
  ];
  if (!permitirImagem ||
      imagens.isEmpty ||
      bytesDoTurno == null ||
      bytesDoTurno.isEmpty) {
    return {'role': mensagem.autor, 'content': texto};
  }
  final conteudo = <Map<String, Object?>>[];
  if (texto.trim().isNotEmpty) {
    conteudo.add({'type': 'text', 'text': texto});
  }
  for (final imagem in imagens) {
    conteudo.add({
      'type': 'image_url',
      'image_url': {
        'url': 'data:${imagem.mime.isEmpty ? mime : imagem.mime};'
            'base64,${imagemEmBase64(bytesDoTurno)}',
      },
    });
  }
  return {'role': mensagem.autor, 'content': conteudo};
}

/// O que o provedor precisa receber de uma mensagem.
class MensagemTipoParaProvedor {
  const MensagemTipoParaProvedor({required this.autor, required this.blocos});

  final String autor;
  final List<BlocoConversa> blocos;
}

String _textoDosBlocos(List<BlocoConversa> blocos) {
  final partes = <String>[];
  for (final bloco in blocos) {
    switch (bloco) {
      case BlocoTexto():
        if (bloco.texto.trim().isNotEmpty) partes.add(bloco.texto.trim());
      case BlocoImagem():
        final descricao = descricaoDaImagemParaModelo(bloco);
        if (descricao.isNotEmpty) partes.add('[Imagem] $descricao');
      case BlocoCartao():
        final detalhe = bloco.detalhe.trim().isEmpty
            ? ''
            : ' — ${bloco.detalhe.trim()}';
        partes.add('${resumoDoCartao(bloco)}$detalhe');
    }
  }
  return partes.join('\n');
}

/// Aplica o bloco de imagem só ao último turno do usuário, quando permitido.
///
/// Recebe a lista de mensagens no formato `role/content` (texto) já montada por
/// `montarMensagens` e devolve uma cópia com o último turno do usuário em
/// formato de partes quando há imagem autorizada e bytes. Sem permissão, a
/// lista volta igual.
List<Map<String, Object?>> mensagensParaProvedor(
  List<Map<String, String>> base, {
  required List<BlocoConversa> blocosDoTurno,
  bool permitirImagem = false,
  Uint8List? bytesDoTurno,
  String mime = 'image/jpeg',
}) {
  final saida = <Map<String, Object?>>[
    for (final item in base) {'role': item['role'], 'content': item['content']},
  ];
  if (!permitirImagem || bytesDoTurno == null || bytesDoTurno.isEmpty) {
    return saida;
  }
  final temImagem = blocosDoTurno.any((b) =>
      b is BlocoImagem && b.doAparelho);
  if (!temImagem) return saida;
  for (var i = saida.length - 1; i >= 0; i--) {
    if (saida[i]['role'] == 'user') {
      saida[i] = conteudoParaProvedor(
        MensagemTipoParaProvedor(autor: 'user', blocos: blocosDoTurno),
        permitirImagem: true,
        bytesDoTurno: bytesDoTurno,
        mime: mime,
      );
      break;
    }
  }
  return saida;
}

/// JSON da mensagem antiga para a nova forma: usado só para conferir migração.
String jsonDeMigracao(Map bruto) => jsonEncode({
      ...bruto,
      'blocos': blocosParaJson(migrarBlocosDaMensagem(bruto)),
    });

/// Anexo de imagem na conversa (Fase 6) — regras puras.
///
/// Nada aqui usa Flutter, rede ou disco: validação de bytes e formato, conta
/// da miniatura, texto alternativo, nome de arquivo seguro e identificador
/// local do anexo. Quem grava a miniatura é `services/anexo_store.dart`; quem
/// decodifica e redimensiona é `services/anexo_service.dart`.
library;

import 'dart:convert';
import 'dart:typed_data';

/// Tamanho máximo aceito para uma imagem de anexo (6 MB).
const int anexoTamanhoMaximo = 6 * 1024 * 1024;

/// Maior lado da miniatura guardada no aparelho.
const int anexoLadoMiniatura = 512;

/// Limite de anexos numa mesma mensagem.
const int anexosPorMensagem = 3;

/// Formatos aceitos no anexo (os mesmos do provedor de visão).
const List<String> mimesDeAnexo = ['image/jpeg', 'image/png', 'image/webp'];

/// `true` quando o formato pode ser anexado.
bool mimeDeAnexoPermitido(String mime) =>
    mimesDeAnexo.contains(mime.toLowerCase().trim());

/// Recusa explicada de anexo, ou `null` quando pode seguir.
String? validarAnexoBytes(
  Uint8List bytes,
  String mime, {
  int maxBytes = anexoTamanhoMaximo,
}) {
  if (bytes.isEmpty) {
    return 'A imagem está vazia. Escolha outra foto.';
  }
  if (!mimeDeAnexoPermitido(mime)) {
    return 'Formato não aceito ($mime). Use JPEG, PNG ou WebP.';
  }
  if (bytes.length > maxBytes) {
    final mb = (bytes.length / (1024 * 1024)).toStringAsFixed(1);
    final limite = (maxBytes / (1024 * 1024)).toStringAsFixed(0);
    return 'A imagem tem $mb MB. O limite é $limite MB; escolha uma menor.';
  }
  return null;
}

/// Lado da miniatura: o maior lado vira [ladoMax], mantendo a proporção.
///
/// Imagem já pequena fica do mesmo tamanho. Dimensão inválida cai num quadrado
/// de [ladoMax] para a tela não quebrar.
({int largura, int altura}) calcularMiniatura(
  int largura,
  int altura, {
  int ladoMax = anexoLadoMiniatura,
}) {
  if (largura <= 0 || altura <= 0 || ladoMax <= 0) {
    return (largura: ladoMax > 0 ? ladoMax : 1, altura: ladoMax > 0 ? ladoMax : 1);
  }
  final maior = largura > altura ? largura : altura;
  if (maior <= ladoMax) return (largura: largura, altura: altura);
  final escala = ladoMax / maior;
  final nova = (largura * escala).round().clamp(1, ladoMax);
  final novaAltura = (altura * escala).round().clamp(1, ladoMax);
  return (largura: nova, altura: novaAltura);
}

/// Nome de arquivo seguro para a miniatura (sem caminho nem caractere especial).
String nomeArquivoSeguro(String id, String mime) {
  final base = id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
  final ext = switch (mime.toLowerCase().trim()) {
    'image/png' => 'png',
    'image/webp' => 'webp',
    _ => 'jpg',
  };
  return '${base.isEmpty ? 'anexo' : base}.$ext';
}

/// Identificador local do anexo: hash simples dos bytes + horário.
///
/// Não é assinatura criptográfica: serve só para nomear a miniatura e achar os
/// órfãos. O mesmo arquivo no mesmo milissegundo gera o mesmo id.
String idLocalDeAnexo(Uint8List bytes, DateTime agora) {
  var hash = 0xcbf29ce484222325;
  for (final byte in bytes) {
    hash ^= byte;
    hash = (hash * 0x100000001b3) & 0xFFFFFFFFFFFFFFFF;
  }
  final hex = hash.toUnsigned(64).toRadixString(16).padLeft(16, '0');
  return 'img-$hex-${agora.millisecondsSinceEpoch.toRadixString(36)}';
}

/// Texto alternativo da imagem, para leitor de tela e para o modelo quando a
/// imagem não é enviada. Nunca inventa conteúdo: usa a legenda ou a origem.
String textoAlternativoDeImagem({String legenda = '', String origem = 'anexo'}) {
  final limpa = legenda
      .replaceAll(RegExp(r'<[^>]*>'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (limpa.length > 120) {
    return '${limpa.substring(0, 120).trimRight()}…';
  }
  if (limpa.isNotEmpty) return 'Imagem anexada: $limpa';
  return switch (origem) {
    'camera' => 'Foto tirada pela câmera.',
    'galeria' => 'Imagem escolhida da galeria.',
    'palco' => 'Imagem encontrada no palco.',
    'gerada' => 'Imagem gerada pelo JARVIS.',
    _ => 'Imagem anexada.',
  };
}

/// Mime a partir do nome do arquivo escolhido.
String mimePorNomeDeArquivo(String nome) {
  final minusculo = nome.toLowerCase().trim();
  if (minusculo.endsWith('.png')) return 'image/png';
  if (minusculo.endsWith('.webp')) return 'image/webp';
  if (minusculo.endsWith('.jpg') || minusculo.endsWith('.jpeg')) {
    return 'image/jpeg';
  }
  return 'application/octet-stream';
}

/// Texto de consentimento negado, usado quando a imagem fica só no aparelho.
const String avisoSemConsentimento =
    'Imagem guardada aqui, sem envio. Autorize o modo visão para eu analisar.';

/// Frase curta de recusa quando a imagem não pode ser analisada agora.
String explicacaoSemAnalise(String motivo) =>
    'Não analisei a imagem agora: $motivo';

/// Base64 puro dos bytes, para montar o bloco `image_url` quando houver
/// consentimento e um provedor com visão.
String imagemEmBase64(Uint8List bytes) => base64Encode(bytes);

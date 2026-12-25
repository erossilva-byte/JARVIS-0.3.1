/// Anexos do chat principal: arquivo ou foto escolhidos na conversa.
///
/// Dart puro: sem Flutter, sem rede e sem armazenamento. A leitura do arquivo
/// fica em `documentos_extrator.dart` e a análise da foto em `visao_service.dart`.
library;

import 'documentos.dart';
import 'visao_estruturada.dart';

const extensoesImagemNoChat = <String>{'jpg', 'jpeg', 'png', 'webp'};

/// Extensão em minúsculas, sem o ponto; vazia quando o nome não tem extensão.
String extensaoDoAnexo(String nome) {
  final limpo = nome.trim().toLowerCase();
  final ponto = limpo.lastIndexOf('.');
  if (ponto < 0 || ponto == limpo.length - 1) return '';
  return limpo.substring(ponto + 1);
}

bool nomePareceImagem(String nome) =>
    extensoesImagemNoChat.contains(extensaoDoAnexo(nome));

bool _bytesDeJpeg(List<int> bytes) =>
    bytes.length >= 3 &&
    bytes[0] == 0xFF &&
    bytes[1] == 0xD8 &&
    bytes[2] == 0xFF;

bool _bytesDePng(List<int> bytes) =>
    bytes.length >= 4 &&
    bytes[0] == 0x89 &&
    bytes[1] == 0x50 &&
    bytes[2] == 0x4E &&
    bytes[3] == 0x47;

bool _bytesDeWebp(List<int> bytes) =>
    bytes.length >= 12 &&
    bytes[0] == 0x52 &&
    bytes[1] == 0x49 &&
    bytes[2] == 0x46 &&
    bytes[3] == 0x46 &&
    bytes[8] == 0x57 &&
    bytes[9] == 0x45 &&
    bytes[10] == 0x42 &&
    bytes[11] == 0x50;

/// MIME da imagem quando o anexo é JPEG, PNG ou WebP; nulo para outro arquivo.
///
/// O conteúdo manda mais que o nome: um `.jpg` que não tem cabeçalho de imagem
/// continua sendo tratado como imagem (para a leitura recusar com aviso claro),
/// e um arquivo sem extensão com cabeçalho de imagem é reconhecido como foto.
String? mimeDeImagemNoChat({required String nome, required List<int> bytes}) {
  if (_bytesDeJpeg(bytes)) return 'image/jpeg';
  if (_bytesDePng(bytes)) return 'image/png';
  if (_bytesDeWebp(bytes)) return 'image/webp';
  if (!nomePareceImagem(nome)) return null;
  final extensao = extensaoDoAnexo(nome);
  if (extensao == 'png') return 'image/png';
  if (extensao == 'webp') return 'image/webp';
  return 'image/jpeg';
}

/// Texto do pedido no chat quando a pessoa anexa uma foto.
String pedidoDeFotoNoChat(String nome, String pergunta) {
  final limpa = pergunta.trim();
  if (limpa.isNotEmpty) return limpa;
  final arquivo = nome.trim().isEmpty ? 'foto' : nome.trim();
  return 'Analise a foto “$arquivo”.';
}

/// Texto do pedido no chat quando a pessoa anexa um arquivo de texto.
String pedidoDoArquivoNoChat(String nome, String pergunta) {
  final limpa = pergunta.trim();
  if (limpa.isNotEmpty) return limpa;
  final arquivo = nome.trim().isEmpty ? 'arquivo' : nome.trim();
  return 'resuma o arquivo “$arquivo”';
}

/// Tipo de resposta para o arquivo anexado, a partir do que a pessoa escreveu.
///
/// Sem pergunta, o pedido é resumir o arquivo recém-anexado. Comparação não
/// se aplica a um único arquivo: vira pergunta sobre ele.
PedidoDocumento pedidoDeAnaliseDoArquivo({
  required String nome,
  required String pergunta,
}) {
  final texto = pedidoDoArquivoNoChat(nome, pergunta);
  final detectado =
      pedidoDeDocumento('$texto (arquivo)', temDocumentos: false) ??
          pedidoDeDocumento(texto, temDocumentos: true);
  var tipo = detectado?.tipo ?? TipoPedidoDocumento.perguntar;
  if (tipo == TipoPedidoDocumento.comparar) tipo = TipoPedidoDocumento.perguntar;
  return PedidoDocumento(tipo: tipo, consulta: texto, textoOriginal: texto);
}

/// Resposta legível da análise de uma foto; nula quando o provedor não devolveu
/// nada. Nunca mostra o JSON cru.
String? respostaDeAnaliseDeFoto(String bruto) {
  final lida = interpretarAnaliseVisao(bruto);
  if (lida.vazia) return null;
  return lida.textoExibicao;
}

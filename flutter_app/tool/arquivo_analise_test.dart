// ignore_for_file: avoid_print

import 'dart:convert';

import 'package:jarvis_nova/core/arquivo_analise.dart';
import 'package:jarvis_nova/core/documentos.dart';

void main() {
  // Extensão do anexo.
  if (extensaoDoAnexo('Foto.JPG') != 'jpg') throw StateError('extensão JPG');
  if (extensaoDoAnexo('contrato.pdf') != 'pdf') throw StateError('extensão pdf');
  if (extensaoDoAnexo('sem_extensao') != '') throw StateError('sem extensão');
  if (!nomePareceImagem('minha foto.WEBP')) throw StateError('webp é imagem');
  if (nomePareceImagem('contrato.docx')) throw StateError('docx não é imagem');

  // MIME pela assinatura do arquivo e pelo nome.
  final jpeg = [0xFF, 0xD8, 0xFF, 0xE0, 0, 0, 0, 0, 0, 0, 0, 0];
  final png = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 0];
  final webp = [
    0x52, 0x49, 0x46, 0x46, 0, 0, 0, 0, 0x57, 0x45, 0x42, 0x50
  ];
  if (mimeDeImagemNoChat(nome: 'foto', bytes: jpeg) != 'image/jpeg') {
    throw StateError('JPEG pelo conteúdo');
  }
  if (mimeDeImagemNoChat(nome: 'foto', bytes: png) != 'image/png') {
    throw StateError('PNG pelo conteúdo');
  }
  if (mimeDeImagemNoChat(nome: 'foto', bytes: webp) != 'image/webp') {
    throw StateError('WebP pelo conteúdo');
  }
  if (mimeDeImagemNoChat(nome: 'foto.jpg', bytes: utf8.encode('texto')) !=
      'image/jpeg') {
    throw StateError('nome .jpg continua sendo imagem');
  }
  if (mimeDeImagemNoChat(
          nome: 'contrato.pdf', bytes: utf8.encode('conteúdo')) !=
      null) {
    throw StateError('PDF não é imagem');
  }

  // Pedido de arquivo: sem pergunta, resume o anexo.
  final resumo = pedidoDeAnaliseDoArquivo(nome: 'contrato.pdf', pergunta: '');
  if (resumo.tipo != TipoPedidoDocumento.resumir) {
    throw StateError('sem pergunta deve ser resumo');
  }
  if (!resumo.textoOriginal.contains('contrato.pdf')) {
    throw StateError('o pedido deve citar o arquivo');
  }
  final pergunta = pedidoDeAnaliseDoArquivo(
      nome: 'gastos.csv', pergunta: 'qual o total da coluna valor?');
  if (pergunta.tipo != TipoPedidoDocumento.perguntar) {
    throw StateError('pergunta com “?” deve ser pergunta');
  }
  final total = pedidoDeAnaliseDoArquivo(
      nome: 'gastos.csv', pergunta: 'quanto gastei no total?');
  if (total.tipo != TipoPedidoDocumento.perguntar) {
    throw StateError('“quanto” deve ser pergunta');
  }
  final comparar = pedidoDeAnaliseDoArquivo(
      nome: 'proposta.pdf', pergunta: 'compare com o contrato');
  if (comparar.tipo != TipoPedidoDocumento.perguntar) {
    throw StateError('um único anexo não compara: vira pergunta');
  }
  final resumoComTexto = pedidoDeAnaliseDoArquivo(
      nome: 'proposta.pdf', pergunta: 'resuma esse arquivo');
  if (resumoComTexto.tipo != TipoPedidoDocumento.resumir) {
    throw StateError('“resuma” deve ser resumo');
  }

  // Pedido de foto.
  if (pedidoDeFotoNoChat('mesa.jpg', '') != 'Analise a foto “mesa.jpg”.') {
    throw StateError('pedido padrão de foto');
  }
  if (pedidoDeFotoNoChat('mesa.jpg', '  o que tem aqui?  ') !=
      'o que tem aqui?') {
    throw StateError('a pergunta da pessoa prevalece');
  }

  // Resposta de foto: estruturada vira texto legível, sem JSON cru.
  final estruturada = respostaDeAnaliseDeFoto(
      '{"summary":"Uma xícara sobre a mesa.",'
      '"objects":[{"label":"Pessoa","confidence":0.9}],'
      '"text":["SAIDA"]}');
  if (estruturada == null ||
      !estruturada.contains('Uma xícara sobre a mesa.') ||
      !estruturada.contains('Pessoa') ||
      !estruturada.contains('SAIDA') ||
      estruturada.contains('{')) {
    throw StateError('resposta estruturada: $estruturada');
  }
  if (respostaDeAnaliseDeFoto('Vi uma cadeira azul.') !=
      'Vi uma cadeira azul.') {
    throw StateError('texto puro volta como está');
  }
  if (respostaDeAnaliseDeFoto('   ') != null) {
    throw StateError('resposta vazia vira nula');
  }
  print('OK: anexos do chat (foto ou arquivo)');
}

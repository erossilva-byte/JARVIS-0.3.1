// ignore_for_file: avoid_print

import 'dart:convert';

import 'package:jarvis_nova/core/agenda.dart';
import 'package:jarvis_nova/core/anexo_email.dart';
import 'package:jarvis_nova/core/conta_google.dart';
import 'package:jarvis_nova/core/documentos.dart';

DocumentoLocal _doc(String id, String nome) => DocumentoLocal(
      id: id,
      nome: nome,
      formato: formatoDeNome(nome),
      tamanhoBytes: 2048,
      criadoEm: DateTime(2026, 12, 10),
      trechos: [
        TrechoDocumento(numero: 1, rotulo: 'p. 1', texto: 'Texto de $nome.'),
      ],
    );

void main() {
  final proposta = _doc('d1', 'proposta.pdf');
  final contrato = _doc('d2', 'contrato.pdf');
  final docs = [proposta, contrato];

  // 1. Limite e tipo de arquivo.
  assert(limiteAnexoEmailBytes == 3 * 1024 * 1024, 'limite de anexo mudou');
  assert(mimeDoDocumento('contrato.pdf') == 'application/pdf', 'MIME de PDF');
  assert(mimeDoDocumento('plano.docx').contains('wordprocessingml'),
      'MIME de DOCX');
  assert(mimeDoDocumento('gastos.xlsx').contains('spreadsheetml'),
      'MIME de XLSX');
  assert(mimeDoDocumento('gastos.csv') == 'text/csv', 'MIME de CSV');
  assert(mimeDoDocumento('notas.txt') == 'text/plain', 'MIME de TXT');
  assert(mimeDoDocumento('foto.jpg') == 'application/octet-stream',
      'MIME desconhecido');
  assert(nomeSeguroDeArquivo('../../etc/passwd') == 'passwd',
      'nome seguro removeu pasta');
  assert(nomeSeguroDeArquivo('a:b"c.pdf') == 'a_b_c.pdf',
      'nome seguro trocou caracteres proibidos');
  assert(nomeSeguroDeArquivo('  ') == 'anexo', 'nome vazio devia virar anexo');

  // 2. Pedido de anexo: escolhe pelo nome, sem inventar.
  final pedido = pedidoDeAnexo('anexe o contrato', docs)!;
  assert(pedido.documento?.nome == 'contrato.pdf', 'escolha por palavra');
  assert(pedido.textoParaEmail.isEmpty, 'frase só de anexo não vira e-mail');

  final inteiro = pedidoDeAnexo('anexe a proposta.pdf', docs)!;
  assert(inteiro.documento?.nome == 'proposta.pdf', 'escolha por nome inteiro');

  final entre = interpretarPedidoEmailComAnexo(
    'responda para maria@exemplo.com dizendo que segue a proposta, anexe a proposta.pdf',
    docs,
  );
  assert(entre.email != null, 'e-mail com anexo não foi reconhecido');
  assert(entre.email!.corpo == 'Segue a proposta.',
      'cláusula de anexo sobrou no corpo: ${entre.email!.corpo}');
  assert(entre.email!.email == 'maria@exemplo.com', 'destinatário errado');
  assert(entre.email!.assunto == 'Resposta', 'assunto mudou');
  assert(entre.anexo?.documento?.nome == 'proposta.pdf', 'anexo não escolhido');

  final depois = interpretarPedidoEmailComAnexo(
    'responda ao João dizendo que aceito a reunião e anexe o contrato.pdf',
    docs,
  );
  assert(depois.email != null, 'e-mail com “e anexe” não reconhecido');
  assert(depois.email!.corpo == 'Aceito a reunião.',
      'corpo com “e anexe”: ${depois.email!.corpo}');
  assert(depois.anexo?.documento?.nome == 'contrato.pdf',
      'anexo depois de “e” não escolhido');

  // 3. Texto do e-mail que manda o destinatário anexar não vira anexo nosso.
  final instr = interpretarPedidoEmailComAnexo(
    'responda ao João dizendo que anexe o contrato.pdf',
    docs,
  );
  assert(instr.anexo == null, 'ordem dentro do corpo virou anexo');
  assert(instr.email != null && instr.email!.corpo == 'Anexe o contrato.pdf.',
      'corpo instrucional mudou: ${instr.email?.corpo}');

  // “envie …” só vale como anexo quando fala em anexo.
  assert(pedidoDeAnexo('envie o contrato.pdf', docs) == null,
      'envie sem “anexo” não devia virar anexo');
  assert(pedidoDeAnexo('envie o contrato.pdf em anexo', docs)?.documento?.nome ==
      'contrato.pdf', 'envie com “em anexo” devia anexar');
  assert(pedidoDeAnexo('quero anexar o contrato', docs)?.documento?.nome ==
      'contrato.pdf', 'quero anexar devia anexar');

  // 4. Ambiguidade e documento ausente: nunca chuta.
  final ambiguo = pedidoDeAnexo('anexe o documento', docs)!;
  assert(ambiguo.documento == null && ambiguo.ambiguo, 'ambiguidade ignorada');
  assert(ambiguo.candidatos.length == 2, 'candidatos não listados');

  final doisNomes = [
    _doc('d3', 'proposta 2026.pdf'),
    _doc('d4', 'contrato.pdf'),
  ];
  assert(pedidoDeAnexo('anexe a proposta', doisNomes)?.documento?.nome ==
      'proposta 2026.pdf', 'nome composto não escolhido');

  final faltou = pedidoDeAnexo('anexe o relatorio', docs)!;
  assert(faltou.documento == null && faltou.faltouDocumento,
      'nome inexistente não devia escolher');
  assert(faltou.candidatos.length == 2, 'lista de guardados ausente');

  final vazio = pedidoDeAnexo('anexe o contrato.pdf', const [])!;
  assert(vazio.documento == null && vazio.faltouDocumento,
      'sem documentos não pode anexar');
  assert(vazio.candidatos.isEmpty, 'sem documentos não há candidatos');

  final unico = pedidoDeAnexo('anexe o documento', [proposta])!;
  assert(unico.documento?.nome == 'proposta.pdf',
      'com um só documento, “anexe o documento” usa ele');
  assert(pedidoDeAnexo('que dia é hoje?', docs) == null,
      'frase comum virou anexo');

  // 5. Descrição do rascunho mostra o anexo.
  final semAnexo = RascunhoEmail(
    destinatario: 'Maria',
    email: 'maria@exemplo.com',
    assunto: 'Resposta',
    corpo: 'Segue a proposta.',
  );
  assert(!descreverRascunhoEmail(semAnexo).contains('Anexo:'),
      'rascunho sem anexo não pode mostrar Anexo');
  final comAnexo = semAnexo.copiarCom(
    anexo: const AnexoRascunho(
      documentoId: 'd1',
      nome: 'proposta.pdf',
      mime: 'application/pdf',
      tamanhoBytes: 2048,
    ),
  );
  final descricao = descreverRascunhoEmail(comAnexo);
  assert(descricao.contains('Anexo: proposta.pdf (2,0 kB)'),
      'descrição sem anexo legível: $descricao');
  assert(comAnexo.temAnexo && !comAnexo.semAnexo().temAnexo,
      'cópia sem anexo falhou');
  assert(comAnexo.copiarCom(assunto: 'Outro').anexo != null,
      'copiarCom perdeu o anexo');

  // 6. MIME do rascunho com anexo em base64, sem chamar envio.
  final bytes = utf8.encode('%PDF-1.4 conteúdo de teste');
  final mime = mimeDeRascunho(comAnexo, anexoBytes: bytes);
  assert(mime.contains('Content-Type: multipart/mixed; boundary='),
      'fronteira multipart ausente');
  assert(mime.contains('Content-Type: text/plain; charset=UTF-8'),
      'parte do texto ausente');
  assert(mime.contains('Segue a proposta.'), 'corpo ausente no multipart');
  assert(
      mime.contains('Content-Type: application/pdf; name="proposta.pdf"'),
      'tipo do anexo ausente');
  assert(mime.contains('Content-Transfer-Encoding: base64'),
      'codificação base64 ausente');
  assert(mime.contains('Content-Disposition: attachment; filename='),
      'disposição de anexo ausente');
  assert(mime.contains(base64.encode(bytes)), 'conteúdo do anexo ausente');
  assert(mime.contains('--\r\n') || mime.contains('----=_JarvisAnexo_8f2c1d--'),
      'fechamento do multipart ausente');

  final corpoGmail = corpoDeRascunhoGmail(comAnexo, anexoBytes: bytes);
  final bruto = ((corpoGmail['message'] as Map)['raw'] as String);
  assert(utf8.decode(base64Url.decode(bruto)) == mime,
      'base64url do rascunho com anexo não bate');
  assert(!bruto.contains('send'), 'corpo do rascunho não fala em envio');

  // Nome com acento: nome legível no filename* e versão ASCII no fallback.
  final acentuado = semAnexo.copiarCom(
    anexo: const AnexoRascunho(
      documentoId: 'd5',
      nome: 'proposta única.pdf',
      mime: 'application/pdf',
      tamanhoBytes: 10,
    ),
  );
  final mimeAcento = mimeDeRascunho(acentuado, anexoBytes: [1, 2, 3]);
  assert(mimeAcento.contains("filename*=UTF-8''proposta%20%C3%BAnica.pdf"),
      'filename* sem UTF-8 correto');
  assert(mimeAcento.contains('filename="proposta _nica.pdf"'),
      'fallback ASCII errado');

  bool lancou(void Function() f) {
    try {
      f();
      return false;
    } catch (_) {
      return true;
    }
  }

  assert(lancou(() => mimeDeRascunho(comAnexo)),
      'anexo sem bytes devia recusar');
  assert(
      lancou(() => mimeDeRascunho(comAnexo,
          anexoBytes: List<int>.filled(limiteAnexoEmailBytes + 1, 1))),
      'anexo acima do limite devia recusar');
  assert(
      lancou(() => mimeDeRascunho(comAnexo,
          anexoBytes: const [])),
      'anexo vazio devia recusar');

  // Sem anexo, o MIME continua simples e igual ao de antes.
  final simples = mimeDeRascunho(semAnexo);
  assert(!simples.contains('multipart/mixed'),
      'rascunho sem anexo ficou multipart');
  assert(simples.contains('Content-Type: text/plain; charset=UTF-8'),
      'rascunho sem anexo perdeu o texto');

  print('anexo_email_test: ok');
}

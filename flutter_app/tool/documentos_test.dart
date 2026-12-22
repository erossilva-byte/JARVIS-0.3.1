import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:jarvis_nova/core/documentos.dart';
import 'package:jarvis_nova/services/documentos_extrator.dart';

int _crc32(List<int> dados) {
  var crc = 0xFFFFFFFF;
  for (final byte in dados) {
    crc ^= byte;
    for (var i = 0; i < 8; i++) {
      crc = (crc & 1) != 0 ? (crc >> 1) ^ 0xEDB88320 : crc >> 1;
    }
  }
  return (crc ^ 0xFFFFFFFF) & 0xffffffff;
}

List<int> _u16(int valor) => [valor & 0xff, (valor >> 8) & 0xff];

List<int> _u32(int valor) => [
      valor & 0xff,
      (valor >> 8) & 0xff,
      (valor >> 16) & 0xff,
      (valor >> 24) & 0xff,
    ];

List<int> _zip(Map<String, String> entradas) {
  final local = BytesBuilder();
  final central = BytesBuilder();
  var offset = 0;
  for (final entrada in entradas.entries) {
    final nome = utf8.encode(entrada.key);
    final dados = utf8.encode(entrada.value);
    final crc = _crc32(dados);
    final cabecalho = <int>[
      ..._u32(0x04034b50),
      ..._u16(20),
      ..._u16(0),
      ..._u16(0),
      ..._u16(0),
      ..._u16(0),
      ..._u32(crc),
      ..._u32(dados.length),
      ..._u32(dados.length),
      ..._u16(nome.length),
      ..._u16(0),
    ];
    local.add(cabecalho);
    local.add(nome);
    local.add(dados);
    central.add(<int>[
      ..._u32(0x02014b50),
      ..._u16(20),
      ..._u16(20),
      ..._u16(0),
      ..._u16(0),
      ..._u16(0),
      ..._u16(0),
      ..._u32(crc),
      ..._u32(dados.length),
      ..._u32(dados.length),
      ..._u16(nome.length),
      ..._u16(0),
      ..._u16(0),
      ..._u16(0),
      ..._u16(0),
      ..._u32(0),
      ..._u32(offset),
    ]);
    central.add(nome);
    offset += cabecalho.length + nome.length + dados.length;
  }
  final centralBytes = central.toBytes();
  final eocd = <int>[
    ..._u32(0x06054b50),
    ..._u16(0),
    ..._u16(0),
    ..._u16(entradas.length),
    ..._u16(entradas.length),
    ..._u32(centralBytes.length),
    ..._u32(offset),
    ..._u16(0),
  ];
  return [...local.toBytes(), ...centralBytes, ...eocd];
}

String _pdf({String? conteudo, bool protegido = false}) {
  final texto = conteudo ??
      'BT /F1 12 Tf 72 720 Td (Prazo de entrega: 10 dias.) Tj '
          '0 -14 Td (Valor total: R\$ 1.250,00) Tj ET';
  final extra = protegido
      ? '5 0 obj << /Filter /Standard /V 1 /R 2 >> endobj\n'
      : '';
  final objetos = '''%PDF-1.4
1 0 obj << /Type /Catalog /Pages 2 0 R >> endobj
2 0 obj << /Type /Pages /Kids [3 0 R] /Count 1 >> endobj
3 0 obj << /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Contents 4 0 R /Resources << /Font << /F1 6 0 R >> >> >> endobj
4 0 obj << /Length ${texto.length} >>
stream
$texto
endstream
endobj
$extra
6 0 obj << /Type /Font /Subtype /Type1 /BaseFont /Helvetica >> endobj
trailer << /Root 1 0 R ${protegido ? '/Encrypt 5 0 R ' : ''}>>
%%EOF
''';
  return objetos;
}

String _documentoXml() => '''<?xml version="1.0" encoding="UTF-8"?>
<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
<w:body>
<w:p><w:r><w:t>Contrato de serviço</w:t></w:r></w:p>
<w:p><w:r><w:t>Prazo: 30 dias.</w:t></w:r></w:p>
</w:body></w:document>''';

String _planilhaXml() => '''<?xml version="1.0" encoding="UTF-8"?>
<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
<sheetData>
<row r="1"><c r="A1" t="s"><v>0</v></c><c r="B1" t="s"><v>1</v></c></row>
<row r="2"><c r="A2" t="s"><v>2</v></c><c r="B2"><v>10.5</v></c></row>
<row r="3"><c r="A3" t="s"><v>3</v></c><c r="B3"><v>5</v></c></row>
</sheetData></worksheet>''';

String _sharedStringsXml() => '''<?xml version="1.0" encoding="UTF-8"?>
<sst xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
<si><t>Item</t></si><si><t>Valor</t></si><si><t>Café</t></si><si><t>Pão</t></si>
</sst>''';

void main() {
  // 1. TXT e CSV: trechos por linhas e conta honesta de coluna.
  final txt = lerDocumento(
    nome: 'notas.txt',
    bytes: utf8.encode('Primeira linha.\nSegunda linha com ação.\n'),
  );
  assert(txt.ok, 'TXT legível recusado: ${txt.erro}');
  assert(txt.documento!.formato == 'txt', 'formato TXT não reconhecido');
  assert(txt.documento!.trechos.single.rotulo.startsWith('linhas 1'),
      'rótulo de linhas ausente');
  assert(txt.documento!.textoCompleto.contains('Segunda linha com ação'),
      'texto do TXT perdido');

  final csv = lerDocumento(
    nome: 'gastos.csv',
    bytes: utf8.encode('Item;Valor\nCafé;10,50\nPão;5,00\n'),
  );
  assert(csv.ok, 'CSV recusado: ${csv.erro}');
  final resumo = resumirPlanilha(csv.documento!);
  assert(resumo != null && resumo.contains('2 linha(s) de dados'),
      'resumo da planilha não contou as linhas: $resumo');
  assert(resumo!.contains('Valor'), 'resumo da planilha sem a coluna Valor');
  final soma = calcularTotalDeColuna(csv.documento!, 'quanto some a coluna Valor?');
  assert(soma != null && soma.contains('15,5'),
      'soma da coluna não bateu: $soma');
  assert(calcularTotalDeColuna(csv.documento!, 'quanto some a coluna Idade?') ==
      null, 'coluna inexistente inventou total');

  // 2. PDF: texto por página, senha e PDF sem texto legível.
  final pdf = lerDocumento(nome: 'contrato.pdf', bytes: latin1.encode(_pdf()));
  assert(pdf.ok, 'PDF simples recusado: ${pdf.erro}');
  assert(pdf.documento!.trechos.single.rotulo == 'p. 1',
      'página do PDF não citada como p. 1');
  assert(pdf.documento!.textoCompleto.contains('Prazo de entrega: 10 dias'),
      'texto do PDF não extraído');
  assert(pdf.documento!.textoCompleto.contains('R\$ 1.250,00'),
      'valor com cifrão perdido no PDF');
  final protegido = lerDocumento(
      nome: 'cofre.pdf', bytes: latin1.encode(_pdf(protegido: true)));
  assert(!protegido.ok && protegido.erro!.contains('senha'),
      'PDF protegido não recusou com o motivo de senha: ${protegido.erro}');
  final digitalizado = lerDocumento(
    nome: 'scanner.pdf',
    bytes: latin1.encode(_pdf(conteudo: 'q 1 0 0 1 0 0 cm Q')),
  );
  assert(!digitalizado.ok && digitalizado.erro!.contains('Não consegui extrair'),
      'PDF sem texto não avisou de forma honesta: ${digitalizado.erro}');

  // 3. DOCX: ZIP com word/document.xml.
  final docx = lerDocumento(
      nome: 'proposta.docx', bytes: _zip({'word/document.xml': _documentoXml()}));
  assert(docx.ok, 'DOCX recusado: ${docx.erro}');
  assert(docx.documento!.textoCompleto.contains('Contrato de serviço'),
      'título do DOCX perdido');
  assert(docx.documento!.textoCompleto.contains('Prazo: 30 dias'),
      'parágrafo do DOCX perdido');
  assert(docx.documento!.trechos.single.rotulo == 'trecho 1',
      'rótulo de trecho do DOCX errado');

  // 4. XLSX: abas, células compartilhadas, resumo e soma.
  final xlsx = lerDocumento(
    nome: 'despesas.xlsx',
    bytes: _zip({
      'xl/workbook.xml':
          '<workbook><sheets><sheet name="Gastos" sheetId="1"/></sheets></workbook>',
      'xl/sharedStrings.xml': _sharedStringsXml(),
      'xl/worksheets/sheet1.xml': _planilhaXml(),
    }),
  );
  assert(xlsx.ok, 'XLSX recusado: ${xlsx.erro}');
  assert(xlsx.documento!.trechos.single.rotulo == 'aba Gastos',
      'aba do XLSX não citada');
  assert(xlsx.documento!.textoCompleto.contains('Café\t10.5'),
      'linhas do XLSX não extraídas');
  final somaXlsx =
      calcularTotalDeColuna(xlsx.documento!, 'qual o total da coluna valor?');
  assert(somaXlsx != null && somaXlsx.contains('15,5'),
      'soma do XLSX errada: $somaXlsx');

  // 5. Limites e formatos recusados.
  final formato = lerDocumento(
      nome: 'programa.exe', bytes: latin1.encode('MZ'));
  assert(!formato.ok && formato.erro!.contains('Formato não suportado'),
      'formato estranho aceito');
  final vazio = lerDocumento(nome: 'vazio.txt', bytes: <int>[]);
  assert(!vazio.ok && vazio.erro!.contains('vazio'), 'arquivo vazio aceito');
  final grande = lerDocumento(
      nome: 'enorme.txt', bytes: List<int>.filled(limiteBytesDocumento + 1, 65));
  assert(!grande.ok && grande.erro!.contains('5 MB'),
      'arquivo acima de 5 MB aceito');
  final gigante = 'a' * (limiteCaracteresDocumento + 500);
  final cortado = lerDocumento(nome: 'longo.txt', bytes: utf8.encode(gigante));
  assert(cortado.ok && cortado.documento!.aviso.contains('cortado'),
      'texto acima do limite não avisou que foi cortado');

  // 6. Pedido, seleção, contexto, citações e resposta local.
  final docA = lerDocumento(
    nome: 'proposta-alpha.txt',
    bytes: utf8.encode('Proposta Alpha\nPrazo: 10 dias.\nValor: 250 reais.\n'),
    agora: DateTime(2026, 12, 1),
    id: 'a',
  ).documento!;
  final docB = lerDocumento(
    nome: 'proposta-beta.txt',
    bytes: utf8.encode('Proposta Beta\nPrazo: 20 dias.\nValor: 300 reais.\n'),
    agora: DateTime(2026, 12, 2),
    id: 'b',
  ).documento!;
  final docs = [docA, docB];

  assert(pedidoDeDocumento('quais são os prazos e os valores?',
              temDocumentos: true)
          ?.tipo ==
      TipoPedidoDocumento.perguntar, 'pergunta solta não virou pergunta de documento');
  assert(pedidoDeDocumento('quais são os prazos?') == null,
      'pergunta sem documento guardado virou consulta');
  assert(pedidoDeDocumento('resuma a conversa', temDocumentos: true) == null,
      'resuma a conversa foi sequestrada');
  assert(pedidoDeDocumento('resuma o documento')?.tipo ==
      TipoPedidoDocumento.resumir, 'resuma o documento não reconhecido');
  assert(pedidoDeDocumento('o que é um documento?') == null,
      'pergunta genérica virou consulta de documento');
  assert(pedidoDeDocumento('compare as duas propostas')?.tipo ==
      TipoPedidoDocumento.comparar, 'comparação não reconhecida');

  final selecionados =
      selecionarDocumentos('resuma a proposta beta', docs,
          tipo: TipoPedidoDocumento.resumir);
  assert(selecionados.length == 1 && selecionados.single.id == 'b',
      'nome citado não escolheu o documento certo');
  final comparados = selecionarDocumentos('compare os documentos', docs,
      tipo: TipoPedidoDocumento.comparar);
  assert(comparados.length == 2, 'comparação sem documentos não pegou dois');

  final contexto = montarContextoDocumentos(
      docs, 'quais são os prazos e os valores?',
      tipo: TipoPedidoDocumento.perguntar);
  assert(!contexto.vazio, 'contexto de documentos vazio');
  assert(contexto.citacoes.isNotEmpty, 'contexto sem citações');
  assert(contexto.citacoes.first.marca.startsWith('Doc 1 · '),
      'marca da citação fora do padrão');
  assert(contexto.texto.contains('[Doc 1 · linhas 1'),
      'contexto sem a marca do trecho');
  final mensagens = montarMensagensDeDocumentos(
      pedidoDeDocumento('quais são os prazos e os valores?',
          temDocumentos: true)!,
      contexto);
  assert(mensagens.length == 2 && mensagens.first['content']!.contains('SOMENTE'),
      'instrução de documentos ausente');
  final local = respostaLocalDeDocumentos(
      pedidoDeDocumento('quais são os prazos?', temDocumentos: true)!,
      montarContextoDocumentos([docA], 'prazos',
          tipo: TipoPedidoDocumento.perguntar));
  assert(local.contains('[Doc 1 · linhas 1') && local.contains('alpha'),
      'resposta local sem citação clara: $local');

  final citacao = contexto.citacoes.first;
  final volta = CitacaoDocumento.deJson(jsonDecode(jsonEncode(citacao.paraJson())));
  assert(volta != null && volta.documentoId == citacao.documentoId,
      'citação não sobreviveu ao JSON');
  final docVolta = documentosDeJson(jsonDeDocumentos(docs));
  assert(docVolta.length == 2 && docVolta.first.trechos.single.texto.isNotEmpty,
      'documento não sobreviveu ao JSON');

  stdout.writeln(
      'OK: documentos — TXT, CSV, PDF, DOCX, XLSX, limites, busca por trecho, citações e planilha');
}

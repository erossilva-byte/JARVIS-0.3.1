import 'dart:convert';
import 'dart:io' show ZLibDecoder;

import '../core/documentos.dart';

/// Extração local de texto: PDF, DOCX, XLSX, CSV e TXT.
///
/// Tudo acontece no aparelho, sem rede e sem chave. Quando um arquivo não tem
/// texto legível (PDF Digitalizado, protegido por senha, ZIP quebrado ou
/// formato fora da lista), a leitura devolve o motivo em vez de inventar
/// conteúdo.
class DocumentoErro implements Exception {
  const DocumentoErro(this.mensagem);
  final String mensagem;
  @override
  String toString() => mensagem;
}

/// Lê [bytes] conforme a extensão de [nome] e devolve o documento com trechos
/// citáveis (página, aba, bloco ou linhas).
ResultadoLeituraDocumento lerDocumento({
  required String nome,
  required List<int> bytes,
  DateTime? agora,
  String? id,
}) {
  final limpo = nome.trim();
  final extensao = extensaoDocumento(limpo);
  if (extensao == null) {
    return const ResultadoLeituraDocumento.falha(
        'Formato não suportado. Aceito PDF, DOCX, XLSX, CSV e TXT.');
  }
  final tamanhoErro = validarTamanhoDocumento(bytes.length);
  if (tamanhoErro != null) return ResultadoLeituraDocumento.falha(tamanhoErro);
  final quando = agora ?? DateTime.now();
  try {
    final (:trechos, :aviso) = switch (extensao) {
      'txt' => _lerTextoSimples(bytes),
      'csv' => _lerCsv(bytes),
      'docx' => _lerDocx(bytes),
      'xlsx' => _lerXlsx(bytes),
      _ => _lerPdf(bytes),
    };
    if (trechos.isEmpty) {
      throw DocumentoErro(
          'Não encontrei texto legível em “$limpo”. O arquivo pode estar vazio, '
          'ser uma imagem digitalizada ou usar uma codificação que não consigo ler.');
    }
    final documento = DocumentoLocal(
      id: id ?? '${quando.microsecondsSinceEpoch}-${limpo.hashCode.abs()}',
      nome: limpo,
      formato: extensao,
      tamanhoBytes: bytes.length,
      criadoEm: quando,
      trechos: trechos,
      aviso: aviso,
    );
    return ResultadoLeituraDocumento.ok(documento);
  } on DocumentoErro catch (erro) {
    return ResultadoLeituraDocumento.falha(erro.mensagem);
  } catch (_) {
    return const ResultadoLeituraDocumento.falha(
        'Não consegui ler este arquivo. Ele pode estar corrompido ou em um formato inesperado.');
  }
}

// ------------------------------------------------------------- texto e CSV

String _textoDeBytes(List<int> bytes) {
  if (bytes.length >= 2) {
    if (bytes[0] == 0xFF && bytes[1] == 0xFE) {
      return _utf16(bytes.sublist(2), little: true);
    }
    if (bytes[0] == 0xFE && bytes[1] == 0xFF) {
      return _utf16(bytes.sublist(2), little: false);
    }
  }
  final inicio =
      bytes.length >= 3 && bytes[0] == 0xEF && bytes[1] == 0xBB && bytes[2] == 0xBF
          ? 3
          : 0;
  final utf = utf8.decode(bytes.sublist(inicio), allowMalformed: true);
  final ruins = RegExp('\uFFFD').allMatches(utf).length;
  if (ruins > 2 && ruins * 50 > utf.length) {
    return latin1.decode(bytes.sublist(inicio), allowInvalid: true);
  }
  return utf;
}

String _utf16(List<int> bytes, {required bool little}) {
  final unidades = <int>[];
  for (var i = 0; i + 1 < bytes.length; i += 2) {
    unidades.add(little
        ? bytes[i] | (bytes[i + 1] << 8)
        : (bytes[i] << 8) | bytes[i + 1]);
  }
  return String.fromCharCodes(unidades);
}

({List<TrechoDocumento> trechos, String aviso}) _lerTextoSimples(
    List<int> bytes) {
  final texto = _textoDeBytes(bytes).replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  return _limitarTrechos(_trechosDeLinhas(texto, 'linhas'));
}

({List<TrechoDocumento> trechos, String aviso}) _lerCsv(List<int> bytes) {
  final texto = _textoDeBytes(bytes).replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  final linhas = texto.split('\n').where((l) => l.trim().isNotEmpty).toList();
  if (linhas.isEmpty) return (trechos: const [], aviso: '');
  return _limitarTrechos(_trechosDeLinhas(linhas.join('\n'), 'linhas',
      linhasPorTrecho: 30));
}

List<TrechoDocumento> _trechosDeLinhas(
  String texto,
  String prefixo, {
  int linhasPorTrecho = 40,
}) {
  final linhas = texto.split('\n');
  final saida = <TrechoDocumento>[];
  var numero = 1;
  for (var i = 0; i < linhas.length; i += linhasPorTrecho) {
    final fim = i + linhasPorTrecho < linhas.length
        ? i + linhasPorTrecho
        : linhas.length;
    final bloco = linhas.sublist(i, fim).join('\n').trim();
    if (bloco.isEmpty) continue;
    saida.add(TrechoDocumento(
      numero: numero++,
      rotulo: '$prefixo ${i + 1}–$fim',
      texto: bloco,
    ));
  }
  return saida;
}

({List<TrechoDocumento> trechos, String aviso}) _limitarTrechos(
    List<TrechoDocumento> trechos) {
  var restante = limiteCaracteresDocumento;
  var cortado = false;
  final saida = <TrechoDocumento>[];
  for (final trecho in trechos) {
    if (restante <= 0) {
      cortado = true;
      break;
    }
    var texto = trecho.texto;
    if (texto.length > restante) {
      texto = texto.substring(0, restante).trimRight();
      cortado = true;
    }
    if (texto.trim().isEmpty) continue;
    saida.add(TrechoDocumento(
      numero: saida.length + 1,
      rotulo: trecho.rotulo,
      texto: texto,
    ));
    restante -= texto.length;
  }
  return (
    trechos: saida,
    aviso: cortado
        ? 'O texto passou do limite de ${limiteCaracteresDocumento ~/ 1000} mil '
            'caracteres e foi cortado.'
        : '',
  );
}

// -------------------------------------------------------------------- XML

String _decodificarXml(String bruto) {
  var s = bruto;
  s = s.replaceAllMapped(RegExp(r'&(#x[0-9a-fA-F]+|#[0-9]+|amp|lt|gt|quot|apos);'),
      (m) {
    final e = m.group(1)!;
    switch (e) {
      case 'amp':
        return '&';
      case 'lt':
        return '<';
      case 'gt':
        return '>';
      case 'quot':
        return '"';
      case 'apos':
        return "'";
    }
    final negativo = e.startsWith('#x') || e.startsWith('#');
    final codigo = e.startsWith('#x')
        ? int.tryParse(e.substring(2), radix: 16)
        : int.tryParse(e.substring(1));
    if (negativo &&
        codigo != null &&
        codigo > 0 &&
        codigo <= 0x10ffff &&
        !(codigo >= 0xd800 && codigo <= 0xdfff)) {
      return String.fromCharCode(codigo);
    }
    return m.group(0)!;
  });
  return s;
}

// -------------------------------------------------------------------- DOCX

({List<TrechoDocumento> trechos, String aviso}) _lerDocx(List<int> bytes) {
  final zip = _lerZip(bytes);
  if (zip == null) {
    throw const DocumentoErro(
        'Este DOCX não abriu: o arquivo não parece um pacote ZIP válido.');
  }
  String? xml;
  for (final entrada in zip.entries) {
    if (entrada.key.toLowerCase() == 'word/document.xml') {
      xml = utf8.decode(entrada.value, allowMalformed: true);
      break;
    }
  }
  if (xml == null) {
    throw const DocumentoErro(
        'Este DOCX não tem o texto principal (word/document.xml).');
  }
  final paragrafos = <String>[];
  for (final parte in xml.split('</w:p>')) {
    var texto = parte
        .replaceAll(RegExp(r'<w:tab\b[^>]*/>'), '\t')
        .replaceAll(RegExp(r'<w:br\b[^>]*/>'), '\n')
        .replaceAll(RegExp(r'<[^>]+>'), '');
    texto = _decodificarXml(texto).replaceAll('\u00a0', ' ').trim();
    if (texto.isNotEmpty) paragrafos.add(texto);
  }
  if (paragrafos.isEmpty) return (trechos: const [], aviso: '');
  final trechos = <TrechoDocumento>[];
  final buffer = StringBuffer();
  var numero = 1;
  void fechar() {
    final bloco = buffer.toString().trim();
    if (bloco.isEmpty) return;
    final atual = numero;
    numero++;
    trechos.add(TrechoDocumento(
      numero: atual,
      rotulo: 'trecho $atual',
      texto: bloco,
    ));
    buffer.clear();
  }

  for (final paragrafo in paragrafos) {
    if (buffer.isNotEmpty && buffer.length + paragrafo.length > 1800) fechar();
    if (buffer.isNotEmpty) buffer.write('\n');
    buffer.write(paragrafo);
  }
  fechar();
  return _limitarTrechos(trechos);
}

// -------------------------------------------------------------------- XLSX

({List<TrechoDocumento> trechos, String aviso}) _lerXlsx(List<int> bytes) {
  final zip = _lerZip(bytes);
  if (zip == null) {
    throw const DocumentoErro(
        'Esta planilha XLSX não abriu: o arquivo não parece um pacote ZIP válido.');
  }
  String? achar(String nome) {
    final alvo = nome.toLowerCase();
    for (final entrada in zip.entries) {
      if (entrada.key.toLowerCase() == alvo) {
        return utf8.decode(entrada.value, allowMalformed: true);
      }
    }
    return null;
  }

  final strings = <String>[];
  final shared = achar('xl/sharedStrings.xml');
  if (shared != null) {
    for (final m
        in RegExp(r'<si\b[^>]*>(.*?)</si>', dotAll: true).allMatches(shared)) {
      final corpo = m.group(1) ?? '';
      final textos = RegExp(r'<t\b[^>]*>(.*?)</t>', dotAll: true)
          .allMatches(corpo)
          .map((t) => _decodificarXml(t.group(1) ?? ''))
          .join();
      strings.add(textos);
    }
  }

  final nomes = <String>[];
  final workbook = achar('xl/workbook.xml');
  if (workbook != null) {
    for (final m
        in RegExp(r'<sheet\b[^>]*\bname="([^"]*)"').allMatches(workbook)) {
      nomes.add(_decodificarXml(m.group(1) ?? 'Planilha'));
    }
  }

  final planilhas = zip.keys
      .where((n) => RegExp(r'^xl/worksheets/sheet\d+\.xml$').hasMatch(n))
      .toList()
    ..sort((a, b) {
      int numero(String n) =>
          int.tryParse(RegExp(r'sheet(\d+)\.xml').firstMatch(n)!.group(1)!) ?? 0;
      return numero(a).compareTo(numero(b));
    });

  final trechos = <TrechoDocumento>[];
  for (var i = 0; i < planilhas.length; i++) {
    final xml = achar(planilhas[i]);
    if (xml == null) continue;
    final linhas = <String>[];
    for (final linhaMatch
        in RegExp(r'<row\b[^>]*>(.*?)</row>', dotAll: true).allMatches(xml)) {
      final linhaXml = linhaMatch.group(1) ?? '';
      final celulas = <int, String>{};
      var sequencial = 0;
      for (final m in RegExp(r'<c\b([^>]*?)(?:/>|>(.*?)</c>)', dotAll: true)
          .allMatches(linhaXml)) {
        final attrs = m.group(1) ?? '';
        final interno = m.group(2) ?? '';
        final ref = RegExp(r'\br="([A-Z]+)\d+"').firstMatch(attrs)?.group(1);
        final coluna = ref == null ? sequencial : _colunaDeLetras(ref);
        sequencial = coluna + 1;
        final tipo = RegExp(r'\bt="([^"]+)"').firstMatch(attrs)?.group(1) ?? '';
        String valor = '';
        if (tipo == 'inlineStr') {
          valor = RegExp(r'<t\b[^>]*>(.*?)</t>', dotAll: true)
              .allMatches(interno)
              .map((t) => _decodificarXml(t.group(1) ?? ''))
              .join();
        } else {
          final v = RegExp(r'<v\b[^>]*>(.*?)</v>', dotAll: true)
              .firstMatch(interno)
              ?.group(1);
          if (v != null) {
            final bruto = _decodificarXml(v);
            if (tipo == 's') {
              final indice = int.tryParse(bruto.trim());
              valor = indice != null && indice >= 0 && indice < strings.length
                  ? strings[indice]
                  : '';
            } else if (tipo == 'b') {
              valor = bruto.trim() == '1' ? 'VERDADEIRO' : 'FALSO';
            } else {
              valor = bruto;
            }
          }
        }
        valor = valor.replaceAll(RegExp(r'[\t\r\n]+'), ' ').trim();
        if (valor.isNotEmpty) celulas[coluna] = valor;
      }
      if (celulas.isEmpty) continue;
      final maior = celulas.keys.fold<int>(0, (a, b) => a > b ? a : b);
      final linha = List<String>.generate(
          maior + 1, (c) => celulas[c] ?? '');
      while (linha.isNotEmpty && linha.last.isEmpty) {
        linha.removeLast();
      }
      if (linha.any((c) => c.isNotEmpty)) linhas.add(linha.join('\t'));
    }
    if (linhas.isEmpty) continue;
    final nomeAba = i < nomes.length && nomes[i].trim().isNotEmpty
        ? nomes[i].trim()
        : 'Planilha ${i + 1}';
    trechos.add(TrechoDocumento(
      numero: trechos.length + 1,
      rotulo: 'aba $nomeAba',
      texto: linhas.join('\n'),
    ));
  }
  return _limitarTrechos(trechos);
}

int _colunaDeLetras(String letras) {
  var valor = 0;
  for (final unidade in letras.toUpperCase().codeUnits) {
    valor = valor * 26 + (unidade - 64);
  }
  return valor > 0 ? valor - 1 : 0;
}

// ---------------------------------------------------------------------- ZIP

int _u16(List<int> d, int i) => d[i] | (d[i + 1] << 8);

int _u32(List<int> d, int i) =>
    d[i] | (d[i + 1] << 8) | (d[i + 2] << 16) | (d[i + 3] << 24);

Map<String, List<int>>? _lerZip(List<int> dados) {
  if (dados.length < 22) return null;
  var eocd = -1;
  final minimo = dados.length - 65557 < 0 ? 0 : dados.length - 65557;
  for (var i = dados.length - 22; i >= minimo; i--) {
    if (_u32(dados, i) == 0x06054b50) {
      eocd = i;
      break;
    }
  }
  if (eocd < 0) return null;
  final total = _u16(dados, eocd + 10);
  var pos = _u32(dados, eocd + 16);
  final mapa = <String, List<int>>{};
  for (var n = 0; n < total; n++) {
    if (pos + 46 > dados.length || _u32(dados, pos) != 0x02014b50) return null;
    final metodo = _u16(dados, pos + 10);
    final comprimido = _u32(dados, pos + 20);
    final nomeLen = _u16(dados, pos + 28);
    final extraLen = _u16(dados, pos + 30);
    final comentLen = _u16(dados, pos + 32);
    final localOff = _u32(dados, pos + 42);
    if (pos + 46 + nomeLen > dados.length) return null;
    final nome = utf8.decode(dados.sublist(pos + 46, pos + 46 + nomeLen),
        allowMalformed: true);
    pos += 46 + nomeLen + extraLen + comentLen;
    if (localOff + 30 > dados.length || _u32(dados, localOff) != 0x04034b50) {
      continue;
    }
    final lNome = _u16(dados, localOff + 26);
    final lExtra = _u16(dados, localOff + 28);
    final inicio = localOff + 30 + lNome + lExtra;
    final fim = inicio + comprimido;
    if (inicio < 0 || fim > dados.length || fim < inicio) continue;
    List<int> conteudo;
    if (metodo == 0) {
      conteudo = dados.sublist(inicio, fim);
    } else if (metodo == 8) {
      try {
        conteudo = ZLibDecoder(raw: true).convert(dados.sublist(inicio, fim));
      } catch (_) {
        continue;
      }
    } else {
      continue;
    }
    mapa[nome] = conteudo;
  }
  return mapa.isEmpty ? null : mapa;
}

// ---------------------------------------------------------------------- PDF

class _PdfObjeto {
  _PdfObjeto(this.dict, this.stream);
  final String dict;
  final List<int>? stream;
}

({List<TrechoDocumento> trechos, String aviso}) _lerPdf(List<int> bytes) {
  final bruto = latin1.decode(bytes, allowInvalid: true);
  final cabeca = bruto.length > 1024 ? bruto.substring(0, 1024) : bruto;
  if (!bruto.startsWith('%PDF-') && !cabeca.contains('%PDF-')) {
    throw const DocumentoErro('Este arquivo não parece um PDF válido.');
  }
  if (RegExp(r'/Encrypt\b').hasMatch(bruto)) {
    throw const DocumentoErro(
        'Este PDF está protegido por senha. Remova a proteção ou exporte uma '
        'cópia sem senha para eu conseguir ler.');
  }

  final objetos = <int, _PdfObjeto>{};
  for (final m in RegExp(r'(\d+)\s+(\d+)\s+obj\b').allMatches(bruto)) {
    final numero = int.tryParse(m.group(1)!);
    if (numero == null) continue;
    final fimObj = bruto.indexOf('endobj', m.end);
    if (fimObj < 0) continue;
    final corpo = bruto.substring(m.end, fimObj);
    final idxStream = corpo.indexOf('stream');
    if (idxStream >= 0) {
      final dict = corpo.substring(0, idxStream);
      var inicio = idxStream + 6;
      if (inicio < corpo.length && corpo[inicio] == '\r') inicio++;
      if (inicio < corpo.length && corpo[inicio] == '\n') inicio++;
      var fim = corpo.lastIndexOf('endstream');
      if (fim > inicio) {
        if (corpo[fim - 1] == '\n') fim--;
        if (fim > inicio && corpo[fim - 1] == '\r') fim--;
        objetos[numero] = _PdfObjeto(
          dict,
          corpo.substring(inicio, fim).codeUnits,
        );
        continue;
      }
    }
    objetos.putIfAbsent(numero, () => _PdfObjeto(corpo, null));
  }

  List<int>? inflar(_PdfObjeto obj) {
    final dados = obj.stream;
    if (dados == null) return null;
    final filtro = RegExp(r'/Filter\s*(\[[^\]]*\]|/[A-Za-z0-9]+)')
            .firstMatch(obj.dict)
            ?.group(1) ??
        '';
    if (filtro.isEmpty) return dados;
    if (!filtro.contains('FlateDecode')) return null;
    try {
      return ZLibDecoder().convert(dados);
    } catch (_) {
      try {
        return ZLibDecoder(raw: true).convert(dados);
      } catch (_) {
        return null;
      }
    }
  }

  String conteudoDe(int pagina) {
    final objeto = objetos[pagina];
    if (objeto == null) return '';
    final refs = <int>[];
    final achado = RegExp(r'/Contents\s*(\[[^\]]*\]|\d+\s+\d+\s+R)')
        .firstMatch(objeto.dict);
    if (achado != null) {
      for (final r
          in RegExp(r'(\d+)\s+\d+\s+R').allMatches(achado.group(1)!)) {
        final ref = int.tryParse(r.group(1)!);
        if (ref != null) refs.add(ref);
      }
    }
    final saida = StringBuffer();
    for (final ref in refs) {
      final obj = objetos[ref];
      if (obj == null) continue;
      final dados = inflar(obj);
      if (dados == null) continue;
      saida.write(latin1.decode(dados, allowInvalid: true));
      saida.write('\n');
    }
    return _textoDeConteudo(saida.toString());
  }

  final paginas = objetos.entries
      .where((e) => RegExp(r'/Type\s*/Page\b').hasMatch(e.value.dict))
      .map((e) => e.key)
      .toList()
    ..sort();

  final trechos = <TrechoDocumento>[];
  for (final pagina in paginas) {
    final texto = conteudoDe(pagina);
    if (texto.trim().isEmpty) continue;
    trechos.add(TrechoDocumento(
      numero: trechos.length + 1,
      rotulo: 'p. ${trechos.length + 1}',
      texto: texto.trim(),
    ));
  }

  if (trechos.isEmpty) {
    // PDF sem lista de páginas legível: tenta todos os fluxos com texto.
    final saida = StringBuffer();
    for (final obj in objetos.values) {
      final dados = inflar(obj);
      if (dados == null) continue;
      final conteudo = latin1.decode(dados, allowInvalid: true);
      if (!conteudo.contains('BT')) continue;
      final texto = _textoDeConteudo(conteudo);
      if (texto.trim().isNotEmpty) saida.writeln(texto.trim());
    }
    final texto = saida.toString().trim();
    if (texto.length >= 20) {
      trechos.add(TrechoDocumento(numero: 1, rotulo: 'trecho 1', texto: texto));
    }
  }

  if (trechos.isEmpty) {
    throw const DocumentoErro(
        'Não consegui extrair texto deste PDF. Ele pode ser digitalizado (só '
        'imagem), estar protegido ou usar uma fonte que não consigo ler; não vou '
        'inventar o conteúdo.');
  }
  return _limitarTrechos(trechos);
}

bool _delimitadorPdf(String c) {
  final codigo = c.codeUnitAt(0);
  if (codigo <= 32) return true;
  return const {'(', ')', '<', '>', '[', ']', '{', '}', '/', '%'}.contains(c);
}

({String texto, int fim}) _lerLiteralPdf(String s, int inicio) {
  final saida = StringBuffer();
  var i = inicio + 1;
  var nivel = 1;
  while (i < s.length) {
    final c = s[i];
    if (c == '\\') {
      i++;
      if (i >= s.length) break;
      final e = s[i];
      switch (e) {
        case 'n':
          saida.write('\n');
          i++;
        case 'r':
          saida.write('\r');
          i++;
        case 't':
          saida.write('\t');
          i++;
        case 'b':
          saida.write('\b');
          i++;
        case 'f':
          saida.write('\f');
          i++;
        case '(':
        case ')':
        case '\\':
          saida.write(e);
          i++;
        case '\r':
          i++;
          if (i < s.length && s[i] == '\n') i++;
        case '\n':
          i++;
        default:
          if (RegExp(r'[0-7]').hasMatch(e)) {
            var oct = e;
            i++;
            for (var k = 0; k < 2 && i < s.length && RegExp(r'[0-7]').hasMatch(s[i]);
                k++) {
              oct += s[i];
              i++;
            }
            saida.writeCharCode(int.parse(oct, radix: 8));
          } else {
            saida.write(e);
            i++;
          }
      }
      continue;
    }
    if (c == '(') {
      nivel++;
      saida.write(c);
      i++;
      continue;
    }
    if (c == ')') {
      nivel--;
      i++;
      if (nivel == 0) break;
      saida.write(c);
      continue;
    }
    saida.write(c);
    i++;
  }
  return (texto: saida.toString(), fim: i);
}

String _decodificarHexPdf(String hex) {
  var limpo = hex.replaceAll(RegExp(r'[^0-9a-fA-F]'), '');
  if (limpo.length.isOdd) limpo = '${limpo}0';
  final bytes = <int>[];
  for (var i = 0; i + 1 < limpo.length; i += 2) {
    bytes.add(int.parse(limpo.substring(i, i + 2), radix: 16));
  }
  if (bytes.length >= 2 && bytes[0] == 0xFE && bytes[1] == 0xFF) {
    return _utf16(bytes.sublist(2), little: false);
  }
  if (bytes.length >= 2 && bytes[0] == 0xFF && bytes[1] == 0xFE) {
    return _utf16(bytes.sublist(2), little: true);
  }
  return latin1.decode(bytes, allowInvalid: true);
}

String _textoDeConteudo(String s) {
  final saida = StringBuffer();
  final pilha = <Object>[];
  final arrays = <List<Object>>[];
  void adicionar(Object valor) {
    if (arrays.isNotEmpty) {
      arrays.last.add(valor);
    } else {
      pilha.add(valor);
    }
  }

  var i = 0;
  while (i < s.length) {
    final c = s[i];
    if (c == ' ' ||
        c == '\n' ||
        c == '\r' ||
        c == '\t' ||
        c == '\x00' ||
        c == '\f') {
      i++;
      continue;
    }
    if (c == '%') {
      while (i < s.length && s[i] != '\n' && s[i] != '\r') {
        i++;
      }
      continue;
    }
    if (c == '(') {
      final lido = _lerLiteralPdf(s, i);
      adicionar(lido.texto);
      i = lido.fim;
      continue;
    }
    if (c == '<') {
      if (i + 1 < s.length && s[i + 1] == '<') {
        i += 2;
        continue;
      }
      final fim = s.indexOf('>', i + 1);
      if (fim < 0) break;
      adicionar(_decodificarHexPdf(s.substring(i + 1, fim)));
      i = fim + 1;
      continue;
    }
    if (c == '>') {
      i += (i + 1 < s.length && s[i + 1] == '>') ? 2 : 1;
      continue;
    }
    if (c == '[') {
      arrays.add(<Object>[]);
      i++;
      continue;
    }
    if (c == ']') {
      if (arrays.isNotEmpty) {
        final lista = arrays.removeLast();
        if (arrays.isNotEmpty) {
          arrays.last.add(lista);
        } else {
          pilha.add(lista);
        }
      }
      i++;
      continue;
    }
    if (c == '/') {
      var j = i + 1;
      while (j < s.length && !_delimitadorPdf(s[j])) {
        j++;
      }
      adicionar('/${s.substring(i + 1, j)}');
      i = j;
      continue;
    }
    var j = i;
    while (j < s.length && !_delimitadorPdf(s[j])) {
      j++;
    }
    final token = s.substring(i, j);
    i = j == i ? i + 1 : j;
    final numero = double.tryParse(token);
    if (numero != null) {
      adicionar(numero);
      continue;
    }
    if (token == 'Tj' || token == "'" || token == '"') {
      if (token != 'Tj') saida.write('\n');
      Object? ultimo;
      if (arrays.isNotEmpty && arrays.last.isNotEmpty) {
        ultimo = arrays.last.last;
      } else if (pilha.isNotEmpty) {
        ultimo = pilha.last;
      }
      if (ultimo is String) saida.write(ultimo);
    } else if (token == 'TJ') {
      final op = pilha.isNotEmpty ? pilha.last : null;
      if (op is List) {
        for (final item in op) {
          if (item is String) {
            saida.write(item);
          } else if (item is num && item < -120) {
            saida.write(' ');
          }
        }
      }
    } else if (token == 'Td' ||
        token == 'TD' ||
        token == 'T*' ||
        token == 'Tm' ||
        token == 'ET') {
      saida.write('\n');
    }
    pilha.clear();
    arrays.clear();
  }

  final linhas = <String>[];
  for (final bruta in saida.toString().split('\n')) {
    final linha = bruta.replaceAll(RegExp(r'[ \t]+'), ' ').trim();
    if (linha.isNotEmpty) linhas.add(linha);
  }
  return linhas.join('\n');
}

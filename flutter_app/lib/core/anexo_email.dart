/// Anexo de documento local em rascunho de e-mail — Dart puro.
///
/// Sem Flutter, sem plugin e sem rede. Reconhece o pedido de anexo na frase
/// (“anexe o contrato.pdf”), escolhe o documento já lido na Fase 2 sem
/// inventar, e diz o tipo do arquivo. O envio continua dependendo do “sim”.
library;

import 'agenda.dart';
import 'documentos.dart';

const _mimesPorFormato = <String, String>{
  'pdf': 'application/pdf',
  'docx':
      'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  'xlsx':
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  'csv': 'text/csv',
  'txt': 'text/plain',
};

/// Tipo MIME do documento pelo nome do arquivo.
String mimeDoDocumento(String nome) {
  final formato = extensaoDocumento(nome) ?? '';
  return _mimesPorFormato[formato] ?? 'application/octet-stream';
}

/// Nome seguro para gravar o anexo na pasta temporária do app: sem pasta,
/// sem caracteres de controle e sem nomes reservados do sistema.
String nomeSeguroDeArquivo(String nome) {
  var limpo = nome.trim().split(RegExp(r'[\\/]')).last;
  limpo = limpo.replaceAll(RegExp(r'[\x00-\x1f"*?<>|:]'), '_').trim();
  if (limpo.isEmpty || limpo == '.' || limpo == '..') return 'anexo';
  if (limpo.length > 120) {
    final ponto = limpo.lastIndexOf('.');
    final extensao = ponto > 0 && limpo.length - ponto <= 6
        ? limpo.substring(ponto)
        : '';
    limpo = '${limpo.substring(0, 120 - extensao.length)}$extensao';
  }
  return limpo;
}

String _semAcento(String texto) {
  const de = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
  const para = 'aaaaaeeeeiiiiooooouuuucn';
  final saida = StringBuffer();
  for (final rune in texto.toLowerCase().runes) {
    final caractere = String.fromCharCode(rune);
    final indice = de.indexOf(caractere);
    saida.write(indice < 0 ? caractere : para[indice]);
  }
  return saida.toString();
}

String _normalizar(String texto) =>
    _semAcento(texto).replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();

/// Pedido de anexo reconhecido na frase.
class AnexoPedido {
  const AnexoPedido({
    this.documento,
    this.citado = '',
    this.ambiguo = false,
    this.faltouDocumento = false,
    this.candidatos = const [],
    this.clausula = '',
    this.textoParaEmail = '',
  });

  /// Documento escolhido; nulo quando faltou ou quando há ambiguidade.
  final DocumentoLocal? documento;

  /// Nome ou palavra que a pessoa citou para o anexo.
  final String citado;

  /// Mais de um documento serve para o pedido; [candidatos] lista os nomes.
  final bool ambiguo;

  /// Nenhum documento guardado serve para o pedido.
  final bool faltouDocumento;

  /// Nomes dos documentos guardados parecidos com o pedido.
  final List<String> candidatos;

  /// Trecho da frase que pediu o anexo.
  final String clausula;

  /// Frase sem a cláusula de anexo, para o e-mail ser montado só com o texto.
  final String textoParaEmail;
}

/// Resultado de ler a frase de e-mail já separando o pedido de anexo.
class PedidoEmailComAnexo {
  const PedidoEmailComAnexo({
    this.email,
    this.anexo,
    this.textoParaEmail = '',
  });

  final PedidoEmail? email;
  final AnexoPedido? anexo;
  final String textoParaEmail;
}

const _verbosAnexo = <String>[
  'anexe', 'anexar', 'anexa', 'anexando', 'anexado', 'anexada',
  'junte', 'junta', 'juntar', 'inclua', 'incluir', 'acrescente', 'acrescentar',
  'coloque', 'colocar', 'envie', 'enviar', 'envia', 'mande', 'mandar', 'manda',
];

/// Verbos que só valem como pedido de anexo quando a cláusula fala em anexo.
const _verbosQueExigemAnexo = <String>{
  'envie', 'enviar', 'envia', 'mande', 'mandar', 'manda',
};

final _verboAnexo = RegExp(
  '\\b(?:${_verbosAnexo.join('|')})\\b',
  caseSensitive: false,
);

final _prefixoValido = RegExp(
  r'(?:^|[\s,;.])(?:e|também|tambem|quero|preciso|pode|gostaria\s+de)\s*$',
  caseSensitive: false,
);

final _separadorFinal = RegExp(r'[,;.]$');

/// Palavras que não identificam o documento: só dizem que é um anexo.
const _ignoradas = <String>{
  'anexe', 'anexar', 'anexa', 'anexando', 'anexado', 'anexada',
  'junte', 'junta', 'juntar', 'inclua', 'incluir', 'acrescente', 'acrescentar',
  'coloque', 'colocar', 'envie', 'enviar', 'envia', 'mande', 'mandar', 'manda',
  'anexo', 'anexos', 'em', 'como', 'no', 'na', 'ao', 'a', 'o', 'os', 'as',
  'um', 'uma', 'uns', 'umas', 'de', 'do', 'da', 'dos', 'das', 'para', 'pra',
  'pro', 'com', 'e', 'por', 'favor', 'meu', 'minha', 'meus', 'minhas',
  'email', 'mail', 'gmail', 'mensagem', 'rascunho', 'correio',
  'documento', 'documentos', 'arquivo', 'arquivos', 'pdf', 'docx', 'xlsx',
  'csv', 'txt', 'planilha', 'planilhas', 'texto', 'ja', 'agora', 'tambem',
  'quero', 'preciso', 'pode', 'gostaria', 'responda', 'responder', 'responde',
  'dizendo', 'que', 'ele', 'ela', 'segue', 'vai', 'junto',
};

/// Tokens do pedido que podem nomear o documento (fora as palavras genéricas).
List<String> _tokensCitados(String clausula) => _normalizar(clausula)
    .split(' ')
    .where((t) => t.isNotEmpty && !_ignoradas.contains(t))
    .toList();

String _tokenDeNome(String nome) => _normalizar(nomeSemExtensao(nome));

String _limparAntes(String antes) {
  var t = antes.trimRight();
  t = t.replaceAll(RegExp(r'[,;.]\s*$'), '').trimRight();
  t = t.replaceAll(
    RegExp(r'\s+(?:e|também|tambem|quero|preciso|pode|gostaria\s+de)$',
        caseSensitive: false),
    '',
  ).trim();
  return t;
}

/// Procura a cláusula de anexo: verbo no começo, depois de vírgula/ponto ou
/// de “e”/“quero”/“preciso”/“pode”. Depois de “dizendo que…” não conta, para
/// “diga a ele que anexe o contrato” continuar sendo texto do e-mail.
({int inicio, String clausula})? _localizarClausula(String texto) {
  for (final m in _verboAnexo.allMatches(texto)) {
    final verbo = m.group(0)!.toLowerCase();
    final antes = texto.substring(0, m.start);
    final antesLimpo = antes.trimRight();
    var valido = antesLimpo.isEmpty ||
        _separadorFinal.hasMatch(antesLimpo) ||
        _prefixoValido.hasMatch(antes);
    if (!valido) continue;
    final clausula = texto.substring(m.start).trim();
    if (_verbosQueExigemAnexo.contains(verbo) &&
        !RegExp(r'\banexo\b', caseSensitive: false)
            .hasMatch(_normalizar(clausula))) {
      continue;
    }
    return (inicio: m.start, clausula: clausula);
  }
  return null;
}

AnexoPedido _resolverAnexo(
  String clausula,
  String textoParaEmail,
  List<DocumentoLocal> documentos,
) {
  final limpo = _normalizar(clausula);
  final tokens = _tokensCitados(clausula);
  final citado = tokens.join(' ');
  final nomes = [for (final d in documentos) d.nome];

  AnexoPedido ambiguo(List<DocumentoLocal> lista) => AnexoPedido(
        citado: citado,
        ambiguo: true,
        candidatos: [for (final d in lista) d.nome],
        clausula: clausula,
        textoParaEmail: textoParaEmail,
      );

  // 1. Nome inteiro do arquivo (com extensão) citado na frase.
  final porNomeCompleto = documentos.where((d) {
    final completo = _normalizar(d.nome);
    return completo.isNotEmpty &&
        RegExp('(?:^| )${RegExp.escape(completo)}(?: |\$)').hasMatch(limpo);
  }).toList();
  if (porNomeCompleto.length == 1) {
    return AnexoPedido(
      documento: porNomeCompleto.first,
      citado: porNomeCompleto.first.nome,
      clausula: clausula,
      textoParaEmail: textoParaEmail,
    );
  }
  if (porNomeCompleto.length > 1) return ambiguo(porNomeCompleto);

  // 2. Nome sem extensão inteiro na frase.
  final porBase = documentos.where((d) {
    final base = _tokenDeNome(d.nome);
    return base.isNotEmpty &&
        RegExp('(?:^| )${RegExp.escape(base)}(?: |\$)').hasMatch(limpo);
  }).toList();
  if (porBase.length == 1) {
    return AnexoPedido(
      documento: porBase.first,
      citado: porBase.first.nome,
      clausula: clausula,
      textoParaEmail: textoParaEmail,
    );
  }
  if (porBase.length > 1) return ambiguo(porBase);

  // 3. Palavra exclusiva de um documento (ignora palavras compartilhadas).
  if (tokens.isNotEmpty) {
    final pontuados = <({DocumentoLocal doc, int pontos})>[];
    for (final d in documentos) {
      final doDoc = _tokenDeNome(d.nome)
          .split(' ')
          .where((t) => t.length >= 3 && !_ignoradas.contains(t))
          .toSet();
      final compartilhado = <String>{};
      for (final outro in documentos) {
        if (outro.id == d.id) continue;
        final doOutro = _tokenDeNome(outro.nome)
            .split(' ')
            .where((t) => t.length >= 3 && !_ignoradas.contains(t))
            .toSet();
        compartilhado.addAll(doDoc.intersection(doOutro));
      }
      var pontos = 0;
      for (final t in tokens) {
        if (doDoc.contains(t) && !compartilhado.contains(t)) pontos++;
      }
      if (pontos > 0) pontuados.add((doc: d, pontos: pontos));
    }
    if (pontuados.isNotEmpty) {
      final maior = pontuados
          .map((p) => p.pontos)
          .fold<int>(0, (a, b) => a > b ? a : b);
      final melhores =
          pontuados.where((p) => p.pontos == maior).map((p) => p.doc).toList();
      if (melhores.length == 1) {
        return AnexoPedido(
          documento: melhores.first,
          citado: melhores.first.nome,
          clausula: clausula,
          textoParaEmail: textoParaEmail,
        );
      }
      return ambiguo(melhores);
    }
  }

  // 4. Sem nome de documento: “anexe o arquivo”, “anexe o documento”.
  if (tokens.isEmpty) {
    if (documentos.isEmpty) {
      return AnexoPedido(
        faltouDocumento: true,
        clausula: clausula,
        textoParaEmail: textoParaEmail,
      );
    }
    if (documentos.length == 1) {
      return AnexoPedido(
        documento: documentos.first,
        citado: documentos.first.nome,
        clausula: clausula,
        textoParaEmail: textoParaEmail,
      );
    }
    return ambiguo(documentos);
  }

  // 5. Citou um nome que não está entre os documentos guardados.
  return AnexoPedido(
    citado: citado,
    faltouDocumento: true,
    candidatos: nomes,
    clausula: clausula,
    textoParaEmail: textoParaEmail,
  );
}

AnexoPedido? _analisar(String texto, List<DocumentoLocal> documentos) {
  final original = texto.trim();
  if (original.length < 4) return null;
  final achado = _localizarClausula(original);
  if (achado == null) return null;
  final textoParaEmail = _limparAntes(original.substring(0, achado.inicio));
  return _resolverAnexo(achado.clausula, textoParaEmail, documentos);
}

/// Reconhece “anexe o contrato.pdf” (ou “anexe o contrato ao e-mail”).
///
/// Devolve nulo quando a frase não pede anexo. Nunca escolhe no chute entre
/// documentos parecidos: nesse caso marca [AnexoPedido.ambiguo] e lista os
/// nomes para a conversa perguntar.
AnexoPedido? pedidoDeAnexo(String texto, List<DocumentoLocal> documentos) =>
    _analisar(texto, documentos);

/// Lê a frase de e-mail separando o pedido de anexo do corpo.
///
/// “responda ao João dizendo que segue a proposta, anexe a proposta.pdf” vira
/// e-mail com corpo “Segue a proposta.” e anexo “proposta.pdf”.
PedidoEmailComAnexo interpretarPedidoEmailComAnexo(
  String texto,
  List<DocumentoLocal> documentos,
) {
  final anexo = _analisar(texto, documentos);
  final textoEmail = anexo?.textoParaEmail ?? texto.trim();
  return PedidoEmailComAnexo(
    email: pedidoDeEmail(textoEmail),
    anexo: anexo,
    textoParaEmail: textoEmail,
  );
}

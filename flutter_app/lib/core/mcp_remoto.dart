/// MCP remoto, em Dart puro.
///
/// Sem Flutter e sem rede: este arquivo modela servidores MCP, ferramentas
/// expostas, pedidos/respostas JSON-RPC e o registro local. A comunicação real
/// fica no serviço.
library;

import 'dart:convert';

/// Um servidor MCP registrado.
class ServidorMcp {
  const ServidorMcp({
    required this.id,
    required this.nome,
    required this.url,
    this.ativo = false,
    this.versaoProtocolo = '',
  });

  final String id;
  final String nome;
  final String url;
  final bool ativo;
  final String versaoProtocolo;

  ServidorMcp copiarCom({
    String? id,
    String? nome,
    String? url,
    bool? ativo,
    String? versaoProtocolo,
  }) =>
      ServidorMcp(
        id: id ?? this.id,
        nome: nome ?? this.nome,
        url: url ?? this.url,
        ativo: ativo ?? this.ativo,
        versaoProtocolo: versaoProtocolo ?? this.versaoProtocolo,
      );

  Map<String, Object?> paraMapa() => <String, Object?>{
        'id': id,
        'nome': nome,
        'url': url,
        'ativo': ativo,
        'versaoProtocolo': versaoProtocolo,
      };

  static ServidorMcp? deMapa(Object? bruto) {
    if (bruto is! Map) return null;
    final id = bruto['id']?.toString().trim() ?? '';
    final nome = bruto['nome']?.toString().trim() ?? '';
    final url = bruto['url']?.toString().trim() ?? '';
    if (id.isEmpty || url.isEmpty) return null;
    return ServidorMcp(
      id: id,
      nome: nome.isEmpty ? url : nome,
      url: url,
      ativo: bruto['ativo'] == true,
      versaoProtocolo: bruto['versaoProtocolo']?.toString() ?? '',
    );
  }
}

/// Uma ferramenta exposta por um servidor MCP.
class FerramentaMcp {
  const FerramentaMcp({
    required this.nome,
    this.descricao = '',
    this.schema = const {},
    this.servidorId = '',
  });

  final String nome;
  final String descricao;
  final Map<String, Object?> schema;
  final String servidorId;

  Map<String, Object?> paraMapa() => <String, Object?>{
        'nome': nome,
        'descricao': descricao,
        'schema': schema,
        'servidorId': servidorId,
      };

  static FerramentaMcp? deMapa(Object? bruto) {
    if (bruto is! Map) return null;
    final nome = bruto['nome']?.toString().trim() ?? '';
    if (nome.isEmpty) return null;
    return FerramentaMcp(
      nome: nome,
      descricao: bruto['descricao']?.toString() ?? '',
      schema: bruto['schema'] is Map
          ? Map<String, Object?>.from(bruto['schema'] as Map)
          : const {},
      servidorId: bruto['servidorId']?.toString() ?? '',
    );
  }
}

/// Pedido JSON-RPC 2.0.
class PedidoJsonRpc {
  const PedidoJsonRpc({
    required this.id,
    required this.metodo,
    this.parametros = const {},
  });

  final int id;
  final String metodo;
  final Map<String, Object?> parametros;

  Map<String, Object?> paraMapa() => <String, Object?>{
        'jsonrpc': '2.0',
        'id': id,
        'method': metodo,
        'params': parametros,
      };

  String paraJson() => jsonEncode(paraMapa());

  static PedidoJsonRpc? deMapa(Object? bruto) {
    if (bruto is! Map) return null;
    final id = bruto['id'];
    final metodo = bruto['method']?.toString().trim() ?? '';
    if (metodo.isEmpty) return null;
    return PedidoJsonRpc(
      id: id is num ? id.toInt() : 0,
      metodo: metodo,
      parametros: bruto['params'] is Map
          ? Map<String, Object?>.from(bruto['params'] as Map)
          : const {},
    );
  }
}

/// Resposta JSON-RPC 2.0.
class RespostaJsonRpc {
  const RespostaJsonRpc({
    this.id = 0,
    this.resultado,
    this.erro,
  });

  final int id;
  final Object? resultado;
  final Object? erro;

  bool get ok => erro == null;

  static RespostaJsonRpc? deMapa(Object? bruto) {
    if (bruto is! Map) return null;
    return RespostaJsonRpc(
      id: bruto['id'] is num ? (bruto['id'] as num).toInt() : 0,
      resultado: bruto['result'],
      erro: bruto['error'],
    );
  }
}

/// Extrai a URL de um texto.
String? extrairUrlMcp(String texto) {
  final m = RegExp(r'https?://[^ \t\r\n]+').firstMatch(texto.trim());
  if (m == null) return null;
  var url = m.group(0)!;
  while (url.endsWith('.') || url.endsWith(',') || url.endsWith(')')) {
    url = url.substring(0, url.length - 1);
  }
  return url.isEmpty ? null : url;
}

/// Detecta pedido de conexão MCP.
bool pedidoDeConexaoMcp(String texto) {
  final limpo = texto.trim().toLowerCase();
  if (limpo.isEmpty) return false;
  final falaConectar = RegExp(r'\b(conectar|conecta|adicionar|mcp)\b').hasMatch(limpo);
  final temUrl = extrairUrlMcp(texto) != null;
  return falaConectar && (temUrl || limpo.contains('mcp'));
}

/// Detecta pedido de listar ferramentas MCP.
bool pedidoDeListarFerramentasMcp(String texto) {
  final limpo = texto.trim().toLowerCase();
  return RegExp(r'\b(listar|ferramentas|tools)\b').hasMatch(limpo) &&
      limpo.contains('mcp');
}

/// Detecta pedido de chamar ferramenta MCP: "mcp servidor ferramenta {json}".
bool pedidoDeChamarFerramentaMcp(String texto) {
  final limpo = texto.trim().toLowerCase();
  return limpo.contains('mcp') &&
      RegExp(r'\b(chamar|executar|usar|call)\b').hasMatch(limpo);
}

/// Gera id a partir da URL.
String idDeServidorMcp(String url) {
  final limpa = url.trim().toLowerCase();
  var h = 5381;
  for (final c in limpa.codeUnits) {
    h = ((h << 5) + h + c) & 0x7fffffff;
  }
  return 'mcp-$h';
}

/// Registra servidor (evita duplicata por id/url).
List<ServidorMcp> registrarServidorMcp(
    List<ServidorMcp> lista, ServidorMcp novo) {
  if (lista.any((s) => s.id == novo.id || s.url == novo.url)) {
    return List.of(lista);
  }
  return [...lista, novo];
}

/// Remove servidor por id.
List<ServidorMcp> removerServidorMcp(List<ServidorMcp> lista, String id) =>
    lista.where((s) => s.id != id.trim()).toList();

/// Busca servidor por id.
ServidorMcp? buscarServidorMcp(List<ServidorMcp> lista, String id) {
  final alvo = id.trim();
  for (final s in lista) {
    if (s.id == alvo) return s;
  }
  return null;
}

/// Resumo do registro.
String resumoServidoresMcp(List<ServidorMcp> lista) {
  if (lista.isEmpty) return 'Nenhum servidor MCP registrado.';
  final linhas = <String>['Servidores MCP (${lista.length}):'];
  for (final s in lista) {
    final marca = s.ativo ? ' [ativo]' : '';
    linhas.add('• ${s.nome}$marca — ${s.url}');
  }
  return linhas.join('\n');
}

/// Mensagens honestas.
const mensagemMcpSemUrl = 'Informe a URL do servidor MCP (http/https).';
const mensagemMcpIndisponivel =
    'O MCP remoto não está disponível neste aparelho.';

// Aliases.
String? urlDe(String t) => extrairUrlMcp(t);
bool conectar(String t) => pedidoDeConexaoMcp(t);
bool listar(String t) => pedidoDeListarFerramentasMcp(t);
bool chamar(String t) => pedidoDeChamarFerramentaMcp(t);
String idDe(String u) => idDeServidorMcp(u);
List<ServidorMcp> registrar(List<ServidorMcp> l, ServidorMcp n) =>
    registrarServidorMcp(l, n);
List<ServidorMcp> remover(List<ServidorMcp> l, String id) =>
    removerServidorMcp(l, id);
ServidorMcp? buscar(List<ServidorMcp> l, String id) => buscarServidorMcp(l, id);
String resumo(List<ServidorMcp> l) => resumoServidoresMcp(l);
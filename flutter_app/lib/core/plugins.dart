/// MCP (Model Context Protocol): registro declarativo de ferramentas, recursos
/// e prompts de terceiros, com cliente mínimo de JSON-RPC.
///
/// Dart puro, sem Flutter e sem rede. O transporte real fica no serviço; aqui
/// mora o formato, a validação e o registro.
library;

import 'dart:convert';

/// Versão do protocolo MCP suportada.
const versaoMcp = '2024-11-05';

/// Métodos JSON-RPC do MCP.
const metodoMcpInitialize = 'initialize';
const metodoMcpToolsList = 'tools/list';
const metodoMcpToolsCall = 'tools/call';
const metodoMcpResourcesList = 'resources/list';
const metodoMcpResourcesRead = 'resources/read';
const metodoMcpPromptsList = 'prompts/list';
const metodoMcpPromptsGet = 'prompts/get';

/// Um pedido JSON-RPC 2.0.
class PedidoMcp {
  const PedidoMcp({
    required this.id,
    required this.metodo,
    this.parametros = const <String, Object?>{},
  });

  final Object id;
  final String metodo;
  final Map<String, Object?> parametros;

  Map<String, Object?> paraMapa() => <String, Object?>{
        'jsonrpc': '2.0',
        'id': id,
        'method': metodo,
        'params': parametros,
      };

  String paraJson() => jsonEncode(paraMapa());

  static PedidoMcp? deJson(String texto) {
    try {
      final mapa = jsonDecode(texto) as Map<String, Object?>;
      if (mapa['jsonrpc'] != '2.0') return null;
      final metodo = mapa['method'] as String?;
      if (metodo == null || metodo.isEmpty) return null;
      return PedidoMcp(
        id: mapa['id'] ?? 0,
        metodo: metodo,
        parametros: (mapa['params'] as Map?)?.cast<String, Object?>() ??
            const <String, Object?>{},
      );
    } catch (_) {
      return null;
    }
  }
}

/// Um erro JSON-RPC 2.0.
class ErroMcp {
  const ErroMcp({required this.codigo, required this.mensagem});

  final int codigo;
  final String mensagem;

  Map<String, Object?> paraMapa() => <String, Object?>{
        'code': codigo,
        'message': mensagem,
      };

  static const codigoMetodoNaoEncontrado = -32601;
  static const codigoParametroInvalido = -32602;
  static const codigoInterno = -32603;
}

/// Uma resposta JSON-RPC 2.0.
class RespostaMcp {
  const RespostaMcp({
    required this.id,
    this.resultado,
    this.erro,
  });

  final Object id;
  final Object? resultado;
  final ErroMcp? erro;

  bool get ok => erro == null;

  Map<String, Object?> paraMapa() => <String, Object?>{
        'jsonrpc': '2.0',
        'id': id,
        if (erro == null) 'result': resultado,
        if (erro != null) 'error': erro!.paraMapa(),
      };

  String paraJson() => jsonEncode(paraMapa());

  static RespostaMcp? deJson(String texto) {
    try {
      final mapa = jsonDecode(texto) as Map<String, Object?>;
      if (mapa['jsonrpc'] != '2.0') return null;
      final erroMapa = mapa['error'] as Map<String, Object?>?;
      final erro = erroMapa == null
          ? null
          : ErroMcp(
              codigo: (erroMapa['code'] as num?)?.toInt() ?? -32603,
              mensagem: (erroMapa['message'] as String?) ?? 'erro',
            );
      return RespostaMcp(
        id: mapa['id'] ?? 0,
        resultado: mapa['result'],
        erro: erro,
      );
    } catch (_) {
      return null;
    }
  }
}

/// Uma ferramenta exposta por um servidor MCP.
class FerramentaMcp {
  const FerramentaMcp({
    required this.nome,
    required this.descricao,
    this.esquema = const <String, Object?>{},
    this.risco = 'ler',
  });

  final String nome;
  final String descricao;
  final Map<String, Object?> esquema;
  final String risco;

  Map<String, Object?> paraMapa() => <String, Object?>{
        'name': nome,
        'description': descricao,
        'inputSchema': esquema,
      };
}

/// Um recurso exposto por um servidor MCP.
class RecursoMcp {
  const RecursoMcp({
    required this.uri,
    required this.nome,
    this.descricao = '',
    this.mimeType = 'text/plain',
  });

  final String uri;
  final String nome;
  final String descricao;
  final String mimeType;
}

/// Um prompt exposto por um servidor MCP.
class PromptMcp {
  const PromptMcp({
    required this.nome,
    this.descricao = '',
    this.argumentos = const <String>[],
  });

  final String nome;
  final String descricao;
  final List<String> argumentos;
}

/// Configuração de um servidor MCP. O comando é lista fechada no serviço.
class ServidorMcp {
  const ServidorMcp({
    required this.nome,
    required this.comando,
    this.args = const <String>[],
    this.env = const <String, String>{},
    this.habilitado = false,
  });

  final String nome;
  final String comando;
  final List<String> args;
  final Map<String, String> env;
  final bool habilitado;

  bool get configurado => nome.trim().isNotEmpty && comando.trim().isNotEmpty;
}

/// Registro declarativo de servidores e ferramentas MCP.
class RegistroMcp {
  RegistroMcp({List<ServidorMcp>? servidores})
      : _servidores = List<ServidorMcp>.of(servidores ?? const []);

  final List<ServidorMcp> _servidores;
  final List<FerramentaMcp> _ferramentas = <FerramentaMcp>[];

  List<ServidorMcp> get servidores =>
      List<ServidorMcp>.unmodifiable(_servidores);

  List<FerramentaMcp> get ferramentas =>
      List<FerramentaMcp>.unmodifiable(_ferramentas);

  void adicionarServidor(ServidorMcp servidor) {
    if (!_servidores.any((s) => s.nome == servidor.nome)) {
      _servidores.add(servidor);
    }
  }

  void adicionarFerramenta(FerramentaMcp ferramenta) {
    if (!_ferramentas.any((f) => f.nome == ferramenta.nome)) {
      _ferramentas.add(ferramenta);
    }
  }

  FerramentaMcp? ferramentaPorNome(String nome) {
    for (final ferramenta in _ferramentas) {
      if (ferramenta.nome == nome) return ferramenta;
    }
    return null;
  }
}

/// Comandos permitidos para servidores MCP locais (lista fechada).
const comandosMcpPermitidos = <String>[
  'node',
  'npx',
  'python',
  'python3',
];

bool comandoMcpPermitido(String comando) =>
    comandosMcpPermitidos.contains(comando.trim().toLowerCase());

/// Reconhece pedido de MCP no texto.
bool pedidoDeMcp(String texto) {
  final limpo = texto.trim().toLowerCase();
  if (limpo.isEmpty) return false;
  return limpo.startsWith('mcp:') ||
      limpo.contains('servidor mcp') ||
      limpo.contains('ferramenta mcp');
}

/// Limite de servidores MCP registrados.
const limiteServidoresMcp = 20;

/// Limite de ferramentas MCP por servidor.
const limiteFerramentasMcp = 100;

import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/mcp_remoto.dart';

/// Cliente MCP remoto (JSON-RPC 2.0 sobre HTTP).
class McpRemotoService {
  McpRemotoService({http.Client? cliente, SharedPreferences? prefs})
      : _cliente = cliente ?? http.Client(),
        _prefs = prefs;

  static const chaveServidores = 'jarvis.mcp.servidores';

  final http.Client _cliente;
  final SharedPreferences? _prefs;
  final Map<String, List<FerramentaMcp>> _ferramentas = {};

  Future<SharedPreferences> _instancia() async =>
      _prefs ?? await SharedPreferences.getInstance();

  Future<List<ServidorMcp>> carregarServidores() async {
    try {
      final prefs = await _instancia();
      final bruto = prefs.getString(chaveServidores);
      if (bruto == null || bruto.trim().isEmpty) return const [];
      final lista = jsonDecode(bruto);
      if (lista is! List) return const [];
      final saida = <ServidorMcp>[];
      for (final item in lista) {
        final s = ServidorMcp.deMapa(item);
        if (s != null) saida.add(s);
      }
      return saida;
    } catch (_) {
      return const [];
    }
  }

  Future<bool> salvarServidores(List<ServidorMcp> lista) async {
    try {
      final prefs = await _instancia();
      final dados = lista.map((s) => s.paraMapa()).toList();
      return await prefs.setString(chaveServidores, jsonEncode(dados));
    } catch (_) {
      return false;
    }
  }

  /// Conecta a um servidor MCP (initialize + tools/list).
  Future<ServidorMcp> conectar(String url) async {
    final id = idDeServidorMcp(url);
    final init = PedidoJsonRpc(id: 1, metodo: 'initialize', parametros: {
      'protocolVersion': '2024-11-05',
      'capabilities': {},
      'clientInfo': {'name': 'JARVIS', 'version': '1.0'},
    });
    final resposta = await _post(url, init);
    if (!resposta.ok) {
      throw McpRemotoErro('Falha ao inicializar: ${resposta.erro}');
    }
    // tools/list
    final listReq = PedidoJsonRpc(id: 2, metodo: 'tools/list', parametros: {});
    final listResp = await _post(url, listReq);
    final ferramentas = <FerramentaMcp>[];
    if (listResp.ok && listResp.resultado is Map) {
      final tools = (listResp.resultado as Map)['tools'];
      if (tools is List) {
        for (final t in tools) {
          if (t is Map) {
            final f = FerramentaMcp.deMapa({...Map<String, Object?>.from(t), 'servidorId': id});
            if (f != null) ferramentas.add(f);
          }
        }
      }
    }
    _ferramentas[id] = ferramentas;
    return ServidorMcp(
      id: id,
      nome: url,
      url: url,
      ativo: true,
      versaoProtocolo: '2024-11-05',
    );
  }

  List<FerramentaMcp> ferramentasDe(String servidorId) =>
      _ferramentas[servidorId] ?? const [];

  /// Chama uma ferramenta em um servidor.
  Future<Object?> chamarFerramenta(String url, String nome, Map<String, Object?> args) async {
    final req = PedidoJsonRpc(id: 3, metodo: 'tools/call', parametros: {
      'name': nome,
      'arguments': args,
    });
    final resp = await _post(url, req);
    if (!resp.ok) {
      throw McpRemotoErro('Falha ao chamar $nome: ${resp.erro}');
    }
    return resp.resultado;
  }

  Future<RespostaJsonRpc> _post(String url, PedidoJsonRpc pedido) async {
    try {
      final resposta = await _cliente.post(
        Uri.parse(url),
        headers: {'Content-Type': 'application/json'},
        body: pedido.paraJson(),
      );
      if (resposta.statusCode != 200) {
        return RespostaJsonRpc(id: pedido.id, erro: 'HTTP ${resposta.statusCode}');
      }
      final dados = jsonDecode(resposta.body);
      return RespostaJsonRpc.deMapa(dados) ??
          RespostaJsonRpc(id: pedido.id, erro: 'Resposta inválida');
    } catch (e) {
      return RespostaJsonRpc(id: pedido.id, erro: e.toString());
    }
  }
}

class McpRemotoErro implements Exception {
  const McpRemotoErro(this.mensagem);
  final String mensagem;
  @override
  String toString() => mensagem;
}
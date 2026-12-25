// ignore_for_file: avoid_print

import 'dart:convert';

import '../lib/core/mcp_remoto.dart';

void main() {
  final url = extrairUrlMcp('conectar mcp https://exemplo.com/mcp');
  assert(url == 'https://exemplo.com/mcp', 'url');

  assert(pedidoDeConexaoMcp('conectar mcp https://x.com/mcp'), 'conectar');
  assert(pedidoDeListarFerramentasMcp('listar ferramentas mcp'), 'listar');
  assert(pedidoDeChamarFerramentaMcp('mcp chamar ferramenta foo'), 'chamar');
  assert(!pedidoDeConexaoMcp('oi'), 'nao');

  final id = idDeServidorMcp('https://exemplo.com/mcp');
  assert(id.startsWith('mcp-'), 'id');

  final s = ServidorMcp(id: id, nome: 'srv', url: url!, ativo: true);
  var lista = registrarServidorMcp([], s);
  assert(lista.length == 1, 'registrar');
  lista = registrarServidorMcp(lista, s);
  assert(lista.length == 1, 'duplicata');
  assert(buscarServidorMcp(lista, id)?.url == url, 'buscar');
  lista = removerServidorMcp(lista, id);
  assert(lista.isEmpty, 'remover');

  // JSON-RPC
  final req = PedidoJsonRpc(id: 1, metodo: 'tools/list', parametros: {});
  final json = req.paraJson();
  assert(json.contains('tools/list'), 'json');
  final parsed = PedidoJsonRpc.deMapa(jsonDecode(json));
  assert(parsed != null && parsed.metodo == 'tools/list', 'parse pedido');

  final resp = RespostaJsonRpc(id: 1, resultado: {'ok': true});
  assert(resp.ok, 'resp ok');
  // RespostaJsonRpc has no paraMapa; test deMapa via map
  final r2 = RespostaJsonRpc.deMapa({'jsonrpc': '2.0', 'id': 1, 'result': {'ok': true}});
  assert(r2 != null && r2.ok, 'deMapa resp');

  // Ferramenta
  final f = FerramentaMcp(nome: 'foo', descricao: 'bar', servidorId: id);
  final fm = f.paraMapa();
  final fr = FerramentaMcp.deMapa(fm);
  assert(fr != null && fr.nome == 'foo', 'ferramenta roundtrip');

  // Servidor roundtrip
  final sm = s.paraMapa();
  final sr = ServidorMcp.deMapa(sm);
  assert(sr != null && sr.id == id, 'servidor roundtrip');

  assert(resumoServidoresMcp([]).contains('Nenhum'), 'resumo vazio');
  assert(resumoServidoresMcp([s]).contains('srv'), 'resumo');

  // alias
  assert(urlDe('x https://y.com/mcp') == 'https://y.com/mcp', 'alias urlDe');
  assert(conectar('mcp https://z.com'), 'alias conectar');
  assert(listar('listar ferramentas mcp'), 'alias listar');
  assert(chamar('mcp chamar x'), 'alias chamar');
  assert(idDe('https://a.com') .startsWith('mcp-'), 'alias idDe');
  assert(resumo([s]).contains('srv'), 'alias resumo');
  print('ok — mcp_remoto: servidores, ferramentas, JSON-RPC e aliases');
}

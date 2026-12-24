// Teste puro do bloco 7H: MCP (JSON-RPC, ferramentas, recursos e prompts).
// Rodar: dart --enable-asserts tool/mcp_test.dart
import '../lib/core/mcp.dart';
import '../lib/services/mcp_service.dart';

void main() {
  var erros = 0;
  void check(bool cond, String msg) {
    if (!cond) {
      erros++;
      print('FALHA: $msg');
    }
  }

  check(versaoMcp == '2024-11-05', 'versão do MCP');
  check(metodoMcpToolsList == 'tools/list', 'método tools/list');
  check(metodoMcpToolsCall == 'tools/call', 'método tools/call');

  final pedido = PedidoMcp(id: 1, metodo: metodoMcpToolsList);
  final json = pedido.paraJson();
  check(json.contains('"method":"tools/list"'), 'JSON do pedido');
  final lido = PedidoMcp.deJson(json);
  check(lido != null && lido.metodo == metodoMcpToolsList, 'lê o pedido');

  final resposta = RespostaMcp(id: 1, resultado: {'ok': true});
  check(resposta.ok, 'resposta ok');
  check(resposta.paraJson().contains('"result"'), 'JSON da resposta');
  final lidaResposta = RespostaMcp.deJson(resposta.paraJson());
  check(lidaResposta != null && lidaResposta.ok, 'lê a resposta');

  final erro = RespostaMcp(id: 2, erro: const ErroMcp(codigo: -32601, mensagem: 'não encontrado'));
  check(!erro.ok, 'resposta com erro não é ok');
  check(erro.paraJson().contains('"error"'), 'JSON do erro');

  check(PedidoMcp.deJson('{quebrado') == null, 'pedido quebrado é null');
  check(RespostaMcp.deJson('{quebrado') == null, 'resposta quebrada é null');

  final ferramenta = FerramentaMcp(nome: 'ler', descricao: 'lê', risco: 'ler');
  check(ferramenta.paraMapa()['name'] == 'ler', 'ferramenta para mapa');
  final recurso = RecursoMcp(uri: 'file:///a.txt', nome: 'a');
  check(recurso.uri == 'file:///a.txt', 'recurso');
  final prompt = PromptMcp(nome: 'resumir', argumentos: ['texto']);
  check(prompt.argumentos.length == 1, 'prompt');

  final registro = RegistroMcp();
  registro.adicionarServidor(const ServidorMcp(nome: 'local', comando: 'node', habilitado: true));
  check(registro.servidores.length == 1, 'registra servidor');
  registro.adicionarFerramenta(ferramenta);
  check(registro.ferramentas.length == 1, 'registra ferramenta');
  check(registro.ferramentaPorNome('ler') != null, 'busca ferramenta por nome');
  check(registro.ferramentaPorNome('x') == null, 'ferramenta ausente é null');

  // Não duplica.
  registro.adicionarServidor(const ServidorMcp(nome: 'local', comando: 'node'));
  check(registro.servidores.length == 1, 'servidor não duplica');
  registro.adicionarFerramenta(ferramenta);
  check(registro.ferramentas.length == 1, 'ferramenta não duplica');

  check(comandoMcpPermitido('node'), 'node é permitido');
  check(comandoMcpPermitido('Python3'), 'python3 é permitido');
  check(!comandoMcpPermitido('bash'), 'bash não é permitido');
  check(comandosMcpPermitidos.length == 4, 'quatro comandos permitidos');

  check(pedidoDeMcp('mcp: listar'), 'reconhece pedido de MCP');
  check(pedidoDeMcp('servidor mcp local'), 'reconhece servidor MCP');
  check(!pedidoDeMcp('oi'), 'conversa não vira MCP');

  check(limiteServidoresMcp == 20, 'limite de servidores');
  check(limiteFerramentasMcp == 100, 'limite de ferramentas');

  final servico = McpService();
  servico.registrarServidor(const ServidorMcp(nome: 'local', comando: 'node', habilitado: true));
  servico.registrarFerramenta(ferramenta);
  check(servico.ferramentaPorNome('ler') != null, 'serviço busca ferramenta');
  final p = servico.montarPedido(metodoMcpToolsList, 1);
  check(p.metodo == 'tools/list', 'serviço monta pedido');

  if (erros == 0) {
    print('OK: MCP — JSON-RPC, ferramentas, recursos, prompts, registro e '
        'comandos permitidos (7H).');
  } else {
    print('FALHOU: $erros problema(s).');
  }
}

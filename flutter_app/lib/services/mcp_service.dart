import '../core/mcp.dart';

/// Serviço MCP mínimo: registro e chamada por nome. O transporte real fica
/// fora do núcleo puro.
class McpService {
  McpService({RegistroMcp? registro}) : _registro = registro ?? RegistroMcp();

  final RegistroMcp _registro;

  RegistroMcp get registro => _registro;

  void registrarServidor(ServidorMcp servidor) {
    if (servidor.configurado && _registro.servidores.length < limiteServidoresMcp) {
      _registro.adicionarServidor(servidor);
    }
  }

  void registrarFerramenta(FerramentaMcp ferramenta) {
    if (_registro.ferramentas.length < limiteFerramentasMcp) {
      _registro.adicionarFerramenta(ferramenta);
    }
  }

  FerramentaMcp? ferramentaPorNome(String nome) =>
      _registro.ferramentaPorNome(nome);

  PedidoMcp montarPedido(String metodo, Object id,
          [Map<String, Object?> parametros = const <String, Object?>{}]) =>
      PedidoMcp(id: id, metodo: metodo, parametros: parametros);
}

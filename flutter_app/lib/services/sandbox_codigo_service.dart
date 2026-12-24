import 'dart:convert';
import 'dart:math';

import '../core/controle_pc.dart';
import '../core/pareamento.dart';
import '../core/sandbox_codigo.dart';
import 'controle_pc_service.dart';
import 'pareamento_store_prefs.dart';

/// Serviço do sandbox de código (bloco 7E da Fase 7).
///
/// O celular **não** roda código. Sem PC pareado, a resposta é o modo restrito
/// (`respostaDoModoRestrito`), que declara a ausência. Com PC pareado e a
/// credencial de controle (token + impressão do certificado), o pedido segue
/// para `POST /jarvis/sandbox` no PC, pelo mesmo canal HTTPS com certificado
/// preso do bloco 145 — e o PC roda o código em processo separado.
///
/// Falha de rede, de credencial ou de validação vira [ResultadoSandbox] de
/// falha com motivo; nunca sucesso inventado.
class SandboxCodigoService {
  SandboxCodigoService({
    required this.host,
    required this.credencial,
    EnvioAoPc? envio,
    Random? aleatorio,
    DateTime Function()? relogio,
  })  : _envio = envio ??
            ((endereco,
                    {metodo = 'GET',
                    cabecalhos = const <String, String>{},
                    corpo}) =>
                envioAoPcReal(
                  endereco,
                  metodo: metodo,
                  cabecalhos: cabecalhos,
                  corpo: corpo,
                  impressaoConfiada: credencial.certificado,
                )),
        _aleatorio = aleatorio ?? Random.secure(),
        _agora = relogio ?? DateTime.now;

  final String host;
  final CredencialDeControle credencial;
  final EnvioAoPc _envio;
  final Random _aleatorio;
  final DateTime Function() _agora;

  /// Caminho do sandbox no servidor de controle do PC.
  static const String rotaSandbox = '/jarvis/sandbox';

  /// O canal é sempre HTTPS: a impressão do certificado é conferida no
  /// handshake, e não há caminho HTTP alternativo.
  Uri get _base {
    final alvo = host.contains(':') ? '[$host]' : host;
    return Uri.parse('https://$alvo:${credencial.porta}');
  }

  Map<String, String> get _cabecalhos => {
        'Authorization': credencial.cabecalho,
        'Content-Type': 'application/json',
      };

  /// Pede ao PC pareado que rode o código.
  Future<ResultadoSandbox> executar(PedidoSandbox pedido) async {
    final erroLocal = validarPedidoSandbox(pedido);
    if (erroLocal != null) {
      return ResultadoSandbox.falhou(erroLocal,
          linguagem: pedido.linguagem.id);
    }
    if (!credencial.canalSeguro) {
      return ResultadoSandbox.falhou(
        'Este pareamento não tem o certificado do PC. Pareie de novo para '
        'delegar código com segurança.',
        linguagem: pedido.linguagem.id,
      );
    }
    final Map<String, Object?> envelope;
    try {
      envelope = pedidoDeSandbox(
        pedido: pedido,
        agora: _agora(),
        id: idDeSandbox(_aleatorio),
      );
    } on ArgumentError catch (e) {
      return ResultadoSandbox.falhou(e.message.toString(),
          linguagem: pedido.linguagem.id);
    }
    try {
      final resposta = await _envio(
        _base.replace(path: rotaSandbox),
        metodo: 'POST',
        cabecalhos: _cabecalhos,
        corpo: jsonEncode(envelope),
      );
      return lerRespostaDeSandbox(resposta.status, resposta.corpo);
    } on Object {
      return ResultadoSandbox.falhou(
        'Não consegui falar com o PC agora. Confira se ele está ligado, com o '
        'JARVIS aberto e na mesma rede.',
        linguagem: pedido.linguagem.id,
      );
    }
  }

  /// Caminho do aparelho: sem pareamento com controle, modo restrito; com
  /// pareamento, delega ao PC. Nunca executa nada no celular.
  static Future<ResultadoSandbox> delegarDoAparelho(
      PedidoSandbox pedido) async {
    final erroLocal = validarPedidoSandbox(pedido);
    if (erroLocal != null) {
      return ResultadoSandbox.falhou(erroLocal,
          linguagem: pedido.linguagem.id);
    }
    RegistroPareamento? registro;
    try {
      registro = await (await abrirPareamentoStore()).carregar();
    } catch (_) {
      registro = null;
    }
    final credencial = registro?.controle;
    if (registro == null || credencial == null) {
      return ResultadoSandbox.falhou(
        respostaDoModoRestrito(pedido,
            sinais: sinaisDeRiscoDoCodigo(pedido.codigo)),
        linguagem: pedido.linguagem.id,
      );
    }
    return SandboxCodigoService(host: registro.ip, credencial: credencial)
        .executar(pedido);
  }

  /// Resposta do modo restrito, sem tocar em rede nem em armazenamento.
  static ResultadoSandbox modoRestrito(PedidoSandbox pedido) =>
      ResultadoSandbox.falhou(
        respostaDoModoRestrito(pedido,
            sinais: sinaisDeRiscoDoCodigo(pedido.codigo)),
        linguagem: pedido.linguagem.id,
      );
}

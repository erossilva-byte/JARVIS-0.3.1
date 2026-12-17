import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../core/certificado.dart';
import '../core/controle_pc.dart';
import '../core/texto_vivo.dart';

/// Tipo de envio HTTP, injetável para teste.
typedef EnvioAoPc = Future<({int status, Object? corpo})> Function(
  Uri endereco, {
  String metodo,
  Map<String, String> cabecalhos,
  String? corpo,
});

/// Envio real, com prazo curto: rede local responde rápido ou não responde.
///
/// O canal é HTTPS com a impressão do PC presa: `badCertificateCallback` confere
/// o SHA-256 do certificado apresentado e derruba o handshake quando é outro.
/// Sem impressão gravada, nem tenta — é melhor recusar com explicação do que
/// mandar um comando de desligar sem saber quem está do outro lado.
Future<({int status, Object? corpo})> envioAoPcReal(
  Uri endereco, {
  String metodo = 'GET',
  Map<String, String> cabecalhos = const <String, String>{},
  String? corpo,
  String? impressaoConfiada,
}) async {
  final esperada = (impressaoConfiada ?? '').trim().toLowerCase();
  if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(esperada)) {
    throw const _FalhaDeRede(
        'Este pareamento não tem o certificado do PC. Pareie de novo para o '
        'celular saber com quem está falando.');
  }
  var visto = '';
  final cliente = HttpClient()
    ..connectionTimeout = const Duration(seconds: 5)
    ..badCertificateCallback = (cert, host, porta) {
      visto = impressaoDoDer(cert.der);
      return visto == esperada;
    };
  try {
    final pedido = await cliente.openUrl(metodo, endereco);
    pedido.headers.contentType = ContentType.json;
    cabecalhos.forEach(pedido.headers.set);
    if (corpo != null) pedido.write(corpo);
    final resposta = await pedido.close().timeout(const Duration(seconds: 8));
    final texto = await utf8.decoder.bind(resposta).join();
    Object? lido;
    if (texto.isNotEmpty) {
      try {
        lido = jsonDecode(texto);
      } on FormatException {
        lido = null;
      }
    }
    return (status: resposta.statusCode, corpo: lido);
  } on HandshakeException {
    throw _FalhaDeRede(visto.isEmpty
        ? comPersona('O PC respondeu por um canal que não é seguro. Confira se o JARVIS do ' 'PC está atualizado.'): comPersona('O certificado do PC mudou. Se você reinstalou o JARVIS no PC, esqueça ' 'o pareamento e pareie de novo.'));
  } on SocketException {
    throw _FalhaDeRede(comPersona('O PC não respondeu. Confira se ele está ligado, ' 'com o JARVIS aberto e na mesma rede Wi-Fi.'));
  } on TimeoutException {
    throw const _FalhaDeRede('O PC demorou demais para responder.');
  } finally {
    cliente.close(force: true);
  }
}

class _FalhaDeRede implements Exception {
  const _FalhaDeRede(this.mensagem);
  final String mensagem;
}

/// Manda ações autorizadas ao PC pareado.
///
/// A credencial vem do pareamento (bloco 127, estendido neste bloco): o PC
/// entrega porta e token quando o celular confirma a prova de 6 dígitos. Sem
/// credencial, este serviço nem é criado — a tela explica o que fazer.
///
/// Ação perigosa volta `pendente`: o PC pediu confirmação na tela dele. O
/// serviço então consulta o estado até o prazo, em vez de dizer que fez.
class ControlePcService {
  ControlePcService({
    required this.host,
    required this.credencial,
    EnvioAoPc? envio,
    this.espera = const Duration(seconds: 1),
    this.consultasMaximas = segundosDeConfirmacao + 5,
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

  /// Quanto esperar entre duas consultas de confirmação.
  final Duration espera;

  /// Teto de consultas: não fica consultando para sempre.
  final int consultasMaximas;

  final EnvioAoPc _envio;
  final Random _aleatorio;
  final DateTime Function() _agora;

  /// O canal é sempre HTTPS: a impressão do certificado é conferida no
  /// handshake, e não há caminho HTTP alternativo.
  Uri get _base {
    final alvo = host.contains(':') ? '[$host]' : host;
    return Uri.parse('https://$alvo:${credencial.porta}');
  }

  /// O PC mandou a impressão do certificado no pareamento?
  bool get canalSeguro => credencial.canalSeguro;

  Map<String, String> get _cabecalhos => {
        'Authorization': credencial.cabecalho,
        'Content-Type': 'application/json',
      };

  /// Pede a ação e acompanha a confirmação, quando o PC pedir.
  ///
  /// [aoAguardar] é chamado assim que o PC devolve `pendente`, para a tela
  /// mostrar “aguardando o computador” antes de a resposta final chegar.
  Future<RespostaDeControle> executar(
    AcaoDoPc acao, {
    String argumento = '',
    void Function()? aoAguardar,
  }) async {
    final id = idDeControle(_aleatorio);
    final Map<String, Object?> pedido;
    try {
      pedido = pedidoDeControle(
        acao: acao.chave,
        argumento: argumento,
        agora: _agora(),
        id: id,
      );
    } on ArgumentError catch (e) {
      return RespostaDeControle(
        estado: EstadoDoControle.falhou,
        id: id,
        erro: e.message.toString(),
      );
    }

    final RespostaDeControle enviada;
    try {
      final resposta = await _envio(
        _base.replace(path: '/jarvis/controle'),
        metodo: 'POST',
        cabecalhos: _cabecalhos,
        corpo: jsonEncode(pedido),
      );
      enviada = lerRespostaDeControle(resposta.status, resposta.corpo);
    } on _FalhaDeRede catch (e) {
      return RespostaDeControle(
        estado: EstadoDoControle.falhou,
        id: id,
        erro: e.mensagem,
      );
    } on Object {
      return RespostaDeControle(
        estado: EstadoDoControle.falhou,
        id: id,
        erro: 'Não consegui falar com o PC agora.',
      );
    }
    if (!enviada.pendente) return enviada;

    aoAguardar?.call();
    for (var tentativa = 0; tentativa < consultasMaximas; tentativa++) {
      await Future<void>.delayed(espera);
      try {
        final consulta = await _envio(
          _base.replace(path: '/jarvis/controle/$id'),
          metodo: 'GET',
          cabecalhos: _cabecalhos,
        );
        final agora = lerRespostaDeControle(consulta.status, consulta.corpo);
        if (!agora.pendente) return agora;
      } on _FalhaDeRede catch (e) {
        // Uma consulta perdida não cancela a ação: o PC pode estar ocupado
        // mostrando o aviso. Só desiste quando o prazo acaba.
        if (tentativa == consultasMaximas - 1) {
          return RespostaDeControle(
            estado: EstadoDoControle.falhou,
            id: id,
            erro: e.mensagem,
          );
        }
      } on Object {
        if (tentativa == consultasMaximas - 1) {
          return RespostaDeControle(
            estado: EstadoDoControle.falhou,
            id: id,
            erro: 'Não consegui confirmar com o PC se a ação foi aceita.',
          );
        }
      }
    }
    return RespostaDeControle(
      estado: EstadoDoControle.expirado,
      id: id,
      erro: 'Ninguém confirmou no PC em $segundosDeConfirmacao s. A ação não '
          'foi feita.',
    );
  }
}

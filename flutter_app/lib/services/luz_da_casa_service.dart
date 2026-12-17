import 'dart:async';

import 'package:http/http.dart' as http;

import '../core/luz_da_casa.dart';
import 'comandos_android_service.dart';
import 'luz_da_casa_store.dart';
import '../core/texto_vivo.dart';

/// Resultado de um pedido de luz, em texto falável.
class ResultadoLuz {
  const ResultadoLuz({
    required this.ok,
    required this.mensagem,
    this.perguntou = false,
    this.acao = '',
  });

  final bool ok;
  final String mensagem;

  /// A primeira vez: nada foi aceso, a frase é a pergunta.
  final bool perguntou;
  final String acao;
}

/// Executa “liga a luz” depois de decidir entre lanterna e lâmpada.
///
/// A escolha é memorizada na primeira resposta. A lâmpada é Shelly por HTTP
/// local, com prazo de 4 s. Sem lâmpada configurada, o texto diz isso em vez de
/// fingir que acendeu. Hue e Tuya não são suportados.
class LuzDaCasaService {
  LuzDaCasaService({
    LuzDaCasaStore? store,
    ExecutorComandosAndroid? comandos,
    Future<http.Response> Function(Uri)? buscar,
  })  : _store = store ?? LuzDaCasaStore(),
        _comandos = comandos ?? ExecutorComandosAndroid(),
        _buscar = buscar ?? _httpPadrao;

  final LuzDaCasaStore _store;
  final ExecutorComandosAndroid _comandos;
  final Future<http.Response> Function(Uri) _buscar;

  static Future<http.Response> _httpPadrao(Uri url) =>
      http.get(url).timeout(const Duration(seconds: 4));

  /// A frase é sobre luz? Devolve `null` quando não é.
  PedidoDeLuz? entender(String texto) => interpretarLuz(texto);

  /// Executa o pedido, ou pergunta na primeira vez.
  Future<ResultadoLuz> executar(PedidoDeLuz pedido) async {
    final escolha = await _store.carregarEscolha();
    final decisao = decidirLuz(pedido, escolha);
    switch (decisao.destino) {
      case DestinoDaLuz.perguntar:
        return ResultadoLuz(
          ok: false,
          perguntou: true,
          acao: pedido.resumo,
          mensagem: perguntaDeLuz,
        );
      case DestinoDaLuz.lanterna:
        final resultado = await _comandos.executar(
            decisao.ligar ? 'liga a lanterna' : 'desliga a lanterna');
        return ResultadoLuz(
          ok: resultado?.ok ?? false,
          acao: pedido.resumo,
          mensagem: resultado?.mensagem ??
              'A lanterna só funciona no app Android instalado.',
        );
      case DestinoDaLuz.lampada:
        return _lampada(decisao);
    }
  }

  /// Grava a escolha respondida (“lanterna”/“lâmpada”); `null` se não entendeu.
  Future<EscolhaDeLuz?> responder(String texto) async {
    final escolha = EscolhaDeLuz.daResposta(texto);
    if (escolha == null) return null;
    await _store.salvarEscolha(escolha);
    return escolha;
  }

  Future<ResultadoLuz> _lampada(DecisaoDeLuz decisao) async {
    final host = await _store.carregarHost();
    if (host.isEmpty) {
      return ResultadoLuz(
        ok: false,
        acao: decisao.ligar ? 'ligar a lâmpada' : 'desligar a lâmpada',
        mensagem: comPersona('A lâmpada da casa ainda não está configurada. Abra o JARVIS ' 'em Aparelho, seção “Luz da casa”, e informe o endereço da Shelly. ' 'Nada foi aceso.'),
      );
    }
    final url = enderecoDaShelly(host, ligar: decisao.ligar);
    if (url == null) {
      return ResultadoLuz(
        ok: false,
        acao: 'lâmpada da casa',
        mensagem: 'O endereço salvo da lâmpada não é válido. Use o IP local da '
            'Shelly, por exemplo 192.168.0.50. Nada foi aceso.',
      );
    }
    try {
      final resposta = await _buscar(url);
      final estado = estadoDaShelly(resposta.statusCode, resposta.body);
      if (estado == null) {
        return ResultadoLuz(
          ok: false,
          acao: 'lâmpada da casa',
          mensagem: 'A Shelly respondeu HTTP ${resposta.statusCode}, mas não '
              'confirmou o estado da lâmpada. Nada foi confirmado.',
        );
      }
      if (estado != decisao.ligar) {
        return ResultadoLuz(
          ok: false,
          acao: 'lâmpada da casa',
          mensagem: 'A Shelly respondeu, mas a lâmpada ficou '
              '${estado ? 'ligada' : 'desligada'}. O pedido não foi cumprido.',
        );
      }
      return ResultadoLuz(
        ok: true,
        acao: 'lâmpada da casa',
        mensagem: decisao.ligar
            ? 'Lâmpada da casa ligada e confirmada pela Shelly.'
            : 'Lâmpada da casa desligada e confirmada pela Shelly.',
      );
    } on TimeoutException {
      return ResultadoLuz(
        ok: false,
        acao: 'lâmpada da casa',
        mensagem: 'A Shelly não respondeu em 4 s. Confira se ela está na mesma '
            'rede. Nada foi confirmado.',
      );
    } catch (_) {
      return ResultadoLuz(
        ok: false,
        acao: 'lâmpada da casa',
        mensagem: 'Não consegui falar com a Shelly. Confira o endereço e a '
            'rede local. Nada foi confirmado.',
      );
    }
  }

  /// Pedido que gerou a pergunta, para executar assim que a pessoa responder.
  PedidoDeLuz? _pendente;

  /// A conversa está esperando a resposta da pergunta da luz?
  bool get aguardandoResposta => _pendente != null;

  /// Atalho usado pela conversa: entende o texto, executa a luz e espera a
  /// resposta da pergunta quando é a primeira vez.
  ///
  /// Resposta válida (“lanterna”/“lâmpada”) é gravada e o pedido pendente roda
  /// na hora — a pessoa já disse o que queria, não precisa pedir de novo.
  Future<ResultadoLuz?> executarTexto(String texto) async {
    final pedido = interpretarLuz(texto);
    if (pedido == null) {
      final aberto = _pendente;
      if (aberto == null) return null;
      final escolha = await responder(texto);
      if (escolha == null) return null;
      _pendente = null;
      final resultado = await executar(aberto);
      return ResultadoLuz(
        ok: resultado.ok,
        acao: resultado.acao,
        perguntou: false,
        mensagem: 'Memorizei: ${escolha.rotulo}. ${resultado.mensagem}',
      );
    }
    final resultado = await executar(pedido);
    if (resultado.perguntou) {
      _pendente = pedido;
    } else {
      _pendente = null;
    }
    return resultado;
  }
}

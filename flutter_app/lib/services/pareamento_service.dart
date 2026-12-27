import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../core/certificado.dart';
import '../core/comando_remoto.dart';
import '../core/controle_pc.dart';
import '../core/pareamento.dart';
import 'pareamento_store.dart';

/// Canal de pareamento do celular: um servidor HTTP só na rede local.
///
/// Rotas (todas recusam endereço fora da LAN):
/// - `GET  /jarvis/info`     — nome, versão, protocolo, recursos e o desafio;
/// - `POST /jarvis/parear`   — `{dispositivo, prova}`; devolve o token uma vez;
/// - `GET  /jarvis/status`   — exige `Authorization: Bearer <token>`; só leitura;
/// - `POST /jarvis/comando`  — exige o token; executa ação da lista fechada;
/// - `POST /jarvis/esquecer` — exige o token; revoga o acesso do PC.
///
/// O comando só existe quando a tela injeta [executarComando]; sem isso o
/// celular anuncia apenas o recurso `status` e o PC sabe que não deve mandar
/// nada. Nenhuma conexão sai do aparelho: o servidor só responde a quem chega
/// da própria rede local.
class PareamentoService {
  PareamentoService({
    this.porta = portaPareamento,
    this.nome = 'JARVIS no celular',
    this.versao = '',
    this.status,
    this.executarComando,
    this.onSync,
    this.store,
    this.relogio,
    this.aleatorio,
    this.certificado,
    this.gerarCertificado,
  });

  /// Porta pedida; 0 deixa o sistema escolher (usado nos testes).
  final int porta;
  final String nome;
  final String versao;

  /// Leitura do status do aparelho, injetada pela tela.
  final Future<Map<String, Object?>> Function()? status;

  /// Execução de comando, injetada pela tela.
  ///
  /// Sem esta função o canal continua só de leitura — é assim que a tela diz
  /// ao PC, pela negociação, o que aquela versão sabe fazer.
  final Future<Object?> Function(EnvelopeDeComando comando)? executarComando;

  /// Sincronização de memória/rotinas (C4): recebe o pacote do PC, aplica
  /// localmente e devolve o pacote do celular. Nulo = canal não sincroniza.
  final Future<Map<String, Object?>> Function(Map<String, Object?> pacoteRecebido)? onSync;

  final RegistroDeComandos _comandos = RegistroDeComandos();
  final ControleDeForcaBruta _forcaBruta = ControleDeForcaBruta();
  final List<String> _auditoria = <String>[];

  /// Últimos eventos locais de pareamento e comando (ADENDO F). Nada sai do
  /// aparelho; é só para conferir quem pareou, quem falhou e o que foi pedido.
  List<String> get auditoria => List<String>.unmodifiable(_auditoria);

  void _anotar(String evento) {
    _auditoria.add('${_agora().toIso8601String()} $evento');
    if (_auditoria.length > 100) _auditoria.removeAt(0);
  }

  /// Guarda o pareamento entre aberturas do app; nulo não grava nada.
  ///
  /// A tela abre o armazenamento de forma assíncrona e o entrega aqui depois
  /// de criar o serviço — por isso não é `final`.
  PareamentoStore? store;

  /// Injetáveis para teste: relógio e fonte de aleatoriedade.
  final DateTime Function()? relogio;
  final Random? aleatorio;

  /// Certificado TLS do canal. A tela entrega o que está gravado no aparelho;
  /// sem nenhum, o serviço gera um na primeira abertura (e o pareamento passa
  /// a exigir confiança na impressão dele).
  CertificadoDoCanal? certificado;

  /// Injetável para teste; o padrão gera o certificado de verdade.
  final CertificadoDoCanal Function()? gerarCertificado;

  /// O canal está de pé com TLS? Sem certificado ele nem sobe.
  bool get seguro => certificado != null;

  /// Impressão do certificado servido, hexadecimal minúsculo.
  String get impressao => certificado?.impressao ?? '';

  /// Código curto para conferir com a tela do PC.
  String get codigoCurto => certificado?.codigoCurto ?? '';

  HttpServer? _servidor;
  OfertaPareamento? oferta;
  RegistroPareamento? registro;

  /// Chamado quando o PC pareia ou é esquecido.
  void Function()? aoMudar;

  bool get aberto => _servidor != null;
  bool get pareado => registro != null;
  int get portaAtual => _servidor?.port ?? 0;

  DateTime _agora() => (relogio ?? DateTime.now)();
  Random _sorteio() => aleatorio ?? Random.secure();

  /// Sobe o servidor, se ainda não estiver de pé, e devolve o endereço real.
  Future<int> iniciar() async {
    final atual = _servidor;
    if (atual != null) return atual.port;
    // Sem certificado não existe canal: gerar cedo é melhor do que servir
    // HTTP puro “só desta vez”.
    final cert = certificado ??= (gerarCertificado ??
        () => gerarCertificadoDoCanal(nome: nome))();
    final contexto = SecurityContext()
      ..useCertificateChainBytes(utf8.encode(cert.certificadoPem))
      ..usePrivateKeyBytes(utf8.encode(cert.chavePem));
    final servidor = await HttpServer.bindSecure(
        InternetAddress.anyIPv4, porta, contexto,
        shared: false);
    _servidor = servidor;
    servidor.listen(_atender, onError: (_) {});
    return servidor.port;
  }

  /// Abre uma oferta nova: código de 6 dígitos, desafio e prazo.
  Future<OfertaPareamento> abrirOferta() async {
    await iniciar();
    final sorteio = _sorteio();
    final desafio =
        List<int>.generate(16, (_) => sorteio.nextInt(256))
            .map((b) => b.toRadixString(16).padLeft(2, '0'))
            .join();
    final nova = OfertaPareamento(
      codigo: gerarCodigoPareamento(sorteio),
      desafio: desafio,
      criadoEm: _agora(),
    );
    oferta = nova;
    aoMudar?.call();
    return nova;
  }

  /// Lê o pareamento gravado, se a tela ainda não tiver um em memória.
  Future<void> restaurar() async {
    final guardado = store;
    if (guardado == null || registro != null) return;
    final lido = guardado.carregar();
    if (lido == null) return;
    registro = lido;
    aoMudar?.call();
  }

  /// Esquece o PC: token e credencial de controle deixam de valer na hora.
  void esquecer() {
    registro = null;
    final guardado = store;
    if (guardado != null) unawaited(guardado.esquecer());
    aoMudar?.call();
  }

  Future<void> fechar() async {
    final servidor = _servidor;
    _servidor = null;
    oferta = null;
    await servidor?.close(force: true);
  }

  /// Endereços IPv4 da rede local, para digitar no PC.
  static Future<List<String>> enderecosLocais() async {
    try {
      final interfaces = await NetworkInterface.list(
          type: InternetAddressType.IPv4, includeLoopback: false);
      final lista = <String>[];
      for (final interface in interfaces) {
        for (final endereco in interface.addresses) {
          if (enderecoDaRedeLocal(endereco.address) &&
              !lista.contains(endereco.address)) {
            lista.add(endereco.address);
          }
        }
      }
      return lista;
    } on OSError {
      return const [];
    }
  }

  Future<void> _atender(HttpRequest pedido) async {
    final remoto = pedido.connectionInfo?.remoteAddress.address ?? '';
    // Fora da LAN (ou sem informação de origem), nada é respondido.
    if (!enderecoDaRedeLocal(remoto)) {
      await _responder(pedido, 403, {'erro': 'fora da rede local'});
      return;
    }
    final caminho = pedido.uri.path.replaceAll(RegExp(r'/+$'), '');
    try {
      if (pedido.method == 'GET' && caminho == '/jarvis/info') {
        await _info(pedido);
      } else if (pedido.method == 'POST' && caminho == '/jarvis/parear') {
        await _parear(pedido, remoto);
      } else if (pedido.method == 'GET' && caminho == '/jarvis/status') {
        await _status(pedido);
      } else if (pedido.method == 'POST' && caminho == '/jarvis/comando') {
        await _comando(pedido);
      } else if (pedido.method == 'POST' && caminho == '/jarvis/esquecer') {
        await _esquecer(pedido);
      } else if (pedido.method == 'POST' && caminho == '/jarvis/sync') {
        await _sync(pedido);
      } else {
        await _responder(pedido, 404, {'erro': 'rota desconhecida'});
      }
    } catch (_) {
      await _responder(pedido, 500, {'erro': 'falha ao atender o pedido'});
    }
  }

  Future<void> _info(HttpRequest pedido) async {
    final aberta = oferta;
    if (aberta == null || !aberta.valeEm(_agora())) {
      await _responder(pedido, 409, {
        'erro': 'sem oferta de pareamento aberta',
        'precisaOferta': true,
      });
      return;
    }
    await _responder(pedido, 200, {
      'nome': nome,
      'versao': versao,
      'tls': true,
      'impressao': impressao,
      ...negociacao(comando: executarComando != null),
      'desafio': aberta.desafio,
      'expiraEmSegundos': aberta.segundosRestantes(_agora()),
      'tentativas': aberta.tentativasRestantes,
    });
  }

  Future<void> _parear(HttpRequest pedido, String remoto) async {
    final agora = _agora();
    if (_forcaBruta.bloqueado(remoto, agora)) {
      final restam = _forcaBruta.segundosBloqueado(remoto, agora);
      await _responder(pedido, 429, {
        'erro': 'Muitas tentativas erradas. Tente de novo em $restam segundos.',
        'tenteEmSegundos': restam,
      });
      return;
    }
    final aberta = oferta;
    if (aberta == null) {
      await _responder(pedido, 409, {
        'erro': 'sem oferta de pareamento aberta',
        'precisaOferta': true,
      });
      return;
    }
    if (aberta.expirou(_agora())) {
      oferta = null;
      await _responder(pedido, 410, {'erro': 'a oferta expirou'});
      return;
    }
    final corpo = await _corpo(pedido);
    final dispositivo = (corpo['dispositivo'] ?? '').toString().trim();
    final prova = (corpo['prova'] ?? '').toString().trim();
    if (dispositivo.isEmpty || prova.isEmpty) {
      await _responder(pedido, 400, {'erro': 'faltou dispositivo ou prova'});
      return;
    }
    if (!aberta.conferirProva(prova, agora: agora)) {
      final restam = aberta.tentativasRestantes;
      if (restam <= 0) oferta = null;
      _forcaBruta.registrarFalha(remoto, agora);
      _anotar('parear:falha ip=$remoto');
      await _responder(pedido, 403, {
        'erro': 'código incorreto',
        'tentativasRestantes': restam < 0 ? 0 : restam,
      });
      return;
    }
    _forcaBruta.registrarSucesso(remoto);
    final token = tokenDePareamento(_sorteio());
    // O PC entrega a credencial de controle no mesmo corpo do pareamento. Se
    // ela vier torta, o pareamento continua só de leitura — nunca meio ligado.
    registro = RegistroPareamento(
      dispositivo: dispositivo.length > 80
          ? dispositivo.substring(0, 80)
          : dispositivo,
      ip: remoto,
      porta: pedido.connectionInfo?.remotePort ?? 0,
      token: token,
      criadoEm: _agora(),
      controle: credencialDeControleDe(corpo['controle']),
      mac: (corpo['mac'] is String && (corpo['mac'] as String).trim().isNotEmpty)
          ? (corpo['mac'] as String).trim()
          : null,
    );
    final guardado = store;
    if (guardado != null) await guardado.salvar(registro!);
    oferta = null;
    aoMudar?.call();
    _anotar('parear:ok dispositivo=${registro!.dispositivo}');
    await _responder(pedido, 200, {
      'token': token,
      'dispositivo': registro!.dispositivo,
      'nome': nome,
      'versao': versao,
      'tls': true,
      'impressao': impressao,
      ...negociacao(comando: executarComando != null),
    });
  }

  /// Executa um comando do PC pareado, depois de conferir token, protocolo,
  /// prazo, repetição, ação e ritmo — nesta ordem.
  Future<void> _comando(HttpRequest pedido) async {
    if (!_autorizado(pedido)) {
      await _responder(pedido, 401, {'ok': false, 'erro': 'token inválido ou ausente'});
      return;
    }
    final executar = executarComando;
    if (executar == null) {
      await _responder(pedido, 409, {
        'ok': false,
        'erro': 'Este celular está com o canal só de leitura: nenhuma tela registrou comandos.',
        'recursos': const [recursoStatus],
      });
      return;
    }
    final agora = _agora();
    final validacao = validarComando(
      await _corpo(pedido),
      agora: agora,
      idsUsados: _comandos.idsUsados,
    );
    if (!validacao.ok) {
      await _responder(pedido, validacao.codigoHttp, {'ok': false, 'erro': validacao.erro});
      return;
    }
    if (!_comandos.podeExecutar(agora)) {
      await _responder(pedido, 429, {
        'ok': false,
        'erro': 'Comandos demais em pouco tempo. Espere alguns segundos.',
      });
      return;
    }
    final comando = validacao.comando!;
    _comandos.registrar(comando.id, agora);
    _anotar('comando:${comando.acao} id=${comando.id}');
    try {
      final resultado = await executar(comando).timeout(const Duration(seconds: 10));
      await _responder(pedido, 200, {'ok': true, 'id': comando.id, 'resultado': resultado});
    } catch (_) {
      _anotar('comando:falha id=${comando.id}');
      await _responder(pedido, 500, {
        'ok': false,
        'id': comando.id,
        'erro': 'O celular recebeu o comando mas não conseguiu executar.',
      });
    }
  }

  Future<void> _status(HttpRequest pedido) async {
    if (!_autorizado(pedido)) {
      await _responder(pedido, 401, {'erro': 'token inválido ou ausente'});
      return;
    }
    final dados = status == null ? const <String, Object?>{} : await status!();
    await _responder(pedido, 200, {
      'nome': nome,
      'versao': versao,
      'atualizadoEm': _agora().toIso8601String(),
      'status': dados,
    });
  }

  Future<void> _esquecer(HttpRequest pedido) async {
    if (!_autorizado(pedido)) {
      await _responder(pedido, 401, {'erro': 'token inválido ou ausente'});
      return;
    }
    esquecer();
    _anotar('parear:esquecido');
    await _responder(pedido, 200, {'esquecido': true});
  }

  Future<void> _sync(HttpRequest pedido) async {
    if (!_autorizado(pedido)) {
      await _responder(pedido, 401, {'erro': 'token inválido ou ausente'});
      return;
    }
    if (onSync == null) {
      await _responder(pedido, 501, {'erro': 'sincronização não disponível neste aparelho'});
      return;
    }
    final corpo = await _corpo(pedido);
    final recebido = corpo['pacote'] is Map ? Map<String, Object?>.from(corpo['pacote'] as Map) : <String, Object?>{};
    final resposta = await onSync!(recebido);
    _anotar('sync:ok');
    await _responder(pedido, 200, resposta);
  }

  bool _autorizado(HttpRequest pedido) {
    final atual = registro;
    if (atual == null) return false;
    final cabecalho = pedido.headers.value(HttpHeaders.authorizationHeader) ?? '';
    if (!cabecalho.toLowerCase().startsWith('bearer ')) return false;
    final token = cabecalho.substring(7).trim();
    return iguaisEmTempoConstante(atual.token, token);
  }

  Future<Map<String, Object?>> _corpo(HttpRequest pedido) async {
    final texto = await utf8.decoder.bind(pedido).join();
    if (texto.isEmpty) return const {};
    if (texto.length > 4096) return const {};
    final lido = jsonDecode(texto);
    return lido is Map ? Map<String, Object?>.from(lido) : const {};
  }

  Future<void> _responder(
      HttpRequest pedido, int codigo, Map<String, Object?> corpo) async {
    pedido.response.statusCode = codigo;
    pedido.response.headers.contentType = ContentType.json;
    pedido.response.headers.set(HttpHeaders.cacheControlHeader, 'no-store');
    pedido.response.write(jsonEncode(corpo));
    await pedido.response.close();
  }
}

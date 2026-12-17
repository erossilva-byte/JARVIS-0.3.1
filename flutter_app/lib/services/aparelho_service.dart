import 'package:flutter/services.dart';

import '../core/aparelho.dart';
import '../core/dispositivo.dart';
import '../core/localizacao.dart';
import '../core/musica_do_aparelho.dart';
import '../core/pedido_apelido.dart';
import '../core/pedido_app.dart';

/// Ponte com o Android para as capacidades do aparelho.
///
/// Fora do Android (testes, Windows) o canal não existe: cada chamada devolve
/// erro explicado e a tela continua funcionando. Nada aqui declara sucesso sem
/// a resposta nativa.
class AparelhoService {
  AparelhoService({MethodChannel? canal})
      : _canal = canal ?? const MethodChannel('com.jarvis.nova/aparelho');

  final MethodChannel _canal;

  Future<Map<Object?, Object?>?> _chamar(
      String metodo, [Map<String, Object?> argumentos = const {}]) async {
    try {
      return await _canal
          .invokeMapMethod<Object?, Object?>(metodo, argumentos);
    } on MissingPluginException {
      throw const AparelhoIndisponivel(
          'Este aparelho não tem a ponte do Jarvis para os recursos do Android.');
    } on PlatformException catch (erro) {
      throw AparelhoIndisponivel(
          erro.message?.trim().isNotEmpty == true
              ? erro.message!
              : 'O Android recusou a ação.');
    }
  }

  Future<EstadoAparelho> status() async {
    final dados = await _chamar('status');
    return EstadoAparelho.deMapa(dados) ?? const EstadoAparelho();
  }

  /// Memória, armazenamento, bateria, rede e apps instalados, tudo do Android.
  Future<InfoDispositivo> infoDispositivo() async =>
      InfoDispositivo.deMapa(await _chamar('dispositivoInfo'));

  /// Abre o app pelo pacote e informa o que aconteceu de verdade.
  Future<ResultadoAparelho> abrirApp(String pacote) async =>
      ResultadoAparelho.deMapa(
          await _chamar('abrirApp', {'pacote': pacote}));

  /// Ensina (ou esquece) o apelido de um contato no aparelho.
  Future<ResultadoAparelho> aprenderApelido(PedidoApelido pedido) async =>
      ResultadoAparelho.deMapa(await _chamar('aprenderApelido', {
        'apelido': pedido.apelido,
        'nome': pedido.nome,
        'esquecer': pedido.esquecer,
      }));

  /// Apelidos já aprendidos neste aparelho: apelido → nome salvo.
  Future<Map<String, String>> apelidos() async {
    final dados = await _chamar('apelidos');
    final itens = dados?['itens'];
    if (itens is! Map) return const {};
    return {
      for (final entrada in itens.entries)
        if (entrada.value is String)
          entrada.key.toString(): entrada.value as String,
    };
  }

  /// Abre o app já na conversa, no rascunho, na busca ou na rota.
  Future<ResultadoAparelho> abrirComAcao(PedidoAppAcao pedido) async =>
      ResultadoAparelho.deMapa(await _chamar('abrirComAcao', {
        'app': pedido.app.chave,
        'acao': pedido.acao.chave,
        'alvo': pedido.alvo,
        'texto': pedido.texto,
      }));

  Future<bool> temAcessoNotificacoes() async {
    final dados = await _chamar('notificacoesAcesso');
    return dados?['ativo'] == true;
  }

  Future<ResultadoAparelho> abrirAjustesNotificacoes() async =>
      ResultadoAparelho.deMapa(await _chamar('abrirAjustesNotificacoes'));

  Future<List<NotificacaoAparelho>> notificacoes({int limite = 30}) async {
    final dados = await _chamar('notificacoes', {'limite': limite});
    final lista = dados?['itens'];
    if (lista is! List) return const [];
    return lista
        .map(NotificacaoAparelho.deMapa)
        .whereType<NotificacaoAparelho>()
        .toList();
  }

  Future<ResultadoAparelho> limparNotificacoes() async =>
      ResultadoAparelho.deMapa(await _chamar('limparNotificacoes'));

  /// Pede ao Android para reconectar o acesso às notificações e relê as que já
  /// estão na barra. Resolve o caso "acesso autorizado, lista vazia".
  Future<ResultadoAparelho> reconectarNotificacoes() async =>
      ResultadoAparelho.deMapa(await _chamar('notificacoesReconectar'));

  /// Responde pela propria notificacao (RemoteInput), sem abrir o app de
  /// mensagens. [chave] vem de [NotificacaoAparelho.chave]; sem ela, o Android
  /// usa a mensagem respondivel mais recente do [pacote].
  Future<ResultadoAparelho> responderNotificacao({
    required String texto,
    String chave = '',
    String? pacote,
  }) async {
    if (texto.trim().isEmpty) {
      return const ResultadoAparelho.erro(
          'Escreva a resposta antes de enviar.');
    }
    return ResultadoAparelho.deMapa(await _chamar('responderNotificacao', {
      'chave': chave,
      'pacote': pacote ?? '',
      'texto': texto.trim(),
    }));
  }

  /// Permissão e provedores de localização, sem pedir nenhuma leitura ainda.
  Future<EstadoLocalizacao> estadoLocalizacao() async =>
      EstadoLocalizacao.deMapa(await _chamar('localizacaoEstado'));

  /// Pede um ponto ao Android. Devolve a leitura, ou o motivo quando não dá.
  Future<LocalizacaoAparelho> localizacao() async =>
      LocalizacaoAparelho.deMapa(await _chamar('localizacao'));

  /// Ids dos apps de mensagem instalados, na ordem de [appsMensagem].
  Future<List<AppMensagem>> appsDisponiveis() async {
    final dados = await _chamar('appsMensagem');
    final lista = dados?['ids'];
    if (lista is List) {
      final ids = lista.whereType<String>().toSet();
      return appsMensagem.where((a) => ids.contains(a.id)).toList();
    }
    return const [];
  }

  Future<ResultadoAparelho> enviarMensagem(PedidoMensagem pedido) async {
    if (!pedido.pronto) {
      return const ResultadoAparelho.erro(
          'Informe o destinatário e o texto exato da mensagem.');
    }
    final dados = await _chamar('enviarMensagem', {
      'app': pedido.app.id,
      'destino': pedido.destino,
      'texto': pedido.texto,
    });
    return ResultadoAparelho.deMapa(dados);
  }

  /// Exporta todos os contatos em vCard para a pasta do app e devolve o
  /// caminho do arquivo. Quem decide para onde enviar é o usuário, no
  /// compartilhamento do Android.
  Future<ResultadoAparelho> exportarContatos() async {
    final dados = await _chamar('exportarContatos');
    return ResultadoAparelho(
      ok: dados?['ok'] == true,
      mensagem: (dados?['mensagem'] ?? 'O Android não respondeu à exportação.')
          .toString(),
      detalhes: {
        'quantidade': dados?['quantidade'],
        'nome': dados?['nome'],
        'caminho': dados?['caminho'],
        'bytes': dados?['bytes'],
      },
    );
  }

  /// Abre a folha de compartilhamento do Android com um arquivo exportado.
  Future<ResultadoAparelho> compartilharArquivo(String caminho) async =>
      ResultadoAparelho.deMapa(
          await _chamar('compartilharArquivo', {'caminho': caminho}));

  Future<List<ContatoAparelho>> buscarContatos(String nome) async {
    final dados = await _chamar('buscarContatos', {'nome': nome});
    final lista = dados?['itens'];
    if (lista is! List) return const [];
    return lista.map(ContatoAparelho.deMapa).whereType<ContatoAparelho>().toList();
  }

  /// Liga para [destino], no chip padrão ou no chip pedido.
  ///
  /// [chip] é 1 ou 2. O Android recusa quando o aparelho não tem esse chip, e
  /// nesse caso nada é discado por outro chip.
  Future<ResultadoAparelho> ligar(String destino, {int? chip}) async {
    if (destino.trim().isEmpty) {
      return const ResultadoAparelho.erro('Diga para quem ligar.');
    }
    return ResultadoAparelho.deMapa(await _chamar('ligar', {
      'destino': destino,
      if (chip != null) 'chip': chip,
    }));
  }

  /// Pede ao Android para encerrar a chamada ativa.
  ///
  /// Só responde `ok` quando o `TelecomManager` confirma que não há mais
  /// chamada. Sem chamada ativa, ou sem a permissão, nada é encerrado e a
  /// resposta diz o motivo.
  Future<ResultadoAparelho> encerrarLigacao() async =>
      ResultadoAparelho.deMapa(await _chamar('encerrarLigacao'));

  Future<EstadoAparelho> spotifyEstado() async {
    final dados = await _chamar('spotifyEstado');
    final estado = EstadoAparelho.deMapa(dados?['estado']);
    return estado ?? const EstadoAparelho();
  }

  Future<ResultadoAparelho> spotify(PedidoSpotify pedido) async {
    final dados = await _chamar('spotify', {
      'acao': pedido.acao.name,
      'faixa': pedido.faixa,
      'uri': pedido.uri,
      'pacote': pedido.pacote,
    });
    return ResultadoAparelho.deMapa(dados);
  }

  /// O que está tocando agora, lido da sessão de mídia do Android.
  ///
  /// Ação `estado` do mesmo canal da música: não muda nada no player, só lê
  /// título e artista. Sem sessão ativa, o Android responde que não há.
  Future<ResultadoAparelho> midiaAtual() async => ResultadoAparelho.deMapa(
        await _chamar('spotify', {'acao': 'estado', 'faixa': '', 'uri': ''}),
      );

  /// Pacotes dos apps de música conhecidos que estão instalados de verdade.
  ///
  /// O Dart manda a lista (fonte única) e o Android devolve só os presentes;
  /// fora do Android a lista vem vazia e a conversa recusa em vez de abrir um
  /// app que não existe.
  Future<List<String>> appsDeMusicaInstalados() async {
    final dados = await _chamar('appsMusica', {'pacotes': pacotesDeMusica});
    final lista = dados?['pacotes'];
    if (lista is! List) return const [];
    return lista.whereType<String>().toList();
  }

  /// Abre o app de música [pacote] e manda tocar uma única vez.
  ///
  /// O Android só responde `ok` quando a sessão de mídia daquele app fica
  /// tocando em até 8 s; sem isso a resposta diz que o play não foi visto.
  Future<ResultadoAparelho> tocarMusica(String pacote) async =>
      ResultadoAparelho.deMapa(
          await _chamar('midiaTocar', {'pacote': pacote}));

  /// Traz o Jarvis para a frente, acende a tela e garante o microfone ativo.
  Future<ResultadoAparelho> ativarEmSegundoPlano() async =>
      ResultadoAparelho.deMapa(await _chamar('ativarEmSegundoPlano'));

  /// Se o Android já autorizou `contatos`, `sms`, `telefone`, `microfone` ou
  /// `localizacao`. Serve para explicar antes do popup em vez de pedir no
  /// escuro — e para não abrir popup nenhum quando o acesso já existe.
  Future<bool> permissaoConcedida(String recurso) async {
    final dados = await _chamar('permissaoConcedida', {'recurso': recurso});
    return dados?['concedida'] == true;
  }

  /// `microfone`, `contatos`, `sms`, `telefone`, `notificacoes` ou `localizacao`.
  Future<ResultadoAparelho> pedirPermissao(String recurso) async =>
      ResultadoAparelho.deMapa(
          await _chamar('pedirPermissao', {'recurso': recurso}));

  Future<ResultadoAparelho> abrirAjustes(String ajuste) async =>
      ResultadoAparelho.deMapa(await _chamar('abrirAjustes', {'ajuste': ajuste}));
}

class AparelhoIndisponivel implements Exception {
  const AparelhoIndisponivel(this.mensagem);
  final String mensagem;
  @override
  String toString() => mensagem;
}

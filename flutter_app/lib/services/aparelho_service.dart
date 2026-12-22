import 'package:flutter/services.dart';

import '../core/aparelho.dart';
import '../core/confirmacao.dart';
import '../core/confirmacao_de_apps.dart';
import '../core/dispositivo.dart';
import '../core/localizacao.dart';
import '../core/pedido_apelido.dart';
import '../core/pedido_app.dart';
import '../core/rota_voz.dart';
import 'acessibilidade_service.dart';

/// Ponte com o Android para as capacidades do aparelho.
///
/// Fora do Android (testes, Windows) o canal não existe: cada chamada devolve
/// erro explicado e a tela continua funcionando. Nada aqui declara sucesso sem
/// a resposta nativa.
class AparelhoService {
  AparelhoService({MethodChannel? canal, AcessibilidadeService? acessibilidade})
      : _canal = canal ?? const MethodChannel('com.jarvis.nova/aparelho'),
        _acessibilidade = acessibilidade;

  final MethodChannel _canal;

  /// Quando existe, a ligação é conferida lendo a tela do telefone; sem ele
  /// (testes, telas sem automação) fica só a resposta do Android.
  final AcessibilidadeService? _acessibilidade;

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

  /// Abre o app de e-mail com destinatário, assunto e corpo preenchidos e,
  /// quando há [anexoCaminho], o arquivo temporário da pasta `anexos` do app.
  /// O envio continua sendo confirmado pela pessoa no app de e-mail.
  Future<ResultadoAparelho> comporEmail({
    required String destinatario,
    required String assunto,
    required String corpo,
    String? anexoCaminho,
    String? anexoMime,
  }) async {
    final caminho = anexoCaminho?.trim() ?? '';
    final dados = await _chamar('comporEmail', {
      'destinatario': destinatario.trim(),
      'assunto': assunto.trim(),
      'corpo': corpo.trim(),
      if (caminho.isNotEmpty) 'anexoCaminho': caminho,
      if (caminho.isNotEmpty) 'anexoMime': (anexoMime ?? '').trim(),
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

  /// Liga e, quando o Android diz que discou, confere na tela do telefone.
  ///
  /// A frase falada só diz "chamando" com a tela confirmando. Sem leitura (ou
  /// sem a automação autorizada), a resposta continua honesta: discou, confira
  /// no telefone.
  Future<ResultadoAparelho> ligar(String destino) async {
    if (destino.trim().isEmpty) {
      return const ResultadoAparelho.erro('Diga para quem ligar.');
    }
    final resultado = ResultadoAparelho.deMapa(
        await _chamar('ligar', {'destino': destino}));
    return _confirmarLigacao(resultado, destino);
  }

  Future<ResultadoAparelho> _confirmarLigacao(
      ResultadoAparelho resultado, String destino) async {
    final acessibilidade = _acessibilidade;
    if (!resultado.ok ||
        acessibilidade == null ||
        resultado.detalhes['discando'] != true) {
      return resultado;
    }
    try {
      // A tela de chamada chega um instante depois do discador: ler na hora
      // devolveria a tela anterior e a resposta diria que não confirmou.
      await Future<void>.delayed(const Duration(milliseconds: 1200));
      final (vista, _) = await acessibilidade.lerVista();
      final confirmacao = confirmarChamada(vista);
      final numero = (resultado.detalhes['numero'] as String?) ?? '';
      return ResultadoAparelho(
        ok: true,
        mensagem: fraseDaChamada(
            destino: destino, numero: numero, confirmacao: confirmacao),
        detalhes: {
          ...resultado.detalhes,
          'confirmado': confirmacao.confirmado,
          'confirmacao': confirmacao.motivo,
        },
      );
    } catch (_) {
      // Sem leitura a ligação continua valendo; a resposta do Android é a prova.
      return resultado;
    }
  }

  Future<EstadoAparelho> spotifyEstado() async {
    final dados = await _chamar('spotifyEstado');
    final estado = EstadoAparelho.deMapa(dados?['estado']);
    return estado ?? const EstadoAparelho();
  }

  /// Controla o Spotify e, ao tocar, confere a faixa na sessão de mídia.
  ///
  /// O Android diz que o pedido foi entregue; quem prova que é a música certa
  /// é o título que a sessão informa. Sem essa prova, a resposta do Android
  /// (que já é honesta) fica como está.
  Future<ResultadoAparelho> spotify(PedidoSpotify pedido) async {
    final dados = await _chamar('spotify', {
      'acao': pedido.acao.name,
      'faixa': pedido.faixa,
      'uri': pedido.uri,
    });
    return _confirmarFaixa(ResultadoAparelho.deMapa(dados), pedido);
  }

  ResultadoAparelho _confirmarFaixa(
      ResultadoAparelho resultado, PedidoSpotify pedido) {
    if (pedido.acao != AcaoSpotify.tocar || !resultado.ok) return resultado;
    final titulo = resultado.detalhes['titulo']?.toString() ?? '';
    if (titulo.trim().isEmpty) return resultado;
    final estado = resultado.detalhes['estado'];
    final confirmacao = confirmarFaixa(
      pedido: pedido.faixa,
      titulo: titulo,
      artista: resultado.detalhes['artista']?.toString() ?? '',
      tocando: estado is Map && estado['tocando'] == true,
    );
    if (!confirmacao.confirmada) return resultado;
    return ResultadoAparelho(
      ok: true,
      mensagem: fraseDaFaixa(
        pedido: pedido.faixa,
        confirmacao: confirmacao,
        base: resultado.mensagem,
      ),
      detalhes: {...resultado.detalhes, 'confirmado': true},
    );
  }

  /// Abre a rota e confere na tela do mapa, como a ligação é conferida no
  /// telefone. Sem leitura, a resposta continua sendo a do Android.
  Future<ResultadoAparelho> navegar(RotaPedida rota) async {
    final resultado = await abrirComAcao(PedidoAppAcao(
      app: rota.app == AppDeRota.waze ? AppComAcao.waze : AppComAcao.maps,
      acao: TipoAcaoApp.navegar,
      alvo: rota.destino,
    ));
    return _confirmarRota(resultado, rota);
  }

  Future<ResultadoAparelho> _confirmarRota(
      ResultadoAparelho resultado, RotaPedida rota) async {
    final acessibilidade = _acessibilidade;
    if (!resultado.ok || acessibilidade == null) return resultado;
    try {
      // O mapa leva um instante para desenhar a rota; ler antes devolveria a
      // tela anterior.
      await Future<void>.delayed(const Duration(milliseconds: 1500));
      final (vista, _) = await acessibilidade.lerVista();
      final confirmacao = confirmarRota(destino: rota.destino, tela: vista);
      return ResultadoAparelho(
        ok: true,
        mensagem: fraseDaRota(rota: rota, confirmacao: confirmacao),
        detalhes: {
          ...resultado.detalhes,
          'confirmado': confirmacao.confirmada,
          'confirmacao': confirmacao.motivo,
        },
      );
    } catch (_) {
      return resultado;
    }
  }

  /// O que está tocando agora, lido da sessão de mídia do Android.
  ///
  /// Ação `estado` do mesmo canal da música: não muda nada no player, só lê
  /// título e artista. Sem sessão ativa, o Android responde que não há.
  Future<ResultadoAparelho> midiaAtual() async => ResultadoAparelho.deMapa(
        await _chamar('spotify', {'acao': 'estado', 'faixa': '', 'uri': ''}),
      );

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

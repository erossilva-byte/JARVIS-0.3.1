import 'dart:async';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/aparelho.dart';
import '../core/hud.dart';
import '../core/notificacoes_voz.dart';
import '../core/tela_assistida.dart';
import 'acessibilidade_service.dart';
import 'aparelho_service.dart';
import 'fala_jarvis.dart';

/// Ponte com a pílula flutuante do Android.
///
/// A janela, o relógio e o status são nativos (`JarvisHud.kt`): a pílula não
/// pode sumir só porque o motor Flutter está ocupado. As ações que dependem do
/// app — calar, ler a tela, controlar a música — voltam por este canal e são
/// executadas por [HudAcoes], com os mesmos serviços que a voz usa.
class HudControle {
  HudControle._();

  static const canal = MethodChannel('com.jarvis.nova/hud');

  static Future<EstadoDoHud> estado() async =>
      EstadoDoHud.deMapa(await canal.invokeMethod<Object?>('estado'));

  static Future<EstadoDoHud> mostrar() async =>
      EstadoDoHud.deMapa(await canal.invokeMethod<Object?>('mostrar'));

  static Future<EstadoDoHud> esconder() async =>
      EstadoDoHud.deMapa(await canal.invokeMethod<Object?>('esconder'));

  static Future<void> abrirAjusteSobreposicao() =>
      canal.invokeMethod<void>('abrirAjusteSobreposicao');

  /// Liga o canal de volta: o Android chama `acao` com a chave do botão.
  ///
  /// Fica registrado uma vez, na abertura do app. Sem registro, um toque no HUD
  /// não faz nada — e a pílula avisa que a ação não está disponível.
  static void registrarAcoes(HudAcoes acoes) {
    canal.setMethodCallHandler((chamada) async {
      if (chamada.method != 'acao') return null;
      final argumentos = chamada.arguments;
      final id = argumentos is Map ? (argumentos['id'] ?? '').toString() : '';
      return acoes.executar(id);
    });
  }
}

/// Se a pílula fica ligada entre aberturas do app.
///
/// Fica gravado aqui, e não no Android, para a tela de configuração poder
/// mostrar e desfazer sem consultar a janela.
class HudConfig {
  HudConfig._();

  static const chaveHudAtivo = 'jarvis.hud.ativo';
  static const chaveAtalhosHud = 'jarvis.hud.atalhos';

  static bool _carregada = false;
  static bool _ativo = false;
  static List<String> _atalhos = const [];

  static bool get carregada => _carregada;
  static bool get ativo => _ativo;

  /// Os atalhos escolhidos, já limpos pelo catálogo.
  static List<String> get atalhos => List.unmodifiable(_atalhos);

  static Future<void> carregar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _ativo = prefs.getBool(chaveHudAtivo) ?? false;
      _atalhos = atalhosDeTexto(prefs.getString(chaveAtalhosHud) ?? '');
    } catch (_) {
      _ativo = false;
      _atalhos = const [];
    }
    _carregada = true;
  }

  /// Grava a escolha e volta na hora: a pílula abre sem esperar o disco.
  static Future<void> definir(bool ativo) async {
    _ativo = ativo;
    _carregada = true;
    unawaited(_gravar(ativo));
  }

  static Future<void> _gravar(bool ativo) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(chaveHudAtivo, ativo);
    } catch (_) {
      // Sem armazenamento a pílula vale só nesta sessão.
    }
  }

  /// Grava a escolha dos atalhos e volta na hora: a pílula relê sem esperar o
  /// disco, e o que não está no catálogo nunca chega a valer.
  static Future<void> definirAtalhos(Iterable<String> chaves) async {
    _atalhos = atalhosValidos(chaves);
    _carregada = true;
    unawaited(_gravarAtalhos(atalhosEmTexto(_atalhos)));
  }

  static Future<void> _gravarAtalhos(String texto) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(chaveAtalhosHud, texto);
    } catch (_) {
      // Sem armazenamento os atalhos valem só nesta sessão.
    }
  }

  static void reiniciarParaTeste() {
    _carregada = false;
    _ativo = false;
    _atalhos = const [];
  }
}

/// O que cada botão do HUD faz, com os serviços do app.
class HudAcoes {
  HudAcoes({
    AparelhoService? aparelho,
    AcessibilidadeService? acessibilidade,
    FalaJarvis? fala,
  })  : _aparelho = aparelho ?? AparelhoService(),
        _acessibilidade = acessibilidade ?? AcessibilidadeService(),
        _fala = fala ?? FalaJarvis();

  final AparelhoService _aparelho;
  final AcessibilidadeService _acessibilidade;
  final FalaJarvis _fala;

  /// Devolve a frase curta para a pílula mostrar (toast). Nunca lança.
  ///
  /// Ação do aparelho não passa por aqui: se chegou, é botão de app — e um id
  /// desconhecido devolve texto, não silêncio.
  Future<String> executar(String id) async {
    final atalho = atalhoDoHud(id);
    if (atalho != null) {
      // Atalho de app abre no próprio Android; daqui só sai o que é do Flutter.
      if (atalho.pacote.isNotEmpty) return 'Feito no aparelho.';
      try {
        return switch (atalho.chave) {
          'lerNotificacoes' => await _lerNotificacoes(),
          'statusAparelho' => await _statusDoAparelho(),
          _ => 'Atalho sem caminho: ${atalho.chave}',
        };
      } catch (erro) {
        return 'O HUD não conseguiu: $erro';
      }
    }
    final acao = acaoDoHud(id);
    if (acao == null) return 'Ação desconhecida no HUD: $id';
    if (acao.noAparelho) return 'Feito no aparelho.';
    try {
      return switch (acao.chave) {
        'pararFala' => await _pararFala(),
        'lerTela' => await _lerTela(),
        'musica' => await _musica(),
        'proxima' => await _spotify(const PedidoSpotify(AcaoSpotify.proxima)),
        'anterior' => await _spotify(const PedidoSpotify(AcaoSpotify.anterior)),
        _ => 'Ação sem caminho: ${acao.chave}',
      };
    } catch (erro) {
      return 'O HUD não conseguiu: $erro';
    }
  }

  /// Lê em voz alta o que está na barra; sem acesso, explica em vez de inventar.
  Future<String> _lerNotificacoes() async {
    if (!await _aparelho.temAcessoNotificacoes()) {
      return semAcessoAsNotificacoes;
    }
    final lista = await _aparelho.notificacoes();
    unawaited(_fala.falar(falaDeLeitura(lista)));
    if (lista.isEmpty) return 'Não há notificação na barra agora.';
    return lista.length == 1
        ? 'Lendo 1 notificação.'
        : 'Lendo ${lista.length} notificações.';
  }

  /// Fala bateria, rede e volume lidos do aparelho, sem inventar o que faltar.
  Future<String> _statusDoAparelho() async {
    final estado = await _aparelho.status();
    final frase = estado.descrever();
    unawaited(_fala.falar(frase));
    return frase;
  }

  Future<String> _pararFala() async {
    await _fala.parar();
    return 'Fala interrompida.';
  }

  Future<String> _lerTela() async {
    final (vista, motivo) = await _acessibilidade.lerVista();
    if (vista == null) return motivo;
    return resumoDaTelaVista(vista);
  }

  Future<String> _musica() async {
    // O botão é um só: pausa o que toca, toca o que está em pausa.
    final estado = await _aparelho.midiaAtual();
    final tocando = (estado.detalhes['estado'] as Map?)?['tocando'] == true ||
        estado.detalhes['tocando'] == true;
    return _spotify(
        PedidoSpotify(tocando ? AcaoSpotify.pausar : AcaoSpotify.continuar));
  }

  Future<String> _spotify(PedidoSpotify pedido) async {
    final resultado = await _aparelho.spotify(pedido);
    return resultado.mensagem;
  }
}

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/aparelho.dart';
import '../core/hud.dart';
import '../core/tela_assistida.dart';
import 'acessibilidade_service.dart';
import 'aparelho_service.dart';
import 'comandos_android_service.dart';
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

  static Future<EstadoDoHud> mostrar({ConfigHud? config}) async =>
      EstadoDoHud.deMapa(await canal.invokeMethod<Object?>(
          'mostrar', config == null ? null : {'config': config.paraMapa()}));

  static Future<EstadoDoHud> esconder() async =>
      EstadoDoHud.deMapa(await canal.invokeMethod<Object?>('esconder'));

  /// Reaplica posição, tamanho, opacidade, botões e animações na pílula.
  ///
  /// Fora do Android (teste, desktop) o canal não existe: o erro sobe para
  /// quem chamou decidir mostrar ou ignorar, nunca fingir que aplicou.
  static Future<EstadoDoHud> aplicarConfig(ConfigHud config) async =>
      EstadoDoHud.deMapa(await canal.invokeMethod<Object?>(
          'aplicarConfig', {'config': config.paraMapa()}));

  /// Informa ao HUD o estado falado do JARVIS (`ouvindo`, `falando`,
  /// `pensando` ou vazio). A pílula mostra e anima sem consultar o Flutter.
  static Future<void> informarVoz(String estado) =>
      canal.invokeMethod<void>('voz', {'voz': estado});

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
  static const chavePosicao = 'jarvis.hud.posicao';
  static const chaveEscala = 'jarvis.hud.escala';
  static const chaveOpacidade = 'jarvis.hud.opacidade';
  static const chaveHora = 'jarvis.hud.hora';
  static const chaveAnimacoes = 'jarvis.hud.animacoes';
  static const chaveBotoes = 'jarvis.hud.botoes';

  static bool _carregada = false;
  static bool _ativo = false;
  static ConfigHud _config = const ConfigHud();

  static bool get carregada => _carregada;
  static bool get ativo => _ativo;
  static ConfigHud get config => _config;

  static Future<void> carregar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _ativo = prefs.getBool(chaveHudAtivo) ?? false;
      _config = ConfigHud(
        posicao: posicaoHudDe(prefs.getString(chavePosicao)),
        escala: prefs.getDouble(chaveEscala) ?? ConfigHud.escalaPadrao,
        opacidade:
            prefs.getDouble(chaveOpacidade) ?? ConfigHud.opacidadePadrao,
        mostrarHora: prefs.getBool(chaveHora) ?? true,
        animacoes: prefs.getBool(chaveAnimacoes) ?? true,
        botoes: _lerBotoes(prefs.getString(chaveBotoes)),
      ).normalizada();
    } catch (_) {
      _ativo = false;
      _config = const ConfigHud();
    }
    _carregada = true;
  }

  static Set<String> _lerBotoes(String? texto) {
    if (texto == null || texto.trim().isEmpty) return <String>{};
    return {
      for (final chave in texto.split(','))
        if (chave.trim().isNotEmpty) chave.trim(),
    };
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

  /// Guarda a personalização no disco e pede ao Android para reaplicar na
  /// hora. A lista de botões vai como texto separado por vírgula para o
  /// Kotlin ler do mesmo jeito que o resto das preferências.
  static Future<void> salvarConfig(ConfigHud nova) async {
    final limpa = nova.normalizada();
    _config = limpa;
    _carregada = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(chavePosicao, limpa.posicao.name);
      await prefs.setDouble(chaveEscala, limpa.escala);
      await prefs.setDouble(chaveOpacidade, limpa.opacidade);
      await prefs.setBool(chaveHora, limpa.mostrarHora);
      await prefs.setBool(chaveAnimacoes, limpa.animacoes);
      await prefs.setString(chaveBotoes, limpa.botoesEfetivos.join(','));
    } catch (_) {
      // Sem armazenamento a escolha vale só nesta sessão.
    }
  }

  /// Salva a personalização e reaplica no Android; devolve `false` quando a
  /// ponte nativa não respondeu (fora do Android ou serviço fechado).
  static Future<bool> salvarEAplicar(ConfigHud nova) async {
    await salvarConfig(nova);
    try {
      await HudControle.aplicarConfig(nova.normalizada());
      return true;
    } catch (_) {
      return false;
    }
  }

  static void reiniciarParaTeste() {
    _carregada = false;
    _ativo = false;
    _config = const ConfigHud();
  }
}

/// O que cada botão do HUD faz, com os serviços do app.
class HudAcoes {
  HudAcoes({
    AparelhoService? aparelho,
    AcessibilidadeService? acessibilidade,
    FalaJarvis? fala,
    ExecutorComandosAndroid? comandos,
  })  : _aparelho = aparelho ?? AparelhoService(),
        _acessibilidade = acessibilidade ?? AcessibilidadeService(),
        _fala = fala ?? FalaJarvis(),
        _comandos = comandos ?? ExecutorComandosAndroid();

  final AparelhoService _aparelho;
  final AcessibilidadeService _acessibilidade;
  final FalaJarvis _fala;
  final ExecutorComandosAndroid _comandos;

  /// Devolve a frase curta para a pílula mostrar (toast). Nunca lança.
  ///
  /// Ação do aparelho não passa por aqui: se chegou, é botão de app — e um id
  /// desconhecido devolve texto, não silêncio.
  Future<String> executar(String id) async {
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
        'lanterna' => await _lanterna(),
        _ => 'Ação sem caminho: ${acao.chave}',
      };
    } catch (erro) {
      return 'O HUD não conseguiu: $erro';
    }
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

  /// Alterna a lanterna pelo mesmo canal de comandos que a voz usa. O Android
  /// confirma o estado real e devolve a mensagem; falha vira texto, não silêncio.
  Future<String> _lanterna() async {
    final resultado = await _comandos.executar('lanterna');
    return resultado?.mensagem ?? 'Não reconheci o comando de lanterna.';
  }
}
